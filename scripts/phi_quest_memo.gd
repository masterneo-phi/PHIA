class_name PhiQuestMemo
extends RefCounted
## クエストメモのコア (データ・保存・候補検出)。
##
## サーバはクエスト状態を送ってこない (古い DM 前提) ので、
## 受注・完了を断定しない。手動ピン留めと手書きが本線で、
## 自動検出は「候補」止まり: 採用して初めてメモになる。
## 保存単位はキャラ × 世界。1キャラ1ファイル
## (<base_dir>/<キャラキー>.json) の中に世界ごとの束を持つ。
## キャラキーはキャラフォルダ名 (.chara を除く) を優先し、
## 無ければキャラ名 (同名キャラの混在防止、ログファイル名と
## 同じ規則)。世界キーは host:port + 土地名 (オートマッピング
## と同じ)。このファイルは自己完結で、NeoPHI へ同じ内容を
## 置けるよう main の部品に依存しない。

const STATUS_ACTIVE := "active"
const STATUS_CANDIDATE := "candidate"
const STATUS_DONE := "done"
const STATUSES: Array[String] = [STATUS_ACTIVE, STATUS_CANDIDATE, STATUS_DONE]

## 上限。候補は世界ごとに古いものから落とす。active / done は
## 落とさない (周回で再利用するため)。却下の記憶も上限つき。
const MAX_CANDIDATES_PER_WORLD := 50
const MAX_REJECTED_PER_WORLD := 200
const MAX_BODY_CHARS := 8000
const MAX_TITLE_CHARS := 120
const MAX_NOTE_CHARS := 4000
const MAX_DICTIONARY_PHRASES := 200
const MAX_DICTIONARY_PHRASE_CHARS := 60
const MAX_LEARN_FEATURES := 500
const LEARN_SUPPRESS_SCORE := -6
const LEARN_DETECT_SCORE := 6

## ログイン直後・転送直後のバースト (バナー・過去ログ相当) で
## 候補検出を止める時間と、洪水判定 (短時間に大量行)。
const BURST_SUPPRESS_MSEC := 3000
const FLOOD_WINDOW_MSEC := 2000
const FLOOD_LINE_LIMIT := 40
const FLOOD_SUPPRESS_MSEC := 3000

## 依頼らしい言い回しの既定辞書。QuestMemoRegexp.ini の
## パターンがこれに加わる (上書きではなく追加。辞書自体を
## 止めたい場合は種別 ON/OFF で切る)。
const REQUEST_PHRASES: Array[String] = [
	"頼みたい", "お願いしたい", "お願いします", "お願いだ",
	"持ってきて", "持って来て", "届けてほしい", "届けて欲しい",
	"探してほしい", "探して欲しい", "見つけてほしい",
	"倒してほしい", "倒して欲しい", "退治して",
	"話を聞いて", "聞いてほしい", "てほしい", "て欲しい", "助けてほしい", "助けて欲しい",
	"手伝ってほしい", "手伝って欲しい", "力を貸して",
	"クエスト", "依頼", "仕事を頼", "用事を頼",
	"please help", "bring me", "find me", "quest",
]
## アイテム出現・入手らしい行。
const ITEM_PATTERNS: Array[String] = [
	"が現れました", "が現れた", "があらわれた",
	"を手に入れた", "を手に入れました", "を受け取った",
	"を受け取りました", "を入手した", "が手に入った",
	"appeared", "you got", "you received",
]
## 赤文字タグ (キーワード初出は赤文字、という世界作りの作法)。
## 学習の特徴に使う追加の言い回し (辞書検出には使わない)。
const LEARN_PHRASES: Array[String] = [
	"合言葉", "取り返して", "取り戻して", "守ってほしい",
	"集めてほしい", "調べてほしい", "直してほしい",
]
const RED_TAGS: Array[String] = [
	"/*red*/", "/*color=red*/", "/*color=#ff0000*/",
	"/*color=darkred*/", "/*color=maroon*/", "/*color=#800000*/",
	"/*color=#f00*/",
]

var _base_dir := ""
var _char_key := ""
var _data: Dictionary = {"version": 1, "char_key": "", "worlds": {},
		"dictionary": [], "learning": {"weights": {},
		"adopted": 0, "rejected": 0}}
var _hostport := ""
var _world := ""
var _area := ""
var _seq := 0
var _custom_res: Array[RegEx] = []
var custom_bad_count := 0
var _burst_until_msec := 0
var _recent_line_msecs: Array = []
var _flood_until_msec := 0


