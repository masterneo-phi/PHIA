class_name PhiSoundEngine
extends Node
## PHIA側の音声入口。NeoPHIと同じく効果音4ch・-12dB、
## SoundRegexp.ini/SoundFile.ini の最初の一致だけを鳴らす。
## BGM本体はPHIAの録音済み音声再生へ委譲し、互いに止めない。

signal se_started(path: String)
signal se_finished(path: String)

const SE_VOLUME_DB := -12.0

var roots: Array = []
var se_enabled := true
var bgm_enabled := true
var bgm_play_callback: Callable
var bgm_stop_callback: Callable
var bgm_current_callback: Callable
var config_text_loader: Callable
## 空ファイル名ルール (フラッシュ) の通知先。呼び出し側が
## NotFlashRegexp・窓の前面判定・スロットルをまとめて行う。
## 未設定なら従来どおり直接 window_request_attention。
var flash_callback: Callable
## SoundFile の値が URL の時の通知先 (ダウンロード→再生は
## 呼び出し側)。true を返したら処理済みとみなす。
var url_callback: Callable

var _rules := PhiSeRules.new()
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _stream_cache: Dictionary = {}
var _playing_paths: Dictionary = {}


func setup(p_roots: Array) -> void:
	roots = p_roots.duplicate()
	while _players.size() < 4:
		var player := AudioStreamPlayer.new()
		player.volume_db = SE_VOLUME_DB
		player.finished.connect(_on_player_finished.bind(player))
		add_child(player)
		_players.append(player)
	reload_rules()


func reload_rules() -> void:
	var regexp_text := PhiSeRules.DEFAULT_REGEXP_TEXT
	var file_text := PhiSeRules.DEFAULT_FILE_TEXT
	if config_text_loader.is_valid():
		# Each file falls back independently (NeoPHI): placing
		# only one custom file must not void both.
		var r := String(config_text_loader.call("SoundRegexp.ini", ""))
		var f := String(config_text_loader.call("SoundFile.ini", ""))
		if not r.is_empty():
			regexp_text = r
		if not f.is_empty():
			file_text = f
	_rules.load_texts(regexp_text, file_text)


func play_for_line(line: String) -> void:
	if not se_enabled:
		return
	var hit := _rules.match_entry(line)
	if hit.is_empty():
		return
	if bool(hit.get("flash", false)):
		# Empty-file rule = attention flash (Philly/NeoPHI).
		if flash_callback.is_valid():
			flash_callback.call(line)
		else:
			DisplayServer.window_request_attention()
		return
	play_se_entry(String(hit.get("file", "")), false)


func play_se_entry(entry: String, audition: bool = true) -> bool:
	# サウンドテストの試聴は設定OFFでも鳴らす。ログ連動だけ
	# se_enabled に従う（play_for_line側で判定）。
	if entry.is_empty() or _players.is_empty():
		return false
	if entry.begins_with("http://") or entry.begins_with("https://"):
		# SoundFile.ini に URL が書かれた形。取得と再生は
		# 呼び出し側 (上限・キャッシュ・ON/OFF を持つ)。
		if url_callback.is_valid():
			return bool(url_callback.call(entry))
		return false
	var path := PhiSoundPaths.resolve_se(entry, roots)
	if path.is_empty():
		# SoundFile.iniの相対表記が sound/se/... でない環境や、
		# 試聴一覧のファイル名だけが渡る場合の救済。
		path = PhiSoundPaths.resolve_se("sound/se/" + entry.get_file(), roots)
	if path.is_empty():
		push_warning("PHIA SE file not found: " + entry)
		return false
	var stream: AudioStream = _stream_cache.get(path)
	if stream == null:
		stream = PhiWav.load_audio_file(path)
		if stream == null:
			push_warning("PHIA SE decode failed: " + path)
			return false
		_stream_cache[path] = stream
	return play_stream(stream, path)


func play_stream(stream: AudioStream, label: String) -> bool:
	## 取得済みの AudioStream を効果音チャンネルで鳴らす
	## (音声URLのダウンロード再生用)。label は通知用の名前。
	if stream == null or _players.is_empty():
		return false
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	# Stealing a playing channel: notify the previous sound's
	# end first, or the sound-test highlight sticks (NeoPHI).
	var prev := String(_playing_paths.get(player, ""))
	if player.playing and not prev.is_empty():
		se_finished.emit(prev)
	player.stream = stream
	player.volume_db = SE_VOLUME_DB
	_playing_paths[player] = label
	player.play()
	se_started.emit(label)
	return true


func _on_player_finished(player: AudioStreamPlayer) -> void:
	var path := String(_playing_paths.get(player, ""))
	_playing_paths.erase(player)
	if not path.is_empty():
		se_finished.emit(path)


func bgm_play(path: String) -> void:
	if bgm_play_callback.is_valid():
		bgm_play_callback.call(path)


func bgm_stop() -> void:
	if bgm_stop_callback.is_valid():
		bgm_stop_callback.call()


func bgm_current_path() -> String:
	if bgm_current_callback.is_valid():
		return String(bgm_current_callback.call())
	return ""


func bgm_state() -> String:
	return "stop" if bgm_current_path().is_empty() else "play"
