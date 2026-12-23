class_name PhiaFeatures
extends RefCounted
## v0.1.2 judgement-item bundle: pure logic for appraisal capture,
## unew, update check, log filter/HTML, tag and master-magic data.
## UI lives in main.gd; NeoPHI itself is not modified.

const UNEW_URL := "https://www.tofup.net/unew.ini"
const UNEW_MAX_BYTES := 30 * 1024 * 1024
const UNEW_INI_MAX_BYTES := 1024 * 1024
const UPDATE_API_URL := "https://api.github.com/repos/masterneo-phi/PHIA/releases/latest"
const UPDATE_RELEASES_URL := "https://github.com/masterneo-phi/PHIA/releases"
const UPDATE_TAGS_URL := "https://api.github.com/repos/masterneo-phi/PHIA/tags"

const LOG_FILTER_DEFAULTS := [
	"DM.*?> .*?へメッセージを送りました",
	"DM.*?> メッセージを.*?に送信しました\\.",
	"DM.*?> Your message sent to .*?\\.",
	"拾うアイテムを選択して下さい\\.",
	"拾うアイテムの番号を選択",
]

const ITEM_DETAIL_PREFIXES := [
	"  Type  : ", "        : ", "   Fn   : ", "   ATP  : ",
	"          attack to ", "          not weapon",
	"   DFP  : ", "   ER   : ", " Effect : ", "  Value : ",
	"Food Lv : ", "          spoiled food", "          flesh food",
	"  Spell : ", "  Power : ", "  Fn    : ", " Charge : ",
	"  Curse : ", "   S.E. : ", " ** and ,you detect",
	" Status : ", "  please use ",
]
const MAGIC_DETAIL_PREFIXES := [
	"  Spell : ", "  Power : ", "  Fn    : ", " Effect : ",
]

# ------------------------------------------------------------- appraisal
## Simple search/memo appraisal store (item and magic separate).
## Capture formats follow the server Detect/Analyze output, as in
## NeoPHI: item blocks start with "  Name  : ...   Wp  : n";
## magic blocks are the Spell/Power/Fn/Effect four lines, usually
## preceded by a "〜 は <spell> を分析した" heading.

var _appr_kind := "item"
var _appr_char := ""
var _appr_entries: Dictionary = {}
var _appr_lines: Array = []
var _appr_heading := ""
var _appr_heading_pending := false
var appr_world := ""
var appraisal_dir := "user://Appraisal"
var appr_area := ""
var _appr_capture_world := ""
var _appr_capture_area := ""


func _init(kind: String = "item", dir: String = "user://Appraisal") -> void:
	_appr_kind = kind
	appraisal_dir = dir


static func sanitize_name(name: String) -> String:
	var out := ""
	for i in name.length():
		var c := name[i]
		out += "_" if c in "/\\:*?\"<>|" else c
	return out.strip_edges() if not out.strip_edges().is_empty() else "unknown"


func appraisal_bind(char_name: String) -> void:
	if char_name.is_empty() or char_name == _appr_char:
		return
	_appr_char = char_name
	for path in [_appraisal_path(), "user://Appraisal/%s_%s.json" % [sanitize_name(_appr_char), _appr_kind]]:
		if not FileAccess.file_exists(path):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			var entries: Variant = (parsed as Dictionary).get("entries", {})
			if entries is Dictionary:
				for key in entries:
					if not _appr_entries.has(key) and entries[key] is Dictionary:
						_appr_entries[key] = entries[key]
	_appraisal_save()


func _appraisal_path() -> String:
	return appraisal_dir.path_join("%s_%s.json") % [
		sanitize_name(_appr_char), _appr_kind]


func _appraisal_save() -> void:
	if _appr_char.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(appraisal_dir) if appraisal_dir.begins_with("user://") else appraisal_dir)
	var f := FileAccess.open(_appraisal_path(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"version": 1, "kind": _appr_kind, "entries": _appr_entries}))
		f.close()