func _init(base_dir: String = "") -> void:
	_base_dir = base_dir


# ------------------------------------------------------------ keys

static func sanitize_key(text: String) -> String:
	var out := ""
	for i in text.length():
		var ch := text[i]
		if ch in ["/", "\\", ":", "*", "?", "\"", "<", ">", "|"] \
				or ch.unicode_at(0) < 32:
			out += "_"
		else:
			out += ch
	out = out.strip_edges()
	return out if not out.is_empty() else "character"


static func char_key_for(chara_folder: String, char_name: String) -> String:
	## キャラフォルダ名 (.chara を除く) 優先、無ければキャラ名。
	var folder := chara_folder.strip_edges() \
			.trim_suffix("/").trim_suffix("\\")
	if not folder.is_empty():
		var base := folder.get_file()
		if base.to_lower().ends_with(".chara"):
			base = base.left(base.length() - ".chara".length())
		if not base.strip_edges().is_empty():
			return sanitize_key(base)
	return sanitize_key(char_name)


static func world_key_for(hostport: String, world: String) -> String:
	var hp := hostport.strip_edges().to_lower()
	var w := world.strip_edges()
	if hp.is_empty() and w.is_empty():
		return "(unknown)"
	if hp.is_empty():
		return w
	if w.is_empty():
		return hp
	return hp + "|" + w


static func make_title(body: String) -> String:
	for line_v in body.split("\n"):
		var line := String(line_v).strip_edges()
		# DM > や名前 > の前置きは見出しから落とす。
		var gt := line.find(" > ")
		if gt >= 0 and gt <= 24:
			line = line.substr(gt + 3).strip_edges()
		if not line.is_empty():
			return line.left(MAX_TITLE_CHARS)
	return "クエストメモ"


static func normalize_body(body: String) -> String:
	var lines: Array = []
	for line_v in body.replace("\r\n", "\n").split("\n"):
		lines.append(String(line_v).strip_edges(false, true))
	while not lines.is_empty() and String(lines[0]).strip_edges().is_empty():
		lines.pop_front()
	while not lines.is_empty() \
			and String(lines[lines.size() - 1]).strip_edges().is_empty():
		lines.pop_back()
	return "\n".join(lines).left(MAX_BODY_CHARS)


static func body_hash(body: String) -> String:
	## 重複統合・却下記憶のキー。空白の揺れを吸収する。
	var norm := ""
	for line_v in normalize_body(body).split("\n"):
		var line := String(line_v).strip_edges()
		if not line.is_empty():
			norm += line + "\n"
	return norm.sha256_text()


static func now_stamp() -> String:
	var dt := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d %02d:%02d:%02d" % [
		int(dt.year), int(dt.month), int(dt.day),
		int(dt.hour), int(dt.minute), int(dt.second)]


# ------------------------------------------------------------ bind / context

func bind(char_key: String) -> void:
	## キャラを切り替える。同じキーなら読み直さない。
	var key := sanitize_key(char_key)
	if key == _char_key and not _char_key.is_empty():
		return
	_char_key = key
	_load()


func char_key() -> String:
	return _char_key


func file_path() -> String:
	if _base_dir.is_empty() or _char_key.is_empty():
		return ""
	return _base_dir.path_join(_char_key + ".json")


func set_context(hostport: String, world: String, area: String) -> void:
	_hostport = hostport.strip_edges()
	_world = world.strip_edges()
	_area = area.strip_edges()


func world_key() -> String:
	return world_key_for(_hostport, _world)


func _world_bundle(key: String = "") -> Dictionary:
	var k := key if not key.is_empty() else world_key()
	var worlds: Dictionary = _data.get("worlds", {})
	if not worlds.has(k):
		worlds[k] = {"world": _world, "hostport": _hostport,
				"entries": [], "rejected": []}
		_data["worlds"] = worlds
	var bundle: Dictionary = worlds[k]
	if not bundle.has("entries"):
		bundle["entries"] = []
	if not bundle.has("rejected"):
		bundle["rejected"] = []
	return bundle


func _load() -> void:
	_data = {"version": 1, "char_key": _char_key, "worlds": {},
			"dictionary": [], "learning": {"weights": {},
			"adopted": 0, "rejected": 0}}
	var path := file_path()
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(
			FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		_data = parsed
		if not (_data.get("worlds") is Dictionary):
			_data["worlds"] = {}
		_data["char_key"] = _char_key
		if not (_data.get("dictionary") is Array):
			_data["dictionary"] = []
		_data["learning"] = _clean_learning(
				_data.get("learning", {}))


func save() -> bool:
	var path := file_path()
	if path.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(
			ProjectSettings.globalize_path(_base_dir)
			if _base_dir.begins_with("user://") else _base_dir)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(_data, "\t"))
	f.close()
	return true


