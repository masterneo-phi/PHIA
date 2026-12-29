class_name PhiNet
extends RefCounted
## PHIA minimal server session + protocol parser.
##
## Same wire protocol as NeoPHI / Philly (CP932 lines over TCP).
## This is a deliberately small subset: login, map frames
## (#m57 / #m81 / #m121 / #m315 / classic #map), objects and
## characters (#mXX O), notices (name / mapset / area / world),
## chat and log lines, lists, time-of-day (#fx tod), and the
## automatic replies (#lag -> #end-lag, #remap -> #map).
## World transfer (#ch-srv) is followed with the reserve/trans
## handshake (different-host moves ask first).
##
## Events are Dictionaries with a "type" key, delivered through
## the event_received signal from poll().

signal event_received(event: Dictionary)
signal session_error(message: String)
signal session_closed

const CONNECT_TIMEOUT := 10.0
# NeoPHI TRANSFER_TIMEOUT: confirm/reserve/trans may legitimately
# take a while (character save/load between worlds); only the
# TCP connect itself is bounded by CONNECT_TIMEOUT.
const TRANSFER_TIMEOUT := 300.0
const KEEPALIVE_AFTER := 120.0
# NeoPHI MAX_LINES_PER_POLL shape: a login/transfer flood (old
# 7-cell DMs especially) must not be processed in one frame, or
# the main thread stalls and macOS shows the beachball
# (2026-12-25 live report).  Leftover lines stay buffered and
# are processed on the next poll, in order.
const MAX_LINES_PER_POLL := 120
const POLL_BUDGET_MSEC := 8

var host := ""
var port := 0
var char_id := ""
var map_size := 121  # requested: 121=11x11, 315=21x15 (only two)

var _tcp := StreamPeerTCP.new()
var _state := "idle"  # idle | connecting | open | closed
var _connect_deadline := 0.0
var _send_queue: Array[String] = []
var _out := PackedByteArray()
var _in := PackedByteArray()
var _last_recv_msec := 0
var _keepalive_sent := false
var _logged_in := false
var _logout_pending := false
var _logout_deadline := 0.0

# Parser state for the map frame being assembled.
var _cells: Array = []
var _chars: Array = []
var _name_magnify: Dictionary = {}  # #ex-obj S: display name -> {w,h,z}
var _map_w := 0
var _map_h := 0
var _map_dir := 0
var _abs_pos: Variant = null
var _dz_self: Variant = null
var _in_list := false
var _list_lines: Array = []
var _in_more := false
var _chara_clear_pending := true
var _eagle_cells: Array = []
var _eagle_w := 0
var _eagle_h := 0
var _eagle_pos := Vector2i.ZERO
var desired_map_size := 121
# NeoPHI system-magic auto-unequip (PhiAutoUnequip, stage 22):
# default on, re-equip (AutoEquipSystemMagic) default off.
var auto_unequip_enabled := true
var auto_equip := false
var _auto_unequip := PhiAutoUnequip.new()
# WireTrace diagnostic (NeoPHI stage 82/85): off unless
# [Debug] WireTrace=true; lines are drained by main to a file.
var wire_trace := false
var wire_trace_lines: Array[String] = []
var _wire_trace_count := 0
const WIRE_TRACE_CAP := 20000
var login_override: Array[String] = []
var _dst_tcp: StreamPeerTCP = null
var _dst_in := PackedByteArray()
var _dst_out := PackedByteArray()
var _transfer_stage := ""
var _transfer_host := ""
var _transfer_port := 0
var _transfer_deadline := 0.0
var _skipped_lines: Array = []
var _v6_frame := false
var _v6_w := 0
var _v6_h := 0
var _v6_dir := 0
var _v6_rows: Dictionary = {}
var _v6_arows: Dictionary = {}
var _v6_chars: Array = []


static func login_lines(p_char_id: String, p_map_size: int, include_open: bool = true) -> Array[String]:
	# Same shape as NeoPHI's login (Philly defaults), trimmed to
	# what PHIA displays: north-fixed solid map, absolute position,
	# height / edge / scene / tod declarations so the server sends
	# the H / E rows and phantom-view actors in the normal frame.
	var lines: Array[String] = []
	if include_open:
		lines.append("#open " + p_char_id)
	lines.append_array([
		"#version-cli 05107100",
		"#map-iv 2",
		"#status-iv 2",
		"#ex-switch eagleeye=form",
		"#ex-map size=57",  # NeoPHI shape: enter 7x7, upgrade after settling
		"#ex-map style=solid",
		"#ex-switch ex-move-recv=true",
		"#ex-switch ex-list-mode-end=true",
		"#ex-switch ex-disp-magic=true",
		"#ex-switch ex-abspos=true",
		"#ex-switch fx=1",
		"#ex-switch height=1",
		"#ex-switch fastmove=1",
		"#ex-switch pet=1",
		"#ex-switch job=1",
		"#ex-switch big=1",
		"#ex-switch edge=1",
		"#ex-switch scene=1",
		"#ex-switch tod=1",
	])
	return lines


static func post_register_lines(p_map_size: int = 57) -> Array[String]:
	# NeoPHI PhiSession.post_register_lines: remaining normal
	# session settings after character creation, same connection.
	return [
		"#ex-map size=%d" % p_map_size,
		"#ex-map style=solid",
		"#ex-switch ex-move-recv=true",
		"#ex-switch ex-list-mode-end=true",
		"#ex-switch ex-disp-magic=true",
		"#ex-switch ex-abspos=true",
		"#ex-switch fx=1",
		"#ex-switch height=1",
		"#ex-switch fastmove=1",
		"#ex-switch pet=1",
		"#ex-switch job=1",
		"#ex-switch big=1",
		"#ex-switch edge=1",
		"#ex-switch scene=1",
		"#ex-switch tod=1",
	]


func is_open() -> bool:
	return _state == "open" or _state == "connecting"


func connect_to(p_host: String, p_port: int, p_char_id: String) -> void:
	host = p_host
	port = p_port
	char_id = p_char_id
	_tcp = StreamPeerTCP.new()
	_send_queue.clear()
	_out = PackedByteArray()
	_in = PackedByteArray()
	_cells = []
	_chars = []
	_name_magnify.clear()
	_in_list = false
	_in_more = false
	_logged_in = false
	_logout_pending = false
	_keepalive_sent = false
	_cancel_transfer()
	_auto_unequip = PhiAutoUnequip.new()
	var err := _tcp.connect_to_host(host, port)
	if err != OK:
		_state = "closed"
		session_error.emit("接続出来ません: %s" % error_string(err))
		session_closed.emit()
		return
	_state = "connecting"
	_connect_deadline = Time.get_ticks_msec() / 1000.0 + CONNECT_TIMEOUT
	_last_recv_msec = Time.get_ticks_msec()


