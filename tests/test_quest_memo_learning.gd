extends SceneTree
## クエストメモのユーザー辞書・学習・自分の発言登録テスト。
## 実行: godot --headless --path . --script tests/test_quest_memo_learning.gd

const TEST_DIR := "user://quest_memo_learning_test"
var _checks := 0
var _failures := 0


func check(cond: bool, label: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		print("FAIL: ", label)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var store := PhiQuestMemo.new(TEST_DIR)
	store.bind("learn_test")
	store.set_context("example.jp:20017", "WorldA", "town")
	var opts := {"detect": true, "red": true, "item": true,
			"request": true}
	check(store.add_dictionary_phrase("合言葉は"),
			"dictionary phrase added")
	check(not store.add_dictionary_phrase("合言葉は"),
			"dictionary duplicate rejected")
	check(not store.add_dictionary_phrase("合"),
			"dictionary too short rejected")
	check(store.detect_kind("log", "長老「合言葉は月明かりだ」",
			"", "Test", opts) == "dictionary",
			"dictionary phrase classifies")
	var self_entry := store.add_self_speech("次は洞窟の奥へ行く")
	check(String(self_entry.get("source", "")) == "self"
			and String(self_entry.get("status", ""))
					== PhiQuestMemo.STATUS_ACTIVE,
			"self speech registered as active memo")
	for body in ["村長「合言葉は月明かりだ」",
			"村長「合言葉は星空だ」"]:
		var cand := store.add_candidate(body, "dictionary")
		check(String(cand["result"]) == "added",
				"dictionary candidate for learning")
		check(store.adopt(String(cand["entry"]["id"])),
				"adopt for learning")
	check(store.remove_dictionary_phrase("合言葉は"),
			"dictionary phrase removed")
	var learned := store.ingest_line("log",
			"村長「合言葉を覚えておいて」", "", "Test", opts, 100000)
	check(String(learned["result"]) == "added"
			and String(learned["kind"]) == "learned",
			"adopted speaker/phrase learned as candidate")
	check(int(store.learning_summary()["adopted"]) == 2,
			"learning adopted count")
	for body in ["商人「宝石を探してほしい」",
			"商人「指輪を探してほしい」"]:
		var cand2 := store.add_candidate(body, "request")
		check(String(cand2["result"]) == "added",
				"candidate before reject learning")
		check(store.reject(String(cand2["entry"]["id"])),
				"reject for learning")
	var suppressed := store.ingest_line("log",
			"商人「首飾りを探してほしい」", "", "Test", opts, 200000)
	check(String(suppressed["result"]) == "learned_reject",
			"rejected speaker/phrase suppresses similar line")
	check(store.add_dictionary_phrase("秘密の扉"),
			"dictionary phrase for reload")
	var reloaded := PhiQuestMemo.new(TEST_DIR)
	reloaded.bind("learn_test")
	reloaded.set_context("example.jp:20017", "WorldA", "town")
	check(reloaded.dictionary_phrases().has("秘密の扉")
			and int(reloaded.learning_summary()["rejected"]) == 2,
			"dictionary and learning persist")
	check(reloaded.reset_learning()
			and int(reloaded.learning_summary()["features"]) == 0
			and reloaded.dictionary_phrases().has("秘密の扉"),
			"reset learning keeps dictionary")
	# 窓の発言登録・辞書追加 UI
	var window := PhiQuestMemoWindow.new()
	root.add_child(window)
	window.bind(store, "Test", opts, Callable(), Callable())
	window.get("_self_speech_edit").text = "港で船を待つ"
	window.call("_on_add_self_speech_pressed")
	check(window.get("_self_speech_edit").text == "",
			"window self speech clears input")
	window.get("_dictionary_edit").text = "隠し通路"
	window.call("_on_add_dictionary_pressed")
	check(store.dictionary_phrases().has("隠し通路")
			and window.get("_dictionary_list").item_count
					== store.dictionary_phrases().size(),
			"window dictionary add lists phrase")
	window.queue_free()
	await process_frame
	OS.execute("rm", ["-rf",
			ProjectSettings.globalize_path(TEST_DIR)])
	print("quest_memo_learning: ", _checks, " checks, ",
			_failures, " failures")
	quit(1 if _failures > 0 else 0)