# ------------------------------------------------------------ entries

func _new_id() -> String:
	_seq += 1
	return "%s-%d-%d" % [Time.get_datetime_string_from_system()
			.replace("-", "").replace(":", "").replace("T", ""),
			Time.get_ticks_msec() % 100000, _seq]


func _make_entry(body: String, title: String, status: String,
		source: String) -> Dictionary:
	var clean := normalize_body(body)
	var stamp := now_stamp()
	return {
		"id": _new_id(),
		"title": (title.strip_edges() if not title.strip_edges().is_empty()
				else make_title(clean)).left(MAX_TITLE_CHARS),
		"body": clean,
		"status": status if status in STATUSES else STATUS_ACTIVE,
		"pinned": false,
		"world": _world, "area": _area, "hostport": _hostport,
		"world_key": world_key(),
		"created": stamp, "updated": stamp,
		"source": source, "note": "", "count": 1,
		"hash": body_hash(clean), "features": [],
	}


func entries(include_all_worlds: bool = false,
		status_filter: String = "") -> Array:
	## active -> candidate -> done の順、各群は更新の新しい順。
	var out: Array = []
	var worlds: Dictionary = _data.get("worlds", {})
	var keys: Array = worlds.keys() if include_all_worlds else [world_key()]
	for key_v in keys:
		var bundle: Dictionary = worlds.get(String(key_v), {})
		for entry_v in bundle.get("entries", []):
			var e: Dictionary = (entry_v as Dictionary).duplicate()
			if status_filter.is_empty() \
					or String(e.get("status", "")) == status_filter:
				out.append(e)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var rank := {STATUS_ACTIVE: 0, STATUS_CANDIDATE: 1, STATUS_DONE: 2}
		var ra := int(rank.get(String(a.get("status", "")), 3))
		var rb := int(rank.get(String(b.get("status", "")), 3))
		if ra != rb:
			return ra < rb
		if bool(a.get("pinned", false)) != bool(b.get("pinned", false)):
			return bool(a.get("pinned", false))
		return String(a.get("updated", "")) > String(b.get("updated", "")))
	return out


func find_entry(entry_id: String) -> Dictionary:
	var worlds: Dictionary = _data.get("worlds", {})
	for key_v in worlds.keys():
		var bundle: Dictionary = worlds[key_v]
		for entry_v in bundle.get("entries", []):
			if String((entry_v as Dictionary).get("id", "")) == entry_id:
				return (entry_v as Dictionary).duplicate()
	return {}


func _find_ref(entry_id: String) -> Array:
	## [bundle, index]。無ければ []。
	var worlds: Dictionary = _data.get("worlds", {})
	for key_v in worlds.keys():
		var bundle: Dictionary = worlds[key_v]
		var list: Array = bundle.get("entries", [])
		for i in list.size():
			if String((list[i] as Dictionary).get("id", "")) == entry_id:
				return [bundle, i]
	return []


func counts(include_all_worlds: bool = false) -> Dictionary:
	var out := {STATUS_ACTIVE: 0, STATUS_CANDIDATE: 0, STATUS_DONE: 0}
	for e_v in entries(include_all_worlds):
		var st := String((e_v as Dictionary).get("status", ""))
		if out.has(st):
			out[st] = int(out[st]) + 1
	return out


func candidate_count() -> int:
	return int(counts().get(STATUS_CANDIDATE, 0))


func pinned_entry() -> Dictionary:
	for e_v in entries():
		var e: Dictionary = e_v
		if bool(e.get("pinned", false)) \
				and String(e.get("status", "")) == STATUS_ACTIVE:
			return e
	return {}


func add_manual(body: String, title: String = "",
		source: String = "manual") -> Dictionary:
	## 手動ピン留め / 手書き。同じ本文の active が既にあれば
	## それを返す (二重に増やさない)。
	var clean := normalize_body(body)
	if clean.is_empty() and title.strip_edges().is_empty():
		return {}
	if clean.is_empty():
		clean = title.strip_edges()
	var hash := body_hash(clean)
	for e_v in _world_bundle().get("entries", []):
		var e: Dictionary = e_v
		if String(e.get("hash", "")) == hash \
				and String(e.get("status", "")) == STATUS_ACTIVE:
			return e.duplicate()
	var entry := _make_entry(clean, title, STATUS_ACTIVE, source)
	entry["features"] = extract_features(clean, "")
	(_world_bundle()["entries"] as Array).append(entry)
	if source in ["manual", "self"]:
		_learn(entry, 1)
	save()
	return entry.duplicate(true)


