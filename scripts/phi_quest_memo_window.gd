class_name PhiQuestMemoWindow
extends Window
## クエストメモの窓。鑑定リスト窓と同じ作り (左一覧＋右詳細)。
## 一覧は 進行中 / 候補 / 完了 の切替＋検索、右で見出し・本文・
## 自由メモを編集できる。候補は採用 / 却下、メモは完了 / 再開 /
## 削除 / 複製 / 今の目的に設定。書き出し / 読み込み (JSON) と、
## 候補検出・今の目的表示・確認ポップアップの ON/OFF もここに
## 置く (設定の保存は呼び出し側 = main がコールバックで受ける)。
## データは PhiQuestMemo を直接読み書きする。

var title_font: Font = null
var title_size := 20

var _store: PhiQuestMemo = null
var _owner_name := ""
var _settings: Dictionary = {}
var _on_changed := Callable()
var _on_settings := Callable()

var _title_label: Label
var _owner_label: Label
var _search_edit: LineEdit
var _filter_buttons: Dictionary = {}
var _filter := PhiQuestMemo.STATUS_ACTIVE
var _all_worlds_check: CheckBox
var _list: ItemList
var _shown: Array = []
var _selected_id := ""
var _title_edit: LineEdit
var _body_edit: TextEdit
var _note_edit: TextEdit
var _meta_label: Label
var _count_label: Label
var _status_label: Label
var _buttons: Dictionary = {}
var _setting_checks: Dictionary = {}
var _loading := false
var _dirty := false
var _self_speech_edit: LineEdit
var _dictionary_edit: LineEdit
var _dictionary_list: ItemList
var _learning_label: Label
var _import_dialog: FileDialog
var _export_dialog: FileDialog

const FILTER_LABELS := {
	PhiQuestMemo.STATUS_ACTIVE: "進行中",
	PhiQuestMemo.STATUS_CANDIDATE: "候補",
	PhiQuestMemo.STATUS_DONE: "完了",
	"": "全部",
}
const SETTING_LABELS := {
	"detect": "候補を自動検出",
	"red": "赤文字",
	"item": "アイテム出現",
	"request": "依頼の言い回し",
	"popup": "NPC会話の認識時に確認ポップアップ",
	"objective": "今の目的を1行表示",
}


func _init() -> void:
	title = ""
	visible = false
	_build()


func bind(store: PhiQuestMemo, owner_name: String,
		settings: Dictionary, on_changed: Callable,
		on_settings: Callable) -> void:
	_save_if_dirty()
	_store = store
	_owner_name = owner_name
	_settings = settings.duplicate()
	_on_changed = on_changed
	_on_settings = on_settings
	for key_v in _setting_checks.keys():
		var key := String(key_v)
		(_setting_checks[key] as CheckBox).set_pressed_no_signal(
				bool(_settings.get(key, true)))
	refresh()


func set_filter(status: String) -> void:
	_filter = status
	refresh()


func filter_status() -> String:
	return _filter


func shown_count() -> int:
	return _list.item_count


func selected_id() -> String:
	return _selected_id


func select_entry(entry_id: String) -> void:
	_selected_id = entry_id
	refresh()


func refresh() -> void:
	if _store == null:
		return
	_owner_label.text = "キャラクター: %s" % (
			_owner_name if not _owner_name.is_empty() else "(未接続)")
	for key_v in _filter_buttons.keys():
		(_filter_buttons[key_v] as Button).button_pressed = \
				String(key_v) == _filter
	var query := _search_edit.text.strip_edges().to_lower()
	_shown = []
	for e_v in _store.entries(_all_worlds_check.button_pressed, _filter):
		var e: Dictionary = e_v
		if not query.is_empty() and not _matches(e, query):
			continue
		_shown.append(e)
	_list.clear()
	var keep_index := -1
	for i in _shown.size():
		var e: Dictionary = _shown[i]
		var mark := ""
		if bool(e.get("pinned", false)):
			mark = "★ "
		elif String(e.get("status", "")) == PhiQuestMemo.STATUS_CANDIDATE:
			mark = "? "
		elif String(e.get("status", "")) == PhiQuestMemo.STATUS_DONE:
			mark = "済 "
		var idx := _list.add_item(mark + String(e.get("title", "")))
		_list.set_item_metadata(idx, i)
		if String(e.get("id", "")) == _selected_id:
			keep_index = idx
	_refresh_dictionary_ui()
	var counts := _store.counts(_all_worlds_check.button_pressed)
	_count_label.text = "進行中 %d / 候補 %d / 完了 %d" % [
		int(counts.get(PhiQuestMemo.STATUS_ACTIVE, 0)),
		int(counts.get(PhiQuestMemo.STATUS_CANDIDATE, 0)),
		int(counts.get(PhiQuestMemo.STATUS_DONE, 0))]
	if keep_index >= 0:
		_list.select(keep_index)
		_show_detail(keep_index)
	elif _list.item_count > 0:
		_list.select(0)
		_show_detail(0)
	else:
		_selected_id = ""
		_show_detail(-1)


