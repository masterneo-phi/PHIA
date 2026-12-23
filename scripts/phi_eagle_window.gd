class_name PhiEagleWindow
extends Window
## Eagle Eye の広域マップ窓。窓の形は NeoPHI の PhiEagleWindow
## と同じ (題名帯「Eagle Eye ― 名前」・保存ボタン・×・題名
## ドラッグ移動・リサイズ追随・開いている間は位置と大きさを
## 保つ)。中身は PHIA らしく真上から見た 3D 盤面で、指定
## マス分 (サーバが送った w×h、正方形に整え外側は不明チップ)
## をそのまま出す。メインマップは置き換えない。

var title_font: Font = null
var title_size := 20
## 画像を保存した。Main がログに出す (NeoPHI と同じ)。
signal image_saved(path: String)
## 保存先フォルダ (Main のスクリーンショット保存先)。
var save_dir := "user://ScreenShot"
## event -> {root: Node3D, dim: int, frames: [[f0, f1], ...]}
var builder: Callable = Callable()

var _title_label: Label = null
var _container: SubViewportContainer = null
var _viewport: SubViewport = null
var _camera: Camera3D = null
var _board_root: Node3D = null
var _frame_pairs: Array = []
var _anim_frame := -1
var _dim := 0

## 盤面の表示上限 (px)。NeoPHI PhiEagleView.MAX_BOARD_PX と同じ。
const MAX_BOARD_PX := 560.0


func _init() -> void:
	title = ""
	visible = false
	_build()


func show_event(event: Dictionary, source_name: String) -> void:
	if title_font != null and _title_label != null:
		_title_label.add_theme_font_override("font", title_font)
		_title_label.add_theme_font_size_override("font_size", title_size)
	_title_label.text = "Eagle Eye" if source_name.is_empty() \
		else "Eagle Eye ― " + source_name
	if _board_root != null and is_instance_valid(_board_root):
		_board_root.queue_free()
	_board_root = null
	_frame_pairs = []
	var built: Dictionary = builder.call(event) if builder.is_valid() else {}
	_dim = maxi(int(built.get("dim", 0)), 1)
	_board_root = built.get("root", null)
	_frame_pairs = built.get("frames", [])
	if _board_root != null:
		_viewport.add_child(_board_root)
	_fit_camera()
	if visible:
		# 開いている間は、ユーザーが決めた位置・大きさを保つ
		# (NeoPHI と同じ)。画面外へはみ出していたら戻すだけ。
		var rs := get_tree().root.size
		position = Vector2i(
			clampi(position.x, 0, maxi(rs.x - size.x, 0)),
			clampi(position.y, 0, maxi(rs.y - size.y, 0)))
	else:
		# 開いた直後の大きさは NeoPHI と同じ目安: 盤の既定の
		# 大きさ (チップ実寸・最大 560px) + 題名行などの枠。
		var scale := clampf(MAX_BOARD_PX / float(_dim * 32), 0.25, 1.0)
		var need := Vector2i(
			int(_dim * 32 * scale) + 24,
			int((_dim * 32 + 16) * scale) + 18 + title_size + 24)
		var root_size := get_tree().root.size
		need = Vector2i(mini(need.x, maxi(root_size.x - 16, 320)),
			mini(need.y, maxi(root_size.y - 16, 240)))
		popup_centered(need)
		# 埋め込み窓は popup の時点で大きさが min_size へ
		# 戻ってしまうため、表示後に同じ大きさを入れ直す。
		size = need


func _fit_camera() -> void:
	# 真上からのショット: 盤の中心の真上にカメラを置き、北を
	# 画面の上にする。距離は指定マス分が窓に収まる高さ。
	if _camera == null:
		return
	var half := float(maxi(_dim, 1)) / 2.0
	var dist := half / tan(deg_to_rad(_camera.fov / 2.0)) * 1.04
	_camera.look_at_from_position(Vector3(0, dist, 0),
		Vector3(0, 0, 0), Vector3(0, 0, -1))


func _process(_delta: float) -> void:
	# 人の歩行アニメーションは NeoPHI と同じ 500ms 切替。
	if not visible or _frame_pairs.is_empty():
		return
	var frame := int(Time.get_ticks_msec() / 500) % 2
	if frame == _anim_frame:
		return
	_anim_frame = frame
	for pair_v in _frame_pairs:
		var pair: Array = pair_v
		if pair.size() < 2:
			continue
		if is_instance_valid(pair[0]):
			(pair[0] as Node3D).visible = frame == 0
		if is_instance_valid(pair[1]):
			(pair[1] as Node3D).visible = frame == 1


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
	_title_label.text = "Eagle Eye"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_title_label)
	var save_button := Button.new()
	save_button.text = "保存"
	save_button.focus_mode = Control.FOCUS_NONE
	UiStyle.apply_metal_button(save_button)
	save_button.pressed.connect(_save_image)
	head.add_child(save_button)
	var close_button := Button.new()
	close_button.text = "×"
	close_button.focus_mode = Control.FOCUS_NONE
	UiStyle.apply_metal_button(close_button)
	close_button.pressed.connect(func() -> void: hide())
	head.add_child(close_button)
	PhiWindowDrag.attach(head, self)
	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_container)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_container.add_child(_viewport)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	# NeoPHI の盤の外側は黒。真上ショットでも同じにする。
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.94, 0.93, 0.90)
	env.ambient_light_energy = 0.96
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.12
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.0
	env.adjustment_saturation = 0.93
	env_node.environment = env
	_viewport.add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 0.80
	sun.light_color = Color(1.0, 0.98, 0.94)
	# Compatibility では影有効ライトだけ明るくなるため、メイン
	# 画面と同じく影有効＋不透明度0で明るさを揃える。
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.0
	sun.shadow_caster_mask = 0
	_viewport.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18, 38, 0)
	fill.light_energy = 0.85
	fill.light_color = Color(0.96, 0.95, 0.93)
	fill.shadow_enabled = false
	_viewport.add_child(fill)
	_camera = Camera3D.new()
	_camera.fov = 42.0
	_camera.far = 200.0
	_viewport.add_child(_camera)
	_fit_camera()
	min_size = Vector2i(220, 200)
	close_requested.connect(func() -> void: hide())


func _save_image() -> void:
	# 盤面の画像をスクリーンショット保存先へ (NeoPHI と同じ)。
	# 窓全体ではなく盤面の範囲だけを切り取る。
	await get_tree().process_frame
	var img := get_texture().get_image()
	var region := UiStyle.viewport_region(
		Vector2i(img.get_width(), img.get_height()),
		Vector2(size), _container.get_global_rect())
	if region.size.x > 0 and region.size.y > 0:
		img = img.get_region(region)
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(save_dir)
		if save_dir.begins_with("user://") else save_dir)
	var stamp := Time.get_datetime_string_from_system(false, false) \
		.replace(":", "").replace("-", "").replace("T", "_")
	var path := "%s/EagleEye_%s.png" % [save_dir, stamp]
	if img.save_png(path) == OK:
		image_saved.emit(path)