func add_self_speech(text: String, title: String = "") -> Dictionary:
	## 自分で発言文面を追加して登録する (サーバへは送らない)。
	return add_manual(text, title, "self")


func update_entry(entry_id: String, fields: Dictionary) -> bool:
	var ref := _find_ref(entry_id)
	if ref.is_empty():
		return false
	var e: Dictionary = (ref[0]["entries"] as Array)[int(ref[1])]
	for key in ["title", "body", "note"]:
		if fields.has(key):
			var value := String(fields[key])
			if key == "title":
				value = value.strip_edges().left(MAX_TITLE_CHARS)
				if value.is_empty():
					value = make_title(String(e.get("body", "")))
			elif key == "body":
				value = normalize_body(value)
				e["hash"] = body_hash(value)
			else:
				value = value.left(MAX_NOTE_CHARS)
			e[key] = value
	e["updated"] = now_stamp()
	save()
	return true


func set_status(entry_id: String, status: String) -> bool:
	if status not in STATUSES:
		return false
	var ref := _find_ref(entry_id)
	if ref.is_empty():
		return false
	var e: Dictionary = (ref[0]["entries"] as Array)[int(ref[1])]
	e["status"] = status
	if status != STATUS_ACTIVE:
		e["pinned"] = false
	e["updated"] = now_stamp()
	save()
	return true


func adopt(entry_id: String) -> bool:
	## 候補を採用して active メモにする。
	var ref := _find_ref(entry_id)
	if ref.is_empty():
		return false
	var e: Dictionary = (ref[0]["entries"] as Array)[int(ref[1])]
	if String(e.get("status", "")) != STATUS_CANDIDATE:
		return false
	e["status"] = STATUS_ACTIVE
	e["source"] = "auto"
	e["updated"] = now_stamp()
	var learning := _learning()
	learning["adopted"] = int(learning.get("adopted", 0)) + 1
	_learn(e, 2)
	save()
	return true


func reject(entry_id: String) -> bool:
	## 候補を却下し、同じ文面を再候補にしないよう覚える。
	var ref := _find_ref(entry_id)
	if ref.is_empty():
		return false
	var bundle: Dictionary = ref[0]
	var e: Dictionary = (bundle["entries"] as Array)[int(ref[1])]
	_remember_rejected(bundle, String(e.get("hash", body_hash(
			String(e.get("body", ""))))), String(e.get("body", "")))
	var learning := _learning()
	learning["rejected"] = int(learning.get("rejected", 0)) + 1
	_learn(e, -2)
	(bundle["entries"] as Array).remove_at(int(ref[1]))
	save()
	return true


func _remember_rejected(bundle: Dictionary, hash: String,
		body: String) -> void:
	var rejected: Array = bundle.get("rejected", [])
	for r_v in rejected:
		if String((r_v as Dictionary).get("hash", "")) == hash:
			return
	rejected.append({"hash": hash, "body": body.left(200),
			"at": now_stamp()})
	while rejected.size() > MAX_REJECTED_PER_WORLD:
		rejected.pop_front()
	bundle["rejected"] = rejected


func is_rejected(body: String) -> bool:
	var hash := body_hash(body)
	for r_v in _world_bundle().get("rejected", []):
		if String((r_v as Dictionary).get("hash", "")) == hash:
			return true
	return false


func remove_entry(entry_id: String) -> bool:
	var ref := _find_ref(entry_id)
	if ref.is_empty():
		return false
	((ref[0] as Dictionary)["entries"] as Array).remove_at(int(ref[1]))
	save()
	return true


func duplicate_entry(entry_id: String) -> Dictionary:
	## 周回向け複製。複製は active で、ピン留めは引き継がない。
	var src := find_entry(entry_id)
	if src.is_empty():
		return {}
	var copy := src.duplicate()
	copy["id"] = _new_id()
	copy["status"] = STATUS_ACTIVE
	copy["pinned"] = false
	copy["source"] = "manual"
	copy["count"] = 1
	copy["created"] = now_stamp()
	copy["updated"] = now_stamp()
	# 複製先は元の世界束 (今いる世界とは限らない)。
	var bundle := _world_bundle(String(src.get("world_key", world_key())))
	(bundle["entries"] as Array).append(copy)
	save()
	return copy.duplicate()


