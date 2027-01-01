class_name PhiSoundPaths
extends RefCounted
## 音ファイルの場所探し(第5段)。Philly の流儀に合わせる。
##
## - 効果音: `SoundFile.ini` の表記は Philly.exe のあるフォルダ
##   (Philly ルート)からの相対パスか絶対パス。相対は各ルートで探す。
## - BGM: Philly ルート直下の `sound/bgm/` ＋ 通知のファイル名。
##   先に `user://sound/bgm/` も探す(NeoPHI の置き場所)。
## - 表記の `\` は `/` に直す(Windows 形式の表記対策)。
##
## どれも、見つからなければ "" を返す(呼び出し側は無音にする)。


static func normalize_entry(entry: String) -> String:
	## 表記を整える。前後の空白を落とし、`\` を `/` にする。
	return entry.strip_edges().replace("\\", "/")


static func is_absolute(entry: String) -> bool:
	## 絶対パスか(Unix 形式か Windows のドライブ表記か)。
	if entry.begins_with("/"):
		return true
	return entry.length() >= 3 and entry[1] == ":" and entry[2] == "/"


static func resolve_se(entry: String, roots: Array) -> String:
	## 効果音のファイルを探す。絶対パスならその場所だけを見る。
	var rel := normalize_entry(entry)
	if rel.is_empty():
		return ""
	if is_absolute(rel):
		return rel if FileAccess.file_exists(rel) else ""
	# 表記のままを先に、次に sound/se と sound/s.e の
	# 入れ替え・ファイル名だけの形を救済する (Philly 時代の
	# sound/s.e/職員1.wav のような登録を、置き場所が
	# sound/se 側でも拾えるようにする)。
	var variants: Array[String] = [rel]
	if rel.begins_with("sound/s.e/"):
		variants.append("sound/se/" + rel.substr(10))
	elif rel.begins_with("sound/se/"):
		variants.append("sound/s.e/" + rel.substr(9))
	for alt in ["sound/se/", "sound/s.e/"]:
		var cand: String = alt + rel.get_file()
		if not variants.has(cand):
			variants.append(cand)
	for root in roots:
		var base := str(root).replace("\\", "/").trim_suffix("/")
		if base.is_empty():
			continue
		for variant in variants:
			var path := base + "/" + variant
			if FileAccess.file_exists(path):
				return path
	return ""


static func bgm_candidates(file_name: String, roots: Array) -> Array[String]:
	## BGM候補。サーバ指定が .mid でも録音済み .ogg/.mp3/.wav
	## だけを探す（リアルタイムMIDI再生はしない）。
	var out: Array[String] = []
	var name := normalize_entry(file_name)
	if name.is_empty():
		return out
	var stem := name.get_file().get_basename()
	var ext := name.get_file().get_extension().to_lower()
	var names: Array = []
	if ext in ["mid", "midi", ""]:
		for audio_ext in ["ogg", "mp3", "wav"]:
			names.append(stem + "." + audio_ext)
	else:
		names.append(name.get_file())
	for want_v in names:
		out.append("user://sound/bgm/" + String(want_v))
	for root in roots:
		var base := str(root).replace("\\", "/").trim_suffix("/")
		if base.is_empty():
			continue
		for want_v in names:
			out.append(base + "/sound/bgm/" + String(want_v))
	return out


static func resolve_bgm(file_name: String, roots: Array) -> String:
	## 録音済みBGMを探す。見つからなければ ""。
	for path in bgm_candidates(file_name, roots):
		if FileAccess.file_exists(path):
			return path
	return ""
