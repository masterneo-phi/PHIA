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
## World transfer (#ch-srv) is not followed yet: the move is
## declined with #no-srv so the session stays usable instead of
## hanging. phidm-v6 frames are not requested.
##
## Events are Dictionaries with a "type" key, delivered through
## the event_received signal from poll().

signal event_received(event: Dictionary)
signal session_error(message: String)
signal session_closed

const CONNECT_TIMEOUT := 10.0
const KEEPALIVE_AFTER := 120.0

var host := ""
var port := 0
var char_id := ""
var map_size := 121  # requested: 57=7x7, 121=11x11, 315=21x15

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


static func login_lines(p_char_id: String, p_map_size: int) -> Array[String]:
	# Same shape as NeoPHI's login (Philly defaults), trimmed to
	# what PHIA displays: north-fixed solid map, absolute position,
	# height / edge / scene / tod declarations so the server sends
	# the H / E rows and phantom-view actors in the normal frame.
	return [
		"#open " + p_char_id,
		"#version-cli 05107100",
		"#map-iv 2",
		"#status-iv 2",
		"#ex-map size=%d" % p_map_size,
		"#ex-map style=solid",
		"#ex-switch ex-move-recv=true",
		"#ex-switch ex-list-mode-end=true",
		"#ex-switch ex-abspos=true",
		"#ex-switch fx=1",
		"#ex-switch height=1",
		"#ex-switch big=1",
		"#ex-switch edge=1",
		"#ex-switch scene=1",
		"#ex-switch tod=1",
		"#ex-switch eagleeye=form",
		"#ex-switch pet=1",
		"#ex-switch fastmove=1",
		"#ex-switch ex-disp-magic=true",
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
	_in_list = false
	_in_more = false
	_logged_in = false
	_logout_pending = false
	_keepalive_sent = false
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
	_send_queue.append(line)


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


func poll() -> void:
	if _state == "idle" or _state == "closed":
		return
	_tcp.poll()
	var status := _tcp.get_status()
	if _state == "connecting":
		if status == StreamPeerTCP.STATUS_CONNECTED:
			_state = "open"
			_last_recv_msec = Time.get_ticks_msec()
			for line in login_lines(char_id, map_size):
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
		_drain()
		_state = "closed"
		if not _logout_pending:
			session_error.emit("切断されました")
		_logout_pending = false
		session_closed.emit()
		return
	_drain()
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
		_out.append_array(Cp932.encode(line))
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


func _drain() -> void:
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
	# Split into lines on \n (strip a trailing \r).
	while true:
		var nl := _in.find(10)
		if nl < 0:
			break
		var line := _in.slice(0, nl)
		_in = _in.slice(nl + 1)
		if not line.is_empty() and line[line.size() - 1] == 13:
			line = line.slice(0, line.size() - 1)
		_process_line(line)


# ------------------------------------------------------------- parsing

func _emit(event: Dictionary) -> void:
	event_received.emit(event)


func _process_line(raw: PackedByteArray) -> void:
	if raw.is_empty():
		return
	if _in_more:
		if _starts(raw, "#end-more"):
			_in_more = false
			_emit({"type": "mode", "more": false})
		else:
			_emit({"type": "message", "text": Cp932.decode(raw)})
		return
	var is_command := raw[0] == 0x23 and raw.size() > 1 \
		and raw[1] != 0x23 and raw[1] != 0x20
	if is_command:
		# Terrain rows are binary; never decode them as text.
		if _starts(raw, "#m57 M"):
			_parse_mx_m(raw, 7, 7, 98, 18, 7)
			return
		if _starts(raw, "#m81 M"):
			_parse_mx_m(raw, 9, 9, 162, 18, 7)
			return
		if _starts(raw, "#m121 M"):
			_parse_mx_m(raw, 11, 11, 242, 19, 8)
			return
		if _starts(raw, "#m315 M"):
			_parse_mx_m(raw, 21, 15, 630, 19, 8)
			return
		if _starts(raw, "#m57 H"):
			_parse_mx_h(raw, 7, 7, 7)
			return
		if _starts(raw, "#m121 H"):
			_parse_mx_h(raw, 11, 11, 8)
			return
		if _starts(raw, "#m315 H"):
			_parse_mx_h(raw, 21, 15, 8)
			return
		if _starts(raw, "#m57 E"):
			_parse_mx_e(raw, 7, 7, 7)
			return
		if _starts(raw, "#m121 E"):
			_parse_mx_e(raw, 11, 11, 8)
			return
		if _starts(raw, "#m315 E"):
			_parse_mx_e(raw, 21, 15, 8)
			return
		if _starts(raw, "#map M"):
			_parse_map_m(raw)
			return
		if _starts(raw, "#map C"):
			_parse_map_c(raw)
			return
		if _starts(raw, "#m57 O ") or _starts(raw, "#m81 O "):
			_parse_m57_o(raw)
			return
		if _starts(raw, "#m121 O ") or _starts(raw, "#m315 O "):
			_parse_m121_o(raw)
			return
		if _starts(raw, "#ex-eagleeye M "):
			_parse_eagle_row(raw)
			return
		_dispatch(Cp932.decode(raw))
		return
	if _in_list:
		if _list_lines.size() < 2000:
			_list_lines.append(Cp932.decode(raw))
		return
	_emit({"type": "message", "text": Cp932.decode(raw)})


func _dispatch(text: String) -> void:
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
	elif text.begins_with("#end-list") or text == "#ex-list-mode-end":
		_in_list = false
		_emit({"type": "list", "active": true, "lines": _list_lines.duplicate()})
		_list_lines = []
	elif text == "#m57 ." or text == "#m81 ." or text == "#m121 ." \
			or text == "#m315 ." or text == "#map .":
		_finish_map()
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
		# World transfer is not implemented in PHIA yet. Decline so
		# the session stays in this world instead of hanging.
		_send_queue.append("#no-srv")
		_emit({"type": "message",
			"text": "（PHIA: 世界移動は未対応のため、この世界に留まります）"})
	elif text.begins_with("#status ") or text == "#status":
		_emit({"type": "status", "text": text})
	elif text == "#ex-eagleeye start":
		_eagle_cells = []
		_eagle_w = 0
		_eagle_h = 0
	elif text == "#ex-eagleeye end":
		_emit({"type": "eagleEye", "w": _eagle_w, "h": _eagle_h,
			"cells": _eagle_cells.duplicate()})
	elif text.begins_with("#ex-pet "):
		var pet := _parse_pet(text)
		if not pet.is_empty():
			_emit(pet)
	elif text.begins_with("#cond "):
		_emit({"type": "cond", "text": text.substr(6)})
	elif text.begins_with("#fx "):
		_emit({"type": "fx", "kind": text.substr(4).split(" ")[0],
			"text": text})
	# Everything else (#bgm, #ex-*, unknown) is ignored for now.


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
		var cell := {"chip": chip, "attr": attr}
		if chip_idx + 1 < raw.size():
			var hh := _height_for_marker(raw[chip_idx + 1])
			if hh != 0:
				cell["height"] = hh
		_cells.append(cell)


func _note_char(chara: Dictionary) -> void:
	if _chara_clear_pending:
		_chars = []
		_chara_clear_pending = false
	if _chars.size() < 256:
		_chars.append(chara)


func _parse_map_c(raw: PackedByteArray) -> void:
	if raw.size() < 70:
		return
	var x_ch := raw[9]
	var y_ch := raw[11]
	if not (0x30 <= x_ch and x_ch <= 0x39 and 0x30 <= y_ch and y_ch <= 0x39):
		return
	_note_char({
		"id": 0, "x": x_ch - 0x30, "y": y_ch - 0x30,
		"dir": PackedByteArray([raw[13]]).get_string_from_ascii(),
		"name": Cp932.decode(raw.slice(15, 46)).strip_edges(false, true),
		"gra": Cp932.decode(raw.slice(50, 65)).strip_edges(false, true),
		"gigant": PackedByteArray([raw[66]]).get_string_from_ascii(),
		"layer": 12,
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


func _parse_pet(text: String) -> Dictionary:
	# #ex-pet self <type> <name> <mp> <st> <active> <mpmax> <stmax>
	# #ex-pet chr "<owner>" <type> <name> <active>
	var rest := text.substr(8)
	if rest.begins_with("self "):
		var p := rest.substr(5).split(" ", false)
		if p.size() >= 3:
			return {"type": "pet", "self": true, "pet_type": p[0],
				"name": p[1], "active": p.size() >= 5 and p[4] == "1"}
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