func set_pinned(entry_id: String, pinned: bool) -> bool:
	## 「今の目的」は同じ世界の active のうち最大1件。
	var ref := _find_ref(entry_id)
	if ref.is_empty():
		return false
	var bundle: Dictionary = ref[0]
	var target: Dictionary = (bundle["entries"] as Array)[int(ref[1])]
	if pinned and String(target.get("status", "")) != STATUS_ACTIVE:
		return false
	if pinned:
		for e_v in bundle.get("entries", []):
			(e_v as Dictionary)["pinned"] = false
	target["pinned"] = pinned
	target["updated"] = now_stamp()
	save()
	return true


# ------------------------------------------------------------ dictionary / learning

func _learning() -> Dictionary:
	if not (_data.get("learning") is Dictionary):
		_data["learning"] = {"weights": {}, "adopted": 0, "rejected": 0}
	return _data["learning"]


static func _clean_learning(value: Variant) -> Dictionary:
	var weights: Dictionary = {}
	if value is Dictionary:
		var raw = value.get("weights", {})
		if raw is Dictionary:
			for key in raw.keys():
				var w := clampi(int(raw[key]), -10, 10)
				if w != 0 and weights.size() < MAX_LEARN_FEATURES:
					weights[String(key).left(120)] = w
		return {"weights": weights,
				"adopted": maxi(0, int(value.get("adopted", 0))),
				"rejected": maxi(0, int(value.get("rejected", 0)))}
	return {"weights": {}, "adopted": 0, "rejected": 0}


func _merge_learning(other: Variant) -> void:
	var clean := _clean_learning(other)
	var learning := _learning()
	var weights: Dictionary = learning.get("weights", {})
	for key in (clean["weights"] as Dictionary).keys():
		weights[key] = clampi(int(weights.get(key, 0))
				+ int(clean["weights"][key]), -10, 10)
		if int(weights[key]) == 0:
			weights.erase(key)
	learning["weights"] = weights
	learning["adopted"] = int(learning.get("adopted", 0)) + int(clean["adopted"])
	learning["rejected"] = int(learning.get("rejected", 0)) + int(clean["rejected"])
	_trim_learning()


func _trim_learning() -> void:
	var learning := _learning()
	var weights: Dictionary = learning.get("weights", {})
	while weights.size() > MAX_LEARN_FEATURES:
		var weakest := ""
		var weakest_abs := 999
		for key in weights.keys():
			if absi(int(weights[key])) < weakest_abs:
				weakest_abs = absi(int(weights[key]))
				weakest = String(key)
		weights.erase(weakest)
	learning["weights"] = weights


func dictionary_phrases() -> Array:
	if not (_data.get("dictionary") is Array):
		_data["dictionary"] = []
	return (_data["dictionary"] as Array).duplicate()


func add_dictionary_phrase(phrase: String) -> bool:
	## 語句をユーザー辞書へ追加 (部分一致、2文字以上)。
	## 正規表現は QuestMemoRegexp.ini 側で足す。
	var clean := phrase.strip_edges().left(MAX_DICTIONARY_PHRASE_CHARS)
	var phrases := dictionary_phrases()
	if clean.length() < 2 or clean in phrases \
			or phrases.size() >= MAX_DICTIONARY_PHRASES:
		return false
	phrases.append(clean)
	_data["dictionary"] = phrases
	save()
	return true


func remove_dictionary_phrase(phrase: String) -> bool:
	var phrases := dictionary_phrases()
	var clean := phrase.strip_edges()
	if clean not in phrases:
		return false
	phrases.erase(clean)
	_data["dictionary"] = phrases
	save()
	return true


func learning_summary() -> Dictionary:
	var learning := _learning()
	return {"adopted": int(learning.get("adopted", 0)),
			"rejected": int(learning.get("rejected", 0)),
			"features": (learning.get("weights", {}) as Dictionary).size(),
			"dictionary": dictionary_phrases().size()}


func reset_learning() -> bool:
	## 学習の重みだけ消す。却下文面の記憶と辞書は残す。
	_data["learning"] = {"weights": {}, "adopted": 0, "rejected": 0}
	save()
	return true


