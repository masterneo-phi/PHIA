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
	# --- 実例シーケンス (2027-01-02): 張り紙 / バーマスター /
	# NEO王妃。看板は対象外、DM > 張り紙を読んだ は DM として拾う。
	var poster := PhiQuestMemo.new(TEST_DIR)
	poster.bind("poster_test")
	poster.set_context("example.jp:20017", "WorldA", "town")
	var poster_line := "DM > 張り紙を読んだ。『ただいま、王宮では次期国王を募集しています。詳しくは冒険者ギルドもしくはNEO城まで。』"
	var poster_result := poster.ingest_line("log", poster_line,
			poster_line, "Test", opts, 1000000)
	check(String(poster_result["result"]) == "added"
			and poster.candidate_count() == 1
			and String(poster_result["entry"]["body"]).contains("募集しています"),
			"poster DM line detected as candidate")
	# 看板由来行は赤文字・依頼・案内表現があっても無反応。
	for sign_line in [
			"看板 > 次期国王を募集しています。詳しくはNEO城まで。",
			"掲示板「手紙を渡してほしい」",
			"【Board】頼みを聞いてくれるかな",
			"DM > 看板 > 募集しています",
			"DM > 看板を読んだ。『募集しています。詳しくはNEO城まで。』",
			"張り紙「募集しています」"]:
		var sign_result := poster.ingest_line("log", sign_line,
				sign_line + " /*color=red*/x", "Test", opts, 1001000)
		check(String(sign_result["result"]) == "none",
				"signboard line excluded: " + sign_line.left(12))
	check(poster.candidate_count() == 1,
			"signboard lines add no candidate")
	# 赤文字タグの拡張と戦闘・システムノイズ除外。
	check(poster.detect_kind("log", "巫女「合言葉は月」",
			"巫女「/*cl=darkred*/合言葉は月」", "Test", opts) == "red"
			and poster.detect_kind("log", "巫女「合言葉は月」",
					"巫女「/*c=#ff0000*/合言葉は月」", "Test", opts) == "red"
			and poster.detect_kind("log", "巫女「合言葉は月」",
					"巫女「/*color=#cc2222*/合言葉は月」", "Test", opts) == "red"
			and poster.detect_kind("log", "巫女「合言葉は月」",
					"巫女「/*color=blue*/合言葉は月」", "Test", opts) == "",
			"red tag variants color/cl/c hex")
	check(poster.detect_kind("log", "DM > ゴブリンに10ダメージを与えた",
			"DM > /*red*/ゴブリンに10ダメージを与えた", "Test", opts) == ""
			and poster.detect_kind("log", "DM > ログインしました",
					"DM > /*red*/ログインしました", "Test", opts) == "",
			"combat/system red noise excluded")
	var bar := PhiQuestMemo.new(TEST_DIR)
	bar.bind("bar_test")
	bar.set_context("example.jp:20017", "WorldA", "bar")
	var bar1 := bar.ingest_line("log",
			"バーマスター「ちょっと頼みを聞いてくれるかな？（y or n)」",
			"", "Test", opts, 2000000)
	check(String(bar1["result"]) == "added",
			"bar master request opener detected")
	bar.ingest_line("talk", "Test > y", "Test > y", "Test", opts, 2001000)
	var bar2 := bar.ingest_line("log",
			"バーマスター「ゼニスの村の村長に手紙を渡してほしいんだ。頼むよ。」",
			"", "Test", opts, 2002000)
	var bar3 := bar.ingest_line("log",
			"DM > Letter of bar master が現れました.",
			"", "Test", opts, 2003000)
	var bar_body := String(bar3["entry"]["body"])
	check(String(bar2["result"]) == "merged"
			and String(bar3["result"]) == "merged"
			and bar.candidate_count() == 1
			and bar_body.contains("頼みを聞いて")
			and bar_body.contains("手紙を渡してほしい")
			and bar_body.contains("Letter of bar master")
			and not bar_body.contains("Test > y"),
			"bar master sequence merged, self y excluded, item integrated")
	# 採用済み active への追記統合 (新規候補を作らない)。
	var bar_id := String(bar1["entry"]["id"])
	check(bar.adopt(bar_id), "bar candidate adopted")
	var bar4 := bar.ingest_line("log",
			"バーマスター「村長はゼニスの村の中央にいるよ」",
			"", "Test", opts, 2004000)
	check(String(bar4["result"]) == "merged"
			and bar.candidate_count() == 0
			and String(bar.find_entry(bar_id)["body"]).contains("中央にいる"),
			"follow-up appended to adopted active")
	var queen := PhiQuestMemo.new(TEST_DIR)
	queen.bind("queen_test")
	queen.set_context("example.jp:20017", "WorldA", "castle")
	var queen_lines := [
		"NEO王妃「よくぞ参られました、冒険者よ。」",
		"NEO王妃「この国は王が崩御なされ、王子がいない我が王家は途絶えてしまいました。」",
		"NEO王妃「一刻も早く９精霊の神託を受け、王となられる冒険者を心待ちにしております。」",
		"NEO王妃「何かあればまたここにお参りください。ご武運をお祈りいたします。」"]
	var queen_results: Array = []
	for i in queen_lines.size():
		queen_results.append(queen.ingest_line("log", queen_lines[i],
				"", "Test", opts, 3000000 + i * 1000))
	var queen_body := String(queen_results[3]["entry"]["body"])
	# 新方針: NPC の実質的な会話行は依頼表現が無くても
	# dialogue 候補になるため、1行目で候補化し以降は統合。
	check(String(queen_results[0]["result"]) == "added"
			and String(queen_results[0]["kind"]) == "dialogue"
			and String(queen_results[1]["result"]) == "merged"
			and String(queen_results[2]["result"]) == "merged"
			and String(queen_results[3]["result"]) == "merged"
			and queen.candidate_count() == 1
			and queen_body.contains("よくぞ参られました")
			and queen_body.contains("崩御なされ")
			and queen_body.contains("神託を受け")
			and queen_body.contains("ご武運を"),
			"queen sequence: NPC dialogue candidate, purpose line merged")
	# 話者形式が違っても同じキャラ名の一連は1件にまとまる
	# (名前 > ... / DM > 名前「...」)。
	var variant := PhiQuestMemo.new(TEST_DIR)
	variant.bind("variant_test")
	variant.set_context("example.jp:20017", "WorldA", "castle")
	variant.ingest_line("log", "DM > NEO王妃「よくぞ参られました」",
			"", "Test", opts, 4000000)
	var variant_trigger := variant.ingest_line("log",
			"NEO王妃 > 神託を受け、王となる者を心待ちにしております",
			"", "Test", opts, 4001000)
	var variant_follow := variant.ingest_line("log",
			"DM > NEO王妃「ご武運をお祈りいたします」",
			"", "Test", opts, 4002000)
	var variant_body := String(variant_follow["entry"]["body"])
	check(String(variant_trigger["result"]) == "added"
			and String(variant_follow["result"]) == "merged"
			and variant.candidate_count() == 1
			and variant_body.contains("よくぞ参られました")
			and variant_body.contains("神託を受け")
			and variant_body.contains("ご武運を"),
			"same speaker across formats grouped into one entry")
	# --- 統合の時間窓 (20秒) と確認プロンプト延長 (120秒)。
	var win := PhiQuestMemo.new(TEST_DIR)
	win.bind("window_test")
	win.set_context("example.jp:20017", "WorldA", "town")
	var win1 := win.ingest_line("log", "老人「薬草を探してほしい」",
			"", "Test", opts, 5000000)
	var win2 := win.ingest_line("log", "老人「森の奥に生えている」",
			"", "Test", opts, 5000000 + 21000)
	check(String(win1["result"]) == "added"
			and String(win2["result"]) == "none"
			and not String(win.find_entry(
					String(win1["entry"]["id"]))["body"]).contains("森の奥"),
			"follow-up after 20s window not merged")
	var win3 := win.ingest_line("log", "老人「今度は茸を探してほしい」",
			"", "Test", opts, 5000000 + 22000)
	check(String(win3["result"]) == "added"
			and win.candidate_count() == 2
			and not String(win3["entry"]["body"]).contains("薬草"),
			"trigger after window is a separate entry")
	var conf := PhiQuestMemo.new(TEST_DIR)
	conf.bind("confirm_test")
	conf.set_context("example.jp:20017", "WorldA", "bar")
	conf.ingest_line("log",
			"バーマスター「ちょっと頼みを聞いてくれるかな？（y or n)」",
			"", "Test", opts, 6000000)
	conf.ingest_line("talk", "Test > y", "Test > y", "Test", opts,
			6000000 + 60000)
	var conf2 := conf.ingest_line("log",
			"バーマスター「村長に手紙を渡してほしいんだ」",
			"", "Test", opts, 6000000 + 61000)
	check(String(conf2["result"]) == "merged"
			and conf.candidate_count() == 1,
			"confirm prompt extends merge window to 120s")
	# スコア制・否定パターン・確認プロンプト単独。
	check(conf.detect_kind("log", "店員「いらっしゃいませ。料金は100ゴールドです」",
			"", "Test", opts) == ""
			and conf.detect_kind("log", "村人「こんにちは」",
					"村人「/*red*/こんにちは」", "Test", opts) == ""
			and conf.detect_kind("log", "クエスト",
					"", "Test", opts) == ""
			and conf.detect_kind("log", "老人「クエストがあるんじゃ」",
					"", "Test", opts) == "request"
			and conf.detect_kind("log", "老人「引き受けてくれるか？（y or n）」",
					"", "Test", opts) == "request"
			and conf.detect_score("log", "老人「薬草を探してほしい」",
					"", "Test", opts) >= 3,
			"score gate, shop/greeting negatives, confirm prompt")
	# アイテム出現の遡及: 直前の会話ごと候補化。
	var retro := PhiQuestMemo.new(TEST_DIR)
	retro.bind("retro_test")
	retro.set_context("example.jp:20017", "WorldA", "town")
	var retro_talk := retro.ingest_line("log",
			"巫女「神殿の鐘は満月の夜に鳴るのです」",
			"", "Test", opts, 7000000)
	var retro_item := retro.ingest_line("log",
			"DM > Moon Bell が現れました.", "", "Test", opts, 7001000)
	# 新方針では直前の NPC 実質行自体が dialogue 候補になり、
	# アイテム出現はそこへ統合される (遡及統合は下の
	# DM通常行・ダメージ混入テストで別途確認)。
	check(String(retro_talk["result"]) == "added"
			and String(retro_talk["kind"]) == "dialogue"
			and String(retro_item["result"]) == "merged"
			and String(retro_item["kind"]) == "item"
			and retro.candidate_count() == 1
			and String(retro_item["entry"]["body"]).contains("満月の夜")
			and String(retro_item["entry"]["body"]).contains("Moon Bell"),
			"item appearance merges into prior NPC dialogue candidate")
	# 完了文面は既存 active への手がかり (新規候補にしない)。
	var comp := PhiQuestMemo.new(TEST_DIR)
	comp.bind("completion_test")
	comp.set_context("example.jp:20017", "WorldA", "town")
	var comp1 := comp.ingest_line("log", "村長「薬草を探してほしい」",
			"", "Test", opts, 8000000)
	comp.adopt(String(comp1["entry"]["id"]))
	var comp2 := comp.ingest_line("log", "村長「ありがとう、助かったよ」",
			"", "Test", opts, 8000000 + 3600000)
	check(String(comp2["result"]) == "merged"
			and comp.candidate_count() == 0
			and String(comp.find_entry(
					String(comp1["entry"]["id"]))["body"]).contains("助かった"),
			"completion line appended to active memo, no new candidate")
	# エリアが変わったら文脈・統合窓を切る。
	var area_store := PhiQuestMemo.new(TEST_DIR)
	area_store.bind("area_test")
	area_store.set_context("example.jp:20017", "WorldA", "town")
	area_store.ingest_line("log", "老人「薬草を探してほしい」",
			"", "Test", opts, 9000000)
	area_store.set_context("example.jp:20017", "WorldA", "field")
	var area2 := area_store.ingest_line("log", "老人「森の奥じゃ」",
			"", "Test", opts, 9001000)
	check(String(area2["result"]) == "none"
			and area_store.candidate_count() == 1,
			"area change cuts context merge window")
	# --- チャット誤検出: プレイヤー発言は候補にしない。
	var chat := PhiQuestMemo.new(TEST_DIR)
	chat.bind("chat_test")
	chat.set_context("example.jp:20017", "WorldA", "town")
	var chat_opts := {"detect": true, "red": true, "item": true,
			"request": true, "chat_guard": true,
			"players": ["Ringu", "Kimiki"], "npcs": ["村長"],
			"hi_recent": false}
	for chat_line in [
			"Ringu > 薬草を持ってきてほしい",
			"Kimiki > お願いします、募集しています",
			"UnknownPlayer > 手紙を渡してほしい",
			"/**/UnknownPlayer > 募集しています。詳しくはギルドまで",
			"[Ringu] > てほしいんだけど",
			"Test > 頼みたい",
			"UnknownPlayer > 「募集しています」"]:
		var chat_result := chat.ingest_line("log", chat_line,
				chat_line, "Test", chat_opts, 10000000)
		check(String(chat_result["result"]) == "none",
				"player chat excluded: " + chat_line.left(16))
	check(chat.candidate_count() == 0, "chat lines add no candidate")
	# NPC 会話形式は拾う: 名前「」/ DM > 名前 > / 既知NPCの
	# 素の名前 > / hi 直後の素の名前 >。
	check(chat.detect_kind("log", "巫女「鐘を鳴らしてほしい」",
			"", "Test", chat_opts) == "request"
			and chat.detect_kind("log", "DM > 巫女 > 鐘を鳴らしてほしい",
					"", "Test", chat_opts) == "request"
			and chat.detect_kind("log", "村長 > 薬草を探してほしい",
					"", "Test", chat_opts) == "request",
			"NPC dialogue forms detected under chat guard")
	var hi_opts := chat_opts.duplicate()
	hi_opts["hi_recent"] = true
	check(chat.detect_kind("log", "老人 > 薬草を探してほしい",
			"", "Test", hi_opts) == "request",
			"bare speaker line right after hi treated as NPC")
	# --- 会話保存: 「後で」でも候補として残り、原文のまま
	# 改行保持で保存・検索 (話し手名)・書き出しできる。
	var keep := PhiQuestMemo.new(TEST_DIR)
	keep.bind("keep_test")
	keep.set_context("example.jp:20017", "MurderClub", "mansion")
	var keep_lines := [
		"支配人「昨夜、書斎の鍵は私が預かっていました」",
		"支配人「鍵を渡してほしいと言われたのは、夕食の後です」",
		"支配人「その時刻、アリバイはございません」"]
	for i in keep_lines.size():
		keep.ingest_line("log", keep_lines[i], "", "Test", opts,
				11000000 + i * 1000)
	check(keep.candidate_count() == 1,
			"conversation kept as one candidate (later)")
	var keep_reloaded := PhiQuestMemo.new(TEST_DIR)
	keep_reloaded.bind("keep_test")
	keep_reloaded.set_context("example.jp:20017", "MurderClub",
			"mansion")
	var keep_entries := keep_reloaded.entries(false,
			PhiQuestMemo.STATUS_CANDIDATE)
	check(keep_entries.size() == 1
			and String(keep_entries[0]["body"]) == "\n".join(keep_lines)
			and String(keep_entries[0].get("speaker", "")) == "支配人",
			"conversation body verbatim with newlines after reload")
	var keep_export := keep_reloaded.export_to_file(
			TEST_DIR.path_join("keep_export.json"))
	var keep_export_text := FileAccess.get_file_as_string(
			TEST_DIR.path_join("keep_export.json"))
	check(bool(keep_export.get("ok", false))
			and keep_export_text.contains("アリバイはございません"),
			"conversation exportable as JSON")
	var keep_window := PhiQuestMemoWindow.new()
	root.add_child(keep_window)
	keep_window.bind(keep_reloaded, "Test", opts, Callable(),
			Callable())
	keep_window.set_filter(PhiQuestMemo.STATUS_CANDIDATE)
	keep_window.get("_search_edit").text = "支配人"
	keep_window.refresh()
	check(keep_window.shown_count() == 1,
			"window search finds conversation by speaker name")
	keep_window.queue_free()
	await process_frame
	# --- NPC 会話は action_recent 無しでも dialogue、DM 通常
	# 地の文は action_recent だけでは候補にしない (新方針)。
	var act_opts := {"detect": true, "red": true, "item": true,
			"request": true, "chat_guard": true, "players": ["Ringu"],
			"npcs": [], "hi_recent": true, "action_recent": true}
	var noact_opts := act_opts.duplicate()
	noact_opts["action_recent"] = false
	noact_opts["hi_recent"] = false
	var switch_store := PhiQuestMemo.new(TEST_DIR)
	switch_store.bind("switch_test")
	switch_store.set_context("example.jp:20017", "MurderClub",
			"mansion")
	check(switch_store.detect_kind("log",
			"支配人「昨夜、書斎の鍵は私が預かっていました」",
			"", "Test", act_opts) == "dialogue"
			and switch_store.detect_kind("log",
					"支配人「昨夜、書斎の鍵は私が預かっていました」",
					"", "Test", noact_opts) == "dialogue"
			and switch_store.detect_kind("log",
					"DM > 書斎の机の上に、開かれたままの手帳がある",
					"", "Test", act_opts) == ""
			and switch_store.detect_kind("log",
					"店員「いらっしゃいませ。料金は100ゴールドです」",
					"", "Test", act_opts) == ""
			and switch_store.detect_kind("log",
					"Ringu > 薬草を持ってきてほしい",
					"", "Test", act_opts) == "",
			"NPC dialogue without action, DM normal excluded, chat/shop excluded")
	# --- DM 内容ゲートと実文面 (Murder / CUBE / NEO /
	# エルディウス)。DM・地の文は内容を通った時だけ候補、
	# NPC 実質会話は dialogue、ダメージ・システム・風景・
	# 操作説明・店挨拶は硬く除外する。
	var gate := PhiQuestMemo.new(TEST_DIR)
	gate.bind("gate_test")
	gate.set_context("example.jp:20017", "WorldA", "town")
	var gate_opts := {"detect": true, "red": true, "item": true,
			"request": true, "chat_guard": true,
			"players": ["Ringu"],
			"npcs": ["緑川", "夏目 梢", "佐々木", "店主", "村長",
					"鈴木"],
			"hi_recent": false, "action_recent": true}
	for none_line in [
			"DM > ゴブリンに10ダメージを与えた",
			"DM > Testはゴブリンから5ダメージを受けた",
			"DM > ゴブリンの攻撃！",
			"DM > HPが回復した",
			"DM > Ringuが接続しました",
			"DM > 背後で仕切りが閉じた。",
			"DM > 引き出しは、固く閉ざされている。鍵穴もないのに、開かない。",
			"DM > 依頼がある",
			"DM > クエストがある",
			"DM > 詳しくは",
			"DM > 何かしてほしい",
			"DM > それを飲んでください",
			"DM > 先に進んでください",
			"DM > その言葉をここに来るまでの道中でもう得たはずです",
			"DM > 鍵がなければ扉は開かない",
			"DM > 鍵が必要だ",
			"DM > よく見ると、扉の向こうに廊下が見える",
			"DM > 案内板。事件の受付は、東隣のフロントで。回廊と各室へは北の扉から。",
			"DM > 遺体が倒れている。首には絞められた痕がある。",
			"DM > カーソルをログウィンドウに移動してください。",
			"DM > NumLockを有効にしてください",
			"DM > 石碑に『ひらけ』と刻まれている",
			"DM > 連絡船が沈んでしまった."]:
		check(gate.detect_kind("log", none_line, none_line,
				"Test", gate_opts) == "",
				"DM gate none: " + none_line.left(24))
	# 赤文字単独の通常 DM・赤DMシステム文は候補にしない。
	check(gate.detect_kind("log", "DM > 背後で仕切りが閉じた。",
			"DM > /*color=red*/背後で仕切りが閉じた。/*.*/",
			"Test", gate_opts) == ""
			and gate.detect_kind("log",
					"DM > Test は精霊の加護によって、暫しの間無敵となる！",
					"DM > /*color=red*/Test は精霊の加護によって、暫しの間無敵となる！",
					"Test", gate_opts) == ""
			and gate.detect_kind("log",
					"DM > PK行為はログに記録されます.",
					"DM > /*color=red*/PK行為はログに記録されます.",
					"Test", gate_opts) == ""
			and gate.detect_kind("log", "DM > 天井の刻みが読めた。――『ひらけ』",
					"DM > 天井の刻みが読めた。――『/*color=red*/ひらけ/*.*/』",
					"Test", gate_opts) == "red",
			"red alone/system DM excluded, red keyword context kept")
	for cand_line in [
			"DM > 『ただいま、王宮では次期国王を募集しています。",
			"DM > 詳しくは冒険者ギルドもしくはNEO城まで。』",
			"DM > 一刻も早く９精霊の神託を受け、王となられる冒険者を心待ちにしております。",
			"DM > 村長に手紙を渡してほしい",
			"DM > 薬草を探してほしい",
			"DM > 合言葉を言え...",
			"DM > 祠の扉だ。封印は解けている。『開け』と声をかければ、開きそうだ。",
			"DM > ※これが当面のあなたの目的です。忘れないようにしてください。",
			"DM > 宝石を手に入れましょう",
			"DM > 少し話を聞いてみましょう",
			"DM > 引き受けてくれるか？（y or n）"]:
		check(gate.detect_kind("log", cand_line, cand_line,
				"Test", gate_opts) == "request",
				"DM gate candidate: " + cand_line.left(24))
	check(gate.detect_kind("log", "DM > Silver Key が現れました.",
			"", "Test", gate_opts) == "item",
			"DM item appearance candidate")
	# NPC 実質会話 (実文面) は dialogue、挨拶・店・相槌は none。
	check(gate.detect_kind("log",
			"緑川 > その薬は、もうお渡ししましたよ。どうぞ、それを飲んでください",
			"", "Test", gate_opts) == "dialogue"
			and gate.detect_kind("log",
					"夏目 梢 > 夏目梢です。何でも聞いてください",
					"", "Test", gate_opts) == "dialogue"
			and gate.detect_kind("log",
					"佐々木 > 待ってください。おかしいです。篠原さんは、発作のたびに必ずコールを押す人でした。あの人が押さないはずがないんです",
					"", "Test", gate_opts) == "dialogue"
			and gate.detect_kind("log",
					"DM > 案内人「ダンジョン探索で一番大切なことはわかりますか？　あなたはその言葉をここに来るまでの道中でもう得たはずです」",
					"", "Test", gate_opts) == "dialogue"
			and gate.detect_kind("log",
					"DM > 鑑定士「立方体の欠片だ。どこかで、供えを求められる品だ」",
					"", "Test", gate_opts) == "request"
			and gate.detect_kind("log",
					"村長 > すまないがこの看板をBar masterに渡してほしい。よろしく頼みます。",
					"", "Test", gate_opts) == "request"
			and gate.detect_kind("log",
					"鈴木 > そうそう、入るには「S.S.T.」という合言葉が必要だ。",
					"", "Test", gate_opts) in ["dialogue", "request"],
			"real NPC dialogue lines are candidates")
	check(gate.detect_kind("log", "村人「こんにちは」",
			"", "Test", gate_opts) == ""
			and gate.detect_kind("log",
					"バーテンダー「いらっしゃいませ。事件の前の一杯はいかがですか」",
					"", "Test", gate_opts) == ""
			and gate.detect_kind("log",
					"店主 > いらっしゃい！　初心者用武器は10gpだよ。",
					"", "Test", gate_opts) == ""
			and gate.detect_kind("log", "村人「うん、そうだね」",
					"", "Test", gate_opts) == ""
			and gate.detect_kind("log", "村長「ありがとう、助かったよ」",
					"", "Test", gate_opts) == "",
			"NPC greeting/shop/backchannel/completion only excluded")
	# NEO 張り紙の実形 (3行) は1候補にまとまる。候補直後の
	# DM ダメージ・DM通常行は本文に混ざらず、続き行だけ統合。
	var poster3 := PhiQuestMemo.new(TEST_DIR)
	poster3.bind("poster3_test")
	poster3.set_context("example.jp:20017", "NEO", "town")
	poster3.ingest_line("log", "DM > 張り紙を読んだ。",
			"", "Test", gate_opts, 12000000)
	var poster3_b := poster3.ingest_line("log",
			"DM > 『ただいま、王宮では次期国王を募集しています。",
			"", "Test", gate_opts, 12001000)
	var poster3_dmg := poster3.ingest_line("log",
			"DM > ゴブリンに10ダメージを与えた",
			"", "Test", gate_opts, 12002000)
	var poster3_normal := poster3.ingest_line("log",
			"DM > 背後で仕切りが閉じた。",
			"", "Test", gate_opts, 12003000)
	var poster3_c := poster3.ingest_line("log",
			"DM > 　詳しくは冒険者ギルドもしくはNEO城まで。　　』",
			"", "Test", gate_opts, 12004000)
	var poster3_body := String(poster3_c["entry"]["body"])
	check(String(poster3_b["result"]) == "added"
			and String(poster3_dmg["result"]) == "none"
			and String(poster3_normal["result"]) == "none"
			and String(poster3_c["result"]) == "merged"
			and poster3.candidate_count() == 1
			and poster3_body.contains("張り紙を読んだ")
			and poster3_body.contains("募集しています")
			and poster3_body.contains("詳しくは冒険者ギルド")
			and not poster3_body.contains("ダメージ")
			and not poster3_body.contains("仕切り"),
			"poster 3 lines one candidate, DM damage/normal not merged")
	# DM通常行・ダメージは文脈prefix・遡及統合にも入らない。
	var prefix := PhiQuestMemo.new(TEST_DIR)
	prefix.bind("prefix_test")
	prefix.set_context("example.jp:20017", "WorldA", "town")
	prefix.ingest_line("log", "DM > 背後で仕切りが閉じた。",
			"", "Test", gate_opts, 13000000)
	var prefix_cand := prefix.ingest_line("log",
			"DM > 王宮では次期国王を募集しています。詳しくはNEO城まで。",
			"", "Test", gate_opts, 13001000)
	check(String(prefix_cand["result"]) == "added"
			and not String(prefix_cand["entry"]["body"]).contains("仕切り"),
			"DM normal line not in candidate prefix")
	var retro2 := PhiQuestMemo.new(TEST_DIR)
	retro2.bind("retro2_test")
	retro2.set_context("example.jp:20017", "WorldA", "town")
	retro2.ingest_line("log", "巫女「うん」", "", "Test",
			gate_opts, 14000000)
	retro2.ingest_line("log", "DM > ゴブリンに10ダメージを与えた",
			"", "Test", gate_opts, 14001000)
	var retro2_item := retro2.ingest_line("log",
			"DM > Moon Bell が現れました.", "", "Test",
			gate_opts, 14002000)
	check(String(retro2_item["result"]) == "added"
			and not String(retro2_item["entry"]["body"]).contains("ダメージ")
			and not String(retro2_item["entry"]["body"]).contains("巫女"),
			"item retro does not pull damage/short talk across break")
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