func _matches(e: Dictionary, query: String) -> bool:
	for key in ["title", "body", "note", "world", "area", "speaker"]:
		if String(e.get(key, "")).to_lower().contains(query):
			return true
	return false


func _selected_entry() -> Dictionary:
	for e_v in _shown:
		if String((e_v as Dictionary).get("id", "")) == _selected_id:
			return e_v
	return {}


func _show_detail(list_index: int) -> void:
	_loading = true
	_dirty = false
	if list_index < 0 or list_index >= _shown.size():
		_selected_id = ""
		_title_edit.text = ""
		_body_edit.text = ""
		_note_edit.text = ""
		_meta_label.text = ""
	else:
		var e: Dictionary = _shown[list_index]
		_selected_id = String(e.get("id", ""))
		_title_edit.text = String(e.get("title", ""))
		_body_edit.text = String(e.get("body", ""))
		_note_edit.text = String(e.get("note", ""))
		var place := String(e.get("world", ""))
		if not String(e.get("area", "")).is_empty():
			place += " / " + String(e.get("area", ""))
		var status_text: String = {
			PhiQuestMemo.STATUS_ACTIVE: "進行中",
			PhiQuestMemo.STATUS_CANDIDATE: "候補 (未採用)",
			PhiQuestMemo.STATUS_DONE: "完了",
		}.get(String(e.get("status", "")), "")
		_meta_label.text = "%s　場所: %s　作成: %s　更新: %s%s" % [
			status_text,
			place if not place.is_empty() else "(記録なし)",
			String(e.get("created", "")), String(e.get("updated", "")),
			"　★今の目的" if bool(e.get("pinned", false)) else ""]
	_loading = false
	_update_buttons()


func _update_buttons() -> void:
	var e := _selected_entry()
	var has := not e.is_empty()
	var status := String(e.get("status", ""))
	var states := {
		"save": has,
		"adopt": has and status == PhiQuestMemo.STATUS_CANDIDATE,
		"reject": has and status == PhiQuestMemo.STATUS_CANDIDATE,
		"done": has and status == PhiQuestMemo.STATUS_ACTIVE,
		"reopen": has and status == PhiQuestMemo.STATUS_DONE,
		"pin": has and status == PhiQuestMemo.STATUS_ACTIVE,
		"duplicate": has and status != PhiQuestMemo.STATUS_CANDIDATE,
		"delete": has,
	}
	for key_v in states.keys():
		(_buttons[key_v] as Button).disabled = not bool(states[key_v])
	(_buttons["pin"] as Button).text = "今の目的を外す" \
			if has and bool(e.get("pinned", false)) else "今の目的に設定"
	_title_edit.editable = has
	_body_edit.editable = has
	_note_edit.editable = has


func _changed(message: String = "") -> void:
	if not message.is_empty():
		_status_label.text = message
	refresh()
	if _on_changed.is_valid():
		_on_changed.call()


func _save_if_dirty() -> void:
	if not _dirty or _store == null or _selected_id.is_empty():
		return
	_store.update_entry(_selected_id, {
		"title": _title_edit.text, "body": _body_edit.text,
		"note": _note_edit.text})
	_dirty = false


func show_viewer() -> void:
	if title_font != null:
		_title_label.add_theme_font_override("font", title_font)
		_title_label.add_theme_font_size_override("font_size", title_size)
	refresh()
	if visible:
		grab_focus()
		return
	popup_centered(UiStyle.fit_popup_size(Vector2i(920, 780),
			get_tree().root.size))