static func speaker_of(text: String) -> String:
	var t := text.strip_edges()
	if t.begins_with("["):
		var close := t.find("]")
		if close > 0 and close < 12:
			t = t.substr(close + 1).strip_edges()
	var quote := t.find("「")
	if quote > 0 and quote <= 24:
		var name := t.left(quote).strip_edges()
		return name if name != "DM" else ""
	var gt := t.find(" > ")
	if gt > 0 and gt <= 24:
		var name2 := t.left(gt).strip_edges()
		return name2 if name2 != "DM" else ""
	return ""


func extract_features(text: String, kind: String) -> Array:
	var out: Array = []
	var speaker := speaker_of(text)
	if not speaker.is_empty():
		out.append("speaker:" + speaker)
	if not kind.is_empty():
		out.append("kind:" + kind)
	var lower := text.to_lower()
	var phrases: Array = []
	phrases.append_array(REQUEST_PHRASES)
	phrases.append_array(ITEM_PATTERNS)
	phrases.append_array(LEARN_PHRASES)
	phrases.sort_custom(func(a: Variant, b: Variant) -> bool:
		return String(a).length() > String(b).length())
	var matched: Array = []
	for phrase_v in phrases:
		var phrase := String(phrase_v)
		if not lower.contains(phrase.to_lower()):
			continue
		var contained := false
		for m in matched:
			if String(m).contains(phrase):
				contained = true
				break
		if not contained:
			matched.append(phrase)
	for phrase_v in matched:
		var phrase := String(phrase_v)
		out.append("phrase:" + phrase)
		if not speaker.is_empty():
			out.append("speaker_phrase:" + speaker + "|" + phrase)
	for phrase_v in dictionary_phrases():
		if lower.contains(String(phrase_v).to_lower()):
			out.append("dictionary:" + String(phrase_v))
	return out


func learning_score_for(text: String, kind: String = "") -> int:
	var weights: Dictionary = _learning().get("weights", {})
	var score := 0
	for f in extract_features(text, kind):
		score += int(weights.get(String(f), 0))
	return score


func _learn(entry: Dictionary, delta: int) -> void:
	var features: Array = entry.get("features", []) \
			if entry.get("features") is Array else []
	if features.is_empty():
		features = extract_features(String(entry.get("body", "")),
				String(entry.get("source", "")))
		entry["features"] = features
	var learning := _learning()
	var weights: Dictionary = learning.get("weights", {})
	for f in features:
		var amount := 0
		if String(f).begins_with("speaker_phrase:"):
			amount = delta
		elif String(f).begins_with("phrase:") \
				or String(f).begins_with("dictionary:"):
			amount = delta / 2
		if amount == 0:
			continue
		var w := clampi(int(weights.get(String(f), 0)) + amount, -10, 10)
		if w == 0:
			weights.erase(String(f))
		else:
			weights[String(f)] = w
	learning["weights"] = weights
	_trim_learning()


# ------------------------------------------------------------ detection

func load_custom_patterns(text: String) -> void:
	## QuestMemoRegexp.ini (FlashRegexp と同じ形式: 1行目は
	## 説明文、2行目以降が /パターン/)。合う行も候補にする。
	_custom_res.clear()
	custom_bad_count = 0
	var lines := text.split("\n")
	for i in range(1, lines.size()):
		var line := String(lines[i]).strip_edges()
		if line.is_empty():
			continue
		if line.begins_with("/"):
			line = line.substr(1)
			if line.ends_with("/"):
				line = line.substr(0, line.length() - 1)
		if line.is_empty():
			continue
		var re := RegEx.new()
		if re.compile(line) == OK:
			_custom_res.append(re)
		else:
			custom_bad_count += 1


func custom_pattern_count() -> int:
	return _custom_res.size()


func begin_burst(now_msec: int = -1) -> void:
	## ログイン・転送直後。バナー等の大量行を候補にしない。
	var now := now_msec if now_msec >= 0 else Time.get_ticks_msec()
	_burst_until_msec = now + BURST_SUPPRESS_MSEC
	_recent_line_msecs.clear()