func appraisal_entries() -> Array:
	var out: Array = []
	for key in _appr_entries:
		var e: Dictionary = (_appr_entries[key] as Dictionary).duplicate()
		e["id"] = String(key)
		out.append(e)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.get("name", "")) < String(b.get("name", "")))
	return out


func appraisal_set_note(id: String, note: String) -> bool:
	if not _appr_entries.has(id):
		return false
	(_appr_entries[id] as Dictionary)["note"] = note
	_appraisal_save()
	return true


func appraisal_remove(id: String) -> bool:
	if not _appr_entries.has(id):
		return false
	_appr_entries.erase(id)
	_appraisal_save()
	return true


func appraisal_capturing() -> bool:
	return not _appr_lines.is_empty() or _appr_heading_pending


func appraisal_flush() -> Dictionary:
	if _appr_kind == "item" and _appr_lines.size() < 2:
		_appr_lines.clear()
		_appr_heading_pending = false
		return {}
	if _appr_lines.is_empty():
		_appr_heading_pending = false
		return {}
	return _appraisal_complete()


func appraisal_feed(line: String) -> Dictionary:
	if _appr_kind == "item":
		if line.begins_with("  Name  : ") and line.contains("   Wp  : "):
			var done := appraisal_flush()
			_appr_capture_world = appr_world
			_appr_capture_area = appr_area
			_appr_lines = [line]
			return done
		if not _appr_lines.is_empty():
			for prefix in ITEM_DETAIL_PREFIXES:
				if line.begins_with(String(prefix)):
					_appr_lines.append(line)
					return {}
			return appraisal_flush()
		return {}
	# magic
	if line.contains(" を分析した"):
		var done := appraisal_flush()
		_appr_capture_world = appr_world
		_appr_capture_area = appr_area
		var wa := line.find(" は ")
		var wo := line.find(" を分析した")
		_appr_heading = line.substr(wa + 3, wo - wa - 3).strip_edges() \
			if wa >= 0 and wo > wa else ""
		_appr_heading_pending = true
		return done
	if _appr_heading_pending or not _appr_lines.is_empty():
		for prefix in MAGIC_DETAIL_PREFIXES:
			if line.begins_with(String(prefix)):
				_appr_heading_pending = false
				_appr_lines.append(line)
				if line.begins_with(" Effect : "):
					return _appraisal_complete()
				return {}
		_appr_heading_pending = false
		_appr_heading = ""
		if not _appr_lines.is_empty():
			return _appraisal_complete()
		return {}
	if line.begins_with("  Spell : "):
		_appr_capture_world = appr_world
		_appr_capture_area = appr_area
		_appr_lines = [line]
	return {}


func _appraisal_complete() -> Dictionary:
	var lines := _appr_lines.duplicate()
	var heading := _appr_heading
	_appr_lines.clear()
	_appr_heading = ""
	_appr_heading_pending = false
	var name := ""
	if _appr_kind == "item":
		if lines.size() < 2:
			return {}
		var header := String(lines[0])
		var wp_at := header.find("   Wp  : ")
		name = header.substr(10, wp_at - 10).strip_edges() if wp_at > 10 \
			else header.substr(10).strip_edges()
	else:
		for line_v in lines:
			var line := String(line_v)
			if line.begins_with("  Spell : "):
				name = line.substr(10).strip_edges()
				break
		if name.is_empty():
			name = heading
	if name.is_empty():
		return {}
	var text := "\n".join(lines)
	var id := name + "\u0001" + text
	var old_note := ""
	if _appr_entries.has(id):
		old_note = String((_appr_entries[id] as Dictionary).get("note", ""))
	var now := Time.get_datetime_dict_from_system()
	var rec := {
		"name": name, "text": text,
		"date": "%04d/%02d/%02d %02d:%02d" % [int(now.year), int(now.month),
			int(now.day), int(now.hour), int(now.minute)],
		"world": _appr_capture_world, "area": _appr_capture_area,
		"note": old_note,
	}
	_appr_entries[id] = rec
	_appraisal_save()
	var out := rec.duplicate()
	out["id"] = id
	return out