func _refresh_dictionary_ui() -> void:
	if _dictionary_list == null or _store == null:
		return
	_dictionary_list.clear()
	for phrase_v in _store.dictionary_phrases():
		_dictionary_list.add_item(String(phrase_v))
	var s := _store.learning_summary()
	_learning_label.text = "学習: 採用 %d / 却下 %d / 特徴 %d / ユーザー辞書 %d 語" % [
		int(s["adopted"]), int(s["rejected"]),
		int(s["features"]), int(s["dictionary"])]


func _on_add_self_speech_pressed() -> void:
	if _store == null:
		return
	var text := _self_speech_edit.text.strip_edges()
	if text.is_empty():
		_status_label.text = "登録する発言文面を入力してください"
		return
	_save_if_dirty()
	var entry := _store.add_self_speech(text)
	if entry.is_empty():
		_status_label.text = "発言を登録できませんでした"
		return
	_self_speech_edit.text = ""
	_filter = PhiQuestMemo.STATUS_ACTIVE
	_selected_id = String(entry.get("id", ""))
	_changed("自分の発言としてクエストメモに登録しました")


func _on_add_dictionary_pressed() -> void:
	if _store == null:
		return
	var phrase := _dictionary_edit.text.strip_edges()
	if _store.add_dictionary_phrase(phrase):
		_dictionary_edit.text = ""
		_changed("ユーザー辞書に追加しました: " + phrase)
	else:
		_status_label.text = "辞書に追加できませんでした (2文字以上・重複なし・上限200語)"


func _on_remove_dictionary_pressed() -> void:
	if _store == null:
		return
	var phrase := _dictionary_edit.text.strip_edges()
	var selected := _dictionary_list.get_selected_items()
	if phrase.is_empty() and not selected.is_empty():
		phrase = _dictionary_list.get_item_text(selected[0])
	if _store.remove_dictionary_phrase(phrase):
		_dictionary_edit.text = ""
		_changed("ユーザー辞書から削除しました: " + phrase)
	else:
		_status_label.text = "削除する辞書の語句を選んでください"


func _on_reset_learning_pressed() -> void:
	if _store == null:
		return
	_store.reset_learning()
	_changed("学習をリセットしました (辞書と却下文面の記憶は残ります)")