func send_line(line: String) -> void:
	if line.contains("\r") or line.contains("\n"):
		return
	# System magic: internal prefix, never forwarded; send
	# unequip first and remember the cast lines (NeoPHI).
	if line.begins_with(PhiAutoUnequip.CAST_PREFIX):
		var first := _auto_unequip.start(line, Time.get_ticks_msec() / 1000.0)
		if not first.is_empty():
			_send_queue.append(first)
		return
	# NeoPHI: user lines are dropped while a world transfer is in
	# flight (they would go to the old world), and internal
	# #wphi- lines are never forwarded.
	if line.begins_with("#wphi-"):
		return
	if _transfer_stage != "" and not line.begins_with("#"):
		return
	if line.begins_with("#ex-map size="):
		var v := line.trim_prefix("#ex-map size=").strip_edges()
		if v.is_valid_int():
			map_size = int(v)
	_send_queue.append(line)


func send_text(text: String) -> void:
	var lines := text.split("\n")
	if text.ends_with("\n") and not lines.is_empty() and lines[lines.size() - 1] == "":
		lines.remove_at(lines.size() - 1)
	for line in lines:
		send_line(line)


func send_system_magic(text: String, reequip: bool) -> void:
	# NeoPHI PhiSession.send_system_magic.
	if not auto_unequip_enabled:
		send_text(text)
		return
	var flag := "1" if (reequip and auto_equip) else "0"
	send_line(PhiAutoUnequip.CAST_PREFIX + flag + " " + "\t".join(text.split("\n")))


func close_list() -> void:
	# NeoPHI: tell the parser the list closed; send nothing.
	if _in_list:
		_in_list = false
		_list_lines = []
		_emit({"type": "list", "active": false, "lines": []})
		_emit({"type": "mode", "list": false})


func trace_key(kind: String, detail: String) -> void:
	trace_text(kind + " " + detail)


func trace_text(text: String) -> void:
	# NeoPHI trace_text, capped.
	if not wire_trace or _wire_trace_count >= WIRE_TRACE_CAP:
		return
	_wire_trace_count += 1
	wire_trace_lines.append("%d %s" % [Time.get_ticks_msec(), text])


func _trace_wire(kind: String, bytes: PackedByteArray) -> void:
	if not wire_trace or _wire_trace_count >= WIRE_TRACE_CAP:
		return
	_wire_trace_count += 1
	wire_trace_lines.append("%d %s %s" % [Time.get_ticks_msec(), kind, bytes.hex_encode()])


func disconnect_force() -> void:
	# NeoPHI PhiSession.disconnect_force: immediate close, no
	# logout handshake.  PHIA called this but it did not exist,
	# so the force-disconnect menu errored instead of closing.
	_cancel_transfer()
	_send_queue.clear()
	_out = PackedByteArray()
	_close_now()


func disconnect_graceful() -> void:
	if _state == "open" and _logged_in:
		_flush_queue()
		_out.append_array(Cp932.encode("exit"))
		_out.append(10)
		_try_flush()
		_logout_pending = true
		_logout_deadline = Time.get_ticks_msec() / 1000.0 + 2.5
		return
	_close_now()


func _close_now() -> void:
	_tcp.disconnect_from_host()
	_state = "closed"
	_logout_pending = false
	session_closed.emit()


func poll(budget_msec: int = POLL_BUDGET_MSEC, max_lines: int = MAX_LINES_PER_POLL) -> void:
	if _state == "idle" or _state == "closed":
		return
	_tcp.poll()
	var status := _tcp.get_status()
	if _state == "connecting":
		if status == StreamPeerTCP.STATUS_CONNECTED:
			_state = "open"
			_last_recv_msec = Time.get_ticks_msec()
			var lines := login_override if not login_override.is_empty() \
				else login_lines(char_id, map_size)
			for line in lines:
				_send_queue.append(line)
			_flush_queue()
			_try_flush()
		elif status == StreamPeerTCP.STATUS_ERROR \
				or Time.get_ticks_msec() / 1000.0 > _connect_deadline:
			_state = "closed"
			session_error.emit("接続出来ません")
			session_closed.emit()
		return
	if status != StreamPeerTCP.STATUS_CONNECTED:
		_drain(budget_msec, max_lines)
		_state = "closed"
		if not _logout_pending:
			session_error.emit("切断されました")
		_logout_pending = false
		session_closed.emit()
		return
	if _transfer_stage == "trans":
		_poll_transfer()
	else:
		_drain(budget_msec, max_lines)
		if _transfer_stage != "":
			_poll_transfer()
	if _logout_pending and Time.get_ticks_msec() / 1000.0 > _logout_deadline:
		_close_now()
		return
	_flush_queue()
	_try_flush()
	var quiet := float(Time.get_ticks_msec() - _last_recv_msec) / 1000.0
	if not _keepalive_sent and quiet >= KEEPALIVE_AFTER:
		_keepalive_sent = true
		_send_queue.append("#code-sjis")
		_flush_queue()
		_try_flush()


func _flush_queue() -> void:
	for line in _send_queue:
		var bytes := Cp932.encode(line)
		var wire := bytes.duplicate()
		wire.append(10)
		_trace_wire("SENT", wire)
		_out.append_array(bytes)
		_out.append(10)
	_send_queue.clear()


func _try_flush() -> void:
	if _out.is_empty():
		return
	var result := _tcp.put_partial_data(_out)
	if result[0] != OK:
		return
	var sent: int = result[1]
	if sent >= _out.size():
		_out = PackedByteArray()
	elif sent > 0:
		_out = _out.slice(sent)


func _drain(budget_msec: int = POLL_BUDGET_MSEC, max_lines: int = MAX_LINES_PER_POLL) -> void:
	if _tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return
	var guard := 0
	while _tcp.get_available_bytes() > 0 and guard < 64:
		guard += 1
		var result := _tcp.get_data(_tcp.get_available_bytes())
		if result[0] != OK:
			break
		var chunk: PackedByteArray = result[1]
		if chunk.is_empty():
			break
		_last_recv_msec = Time.get_ticks_msec()
		_keepalive_sent = false
		_in.append_array(chunk)
	# Split into lines on \n (strip a trailing \r).  Walk an
	# offset and slice the remainder once: slicing _in per line
	# made a flood O(n^2).  Stop at the per-poll budget and keep
	# the rest for the next frame.
	var offset := 0
	var processed := 0
	var deadline := Time.get_ticks_msec() + budget_msec
	while processed < max_lines:
		var nl := _in.find(10, offset)
		if nl < 0:
			break
		var line := _in.slice(offset, nl)
		offset = nl + 1
		if not line.is_empty() and line[line.size() - 1] == 13:
			line = line.slice(0, line.size() - 1)
		var heavy := _process_line(line)
		processed += 1
		# A finished map board is the expensive line: stop the
		# poll there so its rebuild frame does not also chew
		# through the rest of the flood (gate freeze, 2026-12-25).
		if heavy:
			break
		if processed % 4 == 0 and Time.get_ticks_msec() >= deadline:
			break
	if offset > 0:
		_in = _in.slice(offset)