# ------------------------------------------------------------------ unew
## Philly Unew: unew.ini [ScheduleN] Title/URL/exOption/Date/Memo.
## exOption's token ending in "\" is the extraction folder under the
## data root. The data root is PHIA's graphics/data folder
## (user:// by default), so fetched chara_*/chip_*/sound packs land
## where the runtime search already looks.

static func unew_parse_items(text: String) -> Array:
	var items: Array = []
	var current: Dictionary = {}
	var normalized := text.replace("\r\n", "\n").replace("\r", "\n")
	for raw_line in normalized.split("\n"):
		var line := raw_line.strip_edges()
		if line.is_empty() or line.begins_with(";"):
			continue
		if line.begins_with("[") and line.contains("]"):
			current = {"name": line.substr(1, line.find("]") - 1).strip_edges(),
				"values": {}}
			continue
		if current.is_empty():
			continue
		var eq := line.find("=")
		if eq < 0:
			continue
		var key := line.substr(0, eq).strip_edges().to_lower()
		var value := line.substr(eq + 1).strip_edges()
		while value.length() >= 2 and value.begins_with("\"") \
				and value.ends_with("\""):
			value = value.substr(1, value.length() - 2).strip_edges()
		(current["values"] as Dictionary)[key] = value
		# Emit as soon as a Schedule section has a URL; later keys in
		# the same section update the emitted item in place.
		if String(current["name"]).to_lower().begins_with("schedule"):
			var values: Dictionary = current["values"]
			var url := String(values.get("url", ""))
			if not url.is_empty():
				var ex_option := String(values.get("exoption", ""))
				var item := {
					"id": String(current["name"]),
					"title": String(values.get("title", "")),
					"url": url,
					"date": String(values.get("date", "")),
					"memo": String(values.get("memo", "")),
					"ex_option": ex_option,
					"dest_dir": unew_dest_dir(ex_option),
				}
				var replaced := false
				for i in items.size():
					if String((items[i] as Dictionary)["id"]) == item["id"]:
						items[i] = item
						replaced = true
						break
				if not replaced:
					items.append(item)
	return items


static func unew_dest_dir(ex_option: String) -> String:
	for token in ex_option.split(" ", false):
		var part := token.strip_edges()
		if part.ends_with("\\"):
			while part.ends_with("\\"):
				part = part.substr(0, part.length() - 1)
			return part.replace("\\", "/").to_lower()
	return ""


static func unew_zip_twin(url: String) -> String:
	if url.length() >= 4 and url.substr(url.length() - 4).to_lower() == ".lzh":
		return url.substr(0, url.length() - 4) + ".zip"
	return ""


static func unew_valid_ini(body: PackedByteArray) -> bool:
	if body.is_empty() or body.size() > UNEW_INI_MAX_BYTES:
		return false
	var text := Cp932.decode(body)
	if not text.contains("[Schedule"):
		return false
	for item_v in unew_parse_items(text):
		var item: Dictionary = item_v
		if not String(item.get("url", "")).is_empty() \
				and not String(item.get("date", "")).is_empty():
			return true
	return false


static func unew_load_record() -> Dictionary:
	if not FileAccess.file_exists("user://downloaded.json"):
		return {}
	var parsed: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("user://downloaded.json"))
	return parsed if parsed is Dictionary else {}