func detect_kind(channel: String, plain: String, raw: String,
		self_name: String, opts: Dictionary) -> String:
	## 候補らしい行なら種別 ("red" / "item" / "request" /
	## "regexp")、そうでなければ ""。自分の発言・priv・
	## system・talk (プレイヤー発言) は候補にしない。
	if not bool(opts.get("detect", true)):
		return ""
	if channel != "log":
		return ""
	var body := plain.strip_edges()
	if body.is_empty() or body.length() < 4:
		return ""
	if not self_name.is_empty() \
			and (body.begins_with(self_name + " >")
			or body.begins_with(self_name + ">")):
		return ""
	# 接続・システム系の定型行は候補にしない。
	for prefix in ["DM > 接続", "DM > 切断", "DM > ログイン"]:
		if body.begins_with(prefix):
			return ""
	if bool(opts.get("item", true)):
		for pat_v in ITEM_PATTERNS:
			if body.contains(String(pat_v)):
				return "item"
	if bool(opts.get("request", true)):
		var lower := body.to_lower()
		for phrase_v in dictionary_phrases():
			if lower.contains(String(phrase_v).to_lower()):
				return "dictionary"
		for phrase_v in REQUEST_PHRASES:
			if lower.contains(String(phrase_v).to_lower()):
				return "request"
		for re in _custom_res:
			if re.search(body) != null:
				return "regexp"
		if learning_score_for(body, "") >= LEARN_DETECT_SCORE:
			return "learned"
	if bool(opts.get("red", true)):
		var raw_lower := raw.to_lower()
		for tag_v in RED_TAGS:
			if raw_lower.contains(String(tag_v)):
				return "red"
	return ""


func ingest_line(channel: String, plain: String, raw: String,
		self_name: String, opts: Dictionary,
		now_msec: int = -1) -> Dictionary:
	## 受信行を候補として取り込む。戻り値:
	## {result: added|merged|rejected|exists|none|suppressed,
	##  kind, entry}。added の時だけ呼び出し側が確認
	## ポップアップを出す (merged は回数更新のみ)。
	var now := now_msec if now_msec >= 0 else Time.get_ticks_msec()
	_recent_line_msecs.append(now)
	while not _recent_line_msecs.is_empty() \
			and now - int(_recent_line_msecs[0]) > FLOOD_WINDOW_MSEC:
		_recent_line_msecs.pop_front()
	if _recent_line_msecs.size() > FLOOD_LINE_LIMIT:
		_flood_until_msec = now + FLOOD_SUPPRESS_MSEC
	if now < _burst_until_msec or now < _flood_until_msec:
		return {"result": "suppressed", "kind": "", "entry": {}}
	var kind := detect_kind(channel, plain, raw, self_name, opts)
	if kind.is_empty():
		return {"result": "none", "kind": "", "entry": {}}
	if learning_score_for(plain.strip_edges(), kind) \
			<= LEARN_SUPPRESS_SCORE:
		return {"result": "learned_reject", "kind": kind, "entry": {}}
	return add_candidate(plain, kind)


func add_candidate(body: String, kind: String) -> Dictionary:
	var clean := normalize_body(body)
	if clean.is_empty():
		return {"result": "none", "kind": kind, "entry": {}}
	var hash := body_hash(clean)
	var bundle := _world_bundle()
	for r_v in bundle.get("rejected", []):
		if String((r_v as Dictionary).get("hash", "")) == hash:
			return {"result": "rejected", "kind": kind, "entry": {}}
	for e_v in bundle.get("entries", []):
		var e: Dictionary = e_v
		if String(e.get("hash", "")) != hash:
			continue
		if String(e.get("status", "")) == STATUS_CANDIDATE:
			e["count"] = int(e.get("count", 1)) + 1
			e["updated"] = now_stamp()
			e["area"] = _area
			save()
			return {"result": "merged", "kind": kind,
					"entry": e.duplicate()}
		# 既にメモ (active / done) にある文面は候補にしない。
		return {"result": "exists", "kind": kind, "entry": e.duplicate()}
	var entry := _make_entry(clean, "", STATUS_CANDIDATE, kind)
	entry["features"] = extract_features(clean, kind)
	(bundle["entries"] as Array).append(entry)
	_prune_candidates(bundle)
	save()
	return {"result": "added", "kind": kind, "entry": entry.duplicate()}


func _prune_candidates(bundle: Dictionary) -> void:
	var list: Array = bundle.get("entries", [])
	var candidates: Array = []
	for e_v in list:
		if String((e_v as Dictionary).get("status", "")) \
				== STATUS_CANDIDATE:
			candidates.append(e_v)
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.get("updated", "")) < String(b.get("updated", "")))
	while candidates.size() > MAX_CANDIDATES_PER_WORLD:
		var old: Dictionary = candidates.pop_front()
		list.erase(old)


# ------------------------------------------------------------ export / import