# ------------------------------------------------------------- parsing

func _emit(event: Dictionary) -> void:
	event_received.emit(event)


func _is_terrain_raw(raw: PackedByteArray) -> bool:
	for prefix in ["#m57 M", "#m81 M", "#m121 M", "#m315 M",
			"#m57 H", "#m121 H", "#m315 H", "#m57 E", "#m121 E",
			"#m315 E", "#map M", "#map C", "#m57 O ", "#m81 O ",
			"#m57 W ", "#m81 W ", "#m121 O ", "#m315 O ",
			"#ex-eagleeye M "]:
		if _starts(raw, prefix):
			return true
	return false


# Returns true for a heavy line (finished map board) so the
# drain can stop and leave the rest for the next frame.
func _process_line(raw: PackedByteArray) -> bool:
	if raw.is_empty():
		return false
	if _in_more:
		if _starts(raw, "#end-more"):
			_in_more = false
			_emit({"type": "mode", "more": false})
		else:
			_emit({"type": "message", "text": Cp932.decode(raw)})
		return false
	_trace_wire("RECV", raw)
	# Auto-unequip intercepts the equipment list before parsing
	# (terrain rows are binary and exempt; register sessions too).
	if login_override.is_empty() and not _is_terrain_raw(raw):
		var filtered := _auto_unequip.filter(
			PhiTags.strip_tags(Cp932.decode(raw)),
			Time.get_ticks_msec() / 1000.0)
		if bool(filtered["hidden"]):
			for reply_line in filtered["reply"]:
				_send_queue.append(str(reply_line))
			return false
	var is_command := raw[0] == 0x23 and raw.size() > 1 \
		and raw[1] != 0x23 and raw[1] != 0x20
	if _starts(raw, "#v6 "):
		_feed_v6(raw)
		return false
	if is_command:
		# Terrain rows are binary; never decode them as text.
		if _starts(raw, "#m57 M"):
			_parse_mx_m(raw, 7, 7, 98, 18, 7)
			return false
		if _starts(raw, "#m81 M"):
			_parse_mx_m(raw, 9, 9, 162, 18, 7)
			return false
		if _starts(raw, "#m121 M"):
			_parse_mx_m(raw, 11, 11, 242, 19, 8)
			return false
		if _starts(raw, "#m315 M"):
			_parse_mx_m(raw, 21, 15, 630, 19, 8)
			return false
		if _starts(raw, "#m57 H"):
			_parse_mx_h(raw, 7, 7, 7)
			return false
		if _starts(raw, "#m121 H"):
			_parse_mx_h(raw, 11, 11, 8)
			return false
		if _starts(raw, "#m315 H"):
			_parse_mx_h(raw, 21, 15, 8)
			return false
		if _starts(raw, "#m57 E"):
			_parse_mx_e(raw, 7, 7, 7)
			return false
		if _starts(raw, "#m121 E"):
			_parse_mx_e(raw, 11, 11, 8)
			return false
		if _starts(raw, "#m315 E"):
			_parse_mx_e(raw, 21, 15, 8)
			return false
		if _starts(raw, "#map M"):
			_parse_map_m(raw)
			return false
		if _starts(raw, "#map C"):
			_parse_map_c(raw)
			return false
		if _starts(raw, "#m57 O ") or _starts(raw, "#m81 O "):
			_parse_m57_o(raw)
			return false
		if _starts(raw, "#m57 W ") or _starts(raw, "#m81 W "):
			# Packed pair of O rows (NeoPHI phi_parser).
			var prefix := "#m57 O " if _starts(raw, "#m57 W ") else "#m81 O "
			for span in [[7, 74], [75, 142]]:
				if raw.size() >= span[1]:
					var rebuilt := PackedByteArray()
					rebuilt.append_array(prefix.to_ascii_buffer())
					rebuilt.append_array(raw.slice(span[0], span[1]))
					_parse_m57_o(rebuilt)
			return false
		if _starts(raw, "#m121 O ") or _starts(raw, "#m315 O "):
			_parse_m121_o(raw)
			return false
		if _starts(raw, "#ex-eagleeye M "):
			_parse_eagle_row(raw)
			return false
		return _dispatch(Cp932.decode(raw))
	if _in_list:
		if _list_lines.size() < 2000:
			_list_lines.append(Cp932.decode(raw))
		return false
	_emit({"type": "message", "text": Cp932.decode(raw)})
	return false


