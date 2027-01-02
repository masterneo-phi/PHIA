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
	# --- 転送 DM (2027-01-03 実例): 「DM > ネオ港　憩いの泉
	# へ移動中 ...」を取り込んでいた。単独でも候補直後でも
	# 候補・続き行統合・文脈prefix・遡及統合に入れず、
	# 文脈と統合窓を切る。辞書・正規表現・赤文字より優先。
	var trans := PhiQuestMemo.new(TEST_DIR)
	trans.bind("transfer_test")
	trans.set_context("example.jp:20017", "NEO", "port")
	trans.add_dictionary_phrase("憩いの泉")
	trans.load_custom_patterns("説明\n/移動中/\n")
	var trans_line := "DM > ネオ港　憩いの泉 へ移動中 ..."
	var trans_single := trans.ingest_line("log", trans_line,
			"DM > /*color=red*/ネオ港　憩いの泉 へ移動中 ...",
			"Test", gate_opts, 15000000)
	check(String(trans_single["result"]) == "none"
			and trans.candidate_count() == 0
			and trans.detect_kind("log", trans_line, trans_line,
					"Test", gate_opts) == ""
			and trans.detect_score("log", trans_line, trans_line,
					"Test", gate_opts) == 0,
			"transfer DM alone not a candidate (dict/regexp/red)")
	# 候補直後: 続き行として統合されず、統合窓も切れるので
	# 次の案内続き行は別候補になる。
	var trans_cand := trans.ingest_line("log",
			"DM > 王宮では次期国王を募集しています。",
			"", "Test", gate_opts, 15001000)
	var trans_after := trans.ingest_line("log", trans_line,
			trans_line, "Test", gate_opts, 15002000)
	var trans_next := trans.ingest_line("log",
			"DM > 詳しくは冒険者ギルドもしくはNEO城まで。",
			"", "Test", gate_opts, 15003000)
	var trans_first_body := String(trans.find_entry(
			String(trans_cand["entry"]["id"]))["body"])
	check(String(trans_cand["result"]) == "added"
			and String(trans_after["result"]) == "none"
			and String(trans_next["result"]) == "added"
			and trans.candidate_count() == 2
			and not trans_first_body.contains("移動中")
			and not trans_first_body.contains("詳しくは")
			and not String(trans_next["entry"]["body"]).contains("移動中")
			and not String(trans_next["entry"]["body"]).contains("募集しています"),
			"transfer DM after candidate not merged, context cut")
	# 文脈prefix・遡及統合: 転送前の短い会話も転送行も、
	# アイテム出現の遡及候補へ混ざらない。
	var trans_retro := PhiQuestMemo.new(TEST_DIR)
	trans_retro.bind("transfer_retro_test")
	trans_retro.set_context("example.jp:20017", "NEO", "port")
	trans_retro.ingest_line("log", "巫女「うん」", "", "Test",
			gate_opts, 16000000)
	trans_retro.ingest_line("log", trans_line, trans_line,
			"Test", gate_opts, 16001000)
	var trans_item := trans_retro.ingest_line("log",
			"DM > Moon Bell が現れました.", "", "Test",
			gate_opts, 16002000)
	check(String(trans_item["result"]) == "added"
			and not String(trans_item["entry"]["body"]).contains("移動中")
			and not String(trans_item["entry"]["body"]).contains("巫女"),
			"item retro does not pull transfer DM or prior talk")
	# 類似の転送 DM 定型も除外する。
	for trans_variant in [
			"DM > ネオ港 へ転送中 ...",
			"DM > 転送中です...",
			"DM > 移動しました.",
			"DM > 転送しました。",
			"DM > 移動に失敗しました.",
			"DM > 移動先が見つかりません.",
			"DM > Test は 移動された.",
			"DM > \"Silver Key\" は転送を禁止されています.",
			"DM > Transfer to ... Neo Port",
			"DM > Transfer completed.",
			"DM > Transfer failed.",
			"DM > Test is transed.",
			"DM > Test is refused to trans."]:
		check(trans.detect_kind("log", trans_variant,
				trans_variant, "Test", gate_opts) == "",
				"transfer DM variant excluded: "
						+ trans_variant.left(28))
	# 依頼文・NPC 台詞は除外しない (上の辞書・正規表現は
	# ここでは外して既定判定だけを見る)。
	trans.load_custom_patterns("説明\n")
	trans.remove_dictionary_phrase("憩いの泉")
	check(trans.detect_kind("log",
			"DM > ネオ港へ移動してください。村長に手紙を渡してほしい",
			"", "Test", gate_opts) == "request"
			and trans.detect_kind("log",
					"DM > 移動中の間に薬草を探してほしい",
					"", "Test", gate_opts) == "request"
			and trans.detect_kind("log",
					"老人「ネオ港へ移動してください。村長に手紙を渡してほしい」",
					"", "Test", gate_opts) == "request"
			and trans.detect_kind("log",
					"船長「今、港へ移動中だ。少し待っていてくれ」",
					"", "Test", gate_opts) == "dialogue",
			"move request and NPC dialogue not excluded")
	# --- ギルド係員 (2027-01-03 実例): 自分の数字回答の直後、
	# 赤文字が一部ある素の「名前 > 本文」NPC 台詞。既知 NPC
	# 一覧に無く hi 直後でもないためチャット扱いで落ちていた。
	# 自分の「3」は本文に入れず、係員の台詞を候補にする。
	var guild := PhiQuestMemo.new(TEST_DIR)
	guild.bind("guild_test")
	guild.set_context("example.jp:20017", "NEO", "guild")
	var guild_self := guild.ingest_line("log", "Master NEO > 3",
			"Master NEO > 3", "Master NEO", gate_opts, 17000000)
	var guild_line := "ギルド係員 > 水の町に戦士が集まっているので、そこでなんとかなるかも・・・"
	var guild_result := guild.ingest_line("log", guild_line,
			"ギルド係員 > /*color=red*/水の町/*.*/に戦士が集まっているので、そこでなんとかなるかも・・・",
			"Master NEO", gate_opts, 17001000)
	check(String(guild_self["result"]) == "none"
			and String(guild_result["result"]) == "added"
			and guild.candidate_count() == 1
			and String(guild_result["entry"]["body"]) == guild_line
			and not String(guild_result["entry"]["body"]).contains("Master NEO"),
			"guild clerk red dialogue after self answer captured, self excluded")
	# 同じ話者の続き行 (赤文字なし) も候補へ統合する。
	var guild_follow := guild.ingest_line("log",
			"ギルド係員 > 戦士たちに声をかけてみるといいよ",
			"ギルド係員 > 戦士たちに声をかけてみるといいよ",
			"Master NEO", gate_opts, 17002000)
	check(String(guild_follow["result"]) == "merged"
			and guild.candidate_count() == 1
			and String(guild_follow["entry"]["body"]).contains("声をかけてみる"),
			"guild clerk follow-up merged into candidate")
	# 既知プレイヤーの赤文字発言はチャットのまま除外する。
	var guild_chat := guild.ingest_line("log",
			"Ringu > 水の町に戦士が集まっているよ",
			"Ringu > /*color=red*/水の町/*.*/に戦士が集まっているよ",
			"Master NEO", gate_opts, 17003000)
	check(String(guild_chat["result"]) == "none"
			and guild.candidate_count() == 1,
			"known player red chat still excluded")
	guild.ingest_line("log", "Master NEO > 3", "Master NEO > 3",
			"Master NEO", gate_opts, 17004000)
	var guild_chat2 := guild.ingest_line("log",
			"Ringu > 薬草を探してほしいんだけど",
			"Ringu > 薬草を探してほしいんだけど",
			"Master NEO", gate_opts, 17005000)
	check(String(guild_chat2["result"]) == "none"
			and guild.candidate_count() == 1,
			"known player chat after self answer still excluded")
	# --- 人の会話 (2027-01-03 報告): サーバ生成のプレイヤー
	# 発言形式は、名簿に無く hi 直後で赤文字・依頼・募集・
	# アイテム出現の語があっても候補にしない。通常 /**/名前 >
	# (plain では剥がれるので raw で判定)・大声 (名前) >・
	# エリア {名前} >・party "名前" >・priv [名前] >・
	# fakeaction /*act*/名前 >・自分の括弧形式。
	var pchat := PhiQuestMemo.new(TEST_DIR)
	pchat.bind("player_chat_test")
	pchat.set_context("example.jp:20017", "NEO", "town")
	var pchat_opts := gate_opts.duplicate()
	pchat_opts["players"] = []
	pchat_opts["npcs"] = ["ギルド係員"]
	pchat_opts["hi_recent"] = true
	for pair in [
			["Ringu > 薬草を探してほしい、募集しています",
				"/**/Ringu > /*color=red*/薬草/*.*/を探してほしい、募集しています"],
			["(Ringu) > 薬草を探してほしい",
				"(Ringu) > /*color=red*/薬草/*.*/を探してほしい"],
			["{Ringu} > 詳しくはギルドまで募集しています",
				"{Ringu} > 詳しくはギルドまで募集しています"],
			["\"Ringu\" > 手紙を渡してほしい",
				"\"Ringu\" > 手紙を渡してほしい"],
			["[Ringu] > 鍵が現れました、探してほしい",
				"[Ringu] > 鍵が現れました、探してほしい"],
			["Ringu > 薬草を探してほしい",
				"/*act*/Ringu > 薬草を探してほしい"],
			["(Test) > 薬草を探してほしい",
				"(Test) > 薬草を探してほしい"],
			["Test > 薬草を探してほしい",
				"/**/Test > 薬草を探してほしい"]]:
		var pchat_result := pchat.ingest_line("log", pair[0],
				pair[1], "Test", pchat_opts, 17500000)
		check(String(pchat_result["result"]) == "none"
				and pchat.detect_kind("log", pair[0], pair[1],
						"Test", pchat_opts) == "",
				"player speech format excluded: " + pair[0].left(18))
	check(pchat.candidate_count() == 0,
			"player speech formats add no candidate")
	# 自分の数字回答の直後でも人の発言は通さず、その後の
	# ギルド係員 (素の名前 > + 赤文字一部、hi 直後でも既知
	# NPC でもない) は拾う。
	pchat_opts["hi_recent"] = false
	pchat_opts["npcs"] = []
	pchat.ingest_line("log", "Test > 3", "/**/Test > 3",
			"Test", pchat_opts, 17501000)
	var pchat_after := pchat.ingest_line("log",
			"(Ringu) > 水の町に戦士が集まっているよ",
			"(Ringu) > /*color=red*/水の町/*.*/に戦士が集まっているよ",
			"Test", pchat_opts, 17502000)
	var pchat_guild := pchat.ingest_line("log", guild_line,
			"ギルド係員 > /*color=red*/水の町/*.*/に戦士が集まっているので、そこでなんとかなるかも・・・",
			"Test", pchat_opts, 17503000)
	check(String(pchat_after["result"]) == "none"
			and String(pchat_guild["result"]) == "added"
			and pchat.candidate_count() == 1,
			"player chat after self answer excluded, guild clerk captured")
	# NPC 候補への続き行統合にも人の発言を混ぜない。
	var pchat_merge := pchat.ingest_line("log",
			"Ringu > 戦士たちに声をかけてみるといいよ",
			"/**/Ringu > 戦士たちに声をかけてみるといいよ",
			"Test", pchat_opts, 17504000)
	check(String(pchat_merge["result"]) == "none"
			and not String(pchat.find_entry(
					String(pchat_guild["entry"]["id"]))["body"])\
					.contains("声をかけてみる"),
			"player chat not merged into NPC candidate")
	# --- 看板の拾い残し (2027-01-03): 話者名の末尾形・
	# ヘッダ後の本文行・DM 地の文の看板説明も、赤文字・
	# 依頼・案内表現があっても候補・続き行統合に入れない。
	# 「DM > 張り紙を読んだ。『…募集…』」だけ従来どおり拾う。
	var sign2 := PhiQuestMemo.new(TEST_DIR)
	sign2.bind("signboard2_test")
	sign2.set_context("example.jp:20017", "NEO", "town")
	for sign2_line in [
			"大きな看板 > 次期国王を募集しています。詳しくはNEO城まで。",
			"冒険者ギルドの掲示板「手紙を渡してほしい」",
			"DM > 大きな看板 > 募集しています",
			"GuildBoard > Adventurers wanted. Please help us.",
			"立て札 > この先、薬草を探してほしい",
			"伝言板：合言葉は月明かり",
			"【大きな看板】募集しています。詳しくはNEO城まで。",
			"DM > 看板には『次期国王を募集しています。詳しくはNEO城まで』と書いてある。",
			"DM > 掲示板に張り紙が貼ってある。『手紙を渡してほしい』",
			"DM > 石碑に『ひらけ』と刻まれている。合言葉だ。"]:
		var sign2_result := sign2.ingest_line("log", sign2_line,
				sign2_line + " /*color=red*/x", "Test", gate_opts,
				18000000)
		check(String(sign2_result["result"]) == "none"
				and sign2.detect_kind("log", sign2_line,
						sign2_line, "Test", gate_opts) == "",
				"signboard form excluded: " + sign2_line.left(20))
	check(sign2.candidate_count() == 0,
			"signboard forms add no candidate")
	# ヘッダ行の後の本文行 (引用・案内続き) も看板本文。
	var sign3 := PhiQuestMemo.new(TEST_DIR)
	sign3.bind("signboard3_test")
	sign3.set_context("example.jp:20017", "NEO", "town")
	sign3.ingest_line("log", "【掲示板】", "", "Test", gate_opts,
			19000000)
	var sign3_body := sign3.ingest_line("log",
			"DM > 『ただいま、王宮では次期国王を募集しています。",
			"DM > 『ただいま、王宮では/*color=red*/次期国王を募集しています。",
			"Test", gate_opts, 19001000)
	var sign3_body2 := sign3.ingest_line("log",
			"詳しくは冒険者ギルドもしくはNEO城まで。』",
			"", "Test", gate_opts, 19002000)
	check(String(sign3_body["result"]) == "none"
			and String(sign3_body2["result"]) == "none"
			and sign3.candidate_count() == 0,
			"signboard header body lines excluded")
	# 候補直後の看板とその本文は候補へ統合されず、統合窓も切れる。
	var sign4 := PhiQuestMemo.new(TEST_DIR)
	sign4.bind("signboard4_test")
	sign4.set_context("example.jp:20017", "NEO", "town")
	var sign4_cand := sign4.ingest_line("log",
			"DM > 王宮では次期国王を募集しています。",
			"", "Test", gate_opts, 20000000)
	sign4.ingest_line("log", "大きな看板 > 詳しくはNEO城まで。",
			"", "Test", gate_opts, 20001000)
	var sign4_next := sign4.ingest_line("log",
			"DM > 詳しくは冒険者ギルドもしくはNEO城まで。",
			"", "Test", gate_opts, 20002000)
	check(String(sign4_cand["result"]) == "added"
			and String(sign4_next["result"]) == "none"
			and sign4.candidate_count() == 1
			and not String(sign4.find_entry(
					String(sign4_cand["entry"]["id"]))["body"]).contains("詳しくは"),
			"signboard after candidate not merged, window cut")
	# 「---- Board ----」ヘッダ以降の看板本文も拾わない。
	var board := PhiQuestMemo.new(TEST_DIR)
	board.bind("board_test")
	board.set_context("example.jp:20017", "NEO", "town")
	var board_head := board.ingest_line("log", "---- Board ----",
			"---- Board ----", "Test", gate_opts, 20500000)
	var board_body := board.ingest_line("log",
			"DM > 『次期国王を募集しています。詳しくはNEO城まで。』",
			"DM > 『/*color=red*/次期国王を募集しています。詳しくはNEO城まで。』",
			"Test", gate_opts, 20501000)
	var board_body2 := board.ingest_line("log",
			"冒険者募集。手紙を渡してほしい人はギルドまで。",
			"", "Test", gate_opts, 20502000)
	check(String(board_head["result"]) == "none"
			and String(board_body["result"]) == "none"
			and String(board_body2["result"]) == "none"
			and board.candidate_count() == 0
			and board.detect_kind("log", "---- Board ----",
					"---- Board ----", "Test", gate_opts) == "",
			"Board header and following board body excluded")
	# DM 張り紙案内は従来どおり拾う (看板本文窓の後でも)。
	var sign5 := PhiQuestMemo.new(TEST_DIR)
	sign5.bind("signboard5_test")
	sign5.set_context("example.jp:20017", "NEO", "town")
	var sign5_result := sign5.ingest_line("log",
			"DM > 張り紙を読んだ。『ただいま、王宮では次期国王を募集しています。詳しくは冒険者ギルドもしくはNEO城まで。』",
			"", "Test", gate_opts, 21000000)
	check(String(sign5_result["result"]) == "added"
			and sign5.candidate_count() == 1,
			"DM poster notice still captured")
	# --- Board 全行除外 (2027-01-03 ユーザー報告): Board の
	# 全行を1行ずつ候補に拾っていた。開始から終わりまで
	# 一括除外し、クエスト・ボス・ください等の語、赤文字、
	# ユーザー辞書・カスタム正規表現、アイテム出現・張り紙
	# 例外があっても Board 内では除外が優先する。看板は
	# 全部入れない (DM > 張り紙を読んだ 単独は従来どおり
	# 拾う上の sign5 が区別)。
	var board_full := PhiQuestMemo.new(TEST_DIR)
	board_full.bind("board_full_test")
	board_full.set_context("example.jp:20017", "NEO", "town")
	board_full.add_dictionary_phrase("ボス")
	board_full.load_custom_patterns("説明\n/クエスト/\n")
	var board_lines: Array[String] = [
			"---- Board ----",
			"Master NEO (NEO暦1004/09/22 21:58:13)",
			"----------------------------------------------",
			"●裏クエスト「ボスアタックルーム」",
			"メインクエストのクリアアイテムを持っていれば入場できます。",
			"メインクエストをクリアしてない方で挑戦したい方は、Master NEOか、MOGURA-NYAまで言ってください。",
			"と書き込んでください。",
			"順次対処します。",
			"対処終了まではそのサークルは使用しないでください。",
			"[ 1] Master NEO (NEO暦1013/03/09 00:44:28) 注意",
			"[ 2] Master NEO (NEO暦1007/12/25 22:08:55) 「家」を希望するか「アイテム」を希望するか選択してください。",
			"この世界の感想やマスターへの要望をお書きください",
			"[ 4] ALBA ROSE (NEO暦1025/07/06 20:13:28) DM > ALBA ROSE は Elisa の力を見定めた.",
			"1) [ 2] Master NEO (NEO暦1004/09/22 21:58:13) ●裏クエスト「ボスアタックルーム」",
			"DM > 銀の鍵 が現れました",
			"DM > 張り紙を読んだ。『募集しています。詳しくはNEO城まで。』",
			"看板 > 募集しています。詳しくはNEO城まで。",
			"---- Items ----",
			"[ 1] 銀の鍵"]
	var board_t := 22000000
	for board_line in board_lines:
		var board_result := board_full.ingest_line("log", board_line,
				board_line + " /*color=red*/クエスト/*.*/",
				"Test", gate_opts, board_t)
		check(String(board_result["result"]) == "none",
				"board line excluded: " + board_line.left(24))
		board_t += 1000
	check(board_full.candidate_count() == 0,
			"board full sequence adds no candidate")
	for structural in ["---- Board ----",
			"Master NEO (NEO暦1004/09/22 21:58:13)",
			"----------------------------------------------",
			"[ 1] Master NEO (NEO暦1013/03/09 00:44:28) 注意",
			"[ 2] Master NEO (NEO暦1007/12/25 22:08:55) 「家」を希望するか「アイテム」を希望するか選択してください。",
			"[ 4] ALBA ROSE (NEO暦1025/07/06 20:13:28) DM > ALBA ROSE は Elisa の力を見定めた.",
			"1) [ 2] ALBA ROSE (Sun Jul  6 20:13) クエスト"]:
		check(board_full.detect_kind("log", structural,
				structural + " /*color=red*/x", "Test",
				gate_opts) == "",
				"board structural detect none: " + structural.left(24))
	# Board 終了後 (窓切れ) の NPC 会話は赤文字一部ありでも
	# 従来どおり拾う (ギルド係員の区別を維持)。
	var after_board := board_full.ingest_line("log",
			"ギルド係員 > 水の町に戦士が集まっているので、そこでなんとかなるかも・・・",
			"ギルド係員 > /*color=red*/水の町/*.*/に戦士が集まっているので、そこでなんとかなるかも・・・",
			"Test", gate_opts, board_t + 30000)
	check(String(after_board["result"]) == "added"
			and board_full.candidate_count() == 1,
			"NPC red dialogue after board still captured")
	# 開始行がバースト抑制中に届いてもブロックを開き、
	# 抑制明けの本文を拾わない。
	var board_burst := PhiQuestMemo.new(TEST_DIR)
	board_burst.bind("board_burst_test")
	board_burst.set_context("example.jp:20017", "NEO", "town")
	board_burst.begin_burst(23000000)
	var burst_head := board_burst.ingest_line("log",
			"---- Board ----", "", "Test", gate_opts, 23000100)
	var burst_body := board_burst.ingest_line("log",
			"●裏クエスト「ボスアタックルーム」",
			"●裏クエスト「/*color=red*/ボスアタックルーム」",
			"Test", gate_opts, 23004000)
	var burst_body2 := board_burst.ingest_line("log",
			"メインクエストをクリアしてない方で挑戦したい方は、Master NEOか、MOGURA-NYAまで言ってください。",
			"", "Test", gate_opts, 23005000)
	check(String(burst_head["result"]) == "none"
			and String(burst_body["result"]) == "none"
			and String(burst_body2["result"]) == "none"
			and board_burst.candidate_count() == 0,
			"board header during burst still excludes body")
	# 開始行を取りこぼしても、書き手日時行・区切り線・
	# 一覧行のどれかでブロックを開き直す。
	for start_line in [
			"Master NEO (NEO暦1004/09/22 21:58:13)",
			"----------------------------------------------",
			"[ 1] Master NEO (NEO暦1013/03/09 00:44:28) 注意"]:
		var board_mid := PhiQuestMemo.new(TEST_DIR)
		board_mid.bind("board_mid_test")
		board_mid.set_context("example.jp:20017", "NEO", "town")
		board_mid.ingest_line("log", start_line, "", "Test",
				gate_opts, 24000000)
		var mid_body := board_mid.ingest_line("log",
				"対処終了まではそのサークルは使用しないでください。",
				"対処終了まではそのサークルは/*color=red*/使用しないでください。",
				"Test", gate_opts, 24001000)
		var mid_body2 := board_mid.ingest_line("log",
				"と書き込んでください。", "", "Test", gate_opts,
				24002000)
		check(String(mid_body["result"]) == "none"
				and String(mid_body2["result"]) == "none"
				and board_mid.candidate_count() == 0,
				"board reopened by structural line: "
						+ start_line.left(24))
	# Board 送信の途中でエリア通知 (文脈クリア) が挟まっても
	# 本文・一覧行が漏れない。
	var board_area := PhiQuestMemo.new(TEST_DIR)
	board_area.bind("board_area_test")
	board_area.set_context("example.jp:20017", "NEO", "town")
	board_area.ingest_line("log", "---- Board ----", "", "Test",
			gate_opts, 25000000)
	board_area.set_context("example.jp:20017", "NEO", "guild")
	var area_body := board_area.ingest_line("log",
			"●裏クエスト「ボスアタックルーム」", "", "Test",
			gate_opts, 25001000)
	var area_list := board_area.ingest_line("log",
			"[ 1] Master NEO (NEO暦1013/03/09 00:44:28) 注意",
			"", "Test", gate_opts, 25002000)
	check(String(area_body["result"]) == "none"
			and String(area_list["result"]) == "none"
			and board_area.candidate_count() == 0,
			"board body survives area context clear")
	# 候補直後の Board は候補へ統合されず、統合窓も切れる。
	var board_merge := PhiQuestMemo.new(TEST_DIR)
	board_merge.bind("board_merge_test")
	board_merge.set_context("example.jp:20017", "NEO", "town")
	var merge_cand := board_merge.ingest_line("log",
			"DM > 王宮では次期国王を募集しています。", "", "Test",
			gate_opts, 26000000)
	for merge_line in board_lines:
		board_merge.ingest_line("log", merge_line, "", "Test",
				gate_opts, 26001000)
	check(String(merge_cand["result"]) == "added"
			and board_merge.candidate_count() == 1
			and not String(board_merge.find_entry(
					String(merge_cand["entry"]["id"]))["body"]).contains("ボス"),
			"board after candidate not merged")
	# Board 操作の DM 定型も看板由来として拾わない。
	var board_ops := PhiQuestMemo.new(TEST_DIR)
	board_ops.bind("board_ops_test")
	board_ops.set_context("example.jp:20017", "NEO", "town")
	for op_line in ["DM > 読む記事を選択して下さい.",
			"DM > 読み終わりました.",
			"DM > 次の記事を読みます. '.' で中止できます.",
			"DM > 看板がありません.",
			"DM > Master NEO は記事を読んでいる.",
			"DM > 記事を書きます. '.' だけで終了, '.!' で中止します."]:
		var op_result := board_ops.ingest_line("log", op_line,
				op_line + " /*color=red*/x", "Test", gate_opts,
				27000000)
		check(String(op_result["result"]) == "none"
				and board_ops.detect_kind("log", op_line, op_line,
						"Test", gate_opts) == "",
				"board operation DM excluded: " + op_line.left(24))
	check(board_ops.candidate_count() == 0,
			"board operation lines add no candidate")
	# 看板オブジェ名 (地名・店名) の発言は、main が渡す
	# signboard_speakers で全部除外し、続き行も窓で落とす。
	var sign_obj := PhiQuestMemo.new(TEST_DIR)
	sign_obj.bind("sign_obj_test")
	sign_obj.set_context("example.jp:20017", "NEO", "town")
	var sign_obj_opts := gate_opts.duplicate()
	sign_obj_opts["signboard_speakers"] = ["緑川"]
	sign_obj_opts["hi_recent"] = true
	var sign_obj_result := sign_obj.ingest_line("log",
			"緑川 > 次期国王を募集しています。詳しくはNEO城まで。",
			"緑川 > /*color=red*/次期国王を募集しています。詳しくはNEO城まで。",
			"Test", sign_obj_opts, 28000000)
	var sign_obj_body := sign_obj.ingest_line("log",
			"詳しくは冒険者ギルドもしくはNEO城まで。", "", "Test",
			sign_obj_opts, 28001000)
	check(String(sign_obj_result["result"]) == "none"
			and String(sign_obj_body["result"]) == "none"
			and sign_obj.candidate_count() == 0
			and sign_obj.detect_kind("log",
					"緑川「手紙を渡してほしい」", "", "Test",
					sign_obj_opts) == "",
			"signboard object speaker excluded with body")
	# hi 直後に看板セルを向いている文脈では話者付き行を
	# 看板発言として落とし、文脈が無ければ NPC として拾う。
	var sign_ctx := PhiQuestMemo.new(TEST_DIR)
	sign_ctx.bind("sign_ctx_test")
	sign_ctx.set_context("example.jp:20017", "NEO", "town")
	var sign_ctx_opts := gate_opts.duplicate()
	sign_ctx_opts["signboard_context"] = true
	sign_ctx_opts["hi_recent"] = true
	var sign_ctx_result := sign_ctx.ingest_line("log",
			"DM > 緑川 > 次期国王を募集しています。", "", "Test",
			sign_ctx_opts, 29000000)
	check(String(sign_ctx_result["result"]) == "none"
			and sign_ctx.candidate_count() == 0,
			"signboard context dialogue excluded")
	var sign_ctx_off := sign_ctx.ingest_line("log",
			"村長「薬草を探してほしい」", "", "Test", gate_opts,
			29030000)
	check(String(sign_ctx_off["result"]) == "added"
			and sign_ctx.candidate_count() == 1,
			"NPC dialogue without signboard context captured")
	# --- ポップアップは NPC 会話だけ (2027-01-03 ユーザー
	# 指示「NPCだけ限定」)。DM 由来候補 (張り紙案内・
	# アイテム出現・DM 目的提示) は候補として溜めるだけで
	# popup=false。NPC 会話 (ギルド係員・バーマスター・
	# NEO王妃) は popup=true を維持する。
	var pop_dm := PhiQuestMemo.new(TEST_DIR)
	pop_dm.bind("popup_dm_test")
	pop_dm.set_context("example.jp:20017", "NEO", "town")
	var pop_poster := pop_dm.ingest_line("log", poster_line,
			poster_line, "Test", gate_opts, 30000000)
	check(String(pop_poster["result"]) == "added"
			and not bool(pop_poster.get("popup", true))
			and not bool(pop_poster["entry"].get("popup", true))
			and pop_dm.candidate_count() == 1,
			"DM poster candidate without popup")
	var pop_item_store := PhiQuestMemo.new(TEST_DIR)
	pop_item_store.bind("popup_item_test")
	pop_item_store.set_context("example.jp:20017", "NEO", "town")
	var pop_item := pop_item_store.ingest_line("log",
			"DM > Silver Key が現れました.", "", "Test",
			gate_opts, 30100000)
	check(String(pop_item["result"]) == "added"
			and not bool(pop_item.get("popup", true))
			and pop_item_store.candidate_count() == 1,
			"DM item candidate without popup")
	var pop_purpose_store := PhiQuestMemo.new(TEST_DIR)
	pop_purpose_store.bind("popup_purpose_test")
	pop_purpose_store.set_context("example.jp:20017", "NEO", "town")
	var pop_purpose := pop_purpose_store.ingest_line("log",
			"DM > 一刻も早く９精霊の神託を受け、王となる者を心待ちにしております。",
			"", "Test", gate_opts, 30200000)
	check(String(pop_purpose["result"]) == "added"
			and not bool(pop_purpose.get("popup", true))
			and pop_purpose_store.candidate_count() == 1,
			"DM purpose candidate without popup")
	for npc_case in [
			["popup_guild_test", guild_line,
				"ギルド係員 > /*color=red*/水の町/*.*/に戦士が集まっているので、そこでなんとかなるかも・・・"],
			["popup_bar_test",
				"バーマスター「ちょっと頼みを聞いてくれるかな？（y or n)」",
				"バーマスター「ちょっと頼みを聞いてくれるかな？（y or n)」"],
			["popup_queen_test",
				"NEO王妃「一刻も早く９精霊の神託を受け、王となられる冒険者を心待ちにしております。」",
				"NEO王妃「一刻も早く９精霊の神託を受け、王となられる冒険者を心待ちにしております。」"]]:
		var npc_store := PhiQuestMemo.new(TEST_DIR)
		npc_store.bind(String(npc_case[0]))
		npc_store.set_context("example.jp:20017", "NEO", "town")
		var npc_opts := gate_opts.duplicate()
		npc_opts["hi_recent"] = true
		var npc_result := npc_store.ingest_line("log",
				String(npc_case[1]), String(npc_case[2]), "Test",
				npc_opts, 30300000)
		check(String(npc_result["result"]) == "added"
				and bool(npc_result.get("popup", false))
				and bool(npc_result["entry"].get("popup", false)),
				"NPC dialogue candidate with popup: "
						+ String(npc_case[1]).left(12))
	# --- 英字名は基本プレイヤー (2027-01-03 ユーザー指示)。
	# 素の「英字名 > 本文」は hi 直後・赤文字・依頼表現・
	# 自分の回答直後でも候補にしない。既知 NPC (配置
	# オブジェ)・NPC 会話形式「名前「...」」・スイッチ台詞の
	# DM 包み「DM > 名前 > ...」で NPC と証明できる時だけ通す。
	var eng := PhiQuestMemo.new(TEST_DIR)
	eng.bind("english_name_test")
	eng.set_context("example.jp:20017", "NEO", "town")
	var eng_opts := gate_opts.duplicate()
	eng_opts["players"] = []
	eng_opts["npcs"] = []
	eng_opts["hi_recent"] = true
	for eng_line in ["Alice > 薬草を探してほしい",
			"Ring stone > 手紙を渡してほしい",
			"s7k > 募集しています。詳しくはNEO城まで。"]:
		var eng_result := eng.ingest_line("log", eng_line,
				eng_line.replace(" > ", " > /*color=red*/"),
				"Test", eng_opts, 30400000)
		check(String(eng_result["result"]) == "none"
				and eng.detect_kind("log", eng_line, eng_line,
						"Test", eng_opts) == "",
				"english name treated as player: "
						+ eng_line.left(14))
	eng.ingest_line("log", "Test > 3", "/**/Test > 3", "Test",
			eng_opts, 30401000)
	var eng_after := eng.ingest_line("log",
			"Alice > 薬草を探してほしい",
			"Alice > /*color=red*/薬草/*.*/を探してほしい",
			"Test", eng_opts, 30402000)
	check(String(eng_after["result"]) == "none"
			and eng.candidate_count() == 0,
			"english name after self answer still player")
	check(PhiQuestMemo.is_english_speaker_name("Master NEO")
			and PhiQuestMemo.is_english_speaker_name("s7k")
			and not PhiQuestMemo.is_english_speaker_name("NEO王妃")
			and not PhiQuestMemo.is_english_speaker_name("ギルド係員")
			and not PhiQuestMemo.is_english_speaker_name("123"),
			"english speaker name classification")
	# 証明できる英字名 NPC は候補＋ポップアップ対象。
	var eng_npc_opts := eng_opts.duplicate()
	eng_npc_opts["npcs"] = ["Alice"]
	var eng_known := eng.ingest_line("log",
			"Alice > 薬草を探してほしい", "", "Test",
			eng_npc_opts, 30410000)
	check(String(eng_known["result"]) == "added"
			and bool(eng_known.get("popup", false)),
			"known NPC english name captured with popup")
	var eng_quote_store := PhiQuestMemo.new(TEST_DIR)
	eng_quote_store.bind("english_quote_test")
	eng_quote_store.set_context("example.jp:20017", "NEO", "town")
	var eng_quote := eng_quote_store.ingest_line("log",
			"Queen「神託を受け、王となる者を心待ちにしております」",
			"", "Test", eng_opts, 30500000)
	check(String(eng_quote["result"]) == "added"
			and bool(eng_quote.get("popup", false)),
			"english NPC dialogue form captured with popup")
	var eng_dm_store := PhiQuestMemo.new(TEST_DIR)
	eng_dm_store.bind("english_dmwrap_test")
	eng_dm_store.set_context("example.jp:20017", "NEO", "town")
	var eng_dm := eng_dm_store.ingest_line("log",
			"DM > Queen > 神託を受け、王となる者を心待ちにしております",
			"", "Test", eng_opts, 30600000)
	check(String(eng_dm["result"]) == "added"
			and bool(eng_dm.get("popup", false)),
			"english DM-wrapped switch speech captured with popup")
	# プレイヤー発言形式は既知 NPC 名でも通さない。
	var eng_wrapped := eng_dm_store.ingest_line("log",
			"(Queen) > 薬草を探してほしい", "", "Test",
			eng_npc_opts, 30610000)
	check(String(eng_wrapped["result"]) == "none",
			"wrapped player speech excluded even for known name")
	# --- 3原則 (2027-01-03 ユーザーまとめ): 看板は全て除外、
	# ダイアログは NPC のみ、DM メッセージは辞書で絞る。
	var prin := PhiQuestMemo.new(TEST_DIR)
	prin.bind("principles_test")
	prin.set_context("example.jp:20017", "NEO", "town")
	check(prin.add_dictionary_phrase("秘密の合言葉"),
			"principles dictionary phrase added")
	# (1) 看板はユーザー辞書に当たっても全除外。
	for prin_sign in ["看板 > 秘密の合言葉は月明かり",
			"掲示板「秘密の合言葉を教えてほしい」",
			"DM > 看板 > 秘密の合言葉は月明かり"]:
		var prin_sign_result := prin.ingest_line("log", prin_sign,
				prin_sign, "Test", gate_opts, 30700000)
		check(String(prin_sign_result["result"]) == "none"
				and prin.detect_kind("log", prin_sign, prin_sign,
						"Test", gate_opts) == "",
				"signboard excluded even on dictionary hit: "
						+ prin_sign.left(14))
	check(prin.candidate_count() == 0,
			"signboard dictionary hits add no candidate")
	# (3) DM は辞書で絞る: ユーザー辞書に当たれば候補
	# (ポップアップなし)、ただの DM 文・弱い語単独は候補なし。
	var prin_dm := prin.ingest_line("log",
			"DM > 秘密の合言葉は月明かりだ。", "", "Test",
			gate_opts, 30720000)
	check(String(prin_dm["result"]) == "added"
			and String(prin_dm["kind"]) == "dictionary"
			and not bool(prin_dm.get("popup", true)),
			"DM dictionary hit candidate without popup")
	for prin_plain in ["DM > 背後で仕切りが閉じた。",
			"DM > クエストがある", "DM > 何かしてほしい",
			"DM > それを飲んでください"]:
		check(prin.detect_kind("log", prin_plain, prin_plain,
					"Test", gate_opts) == "",
				"plain DM narrowed out by dictionary: "
						+ prin_plain.left(16))
	# (2) ダイアログは NPC のみ: 上の DM 候補は popup=false、
	# NPC 会話だけ popup=true (既存チェックでも固定済み)。
	var prin_npc := prin.ingest_line("log",
			"村長「薬草を探してほしい」", "", "Test",
			gate_opts, 30730000)
	check(String(prin_npc["result"]) == "added"
			and bool(prin_npc.get("popup", false)),
			"NPC dialogue is the only popup source")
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