static func unew_save_record(record: Dictionary) -> void:
	var f := FileAccess.open("user://downloaded.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(record))
		f.close()


static func unew_status(item: Dictionary, record: Dictionary) -> String:
	var key := String(item.get("url", "")).get_file()
	if key.is_empty() or not record.has(key):
		return ""
	return "取得済み" if String(record[key]) == String(item.get("date", "")) \
		else "新しい版があります"


static func unew_extract(body: PackedByteArray, url: String) -> Dictionary:
	if url.to_lower().ends_with(".zip"):
		var tmp := "user://unew_tmp.zip"
		var f := FileAccess.open(tmp, FileAccess.WRITE)
		if f == null:
			return {"ok": false, "error": "一時ファイルを作れません", "files": {}}
		f.store_buffer(body)
		f.close()
		var reader := ZIPReader.new()
		var err := reader.open(tmp)
		if err != OK:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
			return {"ok": false, "error": "ZIP が開けません", "files": {}}
		var files := {}
		for name in reader.get_files():
			if not name.ends_with("/"):
				files[name] = reader.read_file(name)
		reader.close()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		if files.is_empty():
			return {"ok": false, "error": "ZIP が空です", "files": {}}
		return {"ok": true, "error": "", "files": files}
	return PhiLzh.extract_report(body)


static func unew_write_files(root: String, item: Dictionary,
		files: Dictionary) -> int:
	# Flatten to file names only (NeoPHI/WPHI behaviour), so a pack
	# cannot write outside its destination folder.
	var dest := root
	var sub := String(item.get("dest_dir", ""))
	if not sub.is_empty():
		dest = dest.path_join(sub)
	var count := 0
	for name_v in files:
		var base := String(name_v).replace("\\", "/").get_file()
		if base.is_empty() or base == "." or base == "..":
			continue
		var dir_err := DirAccess.make_dir_recursive_absolute(
			ProjectSettings.globalize_path(dest) if dest.begins_with("user://")
			else dest)
		if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
			return -1
		var f := FileAccess.open(dest.path_join(base), FileAccess.WRITE)
		if f == null:
			return -1
		f.store_buffer(files[name_v])
		f.close()
		count += 1
	return count


# ------------------------------------------------------------ update check
static func parse_version(v: String) -> Array:
	var s := v.strip_edges()
	if s.begins_with("v") or s.begins_with("V"):
		s = s.substr(1)
	var out: Array = []
	for part in s.split("."):
		var digits := ""
		for i in part.length():
			var c := part[i]
			if c >= "0" and c <= "9":
				digits += c
			else:
				break
		out.append(int(digits) if not digits.is_empty() else 0)
	return out


static func version_is_newer(latest: String, current: String) -> bool:
	var a := parse_version(latest)
	var b := parse_version(current)
	for i in maxi(a.size(), b.size()):
		var av := int(a[i]) if i < a.size() else 0
		var bv := int(b[i]) if i < b.size() else 0
		if av != bv:
			return av > bv
	return false


static func parse_latest_release(body_text: String) -> Dictionary:
	var data: Variant = JSON.parse_string(body_text)
	if not (data is Dictionary):
		return {}
	var tag := String((data as Dictionary).get("tag_name", ""))
	if tag.is_empty():
		return {}
	return {"tag": tag,
		"name": String((data as Dictionary).get("name", "")),
		"url": String((data as Dictionary).get("html_url", ""))}


static func parse_latest_tag(body_text: String) -> String:
	# Fallback when no GitHub Release exists yet (releases/latest
	# is 404): the newest version tag still tells whether a newer
	# PHIA exists, so the check never ends in silence.
	var data: Variant = JSON.parse_string(body_text)
	if not (data is Array):
		return ""
	var best := ""
	for entry_v in data:
		if not (entry_v is Dictionary):
			continue
		var name := String((entry_v as Dictionary).get("name", ""))
		if parse_version(name).is_empty() or parse_version(name) == [0]:
			continue
		if best.is_empty() or version_is_newer(name, best):
			best = name
	return best


# ------------------------------------------------------- log filter / HTML
static func log_filter_patterns(text: String) -> Array:
	# Philly LogDeleteRegexp.ini: line 1 is a description, the rest
	# are /pattern/ regular expressions.
	var out: Array = []
	var lines := text.split("\n")
	for i in range(1, lines.size()):
		var line := lines[i].strip_edges()
		if line.is_empty():
			continue
		if line.begins_with("/"):
			line = line.substr(1)
			if line.ends_with("/"):
				line = line.substr(0, line.length() - 1)
		if not line.is_empty():
			out.append(line)
	return out


static func html_escape(text: String) -> String:
	return text.replace("&", "&amp;").replace("<", "&lt;") \
		.replace(">", "&gt;").replace("\"", "&quot;")


static func log_html(title: String, lines: Array) -> String:
	var out := "<!DOCTYPE html>\n<html lang=\"ja\"><head><meta charset=\"utf-8\">"
	out += "<title>%s</title>" % html_escape(title)
	out += "<style>body{background:#10141f;color:#e8ecf5;" \
		+ "font-family:monospace;white-space:pre-wrap;line-height:1.5;" \
		+ "padding:16px}</style></head><body>\n"
	for line_v in lines:
		out += html_escape(String(line_v)) + "\n"
	out += "</body></html>\n"
	return out


# ------------------------------------------------------------ tag insertion
static func tag_items() -> Array:
	# Philly TagMenu defaults (colour / size / style / font).
	var out: Array = []
	for color_name in ["red", "blue", "cyan", "magenta", "navy", "lime",
			"purple", "yellow", "silver", "olive", "teal", "maroon",
			"white", "green", "gray"]:
		out.append(["色タグ " + color_name,
			"/*color=%s*/" % color_name, "/*.*/"])
	out.append(["色タグ Custom", "/*color=#", "*//*.*/"])
	out.append(["サイズ Large", "/*size=large*/", "/*.*/"])
	out.append(["サイズ Small", "/*size=small*/", "/*.*/"])
	for style_name in ["bold", "italic", "strike", "under", "sup", "sub"]:
		out.append(["スタイル " + style_name,
			"/*style=%s*/" % style_name, "/*.*/"])
	out.append(["改行", "/*br*/", ""])
	out.append(["フォント種別", "/*font=", "*//*.*/"])
	return out


# ------------------------------------------------------------ master magic
static func master_magic_items() -> Array:
	# Palette form of NeoPHI's default MasterMagicMenu. Each entry:
	# [caption, steps] where a step is ["send", text],
	# ["int", prompt], ["string", prompt] or ["ok", prompt].
	# %int / %string in send text are substituted from dialogs.
	return [
		["移動 jump", [["send", "cast"], ["send", "list"],
			["int", "対象の No を指定してください"],
			["send", "cast"], ["send", "jump %int"]]],
		["移動 draw", [["send", "cast"], ["send", "list"],
			["int", "対象の No を指定してください"],
			["send", "cast"], ["send", "draw %int"]]],
		["移動 malor", [["string", "移動先座標を指定してください\nxx yy"],
			["send", "cast"], ["send", "malor"], ["send", "%string"]]],
		["移動 basi Rurla", [["send", "cast"], ["send", "list"],
			["string", "対象と移動先座標を指定してください\nn xx yy"],
			["send", "cast"], ["send", "basi Rurla %string"]]],
		["Pass wall", [["send", "cast"], ["send", "Pass wall"]]],
		["Remote lock", [["string", "座標を指定してください\nxx yy"],
			["send", "cast"], ["send", "Remote lock"],
			["send", "%string"]]],
		["Remote unlock", [["string", "座標を指定してください\nxx yy"],
			["send", "cast"], ["send", "Remote unlock"],
			["send", "%string"]]],
		["Remote boards", [["string", "座標を指定してください\nxx yy"],
			["send", "cast"], ["send", "Remote boards"],
			["send", "%string"]]],
		["Remote erase", [["string", "座標を指定してください\nxx yy"],
			["send", "cast"], ["send", "Remote erase"],
			["send", "%string"]]],
		["Thunder of Zeus", [["int", "雷を落とす相手の No を入力してください"],
			["send", "cast"], ["send", "Thunder of Zeus"],
			["send", "%int"]]],
		["Hammer of Ares", [["int", "鉄槌を振り下ろす相手の No を入力してください"],
			["send", "cast"], ["send", "Hammer of Ares"],
			["send", "%int"]]],
		["Eye of the Yog=Sothoth",
			[["send", "cast"], ["send", "Eye of the Yog=Sothoth"]]],
		["Book of the Yog=Sothoth",
			[["send", "cast"], ["send", "Book of the Yog=Sothoth"]]],
		["Dumapic", [["send", "cast"], ["send", "Dumapic"]]],
		["Flag", [["send", "cast"], ["send", "Flag"]]],
		["Variable", [["send", "cast"], ["send", "Variable"]]],
		["Cache", [["send", "cast"], ["send", "Cache"]]],
		["Metamorphosis", [["send", "cast"], ["send", "Metamorphosis"]]],
		["Restoration", [["send", "cast"], ["send", "Restoration"]]],
		["Adjustment inflation",
			[["send", "cast"], ["send", "Adjustment inflation"]]],
		["Master list", [["send", "cast"], ["send", "Master list"]]],
		["Master search", [["send", "cast"], ["send", "Master search"]]],
		["Aegis of Athena", [["send", "cast"], ["send", "Aegis of Athena"]]],
		["Deny PK", [["send", "cast"], ["send", "Deny PK"]]],
		["Permit PK", [["send", "cast"], ["send", "Permit PK"]]],
		["Open box of Pandora",
			[["send", "cast"], ["send", "Open box of Pandora"]]],
		["Close box of Pandora",
			[["send", "cast"], ["send", "Close box of Pandora"]]],
		["DM setup check", [["send", "dmsetupcheck"]]],
		["gfakeaction", [["string", "全体に発信する内容を入力してください"],
			["send", "gfakeaction %string"]]],
		["Load td", [["send", "cast"], ["send", "Load td"]]],
		["Load swt", [["send", "cast"], ["send", "Load swt"]]],
		["Load fd", [["send", "cast"], ["send", "Load fd"]]],
		["Load ed", [["send", "cast"], ["send", "Load ed"]]],
		["Load dd", [["send", "cast"], ["send", "Load dd"]]],
		["Load ddx", [["send", "cast"], ["send", "Load ddx"]]],
		["Load ex", [["send", "cast"], ["send", "Load ex"]]],
		["Load sd", [["send", "cast"], ["send", "Load sd"]]],
		["Load crt", [["send", "cast"], ["send", "Load crt"]]],
		["Save id", [["send", "cast"], ["send", "Save id"]]],
		["Load gate", [["send", "cast"], ["send", "Load gate"]]],
		["Close gate", [["send", "cast"], ["send", "Close gate"]]],
		["Load ban", [["send", "cast"], ["send", "Load ban"]]],
		["Load cmd", [["send", "cast"], ["send", "Load cmd"]]],
		["Load obj", [["send", "cast"], ["send", "Load obj"]]],
		["Load jb", [["send", "cast"], ["send", "Load jb"]]],
		["Load pt", [["send", "cast"], ["send", "Load pt"]]],
		["Load class", [["send", "cast"], ["send", "Load class"]]],
		["Resource", [["string", "地形を入れてください\naa bb"],
			["send", "cast"], ["send", "Resource %string"]]],
		["Wish", [["string", "アイテム性能を入れてください\naaa  0000 00 n 00 00 00 00 00"],
			["send", "cast"], ["send", "Wish %string"]]],
		["Dup", [["send", "cast"], ["send", "Dup"]]],
		["Createobj", [["string", "オブジェデータを入れてください\nt_woman  SDK \"表示名\""],
			["send", "cast"], ["send", "Createobj %string"]]],
		["Eraseobj", [["string", "座標を入れてください\nxx yy"],
			["send", "cast"], ["send", "Eraseobj %string"]]],
		["Save obj", [["send", "cast"], ["send", "Save obj"]]],
		["Evil wind from Malaika",
			[["ok", "世界を停止させます。\nよろしいですか？"],
				["send", "cast"], ["send", "Evil wind from Malaika"]]],
		["Evil wind from Hyades",
			[["ok", "世界を停止させます。\nよろしいですか？"],
				["send", "cast"], ["send", "Evil wind from Hyades"]]],
	]