func _dispatch(text: String) -> bool:
	if text.begins_with("#name "):
		_logged_in = true
		_emit({"type": "notice", "name": text.substr(6)})
	elif text == "#close" or text == "#x":
		if _logout_pending:
			_close_now()
		else:
			_emit({"type": "connection", "state": "closed"})
	elif text == "#lag":
		_send_queue.append("#end-lag")
	elif text == "#remap":
		_send_queue.append("#map")
	elif text == "#more":
		_in_more = true
		_emit({"type": "mode", "more": true})
	elif text == "#list":
		_in_list = true
		_list_lines = []
		_emit({"type": "list", "active": true, "lines": []})
	elif text == "#ex-list-mode-end":
		# NeoPHI/Philly: this closes the list and discards the
		# accumulated lines (it is not #end-list).
		_in_list = false
		_list_lines = []
		_emit({"type": "list", "active": false, "lines": []})
		_emit({"type": "mode", "list": false})
	elif text.begins_with("#end-list"):
		_in_list = false
		_emit({"type": "list", "active": true, "lines": _list_lines.duplicate()})
		_list_lines = []
	elif text == "#attack":
		_emit({"type": "mode", "attack": true})
	elif text == "#end-at":
		_emit({"type": "mode", "attack": false})
	elif text == "#magic":
		_emit({"type": "mode", "magic": true})
	elif text == "#end-mg":
		_emit({"type": "mode", "magic": false})
	elif text.begins_with("#ex-chr-conflict"):
		_emit({"type": "message", "kind": "system",
			"text": "3重状態で消えています。移動してください"})
	elif text == "#m57 ." or text == "#m81 ." or text == "#m121 ." \
			or text == "#m315 ." or text == "#map .":
		_finish_map()
		return true
	elif text.begins_with("#m315 C ") or text.begins_with("#m121 C "):
		var parts := text.split(" ", false)
		if parts.size() >= 7:
			_dz_self = {"x": int(parts[2]), "y": int(parts[3])}
	elif text.begins_with("#mapset-define "):
		var parts := text.substr(15).split(" ", false)
		if parts.size() >= 2:
			_emit({"type": "notice",
				"mapsetDefine": [int(parts[0]) % 4, parts[1]]})
	elif text.begins_with("#mapset "):
		_emit({"type": "notice", "mapset": text.substr(8).strip_edges()})
	elif text.begins_with("#ex-notice land="):
		_emit({"type": "notice", "world": text.substr(16)})
	elif text.begins_with("#ex-notice area="):
		_emit({"type": "notice", "area": text.substr(16)})
	elif text.begins_with("#ex-pos "):
		var parts := text.split(" ", false)
		if parts.size() >= 3:
			_abs_pos = {"x": int(parts[1]), "y": int(parts[2])}
	elif text.begins_with("#ex-map size="):
		_emit({"type": "mapSizeReply",
			"size": int(text.substr(13).strip_edges())})
	elif text.begins_with("#fx tod "):
		var ev := _parse_tod(text.substr(8))
		if not ev.is_empty():
			_emit(ev)
	elif text.begins_with("#ch-srv "):
		_begin_transfer(text.substr(8).strip_edges())
	elif text.begins_with("#set-user-id"):
		_emit({"type": "registered",
			"id": text.substr(12).strip_edges()})
	elif text.begins_with("#bgm"):
		var rest := text.substr(4).strip_edges()
		if not rest.is_empty():
			if not rest.contains("."):
				rest += ".mid"
			_emit({"type": "bgm", "name": rest})
	elif text.begins_with("#ex-bgm-speed"):
		var digits := ""
		for ch in text.substr(13).strip_edges():
			if ch >= "0" and ch <= "9":
				digits += ch
			else:
				break
		if not digits.is_empty():
			_emit({"type": "bgmSpeed", "speed": int(digits)})
	elif text.begins_with("#ex-disp-magic "):
		var dm := _parse_disp_magic(text)
		if not dm.is_empty():
			_emit(dm)
	elif text.begins_with("#status ") or text == "#status":
		_emit({"type": "status", "text": text})
	elif text == "#ex-eagleeye start":
		_eagle_cells = []
		_eagle_w = 0
		_eagle_h = 0
		_eagle_pos = Vector2i.ZERO
	elif text.begins_with("#ex-eagleeye pos"):
		# NeoPHI phi_parser._eagle_parse_pos, same shape.
		var parts := text.split(" ", false)
		if parts.size() >= 4:
			_eagle_pos = Vector2i(int(parts[2]), int(parts[3]))
	elif text == "#ex-eagleeye end":
		_emit({"type": "eagleEye", "w": _eagle_w, "h": _eagle_h,
			"self": {"x": _eagle_pos.x, "y": _eagle_pos.y},
			"cells": _eagle_cells.duplicate()})
	elif text.begins_with("#ex-obj S "):
		_parse_ex_obj(text)
	elif text.begins_with("#ex-pet "):
		var pet := _parse_pet(text)
		if not pet.is_empty():
			_emit(pet)
	elif text.begins_with("#ex-job "):
		var job := _parse_ex_job(text)
		if not job.is_empty():
			_emit(job)
	elif text.begins_with("#cond "):
		_emit({"type": "cond", "text": text.substr(6)})
	elif text == "#m-edit":
		_emit({"type": "edit", "mode": "multi"})
	elif text == "#s-edit":
		_emit({"type": "edit", "mode": "single"})
	elif text == "#.":
		_emit({"type": "edit", "mode": "end"})
	elif text.begins_with("#user "):
		var rest := text.substr(6)
		if rest.length() >= 5:
			var no_text := rest.substr(0, 4).strip_edges()
			var uname := rest.substr(5).strip_edges()
			if no_text.is_valid_int() and uname != "":
				_emit({"type": "user", "no": int(no_text), "name": uname})
	elif text.begins_with("#fx "):
		var rest := text.substr(4)
		var sp := rest.find(" ")
		_emit({"type": "fx",
			"kind": rest if sp < 0 else rest.substr(0, sp),
			"args": "" if sp < 0 else rest.substr(sp + 1),
			"text": text})
	# Everything else (unknown #ex-*) is ignored for now.
	return false



func answer_transfer(yes: bool) -> void:
	if _transfer_stage != "confirm":
		return
	_transfer_stage = ""
	if not yes:
		_send_queue.append("#no-srv")
		_emit({"type": "message", "text": "世界移動をやめました"})
		return
	_start_gate(_transfer_host, _transfer_port)


func _begin_transfer(server: String) -> void:
	# NeoPHI parser form: "#ch-srv <host> [port]" (space separated,
	# port omitted = default 20017).  A "host:port" form is also
	# accepted.  Reading only host:port made every gate fail with
	# 転送先の世界が見つかりません (2026-12-23 live report).
	if _transfer_stage != "":
		return
	var parts := server.split(" ", false)
	if parts.is_empty():
		_send_queue.append("#no-srv")
		_emit({"type": "message", "text": "転送先の世界が見つかりません"})
		return
	if parts.size() == 1 and parts[0].contains(":"):
		var idx := parts[0].rfind(":")
		if idx <= 0 or not parts[0].substr(idx + 1).is_valid_int():
			_send_queue.append("#no-srv")
			_emit({"type": "message", "text": "転送先の世界が見つかりません"})
			return
		_transfer_host = parts[0].substr(0, idx)
		_transfer_port = int(parts[0].substr(idx + 1))
	else:
		_transfer_host = parts[0]
		_transfer_port = 20017
		if parts.size() >= 2:
			if not parts[1].is_valid_int():
				_send_queue.append("#no-srv")
				_emit({"type": "message",
					"text": "転送先の世界が見つかりません"})
				return
			_transfer_port = int(parts[1])
	if _transfer_host.to_lower() != host.to_lower():
		_transfer_stage = "confirm"
		_transfer_deadline = Time.get_ticks_msec() / 1000.0 + TRANSFER_TIMEOUT
		_emit({"type": "transferConfirm", "host": _transfer_host,
			"port": _transfer_port})
		return
	_start_gate(_transfer_host, _transfer_port)


func _start_gate(p_host: String, p_port: int) -> void:
	_transfer_host = p_host
	_transfer_port = p_port
	_dst_tcp = StreamPeerTCP.new()
	_dst_in = PackedByteArray()
	_dst_out = PackedByteArray()
	_emit({"type": "message", "text": "転送先世界へゲート接続開始..."})
	if _dst_tcp.connect_to_host(p_host, p_port) != OK:
		_fail_stay("転送先の世界が見つかりません", "#no-srv")
		return
	_transfer_stage = "connecting"
	_transfer_deadline = Time.get_ticks_msec() / 1000.0 + CONNECT_TIMEOUT


