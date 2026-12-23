class_name PhiChipViewer
extends Window
## マップチップ確認モード (ツール)。マップセットのシートを
## 指数と対応文字つきで一覧する。アイテムシートも選べる。
##
## テーマと transparent は生成側 (main) が当てる。

var title_font: Font = null
var title_size := 20
var body_font: Font = null

var _title_label: Label = null
var _picker: OptionButton = null
var _view: SheetView = null
var _assets: GameAssets = null
var _mapsets: Array[String] = []
var builder: Callable = Callable()
var _viewport: SubViewport = null
var _container: SubViewportContainer = null
var _scroll: ScrollContainer = null
var _preview_root: Node3D = null
var _info: Label = null


class SheetView:
	extends Control
	## シートを拡大して描き、各セルに番号と対応文字を重ねる。
	var texture: Texture2D = null
	var cell := Vector2i(32, 48)
	var cols := 16
	var labels: Array = [] # index -> String (2行目に出す文字)
	var font: Font = null
	var scale_factor := 2

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func set_sheet(p_texture: Texture2D, p_cell: Vector2i, p_cols: int, p_labels: Array) -> void:
		texture = p_texture
		cell = p_cell
		cols = p_cols
		labels = p_labels
		if texture != null:
			var rows := int(texture.get_height()) / cell.y
			custom_minimum_size = Vector2(cols * cell.x * scale_factor, rows * cell.y * scale_factor)
		else:
			custom_minimum_size = Vector2(320, 120)
		queue_redraw()

	func _draw() -> void:
		if texture == null:
			if font != null:
				draw_string(font, Vector2(8, 24), "画像が読めません", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.6, 0.6))
			return
		var rows := int(texture.get_height()) / cell.y
		var count := cols * rows
		for i in range(count):
			var sx := (i % cols) * cell.x
			var sy := (i / cols) * cell.y
			var dest := Rect2((i % cols) * cell.x * scale_factor, (i / cols) * cell.y * scale_factor, cell.x * scale_factor, cell.y * scale_factor)
			draw_texture_rect_region(texture, dest, Rect2(sx, sy, cell.x, cell.y))
			draw_rect(dest, Color(1, 1, 1, 0.25), false, 1.0)
			if font != null:
				var text_col := Color(1, 1, 0.6)
				draw_string(font, dest.position + Vector2(3, 13), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, text_col)
				if i < labels.size() and not str(labels[i]).is_empty():
					draw_string(font, dest.position + Vector2(3, dest.size.y - 4), str(labels[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.7, 0.9, 1.0))


func _init() -> void:
	title = ""
	visible = false
	_build()


func setup(assets: GameAssets, mapsets: Array, current_mapset: String) -> void:
	## 資材とマップセット名の一覧を受け取る。
	_assets = assets
	_mapsets.clear()
	for name in mapsets:
		_mapsets.append(str(name))
	_picker.clear()
	for name in _mapsets:
		_picker.add_item(name)
	_picker.add_item("Items (アイテム)")
	var select := 0
	for i in range(_mapsets.size()):
		if _mapsets[i] == current_mapset:
			select = i
			break
	_picker.select(select)
	_apply_selection(select)


func show_viewer() -> void:
	if title_font != null and _title_label != null:
		_title_label.add_theme_font_override("font", title_font)
		_title_label.add_theme_font_size_override("font_size", title_size)
	_view.font = body_font
	if visible:
		grab_focus()
		return
	popup_centered(UiStyle.fit_popup_size(Vector2i(980, 560), get_tree().root.size))


func _apply_selection(index: int) -> void:
	if _assets == null:
		return
	if index >= _mapsets.size():
		# アイテムシート (32x32 の並び、番号のみ)。アイテムは
		# マップチップではないのでシート表示のまま。
		_container.visible = false
		_scroll.visible = true
		_info.text = "Items（アイテム）　番号のみ"
		var tex: Variant = _assets.items()
		_view.set_sheet(tex, Vector2i(32, 32), 16, [])
		return
	# 3D parts in sheet order (16x2); each part carries its chip
	# number and server character as a label.
	_container.visible = true
	_scroll.visible = false
	_info.text = "%s　3Dパーツ表示（各パーツ上に番号と対応文字）" % _mapsets[index]
	if _preview_root != null and is_instance_valid(_preview_root):
		_preview_root.queue_free()
		_preview_root = null
	if builder.is_valid() and _viewport != null:
		var built: Dictionary = builder.call(_mapsets[index])
		_preview_root = built.get("root")
		if _preview_root != null:
			_viewport.add_child(_preview_root)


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
	_title_label.text = "マップチップ確認"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_title_label)
	var close_button := Button.new()
	close_button.text = "×"
	close_button.focus_mode = Control.FOCUS_NONE
	UiStyle.apply_metal_button(close_button)
	close_button.pressed.connect(func() -> void: hide())
	head.add_child(close_button)
	PhiWindowDrag.attach(head, self)
	_picker = OptionButton.new()
	_picker.focus_mode = Control.FOCUS_NONE
	_picker.item_selected.connect(_apply_selection)
	box.add_child(_picker)
	_info = Label.new()
	_info.text = "3Dパーツ表示"
	box.add_child(_info)
	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_container)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_container.add_child(_viewport)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.10, 0.12, 0.20)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.94, 0.93, 0.90)
	env.ambient_light_energy = 1.18
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.05
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.0
	env.adjustment_saturation = 0.93
	env_node.environment = env
	_viewport.add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 0.82
	sun.light_color = Color(1.0, 0.98, 0.94)
	_viewport.add_child(sun)
	# South fill, as on the main board: without it the faces
	# the camera actually sees (south/east) got ambient only
	# and read far darker than the chip while tops clipped.
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18, 38, 0)
	fill.light_energy = 0.85
	fill.light_color = Color(0.96, 0.95, 0.93)
	fill.shadow_enabled = false
	_viewport.add_child(fill)
	var camera := Camera3D.new()
	camera.fov = 46.0
	_viewport.add_child(camera)
	# look_at() fails before the camera is inside the tree (the
	# window is built hidden), leaving it staring horizontally
	# over the board: the preview area was empty (2026-12-23 live
	# report).  look_at_from_position works outside the tree.
	camera.look_at_from_position(Vector3(0, 8.6, 9.6),
		Vector3(0, 0.2, 0), Vector3.UP)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.visible = false
	box.add_child(_scroll)
	_view = SheetView.new()
	_scroll.add_child(_view)
	close_requested.connect(func() -> void: hide())