func _build() -> void:
	var frame := UiStyle.window_frame()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(frame)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	frame.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	box.add_child(UiStyle.title_band(head))
	_title_label = Label.new()
	_title_label.text = "クエストメモ"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_title_label)
	var close_button := Button.new()
	close_button.text = "×"
	close_button.focus_mode = Control.FOCUS_NONE
	UiStyle.apply_metal_button(close_button)
	close_button.pressed.connect(func() -> void:
		_save_if_dirty()
		hide()
		if _on_changed.is_valid():
			_on_changed.call())
	head.add_child(close_button)
	PhiWindowDrag.attach(head, self)
	_owner_label = Label.new()
	box.add_child(_owner_label)
	# 絞り込み行: 状態切替 + 検索 + 他の世界
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 4)
	box.add_child(filter_row)
	for status_v in [PhiQuestMemo.STATUS_ACTIVE,
			PhiQuestMemo.STATUS_CANDIDATE, PhiQuestMemo.STATUS_DONE, ""]:
		var status := String(status_v)
		var b := Button.new()
		b.text = String(FILTER_LABELS[status])
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		UiStyle.apply_metal_button(b)
		b.pressed.connect(func() -> void:
			_save_if_dirty()
			set_filter(status))
		filter_row.add_child(b)
		_filter_buttons[status] = b
	_search_edit = LineEdit.new()
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_edit.placeholder_text = "検索 (見出し・本文・話し手・場所)"
	_search_edit.text_changed.connect(func(_t: String) -> void: refresh())
	filter_row.add_child(_search_edit)
	_all_worlds_check = CheckBox.new()
	_all_worlds_check.text = "他の世界のメモも表示"
	_all_worlds_check.focus_mode = Control.FOCUS_NONE
	_all_worlds_check.toggled.connect(func(_on: bool) -> void: refresh())
	filter_row.add_child(_all_worlds_check)
	# 一覧 + 詳細
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 8)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(cols)
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(260, 0)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(func(index: int) -> void:
		_save_if_dirty()
		_show_detail(index))
	cols.add_child(_list)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	_meta_label = Label.new()
	_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_meta_label)
	_title_edit = LineEdit.new()
	_title_edit.placeholder_text = "見出し"
	_title_edit.text_changed.connect(func(_t: String) -> void:
		if not _loading:
			_dirty = true)
	right.add_child(_title_edit)
	var body_label := Label.new()
	body_label.text = "本文 (取り込んだログ行・手書き)"
	right.add_child(body_label)
	_body_edit = TextEdit.new()
	_body_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_body_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_edit.placeholder_text = "次に何をするか、依頼の文面などを書けます"
	_body_edit.text_changed.connect(func() -> void:
		if not _loading:
			_dirty = true)
	right.add_child(_body_edit)
	var note_label := Label.new()
	note_label.text = "自由メモ"
	right.add_child(note_label)
	_note_edit = TextEdit.new()
	_note_edit.custom_minimum_size = Vector2(0, 56)
	_note_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_note_edit.text_changed.connect(func() -> void:
		if not _loading:
			_dirty = true)
	right.add_child(_note_edit)
	# 操作行
	var ops := HFlowContainer.new()
	ops.add_theme_constant_override("separation", 4)
	box.add_child(ops)
	_add_button(ops, "new", "新規作成 (手書き)", func() -> void:
		if _store == null:
			return
		_save_if_dirty()
		var entry := _store.add_manual("新しいクエストメモ",
				"新しいクエストメモ")
		_filter = PhiQuestMemo.STATUS_ACTIVE
		_selected_id = String(entry.get("id", ""))
		_changed("手書きメモを作りました。本文を書き換えて保存してください")
		_body_edit.grab_focus()
		_body_edit.select_all())
	_add_button(ops, "save", "保存", func() -> void:
		_dirty = true
		_save_if_dirty()
		_changed("保存しました"))
	_add_button(ops, "adopt", "候補を採用", func() -> void:
		_save_if_dirty()
		if _store.adopt(_selected_id):
			_filter = PhiQuestMemo.STATUS_ACTIVE
			_changed("候補をクエストメモに入れました"))
	_add_button(ops, "reject", "候補を却下", func() -> void:
		if _store.reject(_selected_id):
			_selected_id = ""
			_changed("候補を却下しました。同じ文面は再び候補にしません"))
	_add_button(ops, "pin", "今の目的に設定", func() -> void:
		var e := _selected_entry()
		if _store.set_pinned(_selected_id,
				not bool(e.get("pinned", false))):
			_changed())
	_add_button(ops, "done", "完了にする", func() -> void:
		_save_if_dirty()
		if _store.set_status(_selected_id, PhiQuestMemo.STATUS_DONE):
			_changed("完了へ移しました (消えません。再開・複製できます)"))
	_add_button(ops, "reopen", "再開する", func() -> void:
		if _store.set_status(_selected_id, PhiQuestMemo.STATUS_ACTIVE):
			_filter = PhiQuestMemo.STATUS_ACTIVE
			_changed("進行中へ戻しました"))
	_add_button(ops, "duplicate", "複製", func() -> void:
		_save_if_dirty()
		var copy := _store.duplicate_entry(_selected_id)
		if not copy.is_empty():
			_filter = PhiQuestMemo.STATUS_ACTIVE
			_selected_id = String(copy.get("id", ""))
			_changed("複製しました (進行中)"))
	_add_button(ops, "delete", "削除", func() -> void:
		if _store.remove_entry(_selected_id):
			_selected_id = ""
			_changed("削除しました"))
	# 設定行
	var settings_row := HFlowContainer.new()
	settings_row.add_theme_constant_override("separation", 8)
	box.add_child(settings_row)
	for key_v in ["detect", "red", "item", "request", "popup", "objective"]:
		var key := String(key_v)
		var check := CheckBox.new()
		check.text = String(SETTING_LABELS[key])
		check.button_pressed = true
		check.focus_mode = Control.FOCUS_NONE
		check.toggled.connect(func(on: bool) -> void:
			_settings[key] = on
			if _on_settings.is_valid():
				_on_settings.call(_settings.duplicate()))
		settings_row.add_child(check)
		_setting_checks[key] = check
	var self_row := HBoxContainer.new()
	self_row.add_theme_constant_override("separation", 4)
	box.add_child(self_row)
	_self_speech_edit = LineEdit.new()
	_self_speech_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_self_speech_edit.placeholder_text = "自分の発言・追加したい文面 (例: 次は洞窟の奥へ行く)"
	_self_speech_edit.text_submitted.connect(
			func(_t: String) -> void: _on_add_self_speech_pressed())
	self_row.add_child(_self_speech_edit)
	_add_button(self_row, "add_self_speech", "発言を追加登録",
			_on_add_self_speech_pressed)
	var dict_row := HBoxContainer.new()
	dict_row.add_theme_constant_override("separation", 4)
	box.add_child(dict_row)
	_dictionary_edit = LineEdit.new()
	_dictionary_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dictionary_edit.placeholder_text = "辞書に追加する語句 (部分一致。例: 合言葉は)"
	_dictionary_edit.tooltip_text = "この語句を含む受信行を候補にします。正規表現は QuestMemoRegexp.ini で追加できます"
	_dictionary_edit.text_submitted.connect(
			func(_t: String) -> void: _on_add_dictionary_pressed())
	dict_row.add_child(_dictionary_edit)
	_add_button(dict_row, "add_dictionary", "辞書に追加",
			_on_add_dictionary_pressed)
	_add_button(dict_row, "remove_dictionary", "辞書から削除",
			_on_remove_dictionary_pressed)
	_dictionary_list = ItemList.new()
	_dictionary_list.custom_minimum_size = Vector2(0, 44)
	_dictionary_list.item_selected.connect(func(index: int) -> void:
		_dictionary_edit.text = _dictionary_list.get_item_text(index))
	box.add_child(_dictionary_list)
	var learn_row := HBoxContainer.new()
	learn_row.add_theme_constant_override("separation", 4)
	box.add_child(learn_row)
	_learning_label = Label.new()
	_learning_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_learning_label.tooltip_text = "候補の採用・却下で話し手と言い回しの重みを学習し、似た行の候補化を強めたり弱めたりします"
	learn_row.add_child(_learning_label)
	_add_button(learn_row, "reset_learning", "学習をリセット",
			_on_reset_learning_pressed)
	# 書き出し / 読み込み行
	var io_row := HBoxContainer.new()
	io_row.add_theme_constant_override("separation", 4)
	box.add_child(io_row)
	_count_label = Label.new()
	_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	io_row.add_child(_count_label)
	_add_button(io_row, "export", "書き出し (JSON)", _on_export_pressed)
	_add_button(io_row, "import", "読み込み (JSON)", _on_import_pressed)
	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status_label)


