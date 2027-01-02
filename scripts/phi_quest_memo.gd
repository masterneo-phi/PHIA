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
	"頼みを聞いて", "頼みがある", "お願いがある",
	"聞いてくれるかな", "聞いてくれないか",
	"持ってきて", "持って来て", "届けてほしい", "届けて欲しい",
	"探してほしい", "探して欲しい", "見つけてほしい",
	"倒してほしい", "倒して欲しい", "退治して",
	"話を聞いて", "聞いてほしい", "てほしい", "て欲しい",
	"てくれないか", "てもらえないか", "てくれるかな",
	"てもらえるかな", "助けてほしい", "助けて欲しい",
	"手伝ってほしい", "手伝って欲しい", "力を貸して",
	# 案内 (募集・受付・行き先の提示)。
	"募集しています", "募集しております", "募集中",
	"詳しくは", "受付中", "受付しています", "受付しております",
	"申し込みは", "応募は",
	# 目的提示 (待っている・求めている・神託など)。
	"心待ちにしております", "心待ちにしています",
	"神託を受け", "求めております", "求めています",
	"助けを求め", "救いを求め", "力を求め",
	"クエスト", "依頼", "仕事を頼", "用事を頼",
	# 実文面 (Murder / CUBE / NEO / エルディウス) の言い回し。
	# ください・声をかける等は単独では弱く、判定側で話者と
	# 手がかりの組み合わせを見る (辞書は学習特徴も兼ねる)。
	"ください", "下さい", "声をかけ", "話しかける", "尋ねる",
	"言ってくれたら", "教えてあげる", "目的です", "使命",
	"供えを求められる", "求められる", "忘れないように",
	"手に入れましょう", "受け取るがいい", "話を聞いてみ",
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
	"頼みを聞いて", "聞いてくれるかな", "渡してほしい",
	"募集しています", "募集中", "詳しくは", "受付中",
	"心待ちにしております", "神託を受け", "求めております",
	"助けを求め", "声をかけ", "言ってくれたら",
	"教えてあげる", "目的です", "供えを求められる",
	"忘れないように", "手に入れましょう", "受け取るがいい",
]
## 赤文字タグの色名 (color / cl / c = ... の値)。16進は
## has_red_tag() が赤優勢かどうかで判定する。
const RED_COLOR_NAMES: Array[String] = [
	"red", "darkred", "maroon", "crimson", "firebrick",
	"indianred", "lightcoral", "tomato", "orangered", "salmon",
]
## 戦闘・システム系ノイズ。赤文字でも候補にせず、続き行
## 統合・文脈prefix・遡及統合にも入れない (硬い除外)。
## 実文面の赤DMシステム文 (精霊の加護で無敵・死亡しても・
## PK行為はログに記録されます等) もここで落とす。
const NOISE_PHRASES: Array[String] = [
	"ダメージ", "の攻撃！", "の攻撃!", "攻撃した", "攻撃を受けた",
	"攻撃をかわした", "攻撃が当たらなかった", "命中した",
	"クリティカル", "を倒した！", "を倒した。", "に倒された",
	"息絶えた", "レベルが上がった", "経験値を得た",
	"hpが回復", "mpが回復", "体力が回復", "回復した",
	"ゴールドを手に入れた", "接続しました", "切断しました",
	"ログインしました", "ログアウトしました", "再接続",
	"セーブしました", "保存しました", "パスワードが違",
	"コマンドが違", "そんなコマンド", "移動できません",
	"そこへは行け", "持ちきれません", "所持金が足り",
	"お金が足り", "無敵となる", "死亡しても",
	"記録されます", "ログに記録", "pk行為", "持ち出せません",
	"持ち込めません", "牢獄へ送致", "処分を行う",
	"持ち出し願います", "damage",
]
## 転送 DM の定型 (dm_msg_jp.h / dm_msg_en.h の DMM_TRANS
## 系)。「DM > ネオ港　憩いの泉 へ移動中 ...」は地名の
## 手がかり (港) を含むため、辞書・正規表現・学習や直近
## 候補への続き行統合で取り込まれ得る。硬い除外として
## 扱い、文脈と統合窓もここで切る。行末の定型形に絞る
## ので「ネオ港へ移動してください」「移動中の間に薬草を
## 探してほしい」のような依頼文には当たらない。話者の
## いる NPC 台詞には適用しない (is_transfer_line)。
const TRANSFER_PATTERN := "(へ移動中|へ転送中|転送中)(です)?\\s*(\\.\\.\\.|…)?\\s*$|^(DM\\s*>\\s*)?(移動しました|転送しました|移動に失敗しました|転送に失敗しました|移動先が見つかりません)[。．.]?\\s*$|は\\s*移動された[。．.]?\\s*$|転送を禁止されています[。．.]?\\s*$|(?i)^DM\\s*>\\s*Transfer to\\s+\\.\\.\\.|(?i)^DM\\s*>\\s*Transfer (completed|failed)[.。]?\\s*$|(?i)is transed\\.?\\s*$|(?i)is refused to trans\\.?\\s*$"
## 操作説明 (チュートリアルのキー操作等)。DM の指示文でも
## クエスト候補にしない。目的提示の行は別行で拾う。
const OPERATION_PHRASES: Array[String] = [
	"カーソル", "numlock", "テンキー", "日本語入力", "フルキー",
	"キーを押して", "キーを押す", "alt+", "クリックして",
	"ログウィンドウ", "インストール先", "入力モード",
]
## 看板オブジェクトの発言者名。候補検出は基本 DM メッセージ
## とキャラ (NPC) の会話だけで、看板は対象外 (2027-01-02
## ユーザー指示)。ただし「DM > 張り紙を読んだ。『...』」は
## 看板オブジェクトの発言ではなく DM メッセージなので対象。
## 話者名は完全一致か末尾一致で見る (「大きな看板」
## 「冒険者ギルドの掲示板」は看板、「看板屋」は人)。
const SIGNBOARD_SPEAKER_SUFFIXES: Array[String] = [
	"看板", "掲示板", "掲示", "張り紙", "貼り紙", "張紙",
	"立て札", "立札", "伝言板", "案内板", "石板", "石碑",
	"標識", "道標", "名札",
]
const SIGNBOARD_SPEAKER_SUFFIXES_EN: Array[String] = [
	"board", "signboard", "notice board", "noticeboard",
	"signpost", "sign",
]
## 看板ヘッダ (【掲示板】---- Board ---- 等) の後に続く
## 本文行を看板本文とみなす窓。看板読みは一括で届く前提。
const SIGNBOARD_BODY_WINDOW_MSEC := 15000
## Board (掲示板の書き込み一覧・本文) ブロックの窓。
## 「---- Board ----」→ 書き手と日時 → 区切り線 → 本文
## (#more 内) → 一覧行 ([ 1] 名前 (日時) 題) の一括送信を
## 開始から終わりまで丸ごと除外する (2027-01-03 ユーザー
## 報告: Board の全行を1行ずつ候補に拾っていた)。本文に
## クエスト・ボス・ください等の語や赤文字・辞書・正規表現・
## 学習の一致があっても除外が優先する。開始行がバースト・
## 洪水抑制や裏タブの抑制で取りこぼされても、書き手日時行・
## 区切り線・一覧行のどれかでブロックを開き直す。
const BOARD_BLOCK_WINDOW_MSEC := 15000
## 直近ログ文脈: トリガー前の同話者行を候補本文へ含め、
## トリガー後の同話者行・アイテム出現行・続き行はこの時間内
## なら既存候補 (採用済み active 含む、却下 / done 除く) へ
## 追記統合して新規ポップアップを増やさない。
## 統合の時間窓: 短時間 (20秒) に流れた同話者 / DM の続き行を
## 1つの文章として改行で連ねる。窓を過ぎた行は別件になる。
## ただし (y or n) 等の確認プロンプトで応答待ちの間は、
## プレイヤーが考える時間を考慮して窓を120秒へ延ばす。
const CONTEXT_WINDOW_MSEC := 20000
const CONFIRM_WINDOW_MSEC := 120000
const CONTEXT_MAX_LINES := 20
const CONTEXT_MAX_PRIOR := 5
## 弱い信号 (単独では候補にしない。DM では手がかり・
## キーワード文脈と組み合わさって初めて候補になる)。
const WEAK_PHRASES: Array[String] = [
	"クエスト", "依頼", "詳しくは", "応募は", "申し込みは",
	"お申し込みは", "受付は", "問い合わせは",
]
## 推理・ヒントの弱信号 (Murder のはず／なければ、CUBE の
## 調べる／よく見ると)。単独 DM では候補にせず、キーワード
## 『…』＋声をかける等の組み合わせで拾う。NPC 会話では
## 実質的な台詞として dialogue 候補になる。
const WEAK_SIGNAL_PHRASES: Array[String] = [
	"はずです", "はずだ", "はずがない", "なければ",
	"必要です", "必要だ", "調べる", "よく見ると", "見てみると",
]
const CONFIRM_PHRASES: Array[String] = [
	"y or n", "y/n", "はい/いいえ", "はい／いいえ",
	"受けますか", "引き受けますか", "番号でお答え",
	"数字を発言してください",
]
## 強い依頼表現 (対象の行為が具体的)。DM では行き先・
## 相手・対象の手がかりと組み合わさった時だけ候補にする
## (頼みがある等の切り出しだけは単独でも目的提示)。
const STRONG_REQUEST_PHRASES: Array[String] = [
	"頼みたい", "お願いしたい", "お願いします", "お願いいたします",
	"お願いだ", "頼みを聞いて", "頼みがある", "お願いがある",
	"聞いてくれるかな", "聞いてくれないか", "話を聞いて",
	"持ってきて", "持って来て", "届けてほしい", "届けて欲しい",
	"探してほしい", "探して欲しい", "見つけてほしい",
	"見つけて欲しい", "倒してほしい", "倒して欲しい", "退治して",
	"助けてほしい", "助けて欲しい", "手伝ってほしい",
	"手伝って欲しい", "力を貸して", "取り返して", "取り戻して",
	"守ってほしい", "集めてほしい", "調べてほしい",
	"直してほしい", "渡してほしい", "渡して欲しい",
	"鳴らしてほしい", "仕事を頼", "用事を頼",
	"please help", "bring me", "find me",
]
const REQUEST_OPENER_PHRASES: Array[String] = [
	"頼みがある", "お願いがある", "頼みたい", "お願いしたい",
	"頼みを聞いて", "聞いてくれるかな", "聞いてくれないか",
]
## 汎用依頼 (てほしい・ください等)。手がかり無しの単独
## DM では候補にしない。NPC 会話では実質行として拾う。
const GENERIC_REQUEST_PHRASES: Array[String] = [
	"てほしい", "て欲しい", "てください", "て下さい",
	"てくれないか", "てもらえないか", "てくれるかな",
	"てもらえるかな", "聞いてほしい", "聞いて欲しい",
]
## 案内 (募集・受付)。詳しくは／申し込みは等は行き先の
## 手がかり (〜まで等) と組み合わさった時だけ案内になる。
const GUIDE_PHRASES: Array[String] = [
	"募集しています", "募集しております", "募集中",
	"参加者募集", "冒険者募集", "受付中", "受付しています",
	"受付しております", "ご案内します", "ご案内いたします",
	"一覧をご案内", "案内します",
]
## 目的提示・キーワード発言指示 (心待ち・神託・求める・
## 合言葉を言え・『…』と声をかける等)。DM でも候補になる。
const PURPOSE_PHRASES: Array[String] = [
	"心待ちに", "神託を受け", "求めております", "求めています",
	"助けを求め", "救いを求め", "力を求め", "供えを求められる",
	"求められる", "精霊を求める", "目的です", "使命です",
	"使命だ", "忘れないように", "手に入れましょう",
	"受け取るがいい", "合言葉を言え", "名を唱えよ", "名を呼べ",
	"名を告げよ", "言ってくれたら", "教えてあげる",
	"話を聞いてみましょう", "話を聞いてみてください",
	"尋ねてみましょう", "話しかけてみましょう",
]
## 行き先・相手・対象の手がかり。
const CLUE_PHRASES: Array[String] = [
	"まで", "へ行", "へ向か", "に渡", "を届", "を渡", "を持って",
	"を探", "を見つけ", "を倒", "を集め", "を調べ", "を鳴ら",
	"を置", "に聞", "へお参り", "ギルド", "村長", "城", "神殿",
	"洞窟", "村", "港", "塔", "森", "館", "屋敷", "フロント",
	"受付", "鍵", "手紙", "合言葉", "『", "調査隊", "冒険者",
	"王宮", "教会", "祭壇", "橋", "島", "湖",
]
## 否定パターン: 挨拶だけ・店案内だけの台詞は新規候補に
## しない (実質的な会話が続く行は dialogue として拾う)。
const GREETING_PHRASES: Array[String] = [
	"いらっしゃい", "ようこそ", "こんにちは", "こんばんは",
	"おはよう", "やあ", "どうも",
]
const SHOP_PHRASES: Array[String] = [
	"料金", "値段", "営業時間", "開店", "閉店", "お買い上げ",
	"またのお越し", "買いますか", "売りますか", "ゴールドです",
	"goldです", "gpだよ", "gpです", "gpになります", "一杯は",
	"ご注文", "メニュー",
]
const NEGATIVE_PHRASES: Array[String] = [
	"いらっしゃい", "ようこそ", "こんにちは", "こんばんは",
	"おはよう", "料金", "値段", "営業時間", "開店", "閉店",
	"お買い上げ", "またのお越し", "買いますか", "売りますか",
	"ゴールドです", "goldです",
]
## 完了らしい文面: 完了だけの行は新規候補ではなく既存
## メモへの手がかり (統合可)。
const COMPLETION_PHRASES: Array[String] = [
	"ありがとう", "助かった", "助かりました", "お礼に",
	"感謝します", "感謝しております", "お見事でした",
	"解決しました", "お疲れ様でした",
]
## DM 風景説明の文頭 (調べる説明・遺体説明等)。内容ゲートを
## 通らない DM 行は元々候補にならないが、文脈prefix・
## 続き行統合にも入れないための判定に使う。
const SCENERY_HEADS: Array[String] = [
	"扉", "窓", "壁", "床", "机", "階段", "廊下", "案内板",
	"石碑", "標識", "立て札", "遺体", "死体", "引き出し",
	"部屋", "天井", "柱", "棚", "椅子", "ベッド",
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
## 直近ログ文脈バッファ [{text, speaker, msec}] と、直近に
## 作った / 追記した候補 (追記統合先)。
var _context: Array = []
var _last_entry_id := ""
var _last_entry_msec := -1
var _last_entry_speaker := ""
var _last_awaiting_confirm := false
## 看板ヘッダ直後の本文窓の期限 (msec)。窓内の DM / 地の文
## ・素の名前 > 行は看板本文として候補・統合に入れない。
var _signboard_body_until_msec := -1
## Board ブロックの期限 (msec)。期限内の行は形式 (素の文・
## 名前 > ・DM > ・引用・アイテム出現・張り紙案内) を問わず
## 全て Board 続き行として候補・統合・文脈に入れない。
## エリア／世界通知の文脈クリアでは切らない (Board 送信の
## 途中で land/area 通知が挟まると本文が漏れるため)。
var _board_block_until_msec := -1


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
	_clear_context()
	_board_block_until_msec = -1
	_load()


func char_key() -> String:
	return _char_key


func reload_from_disk() -> void:
	## 同じキャラの別ストア (アクティブタブ等) が保存した内容を
	## 読み直す。文脈バッファ・追記先・カスタムパターンは保つ。
	var context := _context
	var last_id := _last_entry_id
	var last_msec := _last_entry_msec
	var last_speaker := _last_entry_speaker
	_load()
	_context = context
	_last_entry_id = last_id
	_last_entry_msec = last_msec
	_last_entry_speaker = last_speaker


func file_path() -> String:
	if _base_dir.is_empty() or _char_key.is_empty():
		return ""
	return _base_dir.path_join(_char_key + ".json")


func set_context(hostport: String, world: String, area: String) -> void:
	var before := world_key()
	var before_area := _area
	_hostport = hostport.strip_edges()
	_world = world.strip_edges()
	_area = area.strip_edges()
	if world_key() != before or (not before_area.is_empty()
			and not _area.is_empty() and _area != before_area):
		# 世界・エリアが変わったら文脈・統合窓は切る。
		# ただし看板／Board 本文窓は切らない: Board 送信の
		# 途中に land/area 通知が挟まると、ヘッダだけ消えて
		# 本文・一覧行が1行ずつ候補に漏れる。
		_clear_context(true)


func _clear_context(keep_board_windows: bool = false) -> void:
	_context.clear()
	_last_entry_id = ""
	_last_entry_msec = -1
	_last_entry_speaker = ""
	_last_awaiting_confirm = false
	if not keep_board_windows:
		_signboard_body_until_msec = -1
		_board_block_until_msec = -1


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
	## 「名前「...」」「名前 > ...」「DM > 名前「...」」
	## 「DM > 名前 > ...」の話者。DM 自体の文は ""。
	var t := text.strip_edges()
	if t.begins_with("/**/"):
		t = t.substr(4).strip_edges()
	if t.begins_with("["):
		var close := t.find("]")
		if close > 0 and close < 12:
			t = t.substr(close + 1).strip_edges()
	if t.begins_with("DM > "):
		t = t.substr(5).strip_edges()
	elif t.begins_with("DM>"):
		t = t.substr(3).strip_edges()
	var quote := t.find("「")
	if quote > 0 and quote <= 24:
		var name := t.left(quote).strip_edges().trim_suffix(">").strip_edges()
		# 「張り紙を読んだ。『...』」のような DM の地の文は
		# 話者ではない (句読点を含む前置きは名前とみなさない)。
		if name.contains("。") or name.contains("、") \
				or name.contains("『"):
			return ""
		return name if name != "DM" else ""
	var gt := t.find(" > ")
	if gt > 0 and gt <= 24:
		var name2 := t.left(gt).strip_edges()
		return name2 if name2 != "DM" else ""
	return ""


static func is_dm_line(text: String) -> bool:
	var t := text.strip_edges()
	if t.begins_with("/**/"):
		t = t.substr(4).strip_edges()
	return t.begins_with("DM > ") or t.begins_with("DM>")


static func is_signboard_speaker(name: String) -> bool:
	## 話し手名が看板オブジェクトらしいか。完全一致か末尾
	## 一致で見るので「看板屋」(人) は看板にしない。
	var clean := name.strip_edges().trim_prefix("【") \
			.trim_suffix("】").trim_prefix("[") \
			.trim_suffix("]").strip_edges()
	if clean.is_empty():
		return false
	for suffix in SIGNBOARD_SPEAKER_SUFFIXES:
		if clean == suffix or clean.ends_with(suffix):
			return true
	var lower := clean.to_lower()
	for suffix_en in SIGNBOARD_SPEAKER_SUFFIXES_EN:
		if lower == suffix_en or lower.ends_with(" " + suffix_en):
			return true
		# GuildBoard のような連結形も看板とみなす ("sign" は
		# Design 等の人名に当たるので連結形では見ない)。
		if suffix_en in ["board", "signboard", "noticeboard"] \
				and lower.ends_with(suffix_en):
			return true
	return false


static func _board_content(text: String) -> String:
	## Board 構造行判定用に前置き (/**/・DM > ・看板話者 >) と
	## 色タグ残りを取り除く。赤文字タグが一部入っていても
	## 構造行として判定できるようにする。
	var t := text.strip_edges()
	if t.begins_with("/**/"):
		t = t.substr(4).strip_edges()
	var tag_re := RegEx.new()
	if tag_re.compile("/\\*[^*]*\\*/") == OK:
		t = tag_re.sub(t, "", true).strip_edges()
	if is_dm_line(t):
		t = t.substr(t.find(">") + 1).strip_edges()
	if is_signboard_speaker(speaker_of(t)) and t.contains(" > "):
		t = t.substr(t.find(" > ") + 3).strip_edges()
	return t


static func is_board_end_line(text: String) -> bool:
	## Board ブロックの終わり (---- Items ----)。直後の
	## アイテム一覧は通常の看板窓で落とす。
	var body := _board_content(text)
	var re := RegEx.new()
	return re.compile(
			"(?i)^[-=*_~・\\s]*items?[-=*_~・\\s]*$") == OK \
			and re.search(body) != null


static func is_board_structural_line(text: String) -> bool:
	## Board の構造行 (開始・書き手日時・区切り線・一覧行)。
	## サーバの送信形 (phi_data.cpp list_board / load_sd):
	##   ---- Board ----
	##   Master NEO (NEO暦1004/09/22 21:58:13)
	##   ----------------------------------------------
	##   (本文は #more 内)
	##   [ 1] Master NEO (NEO暦1013/03/09 00:44:28) 注意
	##   1) [ 1] ALBA ROSE (Sun Jul  6 20:13) 題名
	##   9) [10] ... and more.
	## 開始行を取りこぼしても、どの構造行からでも Board
	## ブロックを開き直せるよう全て開始扱いにする。赤文字・
	## クエスト等の語が題名に入っていても構造行が優先する。
	var body := _board_content(text)
	if body.is_empty():
		return false
	var patterns: Array[String] = [
		"(?i)^[-=*_~・\\s]*board[-=*_~・\\s]*$",
		"(?i)^[【\\[]\\s*board\\s*[】\\]]",
		"^-{30,}$",
		"^.{1,48}\\((?:[^()]*暦)?\\d{3,4}/\\d{1,2}/\\d{1,2} \\d{1,2}:\\d{2}(?::\\d{2})?\\)(?:\\s.*)?$",
		"^.{1,48}\\((?:Sun|Mon|Tue|Wed|Thu|Fri|Sat) [A-Z][a-z]{2} +\\d{1,2} \\d{1,2}:\\d{2}\\)(?:\\s.*)?$",
		"^(?:\\d+\\) )?\\[\\s*\\d+\\] \\S+ \\(.+\\)",
		"^(?:\\d+\\) )?\\[\\s*\\d+\\] \\.\\.\\. (?:and more|previous)\\.?$",
		"^\\[ [+-]?\\d+W,[+-]?\\d+N\\] ",
	]
	for pattern in patterns:
		var re := RegEx.new()
		if re.compile(pattern) == OK and re.search(body) != null:
			return true
	return false


static func is_signboard_line(text: String) -> bool:
	## 看板由来行か。区別は発言形式で行う:
	## - 話者が看板系 (「大きな看板 > ...」「掲示板「...」」
	##   「DM > 看板 > ...」等、末尾一致) は看板の発言。
	## - 【看板】[Board] 伝言板： ---- Board ---- 等の
	##   ヘッダ行も看板由来 (本文は ingest の本文窓で落とす)。
	## - DM 地の文で看板・掲示板・石碑等の内容を写した行
	##   (「看板には『…』と書いてある」「掲示板に張り紙が
	##   貼ってある。『…』」等) も看板由来。
	## - 「DM > 張り紙を読んだ。『...』」は話者がおらず
	##   DM メッセージの地の文なので看板扱いしない。
	## - 「看板を読んだ / 掲示板を読んだ」は看板の内容その
	##   ものなので対象外 (張り紙だけ DM として拾う)。
	var t := text.strip_edges()
	if t.begins_with("/**/"):
		t = t.substr(4).strip_edges()
	# Board 構造行 (ヘッダ・書き手日時・区切り線・一覧行) は
	# 赤文字やクエスト等の語が入っていても看板由来。
	if is_board_structural_line(t) or is_board_end_line(t):
		return true
	var speaker := speaker_of(t)
	if is_signboard_speaker(speaker):
		return true
	var body := t
	if is_dm_line(body):
		body = body.substr(body.find(">") + 1).strip_edges()
		# DM > 大きな看板 > ... の内側の話者も見る。
		if is_signboard_speaker(speaker_of(body)):
			return true
	var lower := body.to_lower()
	# ---- Board ---- / === 掲示板 === 等の区切りヘッダ。
	var header_re := RegEx.new()
	if header_re.compile(
			"(?i)^[-=*_~・\\s]*(board|signboard|notice ?board|看板|掲示板|案内板|伝言板)[-=*_~・\\s]*$") == OK \
			and header_re.search(body) != null:
		return true
	# 【大きな看板】[GuildBoard] 等の括弧ヘッダ。
	for pair in [["【", "】"], ["[", "]"]]:
		if body.begins_with(pair[0]):
			var close := body.find(pair[1])
			if close > 1 and close <= 24 and is_signboard_speaker(
					body.substr(1, close - 1)):
				return true
			break
	# 伝言板：... / 看板: ... 等のコロンヘッダと、看板。で
	# 始まる地の文。
	for sep in ["：", ":"]:
		var at := body.find(sep)
		if at > 0 and at <= 24 \
				and is_signboard_speaker(body.left(at)):
			return true
	# Board 操作の DM 定型 (読む記事を選択して下さい・
	# 読み終わりました・看板がありません等) も看板由来。
	# 話者のいる会話で同じ語を使う台詞は対象外にしない。
	if speaker.is_empty() and _contains_any(body, [
			"読む記事を選択", "見出しにする記事を選択",
			"消す記事を選択", "読み終わりました",
			"次の記事を読みます", "読むのを止めました",
			"看板がありません", "記事を書きます",
			"書き終わりました", "書込みを止めました",
			"は記事を読んでいる", "は記事を書いています",
			"は記事を消した", "は看板を抜きました",
			"見出しを張り替えた"]):
		return true
	for head in ["看板。", "掲示板。", "案内板。", "石碑。",
			"標識。", "立て札。", "伝言板。",
			"看板を読んだ", "掲示板を読んだ", "案内板を読んだ",
			"伝言板を読んだ"]:
		if body.begins_with(head):
			return true
	# 看板・石碑等の内容を地の文で写した行も看板系として
	# 除外する (刻文内の赤文字含む)。話者がいる会話で
	# 看板に言及する台詞 (村長「この看板を渡してほしい」)
	# は対象外にしない。張り紙を読んだ DM は対象のまま
	# (張り紙は出典語に入れない)。
	if speaker.is_empty():
		var source_re := RegEx.new()
		if source_re.compile(
				"(看板|掲示板|案内板|伝言板|石碑|石板|標識|立て札|立札|道標)(には|に|を|は|が|の[^。]{0,12})?.{0,80}(書いてある|書かれている|書かれていた|刻まれている|刻まれていた|記されている|貼ってある|貼られている|掲示されている|読んだ)") == OK \
				and source_re.search(body) != null:
			return true
	return false


static func is_transfer_line(body: String) -> bool:
	## 移動中・転送中等の転送 DM 定型か。話者のいる NPC
	## 台詞は対象外 (移動を語る会話や「へ移動してください」
	## の依頼まで落とさない)。
	if not speaker_of(body).is_empty():
		return false
	var re := RegEx.new()
	if re.compile(TRANSFER_PATTERN) != OK:
		return false
	return re.search(body.strip_edges()) != null


static func _is_noise_line(body: String) -> bool:
	## 転送 DM 定型も硬い除外に含める (候補化・続き行統合・
	## 文脈prefix・遡及統合のどれにも入れない)。
	if is_transfer_line(body):
		return true
	var lower := body.to_lower()
	for phrase_v in NOISE_PHRASES:
		if lower.contains(String(phrase_v).to_lower()):
			return true
	return false


static func has_red_tag(raw: String) -> bool:
	## /*red*/、/*color=red*/、/*cl=darkred*/、/*c=#ff0000*/
	## 等の赤文字タグ。16進は赤優勢 (r が g/b より十分大きい)
	## ものも赤系とみなす。
	var lower := raw.to_lower()
	if not lower.contains("/*"):
		return false
	var named := RegEx.new()
	named.compile("/\\*\\s*(?:color|cl|c)\\s*=\\s*([a-z]+)\\s*\\*/")
	for m in named.search_all(lower):
		if m.get_string(1) in RED_COLOR_NAMES:
			return true
	var bare := RegEx.new()
	bare.compile("/\\*\\s*(red|darkred|maroon|crimson)\\s*\\*/")
	if bare.search(lower) != null:
		return true
	var hex_re := RegEx.new()
	hex_re.compile(
			"/\\*\\s*(?:color|cl|c)\\s*=\\s*#([0-9a-f]{3,8})\\s*\\*/")
	for m in hex_re.search_all(lower):
		var hex := m.get_string(1)
		var r := 0
		var g := 0
		var b := 0
		if hex.length() == 3:
			r = (hex[0] + hex[0]).hex_to_int()
			g = (hex[1] + hex[1]).hex_to_int()
			b = (hex[2] + hex[2]).hex_to_int()
		elif hex.length() >= 6:
			# #rrggbb / #aarrggbb のどちらでも末尾6桁が色。
			var rgb := hex.right(6)
			r = rgb.substr(0, 2).hex_to_int()
			g = rgb.substr(2, 2).hex_to_int()
			b = rgb.substr(4, 2).hex_to_int()
		else:
			continue
		if r >= 0x99 and r >= g + 0x33 and r >= b + 0x33:
			return true
	return false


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
	# 看板／Board 窓は残す (ログイン直後に届く Board の
	# ヘッダをここで消すと、抑制明けの本文が漏れる)。
	_clear_context(true)


static func _is_self_line(body: String, self_name: String) -> bool:
	if self_name.is_empty():
		return false
	return body.begins_with(self_name + " >") \
			or body.begins_with(self_name + ">") \
			or speaker_of(body) == self_name


static func _is_bare_speaker_gt(body: String) -> bool:
	## 素の「名前 > 本文」形式。プレイヤーチャットと NPC
	## オブジェ発言が同じ形で、形式だけでは区別できない。
	## 「名前「...」」「DM > 名前 > ...」は NPC 会話形式。
	var t := body.strip_edges()
	if t.begins_with("/**/"):
		t = t.substr(4).strip_edges()
	if is_dm_line(t):
		return false
	var gt := t.find(" > ")
	if gt <= 0 or gt > 24:
		return false
	var quote := t.find("「")
	return quote < 0 or gt < quote


static func _unwrapped_speaker(speaker: String) -> String:
	## 大声 (名前)・エリア {名前}・party "名前"・priv [名前]
	## の括弧を落とした素の名前。名簿・自分との照合用。
	var name := speaker.strip_edges()
	for pair in [["(", ")"], ["{", "}"], ["\"", "\""], ["[", "]"]]:
		if name.length() >= 2 and name.begins_with(pair[0]) \
				and name.ends_with(pair[1]):
			return name.substr(1, name.length() - 2).strip_edges()
	return name


static func _is_wrapped_player_speech(body: String) -> bool:
	## サーバが生成するプレイヤー発言形式 (dm_msg.h):
	## priv [名前] > / 大声 (名前) > / エリア {名前} > /
	## party "名前" >。NPC スイッチ台詞はこの形にならない
	## ので、名簿に無く hi 直後・赤文字でも常にチャット。
	var t := body.strip_edges()
	if t.begins_with("/**/"):
		t = t.substr(4).strip_edges()
	for pair in [["[", "] >"], ["(", ") >"], ["{", "} >"],
			["\"", "\" >"]]:
		if t.begins_with(pair[0]):
			var at := t.find(pair[1])
			return at > 1 and at <= 32
	return false


static func _is_hard_player_chat(body: String, speaker: String,
		self_name: String, opts: Dictionary,
		raw: String = "") -> bool:
	## 形式・名簿で確定するプレイヤー発言。hi 直後・自分の
	## 回答直後・赤文字・既知 NPC 名のどれでも NPC 会話へ
	## 戻さない (2027-01-03「人の会話もメモダイアログでる」)。
	## - 通常発言・詠唱はサーバが /**/名前 > で送る (plain
	##   では /**/ が剥がれるので raw も見る)。NPC の素の
	##   「名前 > 本文」には /**/ が付かない。
	## - fakeaction は /*act*/名前 >。
	## - priv / 大声 / エリア / party は括弧付き話者形式。
	## - 話者が接続中名簿 (opts.players) / 自分。
	var plain_head := body.strip_edges()
	var raw_head := raw.strip_edges()
	if _is_bare_speaker_gt(body) and (plain_head.begins_with("/**/")
			or raw_head.begins_with("/**/")
			or raw_head.begins_with("/*act*/")):
		return true
	if _is_wrapped_player_speech(body):
		return true
	if speaker.is_empty():
		return false
	var name := _unwrapped_speaker(speaker)
	if not self_name.is_empty() and name == self_name:
		return true
	var players: Array = opts.get("players", []) \
			if opts.get("players") is Array else []
	return name in players


static func is_english_speaker_name(name: String) -> bool:
	## 英字主体の名前 (英数字・空白・ピリオド・ハイフン・
	## アポストロフィ・アンダースコア可、数字だけの名前は
	## 含めない。s7k のような英数字名も含む)。英字名は基本
	## プレイヤーとして扱う (2027-01-03 ユーザー指示)。
	var clean := _unwrapped_speaker(name)
	if clean.is_empty():
		return false
	var has_letter := false
	for i in clean.length():
		var code := clean.unicode_at(i)
		if (code >= 65 and code <= 90) or (code >= 97 and code <= 122):
			has_letter = true
		elif (code >= 48 and code <= 57) \
				or clean[i] in [" ", ".", "-", "'", "’", "_"]:
			continue
		else:
			return false
	return has_letter


static func _is_proven_npc_speaker(body: String, speaker: String,
		opts: Dictionary) -> bool:
	## 英字名でも NPC と証明できる場合:
	## - 既知 NPC 一覧 (main が渡す配置オブジェ名) にある
	## - NPC 会話形式「名前「...」」(プレイヤー発言はこの形に
	##   ならない)
	## - スイッチ台詞の DM 包み「DM > 名前 > ...」(プレイヤー
	##   発言に DM 前置きは付かない)
	## hi 直後・赤文字・自分の回答直後だけでは証明にならない
	## (人の発言でも起こるため)。
	var name := _unwrapped_speaker(speaker)
	var npcs: Array = opts.get("npcs", []) \
			if opts.get("npcs") is Array else []
	if name in npcs or speaker in npcs:
		return true
	var t := body.strip_edges()
	if t.begins_with("/**/"):
		t = t.substr(4).strip_edges()
	if is_dm_line(t):
		var inner := t.substr(t.find(">") + 1).strip_edges()
		if speaker_of(inner) == speaker and inner.contains(" > "):
			return true
		t = inner
	var quote := t.find("「")
	if quote > 0 and t.left(quote).strip_edges() == speaker:
		return true
	return false


static func _is_player_chat(body: String, speaker: String,
		self_name: String, opts: Dictionary,
		raw: String = "") -> bool:
	## プレイヤーチャット判定。区別の根拠:
	## - 形式・名簿で確定する発言は常にチャット
	##   (_is_hard_player_chat)。
	## - 素の「名前 > 本文」(空コメントなし・括弧なし) は NPC スイッチ台詞の形。話者が
	##   既知 NPC オブジェ (opts.npcs) か直前に hi を送った
	##   (opts.hi_recent) か赤文字が一部ある (ギルド係員
	##   実例) 場合だけ NPC 会話とみなし、それ以外は
	##   チャットとして除外する (opts.chat_guard 有効時)。
	##   盤面キャラはプレイヤーも含むので opts.npcs には
	##   入れない (main 側)。名簿は main が #ulist で
	##   定期取得するので、人の赤文字発言・hi 直後の人の
	##   発言も名簿照合でここへ落ちる。
	if _is_hard_player_chat(body, speaker, self_name, opts, raw):
		return true
	if speaker.is_empty():
		return false
	if is_english_speaker_name(speaker) \
			and not _is_proven_npc_speaker(body, speaker, opts):
		# 英字名は基本プレイヤー。既知 NPC・配置オブジェ・
		# NPC 会話形式で証明できる時だけ NPC 会話として通す。
		return true
	if bool(opts.get("chat_guard", false)) \
			and _is_bare_speaker_gt(body):
		var npcs: Array = opts.get("npcs", []) \
				if opts.get("npcs") is Array else []
		if speaker in npcs or bool(opts.get("hi_recent", false)):
			return false
		if has_red_tag(raw):
			return false
		return true
	return false


static func _contains_any(body: String, phrases: Array) -> bool:
	var lower := body.to_lower()
	for phrase_v in phrases:
		if lower.contains(String(phrase_v).to_lower()):
			return true
	return false


static func has_confirm_prompt(body: String) -> bool:
	## (y or n) 等の確認プロンプトは依頼開始の強い信号。
	return _contains_any(body, CONFIRM_PHRASES)


static func _content_of(body: String) -> String:
	## 話者・DM 前置きを落とした台詞／本文だけを返す。
	var t := body.strip_edges()
	if t.begins_with("/**/"):
		t = t.substr(4).strip_edges()
	if is_dm_line(t):
		t = t.substr(t.find(">") + 1).strip_edges()
	if not speaker_of(body).is_empty():
		var quote := t.find("「")
		var close := t.rfind("」")
		if quote >= 0 and close > quote:
			return t.substr(quote + 1, close - quote - 1).strip_edges()
		var gt := t.find(" > ")
		if gt > 0:
			return t.substr(gt + 3).strip_edges()
	return t.strip_edges().trim_prefix("『").trim_suffix("』") \
			.trim_prefix("「").trim_suffix("」").strip_edges()


static func _remaining_len(content: String, phrases: Array) -> int:
	## 定型句と句読点を落とした残りの長さ (「だけ」判定用)。
	var rest := content
	for phrase_v in phrases:
		rest = rest.replace(String(phrase_v), "")
	for mark in ["。", "、", "！", "？", "!", "?", "…", "・",
			" ", "　", "～", "~"]:
		rest = rest.replace(mark, "")
	return rest.length()


static func _has_clue(body: String) -> bool:
	return _contains_any(body, CLUE_PHRASES)


static func _has_guide(body: String) -> bool:
	## 募集・受付の案内。詳しくは／申し込みは／受付は等は
	## 行き先の手がかりと組み合わさった時だけ案内になる。
	if _contains_any(body, GUIDE_PHRASES):
		return true
	return _contains_any(body, ["詳しくは", "申し込みは",
			"お申し込みは", "応募は", "受付は",
			"問い合わせは"]) and _has_clue(body)


static func _has_keyword_instruction(body: String) -> bool:
	## 『開け』と声をかける／合言葉を言え等の発言指示。
	if body.contains("声をかけ") and (body.contains("『")
			or body.contains("「") or body.contains("ください")
			or body.contains("てみ")):
		return true
	if body.contains("合言葉") and _contains_any(body,
			["言え", "必要", "教えて", "覚え", "唱え"]):
		return true
	return false


static func _has_purpose(body: String) -> bool:
	return _contains_any(body, PURPOSE_PHRASES) \
			or _has_keyword_instruction(body)


static func _has_strong_request(body: String) -> bool:
	return _contains_any(body, STRONG_REQUEST_PHRASES) \
			or has_confirm_prompt(body)


static func _request_gate(body: String) -> bool:
	## DM／地の文の依頼ゲート: 強い依頼・汎用依頼とも
	## 行き先・相手・対象の手がかりが要る。切り出し表現
	## (頼みがある等) と確認プロンプトだけは単独で通す。
	if has_confirm_prompt(body):
		return true
	if _contains_any(body, REQUEST_OPENER_PHRASES):
		return true
	if (_contains_any(body, STRONG_REQUEST_PHRASES)
			or _contains_any(body, GENERIC_REQUEST_PHRASES)) \
			and _has_clue(body):
		return true
	# しましょう は目的・対象の手がかりと組み合わさる時だけ
	# (手に入れましょう・話を聞いてみましょうは PURPOSE 側)。
	if body.contains("ましょう") and (_has_clue(body)
			or _contains_any(body, ["探し", "集め", "倒し",
					"聞い", "話し", "尋ね", "受け取り"])):
		return true
	return false


static func _has_red_keyword_context(body: String) -> bool:
	## 赤文字が合言葉等のキーワード文脈かどうか。赤文字
	## 単独の通常 DM は候補にしない。
	return _contains_any(body, ["合言葉", "キーワード", "言葉は",
			"声をかけ", "言え", "唱え", "刻みが読めた",
			"「調べる」", "『調べる』"]) \
			or (body.contains("『") and _contains_any(body,
					["読めた", "刻み", "声をかけ", "言え",
							"唱え", "はず", "なければ"]))


static func _is_greeting_or_shop_only(body: String) -> bool:
	## 挨拶だけ・店案内だけ。実質的な会話が続く行や依頼・
	## 案内・目的提示のある行は対象にしない。
	if has_confirm_prompt(body) or _has_guide(body) \
			or _has_purpose(body) or _request_gate(body):
		return false
	var content := _content_of(body)
	if _contains_any(content, SHOP_PHRASES):
		return true
	if _contains_any(content, GREETING_PHRASES):
		return _remaining_len(content, GREETING_PHRASES) < 12
	return false


static func _is_negative_line(body: String) -> bool:
	return _is_greeting_or_shop_only(body)


static func _is_completion_line(body: String) -> bool:
	## 完了だけの行 (新規候補にせず既存へ統合可)。
	if has_confirm_prompt(body) or _has_guide(body) \
			or _has_purpose(body) or _request_gate(body):
		return false
	var content := _content_of(body)
	return _contains_any(content, COMPLETION_PHRASES) \
			and _remaining_len(content, COMPLETION_PHRASES) < 20


static func _is_operation_line(body: String) -> bool:
	return _contains_any(body, OPERATION_PHRASES)


static func _is_scenery_dm(body: String) -> bool:
	## DM 風景・遺体説明。話者のいる会話には適用しない。
	if not speaker_of(body).is_empty():
		return false
	var content := _content_of(body)
	if _contains_any(content, ["倒れている", "遺体", "死体",
			"書かれている", "刻まれている"]):
		return true
	for head_v in SCENERY_HEADS:
		var head := String(head_v)
		if content.begins_with(head) and _contains_any(content,
				["だ。", "である", "がある", "が見える",
						"が並んでいる", "は固く", "は閉ざ"]):
			return true
	return false


static func _is_dm_context_line(body: String) -> bool:
	## DM 文脈prefix・続き行として残してよい行か。DM 通常行・
	## 風景説明は直近候補へ混ぜない。
	if _is_noise_line(body) or _is_operation_line(body) \
			or _is_scenery_dm(body) or is_signboard_line(body):
		return false
	return _contains_any(body, ["張り紙を読んだ", "手紙を読んだ",
			"お知らせ", "告知", "案内", "『", "合言葉", "目的",
			"募集", "受付", "詳しくは"]) \
			or _has_guide(body) or _has_purpose(body) \
			or _request_gate(body) or has_confirm_prompt(body) \
			or _contains_any(body, ITEM_PATTERNS)


static func _is_signboard_context_speaker(body: String,
		opts: Dictionary, self_name: String) -> bool:
	## 呼び出し側が知っている看板オブジェ名の発言か。
	## 看板オブジェの名前は地名・店名等で話者名だけでは
	## 看板と分からないため、main が part (sign_* 等) /
	## default 0x81 のオブジェ名を opts で渡す。hi 直後に
	## 看板セルを向いている等の文脈 (signboard_context) では
	## 話者付き行を看板の発言として扱う。
	var speaker := speaker_of(body)
	if speaker.is_empty() or speaker == self_name:
		return false
	var speakers: Array = opts.get("signboard_speakers", []) \
			if opts.get("signboard_speakers") is Array else []
	if speaker in speakers:
		return true
	if bool(opts.get("signboard_context", false)):
		var players: Array = opts.get("players", []) \
				if opts.get("players") is Array else []
		return speaker not in players
	return false


func detect_score(channel: String, plain: String, raw: String,
		self_name: String, opts: Dictionary) -> int:
	## 判定の強さの目安。候補になる行は3以上、弱い語・
	## 赤文字単独・行動直後だけの DM は3未満に留める。
	var kind := detect_kind(channel, plain, raw, self_name, opts)
	if not kind.is_empty():
		return 4
	var body := plain.strip_edges()
	if channel != "log" or body.is_empty() \
			or _is_self_line(body, self_name) \
			or _is_player_chat(body, speaker_of(body), self_name, opts, raw) \
			or is_signboard_line(body) or _is_noise_line(body):
		return 0
	var score := 0
	if _contains_any(body, WEAK_PHRASES) \
			or _contains_any(body, WEAK_SIGNAL_PHRASES):
		score += 1
	if bool(opts.get("red", true)) and has_red_tag(raw):
		score += 1
	if bool(opts.get("action_recent", false)) \
			and not speaker_of(body).is_empty():
		score += 1
	return mini(score, 2)


func detect_kind(channel: String, plain: String, raw: String,
		self_name: String, opts: Dictionary) -> String:
	## 候補らしい行なら種別 ("dialogue" / "request" / "red" /
	## "item" / "dictionary" / "regexp" / "learned")、そうで
	## なければ ""。3原則 (2027-01-03 ユーザーまとめ):
	## (1) 看板は全て除外 (Board・看板オブジェ・看板本文窓。
	##     辞書・正規表現・赤文字・アイテム出現より優先)。
	## (2) ダイアログ (確認ポップアップ) は NPC 会話のみ
	##     (英字名は基本プレイヤーで、NPC と証明できる場合
	##     だけ例外)。
	## (3) DM メッセージは辞書で絞る (依頼・案内・目的提示・
	##     アイテム出現・確認プロンプト・赤キーワード等の
	##     語句辞書、ユーザー辞書、カスタム正規表現、学習の
	##     どれかに当たった時だけ候補。ただの DM 文・弱い語
	##     単独・赤文字単独は候補にせず、候補になっても
	##     ポップアップは出さない)。
	## 方針 (両クライアント共通):
	## - キャラ (NPC) 会話はダイアログ対象。依頼表現が無くても
	##   実質的な会話行は dialogue 候補 (action_recent 不要。
	##   素の名前 > 形式の chat_guard は維持)。挨拶だけ・
	##   店案内だけ・完了だけ・短い相槌は新規候補にしない。
	## - DM メッセージとヘッダ無し地の文は内容ゲートを通った
	##   時だけ候補: アイテム出現、募集・受付・詳しくは〜まで
	##   等の案内、心待ち・神託・求める等の目的提示、確認
	##   プロンプト、強い依頼＋手がかり、ユーザー辞書・
	##   カスタム正規表現、十分強い学習。弱い依頼語単独・
	##   汎用てほしい単独・赤文字単独・action_recent だけの
	##   通常 DM 地の文は候補にしない。
	## - ダメージ・戦闘・システム定型・移動中／転送中の転送
	##   DM・看板・プレイヤー発言は硬く除外する (辞書・
	##   正規表現・学習より先)。「DM > 張り紙を読んだ。『...』」は
	##   DM メッセージなので対象。
	if not bool(opts.get("detect", true)):
		return ""
	if channel != "log":
		return ""
	var body := plain.strip_edges()
	if body.is_empty() or body.length() < 4:
		return ""
	if _is_self_line(body, self_name):
		return ""
	var speaker := speaker_of(body)
	if _is_player_chat(body, speaker, self_name, opts, raw):
		return ""
	if is_signboard_line(body) \
			or _is_signboard_context_speaker(body, opts, self_name):
		return ""
	for prefix in ["DM > 接続", "DM > 切断", "DM > ログイン",
			"DM > ログアウト"]:
		if body.begins_with(prefix):
			return ""
	if _is_noise_line(body):
		return ""
	if bool(opts.get("request", true)):
		var lower := body.to_lower()
		for phrase_v in dictionary_phrases():
			if lower.contains(String(phrase_v).to_lower()):
				return "dictionary"
		for re in _custom_res:
			if re.search(body) != null:
				return "regexp"
	if bool(opts.get("item", true)) \
			and _contains_any(body, ITEM_PATTERNS):
		return "item"
	if _is_greeting_or_shop_only(body) or _is_completion_line(body):
		return ""
	if not speaker.is_empty():
		# NPC 会話: 種別は学習・依頼・案内・目的・赤
		# キーワードを優先し、残りの実質行を dialogue にする。
		if bool(opts.get("request", true)) \
				and learning_score_for(body, "") \
						>= LEARN_DETECT_SCORE:
			return "learned"
		if bool(opts.get("request", true)) and (has_confirm_prompt(body)
				or _has_guide(body) or _has_purpose(body)
				or _request_gate(body)
				or _contains_any(body, WEAK_PHRASES)):
			return "request"
		if bool(opts.get("red", true)) and has_red_tag(raw) \
				and (_has_red_keyword_context(body)
						or _content_of(body).length() >= 10):
			return "red"
		if bool(opts.get("request", true)) \
				and _content_of(body).length() >= 10:
			return "dialogue"
		return ""
	# DM／ヘッダ無し地の文: 内容ゲート必須。風景説明・
	# 操作説明はゲートを通っても候補にしない (辞書・
	# 正規表現・アイテムは上で処理済み)。
	if _is_operation_line(body):
		return ""
	if bool(opts.get("request", true)):
		if has_confirm_prompt(body) or _has_guide(body) \
				or _has_purpose(body) or _request_gate(body):
			return "request"
		# 弱信号 (はず・なければ・調べる等) はキーワード
		# 文脈と組み合わさった時だけ拾う。
		if _contains_any(body, WEAK_SIGNAL_PHRASES) \
				and _has_keyword_instruction(body):
			return "request"
		if learning_score_for(body, "") >= LEARN_DETECT_SCORE:
			return "learned"
	if bool(opts.get("red", true)) and has_red_tag(raw) \
			and _has_red_keyword_context(body) \
			and not _is_scenery_dm(body):
		return "red"
	return ""


func _push_context(body: String, speaker: String, now: int) -> void:
	_context.append({"text": body, "speaker": speaker, "msec": now})
	while _context.size() > CONTEXT_MAX_LINES:
		_context.pop_front()
	while not _context.is_empty() \
			and now - int((_context[0] as Dictionary)["msec"]) \
					> CONFIRM_WINDOW_MSEC:
		_context.pop_front()


func _prior_context(speaker: String, now: int) -> Array:
	## トリガー直前の同話者行 (DM トリガーなら DM / 地の文の
	## ヘッダ行) を古い順に返す。別の話者・看板・自分の発言で
	## 止まる (自分の y / n 応答は本文に入れないが、同話者の
	## 前後関係は切らない)。
	var out: Array = []
	var i := _context.size() - 1
	while i >= 0 and out.size() < CONTEXT_MAX_PRIOR:
		var item: Dictionary = _context[i]
		i -= 1
		if now - int(item["msec"]) > CONTEXT_WINDOW_MSEC:
			break
		var sp := String(item["speaker"])
		if sp in ["__self__", "__chat__"]:
			continue
		if not speaker.is_empty() and sp in ["", "__dm__",
				"__dm_normal__"]:
			# DM の地の文は同話者の前後関係を切らないが、
			# 本文prefixには入れない。
			continue
		if sp in ["__break__", "__dm_normal__"]:
			# ダメージ・システム・看板・DM通常行で文脈を切る。
			break
		if not speaker.is_empty():
			if sp != speaker:
				break
		else:
			# DM トリガー: 案内・目的等の DM 文脈行だけ前置き
			# (張り紙ヘッダ等)。DM通常行は混ぜない。
			if sp != "__dm__":
				break
		out.push_front(String(item["text"]))
	return out


func _prior_context_any(now: int) -> Array:
	## アイテム出現の遡及用: 直前の会話 (最後の話者の一連) を
	## 古い順に返す。トリガー表現が無かった会話でも、アイテム
	## 出現を信号に候補化できるようにする。
	var out: Array = []
	var group_speaker := ""
	var i := _context.size() - 1
	while i >= 0 and out.size() < CONTEXT_MAX_PRIOR:
		var item: Dictionary = _context[i]
		i -= 1
		if now - int(item["msec"]) > CONTEXT_WINDOW_MSEC:
			break
		var sp := String(item["speaker"])
		if sp in ["__self__", "__chat__"]:
			continue
		if sp in ["__break__", "__dm_normal__"]:
			# ダメージ・システム・DM通常行を遡及に混ぜない。
			break
		if sp != "__dm__":
			if group_speaker.is_empty():
				group_speaker = sp
			elif sp != group_speaker:
				break
		out.push_front(String(item["text"]))
	return out


static func _context_tag(body: String, speaker: String) -> String:
	if not speaker.is_empty():
		return speaker
	return "__dm__" if _is_dm_context_line(body) else "__dm_normal__"


static func _is_dm_continuation(body: String, recent: Dictionary) -> bool:
	## DM 続き行として直近 DM 候補へ統合してよい行か。
	## 張り紙案内の続き (詳しくは〜まで・引用の続き) は統合し、
	## DM通常行・風景説明は混ぜない。
	if _is_noise_line(body) or _is_operation_line(body) \
			or _is_scenery_dm(body) or is_signboard_line(body):
		return false
	var content := _content_of(body)
	if content.begins_with("『") or content.begins_with("「") \
			or _contains_any(content, ["詳しくは", "受付は",
					"申し込みは", "お申し込みは", "応募は",
					"問い合わせは", "場所は", "時間は", "連絡は"]):
		return true
	var recent_body := String(recent.get("body", ""))
	# 引用が閉じていない候補への続き行は、引用の終わりや
	# 字下げで続きと分かる行だけ同じ文章として扱う
	# (間に挟まった DM通常行・ダメージは混ぜない)。
	if recent_body.count("『") > recent_body.count("』") \
			or recent_body.count("「") > recent_body.count("」"):
		return content.ends_with("』") or content.ends_with("」") \
				or body.strip_edges().begins_with("DM > 　") \
				or body.begins_with("　")
	return false


func _recent_entry(now: int) -> Dictionary:
	## 追記統合先の既存エントリ参照 (候補 / active のみ)。
	## 却下 (削除済み)・done・時間切れは統合先にしない。
	var window := CONFIRM_WINDOW_MSEC if _last_awaiting_confirm \
			else CONTEXT_WINDOW_MSEC
	if _last_entry_id.is_empty() or _last_entry_msec < 0 \
			or now - _last_entry_msec > window:
		return {}
	var ref := _find_ref(_last_entry_id)
	if ref.is_empty():
		return {}
	var e: Dictionary = (ref[0]["entries"] as Array)[int(ref[1])]
	if String(e.get("status", "")) not in \
			[STATUS_CANDIDATE, STATUS_ACTIVE]:
		return {}
	return e


func _append_line_to_entry(entry: Dictionary, body: String,
		kind: String, speaker: String, now: int) -> Dictionary:
	## 既存候補 / active へ文脈行を追記統合する。同じ行が
	## 既にあれば重複させず回数だけ増やす。
	var lines: Array = []
	for line_v in String(entry.get("body", "")).split("\n"):
		lines.append(String(line_v).strip_edges())
	if body in lines:
		entry["count"] = int(entry.get("count", 1)) + 1
	else:
		entry["body"] = normalize_body(
				String(entry.get("body", "")) + "\n" + body)
		entry["hash"] = body_hash(String(entry["body"]))
		var features: Array = entry.get("features", []) \
				if entry.get("features") is Array else []
		for f in extract_features(body, kind):
			if f not in features:
				features.append(f)
		entry["features"] = features
	entry["updated"] = now_stamp()
	entry["area"] = _area
	_last_entry_id = String(entry.get("id", ""))
	_last_entry_msec = now
	_last_awaiting_confirm = has_confirm_prompt(body)
	if not speaker.is_empty():
		_last_entry_speaker = speaker
	save()
	return {"result": "merged", "kind": kind,
			"entry": entry.duplicate()}


func _entry_containing_line(body: String) -> Dictionary:
	## 本文の1行として既に含むエントリ参照 (候補 / active /
	## done)。無ければ {}。
	for e_v in _world_bundle().get("entries", []):
		var e: Dictionary = e_v
		for line_v in String(e.get("body", "")).split("\n"):
			if String(line_v).strip_edges() == body:
				return e
	return {}


func _is_rejected_line(body: String) -> bool:
	for r_v in _world_bundle().get("rejected", []):
		var rejected_body := String((r_v as Dictionary).get("body", ""))
		for line_v in rejected_body.split("\n"):
			if String(line_v).strip_edges() == body:
				return true
	return false


func _after_self_answer(now: int) -> bool:
	## 直前が自分の短い回答 (メニュー番号・y/n 等) か。
	## その直後の素の「名前 > 本文」は NPC の応答とみなす
	## (「Master NEO > 3」→「ギルド係員 > …」実例)。
	if _context.is_empty():
		return false
	var last: Dictionary = _context[_context.size() - 1]
	if String(last.get("speaker", "")) != "__self__" \
			or now - int(last.get("msec", 0)) > CONTEXT_WINDOW_MSEC:
		return false
	var answer := _content_of(String(last.get("text", ""))) \
			.strip_edges().to_lower()
	if answer in ["y", "n", "yes", "no", "はい", "いいえ"]:
		return true
	var re := RegEx.new()
	return re.compile("^[0-9]+$") == OK \
			and re.search(answer) != null


func ingest_line(channel: String, plain: String, raw: String,
		self_name: String, opts: Dictionary,
		now_msec: int = -1) -> Dictionary:
	## 受信行を候補として取り込む。戻り値:
	## {result: added|merged|rejected|exists|none|suppressed|
	##  learned_reject, kind, entry, popup}。確認ポップアップは
	## NPC 会話由来の added の時だけ (popup=true。2027-01-03
	## ユーザー指示「NPCだけ限定」)。DM 由来候補 (張り紙案内・
	## アイテム出現・DM 目的提示等) は popup=false で、候補と
	## してバッジ／窓に静かに溜める。merged は既存候補への文脈
	## 追記 (表示中ポップアップ本文の更新用に entry を返す)。
	var now := now_msec if now_msec >= 0 else Time.get_ticks_msec()
	var body := plain.strip_edges()
	if body.is_empty():
		return {"result": "none", "kind": "", "entry": {}}
	# Board ブロックは最優先で一括除外する (バースト・洪水
	# 抑制、チャット判定、赤文字、辞書・正規表現・学習、
	# アイテム出現・張り紙案内の例外より先)。開始行が抑制中
	# に届いてもブロックを開き、本文・一覧行まで全行落とす。
	# クエスト・ボス・ください等の語があっても拾わない。
	if is_board_end_line(body):
		# ---- Items ---- で Board は終わり。アイテム一覧は
		# 通常の看板窓で落とす。
		_clear_context()
		_signboard_body_until_msec = now + SIGNBOARD_BODY_WINDOW_MSEC
		_push_context(body, "__break__", now)
		return {"result": "none", "kind": "", "entry": {}}
	if is_board_structural_line(body) \
			or now <= _board_block_until_msec:
		# 構造行と素の本文行は窓を延ばす。話者付き・DM > の
		# 行 (本文内の引用発言等) も窓内なら落とすが、Board
		# 終了後の会話を延々と飲み込まないよう窓は延ばさない。
		if is_board_structural_line(body) \
				or (speaker_of(body).is_empty()
						and not is_dm_line(body)):
			_board_block_until_msec = \
					now + BOARD_BLOCK_WINDOW_MSEC
		_clear_context(true)
		_push_context(body, "__break__", now)
		return {"result": "none", "kind": "", "entry": {}}
	# 看板由来行も抑制より先に窓を開く (ヘッダだけ抑制で
	# 消えると本文が漏れる)。表現があっても候補にも文脈に
	# もしない。赤文字が一部あっても看板では除外が優先する
	# (ギルド係員のような NPC 会話の赤文字とは区別する)。
	if is_signboard_line(body) \
			or _is_signboard_context_speaker(body, opts, self_name):
		_clear_context(true)
		_signboard_body_until_msec = now + SIGNBOARD_BODY_WINDOW_MSEC
		_push_context(body, "__break__", now)
		return {"result": "none", "kind": "", "entry": {}}
	_recent_line_msecs.append(now)
	while not _recent_line_msecs.is_empty() \
			and now - int(_recent_line_msecs[0]) > FLOOD_WINDOW_MSEC:
		_recent_line_msecs.pop_front()
	if _recent_line_msecs.size() > FLOOD_LINE_LIMIT:
		_flood_until_msec = now + FLOOD_SUPPRESS_MSEC
	if now < _burst_until_msec or now < _flood_until_msec:
		return {"result": "suppressed", "kind": "", "entry": {}}
	# 自分の発言 (y 応答など) は本文に入れない。同話者の
	# 前後関係だけ保つため目印としてバッファに残す。
	if channel == "talk" or _is_self_line(body, self_name):
		if _is_self_line(body, self_name):
			_push_context(body, "__self__", now)
		return {"result": "none", "kind": "", "entry": {}}
	if channel != "log":
		return {"result": "none", "kind": "", "entry": {}}
	var effective_opts := opts
	if _is_player_chat(body, speaker_of(body), self_name, opts, raw):
		# 自分の数字・y/n 回答の直後、または直近候補と同じ
		# 話者の続き行は NPC 応答とみなして通す (対象は
		# 未知話者の素の名前 > 行だけ。形式・名簿で確定する
		# プレイヤー発言は通さない: 通常発言の空コメント・
		# priv / 大声 / エリア / party の括弧形式・名簿の人・
		# 自分は、回答直後でも人の会話として除外する)。
		var speaker0 := speaker_of(body)
		var unknown_speaker := not speaker0.is_empty() \
				and _is_bare_speaker_gt(body) \
				and not _is_hard_player_chat(body, speaker0,
						self_name, opts, raw)
		if unknown_speaker and (_after_self_answer(now)
				or (speaker0 == _last_entry_speaker
						and not _recent_entry(now).is_empty())):
			effective_opts = opts.duplicate()
			effective_opts["hi_recent"] = true
		else:
			# プレイヤーチャットは候補にも文脈本文にも
			# 入れない (同話者 NPC の前後関係は切らない)。
			_push_context(body, "__chat__", now)
			return {"result": "none", "kind": "", "entry": {}}
	if now <= _signboard_body_until_msec \
			and not _contains_any(body, ITEM_PATTERNS) \
			and not body.contains("張り紙を読んだ") \
			and not body.contains("貼り紙を読んだ"):
		# 看板ヘッダ (---- Board ---- 等) 以降の本文行。
		# DM / 地の文は窓を延ばし、素の名前 > 行 (掲示の
		# 署名行等) も窓内なら落とすが窓は延ばさない。
		# アイテム出現と DM 張り紙案内は看板本文にしない。
		if speaker_of(body).is_empty():
			_signboard_body_until_msec = \
					now + SIGNBOARD_BODY_WINDOW_MSEC
		_push_context(body, "__break__", now)
		return {"result": "none", "kind": "", "entry": {}}
	if is_transfer_line(body):
		# 移動中・転送中の DM は候補にせず、直前候補への
		# 続き行統合も、移動先の行への文脈prefix・遡及
		# 統合もしないよう、文脈バッファと統合窓を切る。
		_clear_context()
		_push_context(body, "__break__", now)
		return {"result": "none", "kind": "", "entry": {}}
	if _is_noise_line(body):
		# ダメージ・戦闘・システム定型は候補にも統合にも
		# 文脈にも入れず、文脈の前後関係も切る。
		_push_context(body, "__break__", now)
		return {"result": "none", "kind": "", "entry": {}}
	var speaker := speaker_of(body)
	var ctx_speaker := _context_tag(body, speaker)
	var kind := detect_kind(channel, plain, raw, self_name,
			effective_opts)
	if kind.is_empty() and _is_completion_line(body):
		# 完了だけの文面は新規候補にせず、同じ話者 (DM なら
		# 直近 DM 候補) の既存メモへ手がかりとして付ける。
		var target := _recent_entry(now)
		if target.is_empty() or _last_entry_speaker != speaker:
			target = {}
			if not speaker.is_empty():
				for e_v in _world_bundle().get("entries", []):
					var e: Dictionary = e_v
					if String(e.get("status", "")) == STATUS_ACTIVE \
							and String(e.get("speaker", "")) == speaker:
						target = e
		_push_context(body, ctx_speaker, now)
		if not target.is_empty():
			return _append_line_to_entry(target, body,
					"completion", speaker, now)
		return {"result": "none", "kind": "", "entry": {}}
	var recent := _recent_entry(now)
	var same_speaker := not speaker.is_empty() \
			and speaker == _last_entry_speaker
	if is_english_speaker_name(speaker) \
			and not _is_proven_npc_speaker(body, speaker, effective_opts) \
			and not (same_speaker and not recent.is_empty()):
		# 英字名の未証明話者はプレイヤー扱い。自分の回答直後の
		# 通し道 (ギルド係員用) でも候補・統合・文脈に入れない。
		# 証明済み NPC 候補の続き行だけは統合を許す。
		_push_context(body, "__chat__", now)
		return {"result": "none", "kind": "", "entry": {}}
	var dm_merge := speaker.is_empty() \
			and _last_entry_speaker.is_empty() \
			and not recent.is_empty() \
			and (kind != "" or _is_dm_continuation(body, recent))
	if not recent.is_empty() and (same_speaker or kind == "item"
			or dm_merge):
		# 同じ NPC 会話の続き・アイテム出現・張り紙案内の
		# DM 続き行は別候補にせず同じ候補へ統合する。
		# DM通常行は直近候補へ混ぜない。
		_push_context(body, ctx_speaker, now)
		return _append_line_to_entry(recent, body,
				kind if not kind.is_empty() else "context",
				speaker, now)
	if kind.is_empty():
		# トリガーでない行は次のトリガーの文脈として残す。
		# 同話者の続き行は上の統合で処理済み。
		_push_context(body, ctx_speaker, now)
		return {"result": "none", "kind": "", "entry": {}}
	if learning_score_for(body, kind) <= LEARN_SUPPRESS_SCORE:
		_push_context(body, ctx_speaker, now)
		return {"result": "learned_reject", "kind": kind, "entry": {}}
	if _is_rejected_line(body):
		_push_context(body, ctx_speaker, now)
		return {"result": "rejected", "kind": kind, "entry": {}}
	var containing := _entry_containing_line(body)
	if not containing.is_empty():
		_push_context(body, ctx_speaker, now)
		if String(containing.get("status", "")) == STATUS_DONE:
			return {"result": "exists", "kind": kind,
					"entry": containing.duplicate()}
		# 既にメモにある文面の再来 (周回) は、その active /
		# 候補を追記先にして続き行を統合できるようにする。
		return _append_line_to_entry(containing, body, kind,
				speaker, now)
	# 新規候補: 直前の同話者行・DM ヘッダ等を文脈として含める。
	# アイテム出現は遡及信号として直前の会話ごと候補化する。
	var prior := _prior_context_any(now) if kind == "item" \
			else _prior_context(speaker, now)
	_push_context(body, ctx_speaker, now)
	var full_body := body
	if not prior.is_empty():
		prior.append(body)
		full_body = "\n".join(PackedStringArray(prior))
	var result := add_candidate(full_body, kind, make_title(body),
			speaker)
	if String(result.get("result", "")) in ["added", "merged"]:
		var entry: Dictionary = result.get("entry", {})
		_last_entry_id = String(entry.get("id", ""))
		_last_entry_msec = now
		_last_entry_speaker = speaker
		_last_awaiting_confirm = has_confirm_prompt(body)
	return result


func add_candidate(body: String, kind: String, title: String = "",
		speaker: String = "") -> Dictionary:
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
	var entry := _make_entry(clean, title, STATUS_CANDIDATE, kind)
	entry["features"] = extract_features(clean, kind)
	entry["speaker"] = speaker
	entry["detect_kind"] = kind
	# ポップアップは NPC 会話 (話者のいる候補) だけ。話者の
	# 無い DM 由来候補はバッジ／窓に静かに溜める。
	entry["popup"] = not speaker.is_empty()
	(bundle["entries"] as Array).append(entry)
	_prune_candidates(bundle)
	save()
	return {"result": "added", "kind": kind,
			"popup": bool(entry["popup"]),
			"entry": entry.duplicate()}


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