func _close_dst() -> void:
	if _dst_tcp != null:
		_dst_tcp.disconnect_from_host()
		_dst_tcp = null
	_dst_in = PackedByteArray()
	_dst_out = PackedByteArray()


func _cancel_transfer() -> void:
	_close_dst()
	_transfer_stage = ""
	_skipped_lines.clear()


func _fail_stay(message: String, src_line: String) -> void:
	if not message.is_empty():
		_emit({"type": "message", "text": message})
	if not src_line.is_empty():
		_send_queue.append(src_line)
	_close_dst()
	_transfer_stage = ""
	_last_recv_msec = Time.get_ticks_msec()


func _fail_trans() -> void:
	_send_queue.append("#ch-srv-no")
	_emit({"type": "message", "text": "転送失敗"})
	_close_dst()
	_transfer_stage = ""
	_last_recv_msec = Time.get_ticks_msec()
	var skipped := _skipped_lines.duplicate()
	_skipped_lines.clear()
	for line in skipped:
		_process_line(line)


func _dst_flush() -> void:
	if _dst_tcp == null or _dst_out.is_empty():
		return
	var result := _dst_tcp.put_partial_data(_dst_out)
	if result[0] != OK:
		return
	var sent: int = result[1]
	_dst_out = _dst_out.slice(sent) if sent < _dst_out.size() \
		else PackedByteArray()


func _dst_read_lines() -> Array:
	var out: Array = []
	if _dst_tcp == null:
		return out
	var guard := 0
	while _dst_tcp.get_available_bytes() > 0 and guard < 64:
		guard += 1
		var result := _dst_tcp.get_data(_dst_tcp.get_available_bytes())
		if result[0] != OK:
			break
		var chunk: PackedByteArray = result[1]
		if chunk.is_empty():
			break
		_dst_in.append_array(chunk)
	var offset := 0
	while true:
		var nl := _dst_in.find(10, offset)
		if nl < 0:
			break
		var line := _dst_in.slice(offset, nl)
		offset = nl + 1
		if not line.is_empty() and line[line.size() - 1] == 13:
			line = line.slice(0, line.size() - 1)
		out.append(line)
	if offset > 0:
		_dst_in = _dst_in.slice(offset)
	return out


func _complete_transfer() -> void:
	var lines: Array[String] = ["#ch-srv-ok"]
	map_size = 57
	lines.append_array(login_lines("", map_size, false))
	for line in lines:
		_dst_out.append_array(Cp932.encode(line))
		_dst_out.append(10)
	_dst_flush()
	var old_tcp := _tcp
	_tcp = _dst_tcp
	_dst_tcp = null
	_in = _dst_in
	_out = _dst_out
	_dst_in = PackedByteArray()
	_dst_out = PackedByteArray()
	host = _transfer_host
	port = _transfer_port
	_send_queue.clear()
	_skipped_lines.clear()
	_transfer_stage = ""
	_cells = []
	_chars = []
	# Do NOT clear _name_magnify on transfer: the server
	# sends phi.bb (the #ex-obj S lines) at login only;
	# the transfer arrival batch sends phi.inf alone, so
	# clearing here lost every giant setting after a world
	# move (2026-12-26 live report: the spirit statue was
	# enlarged on connect but not after arriving by gate).
	# NeoPHI/Philly keep the table across transfers the
	# same way; a fresh connect still clears it above,
	# where phi.bb is resent.
	_in_list = false
	_in_more = false
	_abs_pos = null
	_dz_self = null
	_chara_clear_pending = true
	_last_recv_msec = Time.get_ticks_msec()
	_keepalive_sent = false
	old_tcp.disconnect_from_host()
	_emit({"type": "message", "text": "転送完了"})
	_emit({"type": "transferDone", "host": host, "port": port})


func _poll_transfer() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	match _transfer_stage:
		"confirm":
			if now > _transfer_deadline:
				answer_transfer(false)
		"connecting":
			_dst_tcp.poll()
			var st := _dst_tcp.get_status()
			if st == StreamPeerTCP.STATUS_CONNECTED:
				_dst_out.append_array(Cp932.encode("#reserve " + char_id))
				_dst_out.append(10)
				_dst_flush()
				_transfer_stage = "reserve"
				_transfer_deadline = now + TRANSFER_TIMEOUT
				_emit({"type": "message", "text": "転送先の予約待ち..."})
			elif st == StreamPeerTCP.STATUS_ERROR or now > _transfer_deadline:
				_fail_stay("転送先の世界が見つかりません", "#no-srv")
		"reserve":
			if now > _transfer_deadline:
				_fail_stay("転送準備失敗", "#no-srv")
				return
			_dst_tcp.poll()
			if _dst_tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
				_fail_stay("転送準備失敗", "#no-srv")
				return
			_dst_flush()
			for line in _dst_read_lines():
				var text := Cp932.decode(line)
				if text == "#rsv-ok":
					_skipped_lines.clear()
					_send_queue.append("#trans %s %d" % [
						_transfer_host, _transfer_port])
					_transfer_stage = "trans"
					_transfer_deadline = now + TRANSFER_TIMEOUT
					return
				if text == "#rsv-no" or text == "#x":
					_fail_stay("転送準備失敗", "#no-srv")
					return
		"trans":
			if now > _transfer_deadline:
				_fail_trans()
				return
			var guard := 0
			while _tcp.get_available_bytes() > 0 and guard < 64:
				guard += 1
				var result := _tcp.get_data(_tcp.get_available_bytes())
				if result[0] != OK:
					break
				var chunk: PackedByteArray = result[1]
				if chunk.is_empty():
					break
				_last_recv_msec = Time.get_ticks_msec()
				_in.append_array(chunk)
			var offset := 0
			while true:
				var nl := _in.find(10, offset)
				if nl < 0:
					break
				var line := _in.slice(offset, nl)
				offset = nl + 1
				if not line.is_empty() and line[line.size() - 1] == 13:
					line = line.slice(0, line.size() - 1)
				var text := Cp932.decode(line)
				if text == "#trs-ok":
					_in = _in.slice(offset)
					_complete_transfer()
					return
				if text == "#trs-no":
					_in = _in.slice(offset)
					_fail_trans()
					return
				_skipped_lines.append(line)
			if offset > 0:
				_in = _in.slice(offset)