func _add_button(parent: Container, key: String, text: String,
		handler: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	UiStyle.apply_metal_button(b)
	b.pressed.connect(handler)
	parent.add_child(b)
	_buttons[key] = b
	return b


func _make_dialog(mode: FileDialog.FileMode, title_text: String) -> FileDialog:
	var d := FileDialog.new()
	d.file_mode = mode
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.title = title_text
	d.transparent = true
	d.filters = PackedStringArray(
			["*.json ; クエストメモ (JSON、ログ原文を含みます)"])
	add_child(d)
	return d


func _on_export_pressed() -> void:
	_save_if_dirty()
	if _export_dialog == null:
		_export_dialog = _make_dialog(FileDialog.FILE_MODE_SAVE_FILE,
				"クエストメモを書き出し")
		_export_dialog.file_selected.connect(func(path: String) -> void:
			var r := _store.export_to_file(path)
			_status_label.text = "書き出しました: %d 件 (%s)" % [
					int(r.get("written", 0)), path] \
					if bool(r.get("ok", false)) \
					else String(r.get("error", "書き出しに失敗しました")))
	_export_dialog.current_file = "クエストメモ.json"
	_export_dialog.popup_centered(Vector2i(760, 520))


func _on_import_pressed() -> void:
	_save_if_dirty()
	if _import_dialog == null:
		_import_dialog = _make_dialog(FileDialog.FILE_MODE_OPEN_FILE,
				"クエストメモを読み込み")
		_import_dialog.file_selected.connect(func(path: String) -> void:
			var stats := _store.import_from_file(path)
			if bool(stats.get("ok", false)):
				_changed("読み込み: 追加 %d / 更新 %d / 重複 %d / 除外 %d" % [
					int(stats.get("added", 0)), int(stats.get("updated", 0)),
					int(stats.get("duplicates", 0)),
					int(stats.get("skipped", 0))])
			else:
				_status_label.text = String(
						stats.get("error", "読み込みに失敗しました")))
	_import_dialog.popup_centered(Vector2i(760, 520))
