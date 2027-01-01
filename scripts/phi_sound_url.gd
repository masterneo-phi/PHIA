class_name PhiSoundUrl
extends RefCounted
## 音声URL再生の対象判定。発火は `/*snd=URL*/` タグと
## SoundFile.ini の値が URL の場合だけ。ログ行の裸URLは
## 自動再生しない (誤爆と、知らない音が鳴る悪用を防ぐ)。
## 取得そのものは呼び出し側 (main) が上限つきで行う。

## 取得する音声の大きさの上限 (バイト)。
const MAX_SOUND_BYTES := 5 * 1024 * 1024
## 取得のタイムアウト (秒)。
const TIMEOUT_SEC := 15.0
## 同時に取得する上限。
const MAX_CONCURRENT := 2
## 鳴らせる拡張子。
const EXTS := ["wav", "ogg", "mp3"]


static func extract_snd_urls(raw_text: String) -> Array[String]:
	## `/*snd=URL*/` タグの URL を、現れた順に重複なく抜く。
	## 裸URLは拾わない。
	var out: Array[String] = []
	var seen := {}
	var lower := raw_text.to_lower()
	var pos := 0
	while true:
		var start := lower.find("/*snd=", pos)
		if start < 0:
			break
		var close := raw_text.find("*/", start + 6)
		if close < 0:
			break
		var body := raw_text.substr(start + 6,
				close - (start + 6)).strip_edges()
		if not body.is_empty():
			var url := body.split(" ", false, 1)[0].strip_edges()
			if not url.is_empty() and not seen.has(url):
				seen[url] = true
				out.append(url)
		pos = close + 2
	return out


static func is_sound_url(url: String) -> bool:
	## http/https で、拡張子が wav/ogg/mp3 のものだけ。
	## userinfo (`@` を含む authority) は受け付けない。
	var parsed := PhiImages.parse_url(url)
	if parsed.is_empty():
		return false
	if not (str(parsed["scheme"]) in ["http", "https"]):
		return false
	return EXTS.has(ext_of(url))


static func ext_of(url: String) -> String:
	## URL のパス部分の拡張子 (小文字、ドット無し)。
	var path := url.split("?")[0].split("#")[0]
	return path.get_extension().to_lower()


static func cache_file_name(url: String) -> String:
	## ディスクキャッシュのファイル名。URL の md5 + 拡張子。
	return url.md5_text() + "." + ext_of(url)