func _parse_disp_magic(text: String) -> Dictionary:
	# #ex-disp-magic <effect> <fn> <power> <sx> <sy> <seffect><sparam>
	#                <ex> <ey> <eeffect><eparam>  (hex numbers)
	var parts := text.split(" ", false)
	if parts.size() < 10:
		return {}
	var nums: Array = []
	for i in [1, 2, 3, 4, 5, 7, 8]:
		nums.append(parts[i].hex_to_int())
	return {"type": "dispMagic", "effect": nums[0], "fn": nums[1],
		"power": nums[2], "sx": nums[3], "sy": nums[4],
		"ex": nums[5], "ey": nums[6],
		"startEffect": parts[6].substr(0, 1),
		"endEffect": parts[9].substr(0, 1)}


func _parse_tod(args: String) -> Dictionary:
	var p := args.split(" ", false)
	if p.is_empty():
		return {}
	match p[0]:
		"auto", "clock":
			if p.size() >= 2:
				return {"type": "fx", "kind": "tod", "mode": p[0],
					"sec": int(p[1]) % 86400,
					"fade_ms": int(p[2]) if p.size() >= 3 else 0}
		"off":
			return {"type": "fx", "kind": "tod", "mode": "off",
				"fade_ms": int(p[1]) if p.size() >= 2 else 0}
		"fixed":
			if p.size() >= 2 and p[1] in ["morning", "day", "evening", "night"]:
				return {"type": "fx", "kind": "tod", "mode": "fixed",
					"phase": p[1],
					"fade_ms": int(p[2]) if p.size() >= 3 else 0}
		"flow":
			# flow <sec> <elapsed_ms> <dur_ms> <auto|hold> <phase>...
			if p.size() >= 6:
				return {"type": "fx", "kind": "tod", "mode": "flow",
					"sec": int(p[1]) % 86400, "elapsed_ms": int(p[2]),
					"dur_ms": int(p[3]), "then": p[4],
					"phases": p.slice(5)}
	return {}


static func _starts(raw: PackedByteArray, prefix: String) -> bool:
	var pb := prefix.to_ascii_buffer()
	if raw.size() < pb.size():
		return false
	for i in pb.size():
		if raw[i] != pb[i]:
			return false
	return true


static func _height_for_marker(b: int) -> int:
	# '1'..'3' = raised, '9' = hollow (NeoPHI height_for_marker).
	if b >= 0x31 and b <= 0x33:
		return b - 0x30
	if b == 0x39:
		return -1
	return 0


func _parse_mx_m(raw: PackedByteArray, w: int, h: int, chip_bytes: int,
		chip_offset: int, dir_offset: int) -> void:
	_map_w = w
	_map_h = h
	if raw.size() > dir_offset:
		_map_dir = raw[dir_offset]
	if raw.size() < chip_offset + chip_bytes:
		_cells = []
		return
	_cells = []
	for i in range(0, chip_bytes, 2):
		_cells.append({"chip": raw[chip_offset + i],
			"attr": raw[chip_offset + i + 1]})


func _parse_mx_h(raw: PackedByteArray, w: int, h: int, offset: int) -> void:
	if _cells.is_empty() or _map_w != w or _map_h != h:
		return
	var count := mini(mini(w * h, _cells.size()), raw.size() - offset)
	for i in count:
		var hv := _height_for_marker(raw[offset + i])
		if hv != 0:
			(_cells[i] as Dictionary)["height"] = hv


func _parse_mx_e(raw: PackedByteArray, w: int, h: int, offset: int) -> void:
	if _cells.is_empty() or _map_w != w or _map_h != h:
		return
	var count := mini(mini(w * h, _cells.size()), (raw.size() - offset) / 2)
	for i in count:
		var cell := _cells[i] as Dictionary
		# Only visible boundaries become codes: '=' cliff, 'f' fence,
		# arrows one-way cliff. '.' / '!' / 'a' are invisible barriers
		# in the original and must stay invisible here too.
		cell["edge_r"] = _edge_code(raw[offset + i * 2])
		cell["edge_d"] = _edge_code(raw[offset + i * 2 + 1])


static func _edge_code(b: int) -> int:
	return b if b in [0x3D, 0x66, 0x3E, 0x3C, 0x76, 0x5E] else 0


func _parse_map_m(raw: PackedByteArray) -> void:
	# Classic 5x5. Body "-" means unchanged.
	_map_w = 5
	_map_h = 5
	if raw.size() > 7 and raw[7] == 0x2D and raw.size() < 20:
		return
	if raw.size() > 7:
		_map_dir = raw[7]
	_cells = []
	for i in 25:
		var chip_idx := 18 + i * 2
		var chip := raw[chip_idx] if chip_idx < raw.size() else 0
		var attr := 0
		if chip_idx + 50 < raw.size() and raw[chip_idx + 50] == 0x2E:
			attr |= 0x60
		if chip_idx + 51 < raw.size() and raw[chip_idx + 51] == 0x2D:
			attr |= 0x08
		if chip == 0x3E and chip_idx + 1 < raw.size() and raw[chip_idx + 1] == 0x3C:
			attr = 0x3C
		var cell := {"chip": chip, "attr": attr}
		if chip_idx + 1 < raw.size():
			var hh := _height_for_marker(raw[chip_idx + 1])
			if hh != 0:
				cell["height"] = hh
		_cells.append(cell)


func _parse_ex_obj(text: String) -> void:
	# Philly giant setting: "#ex-obj S <w> <h> <z> <display name>".
	# w/h are the drawn size in sprite pixels (NeoPHI
	# phi_parser._parse_ex_obj, same shape); z lifts the
	# picture.  The key is the exact display name, not the
	# graphic name.  Sent by the server (phi.bb) at login.
	var parts := text.split(" ", false, 5)
	if parts.size() != 6:
		return
	if not (parts[2].is_valid_int() and parts[3].is_valid_int()
			and parts[4].is_valid_int()):
		return
	var obj_name := parts[5].strip_edges()
	if obj_name.is_empty():
		return
	_name_magnify[obj_name] = {"w": int(parts[2]),
		"h": int(parts[3]), "z": int(parts[4])}


func _note_char(chara: Dictionary) -> void:
	var magnify: Variant = _name_magnify.get(
		String(chara.get("name", "")).strip_edges())
	if magnify != null:
		chara["magnify"] = magnify
	if _chara_clear_pending:
		_chars = []
		_chara_clear_pending = false
	if _chars.size() < 1000:
		_chars.append(chara)