func export_to_file(path: String) -> Dictionary:
	## 全世界の束をそのまま JSON で書き出す (ログ原文を含む)。
	var payload := {"version": 1, "char_key": _char_key,
			"exported": now_stamp(), "worlds": _data.get("worlds", {}),
			"dictionary": dictionary_phrases(),
			"learning": _learning()}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "written": 0,
				"error": "書き出せませんでした: " + path}
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	var written := 0
	for key_v in (payload["worlds"] as Dictionary).keys():
		written += ((payload["worlds"][key_v] as Dictionary)
				.get("entries", []) as Array).size()
	return {"ok": true, "written": written, "error": ""}


func import_from_file(path: String) -> Dictionary:
	## 書き出した JSON を取り込む。同じ id は新しい方を残し、
	## 同じ世界・同じ本文ハッシュは重複として数える。
	var stats := {"ok": false, "added": 0, "updated": 0,
			"duplicates": 0, "skipped": 0, "error": ""}
	if not FileAccess.file_exists(path):
		stats["error"] = "ファイルがありません: " + path
		return stats
	var parsed: Variant = JSON.parse_string(
			FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary) \
			or not ((parsed as Dictionary).get("worlds") is Dictionary):
		stats["error"] = "クエストメモの JSON ではありません"
		return stats
	var worlds_in: Dictionary = parsed["worlds"]
	for key_v in worlds_in.keys():
		var key := String(key_v)
		var bundle_in: Dictionary = worlds_in[key]
		var bundle := _world_bundle(key)
		if String(bundle.get("world", "")).is_empty():
			bundle["world"] = String(bundle_in.get("world", ""))
			bundle["hostport"] = String(bundle_in.get("hostport", ""))
		for entry_v in bundle_in.get("entries", []):
			if not (entry_v is Dictionary):
				stats["skipped"] = int(stats["skipped"]) + 1
				continue
			var incoming: Dictionary = (entry_v as Dictionary).duplicate()
			if String(incoming.get("body", "")).strip_edges().is_empty() \
					and String(incoming.get("title", "")).is_empty():
				stats["skipped"] = int(stats["skipped"]) + 1
				continue
			incoming["body"] = normalize_body(
					String(incoming.get("body", "")))
			if String(incoming.get("title", "")).is_empty():
				incoming["title"] = make_title(
						String(incoming["body"]))
			if String(incoming.get("status", "")) not in STATUSES:
				incoming["status"] = STATUS_ACTIVE
			incoming["hash"] = body_hash(String(incoming["body"]))
			incoming["world_key"] = key
			var ref := _find_ref(String(incoming.get("id", "")))
			if not ref.is_empty() \
					and not String(incoming.get("id", "")).is_empty():
				var existing: Dictionary = \
						(ref[0]["entries"] as Array)[int(ref[1])]
				if String(incoming.get("updated", "")) \
						> String(existing.get("updated", "")):
					(ref[0]["entries"] as Array)[int(ref[1])] = incoming
					stats["updated"] = int(stats["updated"]) + 1
				else:
					stats["duplicates"] = int(stats["duplicates"]) + 1
				continue
			var dup := false
			for e_v in bundle.get("entries", []):
				if String((e_v as Dictionary).get("hash", "")) \
						== String(incoming["hash"]) and String(
						(e_v as Dictionary).get("status", "")) \
						== String(incoming["status"]):
					dup = true
					break
			if dup:
				stats["duplicates"] = int(stats["duplicates"]) + 1
				continue
			if String(incoming.get("id", "")).is_empty():
				incoming["id"] = _new_id()
			(bundle["entries"] as Array).append(incoming)
			stats["added"] = int(stats["added"]) + 1
		for r_v in bundle_in.get("rejected", []):
			if r_v is Dictionary:
				_remember_rejected(bundle,
						String((r_v as Dictionary).get("hash", "")),
						String((r_v as Dictionary).get("body", "")))
		_prune_candidates(bundle)
	var dictionary_in = parsed.get("dictionary", [])
	if dictionary_in is Array:
		var phrases := dictionary_phrases()
		for phrase_v in dictionary_in:
			var clean := String(phrase_v).strip_edges() \
					.left(MAX_DICTIONARY_PHRASE_CHARS)
			if clean.length() >= 2 and clean not in phrases \
					and phrases.size() < MAX_DICTIONARY_PHRASES:
				phrases.append(clean)
		_data["dictionary"] = phrases
	_merge_learning(parsed.get("learning", {}))
	stats["ok"] = true
	save()
	return stats