func _parse_map_c(raw: PackedByteArray) -> void:
	if raw.size() < 70:
		return
	var x_ch := raw[9]
	var y_ch := raw[11]
	if not (0x30 <= x_ch and x_ch <= 0x39 and 0x30 <= y_ch and y_ch <= 0x39):
		return
	var index := 0
	if 0x30 <= raw[6] and raw[6] <= 0x39 and 0x30 <= raw[7] and raw[7] <= 0x39:
		index = (raw[6] - 0x30) * 10 + (raw[7] - 0x30)
	_note_char({
		"id": index, "x": x_ch - 0x30, "y": y_ch - 0x30,
		"status": _hex(raw.slice(47, 49)),
		"dir": PackedByteArray([raw[13]]).get_string_from_ascii(),
		"name": Cp932.decode(raw.slice(15, 46)).strip_edges(false, true),
		"gra": Cp932.decode(raw.slice(50, 65)).strip_edges(false, true),
		"gigant": PackedByteArray([raw[66]]).get_string_from_ascii(),
		# [68..69] type code, same tail as #m57 O.  It was not
		# read here, so a legacy #map C actor always looked
		# like code 0 (2026-12-26 WM guest report).
		"default": _hex(raw.slice(68, 70)) if raw.size() >= 70 else 0,
		"layer": index,
	})


func _parse_m57_o(raw: PackedByteArray) -> void:
	# [7]layer letter [8..12]id [13]X [15]Y [17]dir [19..50]name
	# [54..69]graphic [70]gigant
	if raw.size() < 74:
		return
	var x_ch := raw[13]
	var y_ch := raw[15]
	if not (0x30 <= x_ch and x_ch <= 0x39 and 0x30 <= y_ch and y_ch <= 0x39):
		return
	_note_char({
		"id": _hex(raw.slice(8, 12)), "x": x_ch - 0x30, "y": y_ch - 0x30,
		"dir": PackedByteArray([raw[17]]).get_string_from_ascii(),
		"name": Cp932.decode(raw.slice(19, 50)).strip_edges(false, true),
		"gra": Cp932.decode(raw.slice(54, 69)).strip_edges(false, true),
		"gigant": PackedByteArray([raw[70]]).get_string_from_ascii(),
		"layer": _hex_digit(raw[7]),
		"default": _hex(raw.slice(72, 74)) if raw.size() >= 74 else 0,
		"status": _hex(raw.slice(51, 53)) if raw.size() >= 53 else 0,
		"cn": _hex(raw.slice(75, 81)) if raw.size() >= 81 and raw[74] == 0x20 else 0,
	})


func _parse_m121_o(raw: PackedByteArray) -> void:
	# [8]layer letter [9..13]id [13]':' then X ' ' Y ' ' dir ' ' name...
	if raw.size() < 70 or raw[13] != 0x3A:
		return
	var pos := 14
	var x := 0
	var digits := 0
	while pos < raw.size() and 0x30 <= raw[pos] and raw[pos] <= 0x39:
		x = x * 10 + raw[pos] - 0x30
		pos += 1
		digits += 1
	if digits == 0 or pos >= raw.size():
		return
	pos += 1
	var y := 0
	digits = 0
	while pos < raw.size() and 0x30 <= raw[pos] and raw[pos] <= 0x39:
		y = y * 10 + raw[pos] - 0x30
		pos += 1
		digits += 1
	if digits == 0 or pos + 1 >= raw.size():
		return
	pos += 1
	var base := pos + 2
	if raw.size() < base + 52:
		return
	_note_char({
		"id": _hex(raw.slice(9, 13)), "x": x, "y": y,
		"dir": PackedByteArray([raw[pos]]).get_string_from_ascii(),
		"name": Cp932.decode(raw.slice(base, base + 31)).strip_edges(false, true),
		"gra": Cp932.decode(raw.slice(base + 35, base + 50)).strip_edges(false, true),
		"gigant": PackedByteArray([raw[base + 51]]).get_string_from_ascii(),
		"layer": _hex_digit(raw[8]),
		"default": _hex(raw.slice(base + 53, base + 55)) if raw.size() >= base + 55 else 0,
		"status": _hex(raw.slice(base + 32, base + 34)),
		"cn": _hex(raw.slice(base + 56, base + 62)) if raw.size() >= base + 62 and raw[base + 55] == 0x20 else 0,
	})


static func _hex_digit(b: int) -> int:
	if b >= 0x30 and b <= 0x39:
		return b - 0x30
	if b >= 0x41 and b <= 0x46:
		return b - 0x41 + 10
	if b >= 0x61 and b <= 0x66:
		return b - 0x61 + 10
	return 0


static func _hex(raw: PackedByteArray) -> int:
	var v := 0
	for b in raw:
		v = v * 16 + _hex_digit(b)
	return v


func _parse_eagle_row(raw: PackedByteArray) -> void:
	# "#ex-eagleeye M %2.2d %2.2d " (21 bytes) + 2 bytes per cell.
	if raw.size() < 21:
		return
	var header := raw.slice(0, 21).get_string_from_ascii()
	var parts := header.split(" ", false)
	if parts.size() < 4:
		return
	var size := int(parts[2])
	var row := int(parts[3])
	_eagle_w = size + 1
	_eagle_h = maxi(_eagle_h, row + 1)
	while _eagle_cells.size() < _eagle_w * _eagle_h:
		_eagle_cells.append({"chip": 0x3F, "attr": 0x80})
	for x in _eagle_w:
		var i := 21 + x * 2
		if i + 1 >= raw.size():
			break
		_eagle_cells[row * _eagle_w + x] = {"chip": raw[i],
			"attr": raw[i + 1]}


static func _parse_ex_job(text: String) -> Dictionary:
	# NeoPHI phi_parser._parse_ex_job, same shape:
	# #ex-job self "<job>" "<sex>"
	# #ex-job chr "<name>" "<job>" "<sex>"
	var quoted: Array = []
	var i := 0
	while i < text.length():
		var q1 := text.find("\"", i)
		if q1 < 0:
			break
		var q2 := text.find("\"", q1 + 1)
		if q2 < 0:
			break
		quoted.append(text.substr(q1 + 1, q2 - q1 - 1))
		i = q2 + 1
	if text.begins_with("#ex-job self") and quoted.size() >= 2:
		return {"type": "jobSelf", "job": String(quoted[0]),
			"sex": String(quoted[1])}
	if text.begins_with("#ex-job chr") and quoted.size() >= 3:
		return {"type": "jobChr", "chr": String(quoted[0]),
			"job": String(quoted[1]), "sex": String(quoted[2])}
	return {}


func _parse_pet(text: String) -> Dictionary:
	# #ex-pet self <type> <name> <mp> <st> <active> <mpmax> <stmax>
	# #ex-pet chr "<owner>" <type> <name> <active>
	var rest := text.substr(8)
	if rest.begins_with("self "):
		var p := rest.substr(5).split(" ", false)
		if p.size() >= 3:
			return {"type": "pet", "self": true, "pet_type": p[0],
				"name": p[1], "mp": int(p[2]) if p.size() >= 3 else 0,
				"st": int(p[3]) if p.size() >= 4 else 0,
				"active": p.size() >= 5 and p[4] == "1",
				"mpMax": int(p[5]) if p.size() >= 6 else 100,
				"stMax": int(p[6]) if p.size() >= 7 else 100}
	elif rest.begins_with("chr "):
		var body := rest.substr(4)
		var q1 := body.find("\"")
		var q2 := body.find("\"", q1 + 1) if q1 >= 0 else -1
		if q1 >= 0 and q2 > q1:
			var owner := body.substr(q1 + 1, q2 - q1 - 1)
			var p := body.substr(q2 + 1).strip_edges().split(" ", false)
			if p.size() >= 2:
				return {"type": "pet", "self": false, "owner": owner,
					"pet_type": p[0], "name": p[1],
					"active": p.size() >= 3 and p[2] == "1"}
	return {}



func _feed_v6(raw: PackedByteArray) -> void:
	# Display-only frame assembly (same wire shape NeoPHI reads):
	# M starts, R rows carry (chip, attr) byte pairs, A rows carry
	# mapset slots, O rows carry characters/objects, D defines a
	# mapset slot, "." finishes.  Other rows are not displayed.
	if raw.size() < 5:
		return
	var sub := raw[4]
	if sub == 0x52:  # R
		if _v6_frame and raw.size() >= 9 \
				and raw[6] >= 0x30 and raw[6] <= 0x39 \
				and raw[7] >= 0x30 and raw[7] <= 0x39:
			var row := (raw[6] - 0x30) * 10 + raw[7] - 0x30
			var need := 9 + _v6_w * 2
			if row < _v6_h and raw.size() >= need:
				_v6_rows[row] = raw.slice(9, need)
		return
	if sub == 0x4F:  # O
		_parse_v6_o(raw)
		return
	var text := Cp932.decode(raw)
	var parts := text.split(" ", false)
	match sub:
		0x4D:  # M dir time W H
			_v6_rows.clear(); _v6_arows.clear(); _v6_chars = []
			_v6_frame = false; _v6_w = 0; _v6_h = 0
			if parts.size() >= 6:
				var w := int(parts[4]); var h := int(parts[5])
				if w >= 1 and w <= 128 and h >= 1 and h <= 128:
					_v6_w = w; _v6_h = h; _v6_frame = true
					_v6_dir = parts[2].unicode_at(0) if not parts[2].is_empty() else 0
		0x41:  # A NN slots
			if _v6_frame and text.length() >= 9:
				var row := int(text.substr(6, 2))
				if row >= 0 and row < _v6_h:
					_v6_arows[row] = text.substr(9, _v6_w)
		0x44:  # D slot name
			if parts.size() >= 4:
				var slot := int(parts[2])
				if slot >= 1 and slot <= 15:
					_emit({"type": "notice",
						"mapsetDefine": [slot, " ".join(parts.slice(3))]})
		0x2E:  # .
			_finish_v6_map()


func _parse_v6_o(raw: PackedByteArray) -> void:
	if not _v6_frame or raw.size() < 76 or raw[11] != 0x3A:
		return
	for i in [12, 13, 15, 16]:
		if raw[i] < 0x30 or raw[i] > 0x39:
			return
	if _v6_chars.size() >= 256:
		return
	var v6_chara := {
		"id": _hex(raw.slice(7, 11)),
		"x": (raw[12] - 0x30) * 10 + raw[13] - 0x30,
		"y": (raw[15] - 0x30) * 10 + raw[16] - 0x30,
		"dir": PackedByteArray([raw[18]]).get_string_from_ascii(),
		"name": Cp932.decode(raw.slice(20, 51)).strip_edges(false, true),
		"gra": Cp932.decode(raw.slice(55, 70)).strip_edges(false, true),
		"gigant": PackedByteArray([raw[71]]).get_string_from_ascii(),
		"layer": _hex_digit(raw[6]),
		"default": _hex(raw.slice(73, 75)),
		"status": _hex(raw.slice(52, 54)),
		"cn": 0,
	}
	var v6_magnify: Variant = _name_magnify.get(
		String(v6_chara.get("name", "")).strip_edges())
	if v6_magnify != null:
		v6_chara["magnify"] = v6_magnify
	_v6_chars.append(v6_chara)


func _finish_v6_map() -> void:
	if not _v6_frame or _v6_w <= 0 or _v6_h <= 0:
		_v6_frame = false
		return
	# Self cell is the centre (solid style, which PHIA declares).
	# Crop an oversized view to the largest board PHIA displays
	# (21x15) around the self cell, shifting characters with it,
	# so the board can never be built far off-centre.
	var sx := (_v6_w - 1) / 2
	var sy := (_v6_h - 1) / 2
	var w := mini(_v6_w, 21)
	var h := mini(_v6_h, 15)
	var ox := clampi(sx - w / 2, 0, _v6_w - w)
	var oy := clampi(sy - h / 2, 0, _v6_h - h)
	var cells: Array = []
	for y in h:
		var pairs: PackedByteArray = _v6_rows.get(oy + y, PackedByteArray())
		var arow := String(_v6_arows.get(oy + y, ""))
		for x in w:
			var cell := {"chip": 0x3F, "attr": 0}
			var i := (ox + x) * 2
			if pairs.size() >= i + 2:
				cell["chip"] = pairs[i]
				cell["attr"] = pairs[i + 1]
			if ox + x < arow.length():
				var slot := _hex_digit(arow.unicode_at(ox + x))
				if slot > 0:
					cell["slot"] = slot
			cells.append(cell)
	var chars: Array = []
	for ch_v in _v6_chars:
		var ch: Dictionary = (ch_v as Dictionary).duplicate()
		ch["x"] = int(ch["x"]) - ox
		ch["y"] = int(ch["y"]) - oy
		if int(ch["x"]) >= 0 and int(ch["y"]) >= 0 \
				and int(ch["x"]) < w and int(ch["y"]) < h:
			chars.append(ch)
	var event := {"type": "map", "w": w, "h": h, "dir": _v6_dir,
		"cells": cells, "chars": chars,
		"selfCell": {"x": sx - ox, "y": sy - oy}}
	if _abs_pos != null:
		event["pos"] = _abs_pos
		_abs_pos = null
	_v6_frame = false
	_emit(event)


func _finish_map() -> void:
	var event := {
		"type": "map", "w": _map_w, "h": _map_h, "dir": _map_dir,
		"cells": _cells.duplicate(), "chars": _chars.duplicate(),
	}
	if _abs_pos != null:
		event["pos"] = _abs_pos
		_abs_pos = null
	if _dz_self != null:
		event["selfCell"] = _dz_self
		_dz_self = null
	_chara_clear_pending = true
	_emit(event)
