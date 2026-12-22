extends Node3D
## PHIA (PHI Advance): dedicated 3D display client prototype.
## Builds one town screen as a 3D diorama from a cell array
## (mapset name + chip id per cell), exactly the shape the server
## map frame delivers. No map chip BMPs are used: every part is
## procedural low-poly geometry generated in code.
## Chip -> part mapping lives in data/chip_parts.json.
## Sample screen lives in data/sample_town.json.

const WALL_H := 1.55
const WALL_PARTS := ["wall", "metal_wall", "door", "locked_door", "secret_door_metal",
	"secret_door_brick", "window_wall", "rock_wall", "cliff",
	"glass_wall", "bars"]

var _mats: Dictionary = {}
var _part_grid: Array = []        # part name per cell, row-major
var _ground_h: Array = []         # walk surface height per cell
var _terrain_h: Array = []        # natural terrain height per cell
var _map_w := 0
var _map_h := 0
var _water_nodes: Array = []
var _time := 0.0

var _camera: Camera3D
var _yaw := -32.0                 # degrees, 0 = looking from south
var _yaw_target := -32.0
var _pitch := 46.0
var _dist := 25.5
var _dist_target := 25.5
var _dragging := false
var _shot_path := ""
var _focus := Vector3(0.0, 0.4, 0.0)
var _graphics_dir := ""
var _voxel_cache: Dictionary = {}
var _walk_actors: Array = []      # {frames: [MeshInstance3D, MeshInstance3D], phase: float}
var _chip_opts_grid: Array = []   # chip mapping entry per cell
var _buildings: Array = []        # inferred buildings (see _detect_buildings)
var _cell_building: Array = []    # building index per cell, -1 = none
var _roof_config: Dictionary = {}
var _roof_mode := "eaves"         # eaves (default) | auto | cutaway | always
var _exterior_cells: Dictionary = {}
var _player_cell := Vector2i(-1, -1)
var _player_root: Node3D
var _player_pos := Vector3.ZERO
var _player_dir := "S"
var _focus_target := Vector3(0.0, 0.4, 0.0)
var _focus_locked := false
var _alpha_mats: Dictionary = {}
var _map_path := "res://data/sample_town.json"
var _focus_cell := Vector2i(-1, -1)
var _palette: Dictionary = {}   # chip id -> {base,dark,light} sampled from chip BMP
var _wall_pal_entry: Dictionary = {}  # palette of the plain wall chip (secret doors)
var _water_pal_entry: Dictionary = {}  # palette of the plain water chip (deep water)
var _metal_pal_entry: Dictionary = {}  # palette of the metal wall chip (secret metal door)
var _space_pal_entry: Dictionary = {}  # palette of the space chip (barriers / storehouse)
var _space_part := "cobble"            # part of the space chip in this mapset
var _chip_id_grid: Array = []
var _map_style := ""
var _chip_sheet := ""  # mapset chip sheet name, for per-chip design variants
var _cell_pocket: Array = []   # interior pocket id per cell, -1 = none
var _pocket_serial := 0
var _circle_items: Dictionary = {}  # cell index -> top item in the circle
var _rock_depth: Array = []  # distance into a rock mass per cell


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			_shot_path = arg.trim_prefix("--shot=")
		elif arg.begins_with("--yaw="):
			_yaw = float(arg.trim_prefix("--yaw="))
			_yaw_target = _yaw
		elif arg.begins_with("--pitch="):
			_pitch = clampf(float(arg.trim_prefix("--pitch=")), 15.0, 80.0)
		elif arg.begins_with("--dist="):
			_dist = float(arg.trim_prefix("--dist="))
			_dist_target = _dist
		elif arg == "--noroof":
			_roof_mode = "eaves"
		elif arg.begins_with("--roof-mode="):
			_roof_mode = arg.trim_prefix("--roof-mode=")
			if _roof_mode == "off":
				_roof_mode = "eaves"
			if not (_roof_mode in ["eaves", "auto", "cutaway", "always"]):
				_roof_mode = "eaves"
		elif arg.begins_with("--player="):
			var pp := arg.trim_prefix("--player=").split(",")
			if pp.size() == 2:
				_player_cell = Vector2i(int(pp[0]), int(pp[1]))
		elif arg.begins_with("--graphics="):
			_graphics_dir = arg.trim_prefix("--graphics=")
		elif arg.begins_with("--map="):
			_map_path = arg.trim_prefix("--map=")
		elif arg.begins_with("--focus="):
			var parts := arg.trim_prefix("--focus=").split(",")
			if parts.size() == 2:
				_focus_cell = Vector2i(int(parts[0]), int(parts[1]))
				_focus_locked = true
	var sample := _load_json(_map_path)
	_build_environment(String(sample.get("style", "")))
	_build_camera()
	_build_ui()
	var mapping := _load_json("res://data/chip_parts.json")
	_build_town(sample, mapping)
	if _shot_path != "":
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		print("PHIA screenshot saved: ", _shot_path, " ", img.get_size())
		get_tree().quit()


func _process(delta: float) -> void:
	_time += delta
	_yaw = lerpf(_yaw, _yaw_target, minf(1.0, delta * 7.0))
	_dist = lerpf(_dist, _dist_target, minf(1.0, delta * 7.0))
	_focus = _focus.lerp(_focus_target, minf(1.0, delta * 5.0))
	if _player_root != null:
		_player_root.position = _player_root.position.lerp(
			_player_pos, minf(1.0, delta * 8.0))
	_update_camera()
	_update_roofs(delta)
	for i in _water_nodes.size():
		var n: Node3D = _water_nodes[i]
		if not n.has_meta("base_y"):
			n.set_meta("base_y", n.position.y)
		# Phase from world position, not cell index: neighbouring
		# water cells stay level with each other (no cell seams).
		n.position.y = float(n.get_meta("base_y")) \
			+ sin(_time * 1.6 + (n.position.x + n.position.z) * 0.8) * 0.008
	# Walk animation: toggle the two sprite frames.
	for entry in _walk_actors:
		var frames: Array = entry["frames"]
		var on := int((_time + float(entry["phase"])) / 0.30) % 2 == 0
		(frames[0] as Node3D).visible = on
		(frames[1] as Node3D).visible = not on


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_dist_target = clampf(_dist_target - 1.6, 9.0, 64.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_dist_target = clampf(_dist_target + 1.6, 9.0, 64.0)
		elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_yaw_target -= mm.relative.x * 0.35
		_pitch = clampf(_pitch + mm.relative.y * 0.2, 15.0, 80.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		match k.keycode:
			KEY_Q, KEY_LEFT, KEY_A:
				_yaw_target += 45.0
			KEY_E, KEY_RIGHT, KEY_D:
				_yaw_target -= 45.0
			KEY_W, KEY_UP:
				_pitch = clampf(_pitch + 5.0, 15.0, 80.0)
			KEY_S, KEY_DOWN:
				_pitch = clampf(_pitch - 5.0, 15.0, 80.0)
			KEY_EQUAL, KEY_KP_ADD:
				_dist_target = clampf(_dist_target - 2.0, 9.0, 64.0)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_dist_target = clampf(_dist_target + 2.0, 9.0, 64.0)
			KEY_R:
				_yaw_target = -32.0
				_pitch = 46.0
				_dist_target = 25.5
			KEY_I:
				_move_player(0, -1, "N")
			KEY_K:
				_move_player(0, 1, "S")
			KEY_J:
				_move_player(-1, 0, "W")
			KEY_L:
				_move_player(1, 0, "E")
			KEY_C:
				# eaves (default, no roof) -> auto -> cutaway -> always
				_roof_mode = {"eaves": "auto", "auto": "cutaway",
					"cutaway": "always", "always": "eaves"}.get(_roof_mode, "eaves")
				print("PHIA roof mode: ", _roof_mode)


# ---------------------------------------------------------------- setup

func _build_environment(style: String = "") -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	# Dungeon boards get a dark backdrop/ambient so rock and stone
	# floors do not wash out to pale blue-grey under daylight.
	# Overall light levels are kept low (2026-12-22 user note): with
	# chip-sampled colours the scene read much brighter than the
	# original chips, so ambient/sun/fill and exposure are pulled
	# down toward the chips' own luminance.
	var dungeon := style == "dungeon"
	env.background_color = Color(0.08, 0.09, 0.13) if dungeon else Color(0.42, 0.60, 0.80)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.70) if dungeon else Color(0.75, 0.82, 0.95)
	env.ambient_light_energy = 0.50 if dungeon else 0.44
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 0.96
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.09, 0.13) if dungeon else Color(0.42, 0.60, 0.80)
	env.fog_density = 0.004
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.88
	sun.shadow_blur = 1.6
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	# Soft fill from the opposite side so character sides facing away
	# from the sun keep their hair / skin / clothing colours instead
	# of collapsing to black.
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-38.0, 142.0, 0.0)
	fill.light_energy = 0.30
	fill.light_color = Color(0.82, 0.90, 1.0)
	fill.shadow_enabled = false
	add_child(fill)


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 42.0
	_camera.far = 120.0
	add_child(_camera)
	_update_camera()


func _update_camera() -> void:
	if _camera == null:
		return
	var center := _focus
	var yr := deg_to_rad(_yaw)
	var pr := deg_to_rad(_pitch)
	var offset := Vector3(
		sin(yr) * cos(pr),
		sin(pr),
		cos(yr) * cos(pr)) * _dist
	_camera.position = center + offset
	_camera.look_at(center, Vector3.UP)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	# Minimal UI by design: fixed 3D display, no menus, camera help only.
	label.text = "drag: orbit / wheel: zoom / Q,E: turn / W,S: pitch / IJKL: move / C: eaves/roof / R: reset"
	label.position = Vector2(16, 12)
	var settings := LabelSettings.new()
	settings.font_size = 20
	settings.font_color = Color.WHITE
	settings.outline_size = 6
	settings.outline_color = Color(0.1, 0.12, 0.18, 0.85)
	label.label_settings = settings
	layer.add_child(label)


func _load_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_error("PHIA: failed to load " + path)
	return {}


# ---------------------------------------------------------------- town

func _build_town(sample: Dictionary, mapping: Dictionary) -> void:
	_map_w = int(sample.get("width", 0))
	_map_h = int(sample.get("height", 0))
	var cells: Array = sample.get("cells", [])
	var mapset := String(sample.get("mapset", ""))
	var table: Dictionary = (mapping.get("mapsets", {}) as Dictionary).get(mapset, {})
	var fallback: Dictionary = mapping.get("fallback", {"part": "grass"})
	_part_grid.clear()
	_ground_h.clear()
	_chip_opts_grid.clear()
	_chip_id_grid.clear()
	_palette = sample.get("palette", {})
	# Palette entries by convert_crop chip id: 0=space, 2=# wall,
	# 3=H metal wall, 15=_ water. Indistinguishable-in-2D terrains
	# borrow these so their colour cannot give them away.
	_wall_pal_entry = _palette.get("2", {})
	_metal_pal_entry = _palette.get("3", {})
	_space_pal_entry = _palette.get("0", {})
	_water_pal_entry = _palette.get("15", {})
	_space_part = String((table.get("0", {}) as Dictionary).get("part", "cobble"))
	_map_style = String(sample.get("style", ""))
	_chip_sheet = String(sample.get("chip_sheet", "")).to_lower()
	# Circle contents: board data may carry "circle_items", a list of
	# {x, y, items: [{name, graphic, kind, color}, ...]} (or a single
	# "item"). As in the original, what shows in an open circle is
	# the item on top of the pile, i.e. items[0]; a circle with no
	# entry (or an empty list) is an empty chest.
	_circle_items.clear()
	for entry_v in sample.get("circle_items", []):
		var entry: Dictionary = entry_v
		var items: Array = entry.get("items", [])
		if items.is_empty() and entry.has("item"):
			items = [entry["item"]]
		if items.is_empty():
			continue
		var cx := int(entry.get("x", -1))
		var cy := int(entry.get("y", -1))
		if cx >= 0 and cy >= 0 and cx < _map_w and cy < _map_h:
			_circle_items[cy * _map_w + cx] = items[0]
	for i in cells.size():
		var entry: Dictionary = table.get(str(int(cells[i])), fallback)
		_part_grid.append(String(entry.get("part", "grass")))
		_chip_opts_grid.append(entry)
		_chip_id_grid.append(int(cells[i]))
		_ground_h.append(0.0)
	_compute_terrain_heights()
	_compute_rock_depth()
	_roof_config = _load_json("res://data/roof_parts.json")
	if _focus_cell.x >= 0:
		_focus = _cell_pos(_focus_cell.x, _focus_cell.y) + Vector3(0, 0.55, 0)
		_focus_target = _focus
	_detect_buildings()
	# Raised stone terrace: cells whose part is stone_floor sit higher,
	# and anything standing on them (tree) inherits the height.
	for y in _map_h:
		for x in _map_w:
			if _part_at(x, y) == "stone_floor":
				_ground_h[y * _map_w + x] = 0.45
	for y in _map_h:
		for x in _map_w:
			if _part_at(x, y) == "tree" and _near_part(x, y, "stone_floor"):
				_ground_h[y * _map_w + x] = 0.45
	# Diorama base slab.
	var slab_col := Color(0.16, 0.15, 0.17) if _map_style == "dungeon" else Color(0.36, 0.30, 0.22)
	var rim_col := Color(0.22, 0.21, 0.24) if _map_style == "dungeon" else _pal_ground(Color(0.30, 0.52, 0.26))
	_box(self, Vector3(0, -0.65, 0), Vector3(_map_w + 1.6, 0.9, _map_h + 1.6), slab_col)
	# Slab tops at -0.20 / -0.18, below the lowered water surface
	# (-0.12), so the diorama base never covers water cells.
	_box(self, Vector3(0, -0.25, 0), Vector3(_map_w + 1.2, 0.14, _map_h + 1.2), rim_col)
	for y in _map_h:
		for x in _map_w:
			_build_cell(x, y, _chip_opts_grid[y * _map_w + x])
	_build_roofs()
	_build_objects(sample)
	var player_name := String(sample.get("player", "Neo"))
	for actor_v in sample.get("actors", []):
		var actor: Dictionary = (actor_v as Dictionary).duplicate()
		if String(actor.get("name", "")) == player_name \
				and _player_cell.x >= 0:
			actor["x"] = _player_cell.x
			actor["y"] = _player_cell.y
		_build_actor(actor, String(actor.get("name", "")) == player_name)
	for label_v in sample.get("labels", []):
		var lb: Dictionary = label_v
		var lab := Label3D.new()
		lab.text = String(lb.get("text", ""))
		lab.font_size = 64
		lab.pixel_size = 0.0095
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.no_depth_test = true
		lab.modulate = Color(1, 1, 1)
		lab.outline_size = 12
		lab.outline_modulate = Color(0.05, 0.05, 0.08)
		lab.position = _cell_pos(int(lb.get("x", 0)), int(lb.get("y", 0))) \
			+ Vector3(0, float(lb.get("h", 2.2)), 0)
		add_child(lab)
	# Snap roof/wall transparency to the starting state (no fade-in
	# from opaque when the player starts indoors).
	_update_roofs(10.0)


func _part_at(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= _map_w or y >= _map_h:
		return ""
	return String(_part_grid[y * _map_w + x])


func _near_part(x: int, y: int, part: String) -> bool:
	return _part_at(x + 1, y) == part or _part_at(x - 1, y) == part \
		or _part_at(x, y + 1) == part or _part_at(x, y - 1) == part


# ------------------------------------------------------------- terrain
## Natural height relief (user request 2026-12-22): the height
## direction should give presence, with natural terrain. Fields
## undulate gently, shores slope down to the water, and cliffs
## read as a height difference. Roads, interiors and dungeon
## floors stay flat, and building foundations never float or
## sink: relief is flattened near flat / wall / water cells.
## Heights are deterministic (same place, same height) and the
## ground mesh shares corner heights between cells, so there are
## no steps at cell boundaries. Indistinguishable terrain stays
## indistinguishable: water and deep water share one surface
## height, secret doors and barriers sit on flat ground like the
## walls / blank ground they imitate.

const NATURAL_PARTS := ["grass", "flower_grass", "dirt", "sand", "snow",
	"tree", "rock", "fence", "signpost", "crate", "mist_floor"]


func _compute_terrain_heights() -> void:
	_terrain_h.clear()
	var amp := 0.0
	match _map_style:
		"field":
			amp = 0.38
		"town":
			amp = 0.20
		_:
			amp = 0.0   # dungeon floors stay flat
	for y in _map_h:
		for x in _map_w:
			var part := _part_at(x, y)
			if part in ["water", "deep_water"]:
				_terrain_h.append(-0.12)
				continue
			if part in ["cliff", "rock_wall"]:
				_terrain_h.append(0.55)
				continue
			if amp <= 0.0 or not (part in NATURAL_PARTS):
				_terrain_h.append(0.0)
				continue
			var fx := float(x)
			var fy := float(y)
			var wave := 0.55 * sin(fx * 0.32 + 1.7) * cos(fy * 0.27 - 0.6) \
				+ 0.30 * sin(fx * 0.13 - fy * 0.19 + 4.0) \
				+ 0.15 * sin((fx + fy) * 0.51)
			var h := amp * wave
			# Flatten near roads / floors / walls / water so
			# foundations and paths meet the relief smoothly.
			var flat_near := 99
			var shore := false
			var cliff_near := false
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var np := _part_at(x + dx, y + dy)
					if np == "":
						continue
					var dist := maxi(absi(dx), absi(dy))
					if np in ["water", "deep_water"]:
						if dist <= 1:
							shore = true
						flat_near = mini(flat_near, dist)
					elif np in ["cliff", "rock_wall"]:
						if dist <= 1:
							cliff_near = true
					elif not (np in NATURAL_PARTS):
						flat_near = mini(flat_near, dist)
			if flat_near <= 1:
				h *= 0.25
			elif flat_near == 2:
				h *= 0.6
			if shore:
				h = minf(h, 0.0) - 0.02
			if cliff_near:
				h += 0.12
			_terrain_h.append(h)


func _terrain_h_at(x: int, y: int) -> float:
	if x < 0 or y < 0 or x >= _map_w or y >= _map_h \
			or _terrain_h.size() != _map_w * _map_h:
		return 0.0
	return float(_terrain_h[y * _map_w + x])


func _corner_h(x: int, y: int, cx: int, cy: int) -> float:
	# Height of cell (x,y)'s corner (cx,cy in -1/+1): the average
	# of the cells sharing that corner, so neighbouring terrain
	# tiles meet without a step.
	var sum := 0.0
	var n := 0
	for oy: int in [0, cy]:
		for ox: int in [0, cx]:
			var nx: int = x + ox
			var ny: int = y + oy
			if nx < 0 or ny < 0 or nx >= _map_w or ny >= _map_h:
				sum += _terrain_h_at(x, y)
			else:
				sum += _terrain_h_at(nx, ny)
			n += 1
	return sum / float(n)


func _terrain_tile(p: Vector3, x: int, y: int, color: Color) -> void:
	# Sloped ground quad with shared corner heights, plus a skirt
	# box underneath so slopes never show a gap from the side.
	var corners := [
		Vector3(-0.5, _corner_h(x, y, -1, -1), -0.5),
		Vector3(0.5, _corner_h(x, y, 1, -1), -0.5),
		Vector3(0.5, _corner_h(x, y, 1, 1), 0.5),
		Vector3(-0.5, _corner_h(x, y, -1, 1), 0.5),
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for idx in [0, 2, 1, 0, 3, 2]:
		st.add_vertex(corners[idx])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = p
	mi.material_override = _mat(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var lowest := minf(minf(corners[0].y, corners[1].y),
		minf(corners[2].y, corners[3].y))
	var skirt := _box(self, p + Vector3(0, lowest - 0.14, 0),
		Vector3(1.0, 0.28, 1.0), color.darkened(0.18))
	skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ------------------------------------------------------------- buildings
## Building inference from the flat board alone (the server map has
## no height / storey / roof semantics):
##  - a building is a 4-connected component of wall/door/window cells;
##  - non-wall cells unreachable from the map border are enclosed
##    pockets; a pocket belongs to the wall component it touches most;
##  - a pocket of floor-like cells is an interior; a pocket of outdoor
##    cells (grass/water/tree...) is a courtyard;
##  - a solid wall block with no pocket is a facade-only building (its
##    interior, if any, is another area reached by transfer, so this
##    board cannot show it).
## Roofs are NOT inferred by default (2026-12-22 user decision): the
## board does not say how many storeys a building has, so a guessed
## roof would often be a lie. The default "eaves" mode draws only a
## cornice / eave trim on the wall top and leaves interiors visible.
## A roof is drawn in the default mode only for buildings explicitly
## marked in the correspondence table (chip entry "roof": true or an
## explicit roof_style); the auto / cutaway / always modes (C key)
## remain as opt-in roof displays for every inferred building.
## Storeys / wall height / roof height / roof style come from the
## wall chip's mapping entry (chip_parts.json: stories, wall_height,
## roof_height, roof_color, roof_style) refined by data/roof_parts.json
## (defaults, by_stories, by_size footprint rules). That is the
## client-side stand-in until the server sends real height metadata.

const FLOOR_PARTS := ["wood_floor", "floor_stone", "stone_floor"]
const OUTDOOR_PARTS := ["grass", "flower_grass", "water", "deep_water", "tree", "rock",
	"fence", "bridge", "stairs", "well", "lamp", "signpost", "crate",
	"snow", "cobble", "dirt", "sand", "mist_floor"]


func _detect_buildings() -> void:
	_buildings.clear()
	_pocket_serial = 0
	_cell_building.clear()
	_cell_building.resize(_map_w * _map_h)
	_cell_pocket.clear()
	_cell_pocket.resize(_map_w * _map_h)
	for i in _cell_building.size():
		_cell_building[i] = -1
		_cell_pocket[i] = -1
	var seen: Dictionary = {}
	for y in _map_h:
		for x in _map_w:
			if not (_part_at(x, y) in WALL_PARTS) or seen.has(y * _map_w + x):
				continue
			var cells: Dictionary = {}
			var stack: Array = [[x, y]]
			seen[y * _map_w + x] = true
			while not stack.is_empty():
				var cur: Array = stack.pop_back()
				cells[cur[1] * _map_w + cur[0]] = true
				for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					var nx: int = cur[0] + d[0]
					var ny: int = cur[1] + d[1]
					if _part_at(nx, ny) in WALL_PARTS \
							and not seen.has(ny * _map_w + nx):
						seen[ny * _map_w + nx] = true
						stack.append([nx, ny])
			var id := _buildings.size()
			for idx in cells:
				_cell_building[idx] = id
			_buildings.append({
				"id": id, "walls": cells, "interior": {},
				"courtyard": {}, "wall_nodes": {}, "wall_alpha": {},
				"panels": [], "roof_root": null,
			})
	# Exterior flood from the border over non-wall cells.
	var exterior: Dictionary = {}
	_exterior_cells = exterior
	var queue: Array = []
	for x in _map_w:
		queue.append([x, 0]); queue.append([x, _map_h - 1])
	for y in _map_h:
		queue.append([0, y]); queue.append([_map_w - 1, y])
	# Only outdoor/ground border cells seed the exterior flood. A
	# wood/stone floor cell on the border is a room cut by the frame
	# edge, not the outdoors; seeding from it would mark the whole
	# interior exterior (eaves inside, no ghosting).
	var seeded: Array = []
	for q in queue:
		if _part_at(q[0], q[1]) in OUTDOOR_PARTS:
			seeded.append(q)
	queue = seeded
	while not queue.is_empty():
		var cur: Array = queue.pop_back()
		var cx: int = cur[0]
		var cy: int = cur[1]
		if cx < 0 or cy < 0 or cx >= _map_w or cy >= _map_h:
			continue
		if exterior.has(cy * _map_w + cx) or _part_at(cx, cy) in WALL_PARTS:
			continue
		exterior[cy * _map_w + cx] = true
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			queue.append([cx + d[0], cy + d[1]])
	# Enclosed pockets: non-wall, not exterior.
	var pocket_seen: Dictionary = {}
	for y in _map_h:
		for x in _map_w:
			if _part_at(x, y) in WALL_PARTS or exterior.has(y * _map_w + x) \
					or pocket_seen.has(y * _map_w + x):
				continue
			var cells: Dictionary = {}
			var stack: Array = [[x, y]]
			pocket_seen[y * _map_w + x] = true
			var touch: Dictionary = {}
			var floors := 0
			var outdoors := 0
			while not stack.is_empty():
				var cur: Array = stack.pop_back()
				cells[cur[1] * _map_w + cur[0]] = true
				if _part_at(cur[0], cur[1]) in FLOOR_PARTS:
					floors += 1
				elif _part_at(cur[0], cur[1]) in OUTDOOR_PARTS:
					outdoors += 1
				for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					var nx: int = cur[0] + d[0]
					var ny: int = cur[1] + d[1]
					if _part_at(nx, ny) in WALL_PARTS:
						var bid: int = _cell_building[ny * _map_w + nx]
						if bid >= 0:
							touch[bid] = int(touch.get(bid, 0)) + 1
					elif nx >= 0 and ny >= 0 and nx < _map_w and ny < _map_h \
							and not exterior.has(ny * _map_w + nx) \
							and not pocket_seen.has(ny * _map_w + nx):
						pocket_seen[ny * _map_w + nx] = true
						stack.append([nx, ny])
			if touch.is_empty():
				continue
			var best := -1
			var best_n := -1
			for bid in touch:
				if int(touch[bid]) > best_n:
					best_n = int(touch[bid]); best = int(bid)
			var b: Dictionary = _buildings[best]
			# Outdoor-only pocket = courtyard. Any
			# floor-like cell makes it an interior (mixed pockets are
			# the known ambiguity: atrium / balcony cannot be told
			# apart from a room on this board).
			var key := "courtyard" if floors == 0 and outdoors > 0 else "interior"
			var pocket_id := _pocket_serial
			_pocket_serial += 1
			for idx in cells:
				(b[key] as Dictionary)[idx] = true
				_cell_building[idx] = best
				if key == "interior":
					_cell_pocket[idx] = pocket_id
	for b in _buildings:
		_finish_building(b)
		print("PHIA building ", b["id"], ": walls=", (b["walls"] as Dictionary).size(),
			" interior=", (b["interior"] as Dictionary).size(),
			" courtyard=", (b["courtyard"] as Dictionary).size(),
			" stories=", b["stories"], " wall_h=", snappedf(float(b["wall_h"]), 0.01),
			" roof_style=", b["roof_style"], " roof_specified=", b["roof_specified"])


func _finish_building(b: Dictionary) -> void:
	var min_x := _map_w
	var max_x := -1
	var min_y := _map_h
	var max_y := -1
	for group in ["walls", "interior"]:
		for idx in b[group]:
			min_x = mini(min_x, int(idx) % _map_w)
			max_x = maxi(max_x, int(idx) % _map_w)
			min_y = mini(min_y, int(idx) / _map_w)
			max_y = maxi(max_y, int(idx) / _map_w)
	b["min_x"] = min_x; b["max_x"] = max_x
	b["min_y"] = min_y; b["max_y"] = max_y
	b["center"] = Vector2((float(min_x) + float(max_x)) / 2.0,
		(float(min_y) + float(max_y)) / 2.0)
	# Configuration: wall chip entries first, roof_parts.json second.
	var stories := 1
	var wall_h := 0.0
	var roof_h := 0.0
	var roof_color := ""
	var roof_style := ""
	var eave_color := ""
	var roof_specified := false
	var no_roof := false
	for idx in b["walls"]:
		var opts: Dictionary = _chip_opts_grid[idx]
		stories = maxi(stories, int(opts.get("stories", 1)))
		wall_h = maxf(wall_h, float(opts.get("wall_height", 0.0)))
		roof_h = maxf(roof_h, float(opts.get("roof_height", 0.0)))
		if roof_color == "":
			roof_color = String(opts.get("roof_color", ""))
		if roof_style == "":
			roof_style = String(opts.get("roof_style", ""))
		if eave_color == "":
			eave_color = String(opts.get("eave_color", ""))
		# Explicit correspondence-table marking only; a roof_color or
		# a storey count alone does not imply a roof.
		if opts.get("roof", false) == true \
				or String(opts.get("roof_style", "")) not in ["", "none"]:
			roof_specified = true
		# Glass / rock / cliff entries carry no_roof: such a building
		# never gets a roof in any mode (no glass roof).
		if opts.get("no_roof", false) == true:
			no_roof = true
	var footprint := (max_x - min_x + 1) * (max_y - min_y + 1)
	for rule_v in _roof_config.get("by_size", []):
		var rule: Dictionary = rule_v
		if footprint >= int(rule.get("min_footprint", 99999)):
			stories = maxi(stories, int(rule.get("stories", 1)))
	var defaults: Dictionary = _roof_config.get("defaults", {})
	var by_stories: Dictionary = (_roof_config.get("by_stories", {}) as Dictionary) \
		.get(str(stories), {})
	if wall_h <= 0.0:
		wall_h = float(defaults.get("wall_height", WALL_H)) \
			* (1.0 + float(defaults.get("storey_height_ratio", 0.72)) \
			* float(stories - 1))
	b["stories"] = stories
	b["wall_h"] = wall_h
	b["roof_h"] = roof_h
	b["roof_h_scale"] = float(by_stories.get("roof_height_scale",
		defaults.get("roof_height_scale", 1.0)))
	b["roof_color"] = roof_color
	b["eave_color"] = eave_color
	if bool(defaults.get("roof_default", false)):
		roof_specified = true
	b["roof_specified"] = roof_specified
	if roof_style == "":
		roof_style = String(defaults.get("roof_style", "gable"))
	if not (b["courtyard"] as Dictionary).is_empty() \
			and (b["interior"] as Dictionary).is_empty():
		roof_style = "none"
	if no_roof:
		roof_style = "none"
		roof_specified = false
		b["roof_specified"] = false
	b["roof_style"] = roof_style


func _wall_h_at(x: int, y: int) -> float:
	if x < 0 or y < 0 or x >= _map_w or y >= _map_h:
		return WALL_H
	var bid: int = _cell_building[y * _map_w + x]
	if bid < 0:
		return WALL_H
	return float(_buildings[bid]["wall_h"])


func _player_building() -> int:
	if _player_cell.x < 0 or _player_cell.y < 0 \
			or _player_cell.x >= _map_w or _player_cell.y >= _map_h:
		return -1
	var idx := _player_cell.y * _map_w + _player_cell.x
	var bid: int = _cell_building[idx]
	if bid < 0:
		return -1
	var b: Dictionary = _buildings[bid]
	if (b["interior"] as Dictionary).has(idx) \
			or _part_at(_player_cell.x, _player_cell.y) == "door":
		return bid
	return -1


func _move_player(dx: int, dy: int, dir: String) -> void:
	if _player_root == null or _player_cell.x < 0:
		return
	_player_dir = dir
	_player_root.rotation_degrees.y = \
		{"S": 0.0, "E": 90.0, "N": 180.0, "W": -90.0}.get(dir, 0.0)
	var nx := _player_cell.x + dx
	var ny := _player_cell.y + dy
	var passable := ["grass", "flower_grass", "dirt", "sand", "cobble",
		"stone_floor", "wood_floor", "bridge", "stairs", "door"]
	if not (_part_at(nx, ny) in passable):
		return
	_player_cell = Vector2i(nx, ny)
	var base := 0.12 if _part_at(nx, ny) == "bridge" \
		else maxf(_terrain_h_at(nx, ny), 0.0)
	_player_pos = _cell_pos(nx, ny) + Vector3(0, base, 0)
	if not _focus_locked:
		_focus_target = _player_pos + Vector3(0, 0.55, 0)
	print("PHIA player cell=", _player_cell,
		" building=", _player_building(), " roof_mode=", _roof_mode)


func _set_alpha(node: Node, alpha: float) -> void:
	# GeometryInstance3D.transparency alone does not fade the opaque
	# shared materials here, so swap in a cached alpha duplicate of
	# the original material (quantised, so fades reuse a few copies).
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if not mi.has_meta("orig_mat"):
			mi.set_meta("orig_mat", mi.material_override)
		var orig: Material = mi.get_meta("orig_mat")
		if alpha > 0.98 or orig == null:
			mi.material_override = orig
		else:
			var key := "%d|%d" % [orig.get_instance_id(),
				int(round(alpha * 20.0))]
			if not _alpha_mats.has(key):
				var dup := orig.duplicate() as StandardMaterial3D
				dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				dup.albedo_color.a *= alpha
				_alpha_mats[key] = dup
			mi.material_override = _alpha_mats[key]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
			if alpha > 0.5 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = alpha > 0.02
	for child in node.get_children():
		_set_alpha(child, alpha)


func _update_roofs(delta: float) -> void:
	if _camera == null:
		return
	var k := minf(1.0, delta * 4.5)
	var player_b := _player_building()
	for b in _buildings:
		var center2: Vector2 = b["center"]
		var center_w := Vector3(center2.x - float(_map_w - 1) / 2.0, 0.0,
			center2.y - float(_map_h - 1) / 2.0)
		var cam_dir := Vector2(_camera.position.x - center_w.x,
			_camera.position.z - center_w.z)
		cam_dir = cam_dir.normalized() if cam_dir.length() > 0.01 else Vector2(0, 1)
		var has_interior := not (b["interior"] as Dictionary).is_empty()
		for panel in b["panels"]:
			var normal: Vector2 = panel["normal"]
			var target := 1.0
			match _roof_mode:
				"eaves":
					# Default: no inferred roof. Only buildings marked
					# in the correspondence table keep one, fading
					# out while the player is inside.
					if not bool(b.get("roof_specified", false)) \
							or int(b["id"]) == player_b:
						target = 0.0
				"always":
					target = 1.0
				"cutaway":
					# Dollhouse: keep only the far slope of hollow
					# buildings. The near slope and both gables go:
					# gables are edge-on to the camera yet project as
					# big triangles hanging over the interior.
					if has_interior and normal != Vector2.ZERO \
							and normal.dot(cam_dir) > -0.25:
						target = 0.0
				_:  # auto: whole roof fades while the player is inside
					if int(b["id"]) == player_b:
						target = 0.0
			panel["alpha"] = lerpf(float(panel["alpha"]), target, k)
			_set_alpha(panel["node"], float(panel["alpha"]))
		# Camera-facing walls ghost out while the player is inside so
		# the interior reads at normal pitch, not only from overhead.
		# This stays in the default eaves mode: no roof, but the near
		# wall would still hide the room at low pitch.
		for idx in b["wall_nodes"]:
			var cx := int(idx) % _map_w
			var cy := int(idx) / _map_w
			var rel := Vector2(float(cx) - center2.x, float(cy) - center2.y)
			var facing := rel.length() > 0.01 \
				and rel.normalized().dot(cam_dir) > 0.2
			# Ghost only walls of the player's own pocket (shared-wall
			# neighbours and the far side of a dungeon mass stay solid)
			# and only near the player, between camera and player.
			var near_player := false
			if int(b["id"]) == player_b and _player_cell.x >= 0:
				var ppocket: int = _cell_pocket[_player_cell.y * _map_w + _player_cell.x]
				var to_wall := Vector2(float(cx - _player_cell.x),
					float(cy - _player_cell.y))
				var adjacent := false
				for d_v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var d: Vector2i = d_v
					var nx: int = cx + d.x
					var ny: int = cy + d.y
					if nx >= 0 and ny >= 0 and nx < _map_w and ny < _map_h \
							and ppocket >= 0 \
							and int(_cell_pocket[ny * _map_w + nx]) == ppocket:
						adjacent = true
				near_player = to_wall.length() <= 7.5 \
					and (adjacent or to_wall.length() <= 3.5) \
					and (to_wall.length() < 0.01 \
						or to_wall.normalized().dot(cam_dir) > 0.15)
			var target := 1.0
			if _roof_mode in ["eaves", "auto"] \
					and int(b["id"]) == player_b and facing and near_player:
				target = 0.32
			elif _roof_mode == "cutaway" and has_interior and facing:
				target = 0.12
			var cur := float((b["wall_alpha"] as Dictionary).get(idx, 1.0))
			cur = lerpf(cur, target, k)
			(b["wall_alpha"] as Dictionary)[idx] = cur
			_set_alpha((b["wall_nodes"] as Dictionary)[idx], cur)


func _cell_pos(x: int, y: int) -> Vector3:
	return Vector3(float(x) - float(_map_w - 1) / 2.0, 0.0,
		float(y) - float(_map_h - 1) / 2.0)


func _hash2(x: int, y: int, salt: int) -> int:
	var h := (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
	return absi(h)


func _vary(color: Color, x: int, y: int, amount: float) -> Color:
	# Smooth low-frequency variation in world space: neighbouring
	# cells get nearly the same factor, so large ground / wall areas
	# drift in tone instead of stepping at every cell boundary
	# (per-cell hash variation read as tile seams / Minecraft blocks).
	var fx := float(x)
	var fy := float(y)
	var wave := sin(fx * 0.53 + fy * 0.31) * 0.6 \
		+ sin(fy * 0.47 - fx * 0.23 + 1.7) * 0.4
	var f := 1.0 + wave * amount
	return Color(color.r * f, color.g * f, color.b * f, color.a)


# ------------------------------------------------------------- palette
## Chip-feel palette: representative colours sampled from the mapset
## chip BMP (converter embeds them in the crop JSON; the BMP itself is
## never bundled). Procedural parts blend toward the sampled colour
## and add the motif (plank lines, cobble joints, rock strata), so a
## Basic town, a Snow_field forest and a Dun dungeon keep their own
## colour and texture feel instead of generic grass/stone/wood.
func _pal(x: int, y: int, fallback: Color, shade: int = 0,
		blend: float = 0.85) -> Color:
	if x < 0 or y < 0 or x >= _map_w or y >= _map_h or _palette.is_empty():
		return fallback
	var entry: Dictionary = _palette.get(str(int(_chip_id_grid[y * _map_w + x])), {})
	if entry.is_empty():
		return fallback
	var key := "base" if shade == 0 else ("dark" if shade < 0 else "light")
	var arr: Array = entry.get(key, [])
	if arr.size() < 3:
		return fallback
	var c := Color(float(arr[0]), float(arr[1]), float(arr[2]), fallback.a).srgb_to_linear()
	return fallback.lerp(c, blend)


func _pal_ground(fallback: Color) -> Color:
	var entry: Dictionary = _palette.get("ground", {})
	var arr: Array = entry.get("base", [])
	if arr.size() < 3:
		return fallback
	return fallback.lerp(Color(float(arr[0]), float(arr[1]), float(arr[2])).srgb_to_linear(), 0.85)


func _pal_entry(entry: Dictionary, fallback: Color, shade: int = 0,
		blend: float = 0.85) -> Color:
	var key := "base" if shade == 0 else ("dark" if shade < 0 else "light")
	var arr: Array = entry.get(key, [])
	if arr.size() < 3:
		return fallback
	var c := Color(float(arr[0]), float(arr[1]), float(arr[2]), fallback.a).srgb_to_linear()
	return fallback.lerp(c, blend)


func _pal_wall(fallback: Color, shade: int = 0, blend: float = 0.85) -> Color:
	# Palette colour of the plain wall chip itself. Secret doors
	# use this so their colour matches a wall exactly instead of
	# their own chip.
	return _pal_entry(_wall_pal_entry, fallback, shade, blend)


func _joint_lines(p: Vector3, x: int, y: int, col: Color) -> void:
	# Cobble / stone-tile joints: a paving pattern in world space,
	# offset so no joint falls on a cell boundary. The pattern is
	# continuous across cells (period 0.5, staggered), so it reads
	# as paving, not as the tile grid.
	var soft := Color(col.r, col.g, col.b, 0.45)
	for off in [-0.25, 0.25]:
		_box(self, p + Vector3(0, 0.006, off), Vector3(1.0, 0.012, 0.03), soft)
	var stagger := 0.25 if y % 2 == 0 else -0.25
	for off in [-0.25, 0.25]:
		var vx: float = clampf(stagger + off, -0.48, 0.48)
		_box(self, p + Vector3(vx, 0.006, 0), Vector3(0.03, 0.012, 1.0), soft)

func _space_ground_cell(p: Vector3, x: int, y: int) -> void:
	# Render exactly like the space terrain of this mapset.
	# Barriers (.. / !! / a / ** antimagic) are blank in 2D and
	# the storehouse (ss) uses the space chip, so in 3D they must
	# be indistinguishable from plain ground: no pane, no posts,
	# no chest, no colour clue (user principle 2026-12-22: do not
	# break what the original PHI keeps indistinguishable).
	match _space_part:
		"cobble":
			_ground_tile(p, _vary(_pal_entry(_space_pal_entry,
				Color(0.50, 0.51, 0.56)), x, y, 0.05))
			_joint_lines(p, x, y, _pal_entry(_space_pal_entry,
				Color(0.34, 0.35, 0.40), -1))
		"floor_stone":
			_box(self, p + Vector3(0, -0.05, 0), Vector3(1.0, 0.1, 1.0),
				_vary(_pal_entry(_space_pal_entry, Color(0.48, 0.48, 0.52)), x, y, 0.06))
			_joint_lines(p, x, y, _pal_entry(_space_pal_entry,
				Color(0.30, 0.30, 0.34), -1))
		"snow":
			_ground_tile(p, _vary(_pal_entry(_space_pal_entry,
				Color(0.92, 0.94, 0.97)), x, y, 0.03))
		"sand":
			_ground_tile(p, _vary(_pal_entry(_space_pal_entry,
				Color(0.86, 0.76, 0.55)), x, y, 0.05))
		_:
			_ground_tile(p, _vary(_pal_entry(_space_pal_entry,
				Color(0.26, 0.56, 0.25)), x, y, 0.07))
			if _hash2(x, y, 11) % 3 == 0:
				_grass_tuft(p, x, y)


func _build_cell(x: int, y: int, _opts: Dictionary) -> void:
	var part := _part_at(x, y)
	var p := _cell_pos(x, y)
	match part:
		"grass":
			_terrain_tile(p, x, y, _vary(_pal(x, y, Color(0.26, 0.56, 0.25)), x, y, 0.07))
			if _hash2(x, y, 11) % 3 == 0:
				_grass_tuft(p + Vector3(0, _terrain_h_at(x, y), 0), x, y)
		"flower_grass":
			_terrain_tile(p, x, y, _vary(_pal(x, y, Color(0.29, 0.59, 0.27)), x, y, 0.07))
			_flowers(p + Vector3(0, _terrain_h_at(x, y), 0), x, y)
		"dirt":
			_terrain_tile(p, x, y, _vary(_pal(x, y, Color(0.62, 0.48, 0.34)), x, y, 0.08))
		"sand":
			_terrain_tile(p, x, y, _vary(_pal(x, y, Color(0.86, 0.76, 0.55)), x, y, 0.05))
		"cobble":
			_ground_tile(p, _vary(_pal(x, y, Color(0.50, 0.51, 0.56)), x, y, 0.05))
			_joint_lines(p, x, y, _pal(x, y, Color(0.34, 0.35, 0.40), -1))
		"stone_floor":
			_box(self, p + Vector3(0, 0.225, 0), Vector3(1.0, 0.45, 1.0),
				_vary(Color(0.62, 0.60, 0.58), x, y, 0.05))
			_box(self, p + Vector3(0, 0.465, 0), Vector3(1.0, 0.03, 1.0),
				_vary(Color(0.66, 0.64, 0.62), x, y, 0.04))
		"water", "deep_water":
			# Deep water (^) must look exactly like plain water (_),
			# with no depth or colour clue (user decision
			# 2026-12-22): same geometry, same height, and the
			# plain water chip's palette for both. The surface sits
			# a little below the surrounding ground (top at -0.12
			# against ground top 0), with a wet bank strip where
			# the water meets land.
			_water_surface(p, x, y, true)
		"wall", "metal_wall", "door", "locked_door", "secret_door_metal", \
				"secret_door_brick", "door_open", "window_wall":
			_ground_tile(p, Color(0.55, 0.50, 0.44))
			_wall_cell(p, x, y, part)
		"tree":
			var base: float = _ground_h[y * _map_w + x]
			if base > 0.0:
				_box(self, p + Vector3(0, 0.225, 0), Vector3(1.0, 0.45, 1.0), Color(0.62, 0.60, 0.58))
			else:
				_terrain_tile(p, x, y, _vary(_pal_ground(Color(0.26, 0.56, 0.25)), x, y, 0.07))
				base = _terrain_h_at(x, y)
			_tree(p + Vector3(0, base, 0), x, y)
		"rock":
			# A rock cell inside a rock/wall mass is mountain, not a
			# boulder: render the mass as rock wall (Metro @ ranges).
			var mass := 0
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if _part_at(x + d.x, y + d.y) in ["rock", "rock_wall", "cliff", "wall"]:
					mass += 1
			if mass >= 3:
				_ground_tile(p, Color(0.40, 0.38, 0.36))
				_rock_wall_cell(p, x, y, "cliff")
			else:
				_terrain_tile(p, x, y, _vary(_pal_ground(Color(0.30, 0.56, 0.27)), x, y, 0.07))
				_rock(p + Vector3(0, _terrain_h_at(x, y), 0), x, y)
		"fence":
			_terrain_tile(p, x, y, _vary(_pal_ground(Color(0.26, 0.56, 0.25)), x, y, 0.07))
			_fence(p + Vector3(0, _terrain_h_at(x, y), 0), x, y)
		"bridge":
			_bridge_cell(p, x, y)
		"stairs":
			_ground_tile(p, _vary(Color(0.28, 0.57, 0.26), x, y, 0.07))
			_stairs(p)
		"well":
			_ground_tile(p, Color(0.46, 0.47, 0.52))
			_well(p)
		"lamp":
			_ground_tile(p, Color(0.46, 0.47, 0.52))
			_lamp(p)
		"signpost":
			_terrain_tile(p, x, y, _vary(Color(0.28, 0.57, 0.26), x, y, 0.07))
			_signpost(p + Vector3(0, _terrain_h_at(x, y), 0))
		"crate":
			_terrain_tile(p, x, y, _vary(Color(0.28, 0.57, 0.26), x, y, 0.07))
			_crate(p + Vector3(0, _terrain_h_at(x, y), 0))
		"wood_floor":
			_box(self, p + Vector3(0, -0.05, 0), Vector3(1.0, 0.1, 1.0),
				_vary(_pal(x, y, Color(0.68, 0.52, 0.34)), x, y, 0.05))
			# Plank seams + grain, in the chip's dark tone.
			for dz in [-0.25, 0.25]:
				_box(self, p + Vector3(0, 0.005, dz), Vector3(1.0, 0.02, 0.045),
					_pal(x, y, Color(0.55, 0.41, 0.26), -1))
			_box(self, p + Vector3(0.18, 0.005, -0.16), Vector3(0.5, 0.015, 0.03),
				_pal(x, y, Color(0.60, 0.45, 0.28), -1))
			var frng := RandomNumberGenerator.new()
			frng.seed = _hash2(x, y, 149)
			for i in 3:
				_box(self, p + Vector3(frng.randf_range(-0.25, 0.25), 0.006,
					frng.randf_range(-0.4, 0.4)),
					Vector3(frng.randf_range(0.25, 0.55), 0.012, 0.025),
					_pal(x, y, Color(0.58, 0.43, 0.27), -1))
			if _hash2(x, y, 151) % 3 == 0:
				_cylinder(self, p + Vector3(frng.randf_range(-0.3, 0.3), 0.008,
					frng.randf_range(-0.3, 0.3)), 0.045, 0.014,
					_pal(x, y, Color(0.45, 0.32, 0.20), -1))
		"floor_stone":
			_box(self, p + Vector3(0, -0.05, 0), Vector3(1.0, 0.1, 1.0),
				_vary(_pal(x, y, Color(0.48, 0.48, 0.52)), x, y, 0.06))
			_joint_lines(p, x, y, _pal(x, y, Color(0.30, 0.30, 0.34), -1))
		"snow":
			_terrain_tile(p, x, y, _vary(_pal(x, y, Color(0.92, 0.94, 0.97)), x, y, 0.03))
		"mist_floor":
			_terrain_tile(p, x, y, _vary(_pal(x, y, Color(0.55, 0.58, 0.62)), x, y, 0.06))
		"rock_wall", "cliff":
			_ground_tile(p, Color(0.40, 0.38, 0.36))
			_rock_wall_cell(p, x, y, part)
		"glass_wall":
			_ground_tile(p, Color(0.55, 0.58, 0.60))
			_glass_wall_cell(p, x, y)
		"bars":
			_ground_tile(p, _vary(_pal_ground(Color(0.50, 0.48, 0.45)), x, y, 0.05))
			_bars_cell(p, x, y)
		"plate":
			# Pressure plate (o): a square plate set flush into the
			# ground, no seam around it (user decision 2026-12-22).
			# Only a shallow inset groove marks it as steppable.
			_ground_tile(p, _vary(_pal_ground(Color(0.50, 0.48, 0.45)), x, y, 0.04))
			_box(self, p + Vector3(0, 0.012, 0), Vector3(1.0, 0.024, 1.0),
				_pal(x, y, Color(0.60, 0.56, 0.50)))
			# Groove only on the outer edge of a plate region, so a
			# run of plates is one flush square field with no seams
			# between cells.
			var groove := _pal(x, y, Color(0.42, 0.40, 0.38), -1)
			for d_v in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				var d: Vector2i = d_v
				if _part_at(x + d.x, y + d.y) == "plate":
					continue
				_box(self, p + Vector3(d.x * 0.38, 0.026, d.y * 0.38),
					Vector3(0.80 if d.y != 0 else 0.04, 0.008,
						0.04 if d.y != 0 else 0.80), groove)
		"lava":
			_box(self, p + Vector3(0, -0.16, 0), Vector3(1.0, 0.2, 1.0),
				Color(0.30, 0.08, 0.04))
			_box(self, p + Vector3(0, -0.04, 0),
				Vector3(1.0, 0.05, 1.0), Color(0.92, 0.36, 0.08), 0.85)
			var lrng := RandomNumberGenerator.new()
			lrng.seed = _hash2(x, y, 167)
			for i in 4:
				_box(self, p + Vector3(lrng.randf_range(-0.35, 0.35), 0.0,
					lrng.randf_range(-0.35, 0.35)),
					Vector3(lrng.randf_range(0.14, 0.3), 0.03,
						lrng.randf_range(0.1, 0.22)),
					Color(0.16, 0.10, 0.09))
				_sphere(self, p + Vector3(lrng.randf_range(-0.3, 0.3), 0.02,
					lrng.randf_range(-0.3, 0.3)), 0.06,
					Color(1.0, 0.62, 0.16), Vector3(1, 0.6, 1), 0.9)
		"circle", "circle_locked":
			_ground_tile(p, _vary(_pal_ground(Color(0.48, 0.46, 0.44)), x, y, 0.05))
			_circle_cell(p, x, y, part == "circle_locked")
		"storehouse":
			_space_ground_cell(p, x, y)
		"mist":
			_ground_tile(p, _vary(_pal_ground(Color(0.45, 0.47, 0.50)), x, y, 0.05))
			_mist_cell(p, x, y)
		"barrier_monster", "barrier_intelligent", "barrier_astral", \
				"antimagic":
			_space_ground_cell(p, x, y)
		"invisible":
			# T_UNKNOWN: shown as a dark void cell so the catalog can
			# point at it; in game it is simply not drawn / impassable.
			_box(self, p + Vector3(0, -0.06, 0), Vector3(1.0, 0.12, 1.0),
				Color(0.08, 0.08, 0.11))
		_:
			_ground_tile(p, Color(0.5, 0.5, 0.5))
	# Cheap AO: a soft dark strip where open ground meets a wall,
	# so buildings sit on the ground instead of floating on it.
	if not (part in WALL_PARTS) and not (part in ["water", "deep_water"]):
		for d_v in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var d: Vector2i = d_v
			if _part_at(x + d.x, y + d.y) in WALL_PARTS:
				var strip := _box(self,
					p + Vector3(d.x * 0.43, 0.02, d.y * 0.43),
					Vector3(0.14 if d.x != 0 else 1.0, 0.012,
						0.14 if d.y != 0 else 1.0),
					Color(0.05, 0.05, 0.06, 0.15))
				strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _ground_tile(p: Vector3, color: Color) -> void:
	# One flush slab whose top is the ground surface. No inset top
	# plate and no per-cell speckle patches: those drew a bevel and
	# a pattern break on every cell, so fields read as a grid of
	# blocks (tile seams). Tone drift comes from _vary (smooth in
	# world space) and the triplanar grain texture, both continuous
	# across cell boundaries.
	var slab := _box(self, p + Vector3(0, -0.09, 0), Vector3(1.0, 0.18, 1.0), color)
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------- parts

func _water_mat(col: Color) -> StandardMaterial3D:
	# Smooth water material: no grain texture (its repeat lattice
	# read as a grid on the flat surface) and no per-cell bobbing.
	# One shared colour for every water cell, so neighbouring cells
	# meet with no visible seam.
	var key := "__water|" + col.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.35
	_mats[key] = m
	return m


func _water_surface(p: Vector3, x: int, y: int, bank: bool) -> void:
	# Water surface a little below the surrounding ground: ground
	# top is y=0, water top is y=-0.12. Every cell uses the same
	# smooth material and colour (deep water included, so the two
	# stay indistinguishable), hence no lattice seams. A dark wet
	# strip along land-facing edges makes the step read as a
	# shoreline.
	_box(self, p + Vector3(0, -0.32, 0), Vector3(1.0, 0.2, 1.0),
		Color(0.16, 0.30, 0.42))
	var wcol := Color(0.14, 0.42, 0.72)
	var warr: Array = _water_pal_entry.get("base", [])
	if warr.size() >= 3:
		wcol = wcol.lerp(Color(float(warr[0]), float(warr[1]),
			float(warr[2])).srgb_to_linear(), 0.85)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.0, 0.06, 1.0)
	mi.mesh = mesh
	mi.position = p + Vector3(0, -0.15, 0)
	mi.material_override = _water_mat(wcol)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if bank:
		var wet := _vary(_pal_ground(Color(0.42, 0.38, 0.30)), x, y, 0.04)
		for d_v in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var d: Vector2i = d_v
			if not (_part_at(x + d.x, y + d.y) in ["water", "deep_water", "bridge"]):
				var strip := _box(self,
					p + Vector3(d.x * 0.44, -0.105, d.y * 0.44),
					Vector3(0.12 if d.x != 0 else 1.0, 0.03,
						0.12 if d.y != 0 else 1.0), wet)
				strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _circle_cell(p: Vector3, x: int, y: int, locked: bool) -> void:
	# Protection circle (x) / locked circle (%): a treasure chest
	# (user decision 2026-12-22). The locked circle is the plain
	# closed chest, no seal or lock decoration. The plain (open)
	# circle is the same chest with its lid thrown back; inside is
	# the top item from the board data, or nothing when empty.
	# Rich dark walnut with brass fittings (user instruction
	# 2026-12-22: a deeper brown, cooler-looking chest). The same
	# colours serve the open and locked chests; the locked one
	# stays plain, with no seal or oversized lock added.
	var wood := Color(0.255, 0.125, 0.060)
	var wood_light := Color(0.340, 0.180, 0.090)
	var wood_dark := Color(0.145, 0.065, 0.032)
	var brass := Color(0.760, 0.500, 0.165)
	var brass_dark := Color(0.500, 0.315, 0.095)
	var holder := Node3D.new()
	holder.position = p
	add_child(holder)
	# Body, dark plinth and plank seams on the front/back faces.
	_box(holder, Vector3(0, 0.035, 0), Vector3(0.82, 0.07, 0.62), wood_dark)
	_box(holder, Vector3(0, 0.24, 0), Vector3(0.78, 0.42, 0.58), wood)
	for dz in [-0.292, 0.292]:
		for dy in [0.17, 0.31]:
			_box(holder, Vector3(0, dy, dz), Vector3(0.78, 0.022, 0.012), wood_dark)
		# A slightly lighter centre plank catches the light and
		# keeps the dark body from reading as one flat block.
		_box(holder, Vector3(0, 0.24, dz), Vector3(0.70, 0.105, 0.008), wood_light)
	# Brass bands around the body, with rivets on the front face.
	for dx in [-0.27, 0.27]:
		_box(holder, Vector3(dx, 0.24, 0), Vector3(0.09, 0.44, 0.60), brass)
		for dy in [0.10, 0.24, 0.38]:
			var rivet := _sphere(holder, Vector3(dx, dy, 0.302), 0.020,
				brass_dark, Vector3(1, 1, 0.45))
			rivet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Corner brackets tie the bands and plinth together.
	for dx in [-0.382, 0.382]:
		for dz in [-0.282, 0.282]:
			_box(holder, Vector3(dx, 0.24, dz), Vector3(0.035, 0.42, 0.035), brass_dark)
	# Central latch plate and keyhole on the front. This is a
	# functional fitting, not decoration: the locked chest gets
	# no seal, chain or oversized padlock.
	_box(holder, Vector3(0, 0.355, 0.300), Vector3(0.17, 0.20, 0.025), brass_dark)
	_box(holder, Vector3(0, 0.355, 0.315), Vector3(0.125, 0.155, 0.018), brass)
	var keyhole := _cylinder(holder, Vector3(0, 0.385, 0.328), 0.027, 0.018,
		Color(0.035, 0.025, 0.018))
	keyhole.rotation_degrees.x = 90
	_box(holder, Vector3(0, 0.335, 0.328), Vector3(0.026, 0.065, 0.018),
		Color(0.035, 0.025, 0.018))
	if not locked:
		# Open chest: dark cavity with rim frame. The contents are
		# whatever the board data says is on top of the circle pile
		# (user instruction 2026-12-22): no fixed gold/gems. With no
		# item the chest is simply empty.
		_box(holder, Vector3(0, 0.43, 0), Vector3(0.68, 0.06, 0.48),
			Color(0.075, 0.045, 0.028))
		for dz in [-0.26, 0.26]:
			_box(holder, Vector3(0, 0.465, dz), Vector3(0.80, 0.05, 0.07), brass_dark)
		for dx in [-0.365, 0.365]:
			_box(holder, Vector3(dx, 0.465, 0), Vector3(0.07, 0.05, 0.46), brass_dark)
		var top_item: Dictionary = _circle_items.get(y * _map_w + x, {})
		if not top_item.is_empty():
			_circle_item(holder, top_item)
	# Rounded lid on a hinge at the back (north) edge: closed for
	# the locked chest, thrown back past vertical for the open one.
	var hinge := Node3D.new()
	hinge.position = Vector3(0, 0.45, -0.29)
	hinge.rotation_degrees.x = 0.0 if locked else -108.0
	holder.add_child(hinge)
	var lid := _cylinder(hinge, Vector3(0, 0, 0.29), 0.29, 0.78, wood_light)
	lid.rotation_degrees = Vector3(0, 0, 90)
	lid.scale = Vector3(1.0, 1.0, 0.72)
	for dx in [-0.40, 0.40]:
		var cap := _cylinder(hinge, Vector3(dx, 0, 0.29), 0.30, 0.05, wood_dark)
		cap.rotation_degrees = Vector3(0, 0, 90)
		cap.scale = Vector3(1.0, 1.0, 0.72)
	for dx in [-0.27, 0.27]:
		var band := _cylinder(hinge, Vector3(dx, 0, 0.29), 0.305, 0.09, brass)
		band.rotation_degrees = Vector3(0, 0, 90)
		band.scale = Vector3(1.0, 1.0, 0.72)
	# Locked circle: a plain closed chest with no decoration (user
	# instruction 2026-12-22: no red seal, no big lock). Open vs
	# locked reads from the lid alone.

func _circle_item(holder: Node3D, item: Dictionary) -> void:
	# The top item of an open circle, as a small solid resting in
	# the chest mouth. Kind comes from item.kind, else is guessed
	# from the name/graphic keywords; unknown items get a parcel
	# plus the name label, so filled never reads as empty.
	var name := String(item.get("name", ""))
	var graphic := String(item.get("graphic", ""))
	var kind := String(item.get("kind", "")).to_lower()
	if kind == "":
		var probe := (name + " " + graphic).to_lower()
		for pair in [["sword", "sword"], ["blade", "sword"],
				["shield", "shield"], ["potion", "potion"],
				["bottle", "potion"], ["elixir", "potion"],
				["gem", "gem"], ["jewel", "gem"], ["crystal", "gem"],
				["coin", "coin"], ["gold", "coin"], ["book", "book"],
				["tome", "book"], ["key", "key"], ["armor", "armor"],
				["armour", "armor"], ["mail", "armor"], ["bow", "bow"],
				["staff", "staff"], ["wand", "staff"], ["ring", "ring"]]:
			if probe.contains(pair[0]):
				kind = pair[1]
				break
	var col := Color(0.72, 0.60, 0.42)
	if item.has("color"):
		col = Color.html(String(item["color"]))
	var metal := Color(0.72, 0.75, 0.80)
	var gold := Color(0.88, 0.70, 0.32)
	match kind:
		"sword":
			var blade := _box(holder, Vector3(0.02, 0.58, 0),
				Vector3(0.62, 0.035, 0.10), metal)
			blade.rotation_degrees = Vector3(0, -18, 14)
			var guard := _box(holder, Vector3(-0.24, 0.50, 0.08),
				Vector3(0.05, 0.05, 0.24), gold)
			guard.rotation_degrees.y = -18
			var grip := _cylinder(holder, Vector3(-0.33, 0.47, 0.11),
				0.035, 0.16, Color(0.35, 0.24, 0.16))
			grip.rotation_degrees = Vector3(0, -18, 104)
		"shield":
			var sh := _cylinder(holder, Vector3(0, 0.52, 0), 0.24, 0.06, col)
			sh.rotation_degrees = Vector3(72, 0, 0)
			var boss := _sphere(holder, Vector3(0, 0.56, 0.05), 0.08, gold,
				Vector3(1, 0.7, 1))
			boss.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"potion":
			_sphere(holder, Vector3(0, 0.50, 0), 0.15,
				Color(0.35, 0.65, 0.95) if not item.has("color") else col,
				Vector3(1, 0.92, 1))
			_cylinder(holder, Vector3(0, 0.66, 0), 0.055, 0.14,
				Color(0.55, 0.75, 0.90))
			_cylinder(holder, Vector3(0, 0.75, 0), 0.065, 0.06,
				Color(0.62, 0.48, 0.30))
		"gem":
			var gem := _cone(holder, Vector3(0, 0.56, 0), 0.17, 0.30,
				Color(0.85, 0.30, 0.38) if not item.has("color") else col)
			gem.rotation_degrees.x = 180
		"coin":
			for i in 5:
				_cylinder(holder, Vector3(-0.14 + float(i % 3) * 0.14,
					0.46 + float(i / 3) * 0.05,
					-0.08 + float(i % 2) * 0.16), 0.085, 0.035, gold)
		"book":
			var bk := _box(holder, Vector3(0, 0.50, 0),
				Vector3(0.42, 0.11, 0.32),
				Color(0.45, 0.22, 0.20) if not item.has("color") else col)
			bk.rotation_degrees.y = -14
			var pages := _box(holder, Vector3(0.015, 0.505, 0),
				Vector3(0.40, 0.07, 0.30), Color(0.92, 0.88, 0.78))
			pages.rotation_degrees.y = -14
		"key":
			var ring := _sphere(holder, Vector3(-0.16, 0.52, 0), 0.11, gold,
				Vector3(1, 1, 0.35))
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_box(holder, Vector3(0.08, 0.52, 0), Vector3(0.38, 0.05, 0.05), gold)
			_box(holder, Vector3(0.22, 0.46, 0), Vector3(0.05, 0.12, 0.05), gold)
		"armor":
			_box(holder, Vector3(0, 0.55, 0), Vector3(0.44, 0.34, 0.26), metal)
			for dx in [-0.30, 0.30]:
				_sphere(holder, Vector3(dx, 0.68, 0), 0.13, metal)
		"bow", "staff":
			var shaft := _cylinder(holder, Vector3(0, 0.58, 0), 0.03, 0.78,
				Color(0.48, 0.36, 0.22))
			shaft.rotation_degrees.z = 68
			_sphere(holder, Vector3(0.34, 0.72, 0), 0.07,
				Color(0.55, 0.80, 0.95) if kind == "staff" else gold)
		"ring":
			_sphere(holder, Vector3(0, 0.52, 0), 0.13, gold, Vector3(1, 1, 0.4))
			_sphere(holder, Vector3(0, 0.64, 0.03), 0.055,
				Color(0.85, 0.30, 0.38))
		_:
			# Unknown item: a wrapped parcel, distinct from empty.
			var parcel := _box(holder, Vector3(0, 0.52, 0),
				Vector3(0.44, 0.24, 0.34), col)
			parcel.rotation_degrees.y = -10
			var ribbon := _box(holder, Vector3(0, 0.53, 0),
				Vector3(0.46, 0.25, 0.08), Color(0.75, 0.32, 0.30))
			ribbon.rotation_degrees.y = -10
	var label_text := name if name != "" else graphic
	if label_text != "":
		var lab := Label3D.new()
		lab.text = label_text
		lab.font_size = 48
		lab.pixel_size = 0.0042
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.no_depth_test = true
		lab.modulate = Color(1, 0.96, 0.85)
		lab.outline_size = 10
		lab.outline_modulate = Color(0.05, 0.05, 0.08)
		lab.position = Vector3(0, 1.02, 0)
		holder.add_child(lab)


func _mist_cell(p: Vector3, x: int, y: int) -> void:
	# Mist (//): overlapping flattened translucent spheres with
	# deterministic offsets; neighbours merge into one drifting
	# bank and figures inside are half-hidden. No slab edges.
	var rng := RandomNumberGenerator.new()
	rng.seed = _hash2(x, y, 173)
	for i in 4:
		var h := 0.24 + float(i) * 0.28
		var puff := _sphere(self, p + Vector3(rng.randf_range(-0.16, 0.16),
			h, rng.randf_range(-0.16, 0.16)), rng.randf_range(0.5, 0.68),
			Color(0.82, 0.86, 0.90, 0.16 - float(i) * 0.025),
			Vector3(1.15, 0.42, 1.15))
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _grass_tuft(p: Vector3, x: int, y: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _hash2(x, y, 21)
	for i in 3:
		var off := Vector3(rng.randf_range(-0.32, 0.32), 0.09, rng.randf_range(-0.32, 0.32))
		_cone(self, p + off, 0.07, 0.2, _pal(x, y, Color(0.30, 0.58, 0.26), -1, 0.7))


func _flowers(p: Vector3, x: int, y: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _hash2(x, y, 31)
	var cols := [Color(0.95, 0.45, 0.55), Color(0.98, 0.85, 0.35), Color(0.95, 0.95, 0.95)]
	for i in 6:
		var off := Vector3(rng.randf_range(-0.36, 0.36), 0.07, rng.randf_range(-0.36, 0.36))
		_sphere(self, p + off, 0.055, cols[i % cols.size()])


func _exposed_face(x: int, y: int, bid: int) -> float:
	# Yaw (degrees) of the face a door/window panel should sit on:
	# exterior-facing first, then courtyard, then any non-wall side.
	var dirs := [[0, 1, 0.0], [1, 0, 90.0], [0, -1, 180.0], [-1, 0, -90.0]]
	for want in ["exterior", "courtyard", "open"]:
		for d in dirs:
			var nx: int = x + int(d[0])
			var ny: int = y + int(d[1])
			if _part_at(nx, ny) in WALL_PARTS:
				continue
			var nidx := ny * _map_w + nx
			var inside := nx >= 0 and ny >= 0 and nx < _map_w and ny < _map_h
			if want == "exterior" and (not inside or _exterior_cells.has(nidx)):
				return float(d[2])
			if want == "courtyard" and bid >= 0 and inside \
					and (_buildings[bid]["courtyard"] as Dictionary).has(nidx):
				return float(d[2])
			if want == "open":
				return float(d[2])
	return 0.0

func _wall_cell(p: Vector3, x: int, y: int, part: String) -> void:
	# One holder per wall cell, registered on its building so the
	# camera-facing walls can ghost out with the roof (dollhouse).
	var holder := Node3D.new()
	add_child(holder)
	var bid: int = _cell_building[y * _map_w + x]
	if bid >= 0:
		(_buildings[bid]["wall_nodes"] as Dictionary)[y * _map_w + x] = holder
	var wall_h := _wall_h_at(x, y)
	var stories := 1
	if bid >= 0:
		stories = int(_buildings[bid]["stories"])
	# Secret doors (Z metal / $ brick) must look exactly like a
	# plain wall, with no clue at all (user decision 2026-12-22):
	# no door panel, no seam, and even the palette is borrowed
	# from a neighbouring plain wall cell so the colour cannot
	# give it away either.
	var pal_x := x
	var pal_y := y
	# Z is sent as HH (metal wall) and $ as ## (plain wall) in 2D,
	# so each secret door borrows that wall type's palette.
	var secret_entry: Dictionary = {}
	if part == "secret_door_metal":
		pal_x = -1
		secret_entry = _metal_pal_entry
	elif part == "secret_door_brick":
		pal_x = -1
		secret_entry = _wall_pal_entry
	# Metal wall (H) is grey like the original chip (user
	# decision 2026-12-22); the secret metal door (Z) uses the
	# exact same greys so it cannot be told apart.
	var is_metal := part in ["metal_wall", "secret_door_metal"]
	# Non-metal walls are brick (user decision 2026-12-22): the
	# body is pale mortar and individual bricks with staggered
	# joints and colour variation sit on the exposed faces. The
	# secret brick door ($) uses the exact same formula.
	var plaster := _vary(Color(0.58, 0.60, 0.64), x, y, 0.03) if is_metal \
		else _vary(_pal(pal_x, pal_y, Color(0.76, 0.68, 0.58), 0, 0.55)
		if pal_x >= 0 else _pal_entry(secret_entry, Color(0.76, 0.68, 0.58), 0, 0.55), x, y, 0.03)
	_box(holder, p + Vector3(0, 0.14, 0), Vector3(1.0, 0.28, 1.0),
		Color(0.38, 0.40, 0.44) if is_metal else Color(0.55, 0.52, 0.50))
	_box(holder, p + Vector3(0, wall_h / 2.0 + 0.1, 0), Vector3(1.0, wall_h, 1.0), plaster)
	# Wall-top cap in the chip's dark tone: thick/shared walls would
	# otherwise show a wide white slab where the roof would be.
	_box(holder, p + Vector3(0, wall_h + 0.12, 0), Vector3(1.0, 0.05, 1.0),
		Color(0.40, 0.42, 0.46) if is_metal
		else _pal(pal_x, pal_y, Color(0.66, 0.57, 0.45), -1, 0.55) if pal_x >= 0
		else _pal_entry(secret_entry, Color(0.66, 0.57, 0.45), -1, 0.55))
	# Timber frame band under the eaves on exposed faces, plus a
	# storey band so multi-storey facades read as stacked floors.
	var timber := Color(0.32, 0.34, 0.38) if is_metal else Color(0.42, 0.30, 0.20)
	var bands := [wall_h - 0.02]
	if stories > 1:
		bands.append(WALL_H + 0.1)
	for band_y in bands:
		if not (_part_at(x, y + 1) in WALL_PARTS):
			_box(holder, p + Vector3(0, band_y, 0.5), Vector3(1.0, 0.12, 0.05), timber)
		if not (_part_at(x, y - 1) in WALL_PARTS):
			_box(holder, p + Vector3(0, band_y, -0.5), Vector3(1.0, 0.12, 0.05), timber)
		if not (_part_at(x + 1, y) in WALL_PARTS):
			_box(holder, p + Vector3(0.5, band_y, 0), Vector3(0.05, 0.12, 1.0), timber)
		if not (_part_at(x - 1, y) in WALL_PARTS):
			_box(holder, p + Vector3(-0.5, band_y, 0), Vector3(0.05, 0.12, 1.0), timber)
	# Face texture on exposed sides: horizontal courses with offset
	# vertical joints (brick/plaster feel in the chip's dark tone),
	# deterministic speckle blocks, and a dark base strip (AO) so
	# the wall meets the ground with weight. Flat plaster alone read
	# as untextured card.
	var course := plaster.darkened(0.16) if is_metal \
		else _pal(pal_x, pal_y, plaster.darkened(0.13), -1, 0.5) if pal_x >= 0 \
		else _pal_entry(secret_entry, plaster.darkened(0.13), -1, 0.5)
	for dir_v2 in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		var dir2: Vector2i = dir_v2
		if _part_at(x + dir2.x, y + dir2.y) in WALL_PARTS:
			continue
		var face_off := Vector3(dir2.x * 0.5, 0, dir2.y * 0.5)
		var tang := Vector3(dir2.y, 0, dir2.x)
		if not is_metal:
			# Brick courses: staggered joints, per-brick colour
			# variation, mortar gaps showing the pale body.
			var brick_base := _pal(pal_x, pal_y, Color(0.60, 0.34, 0.24), 0, 0.35) \
				if pal_x >= 0 else _pal_entry(secret_entry, Color(0.60, 0.34, 0.24), 0, 0.35)
			var rows := 7
			for row in rows:
				var by := 0.20 + (float(row) + 0.5) * (wall_h - 0.12) / float(rows)
				var bh := (wall_h - 0.12) / float(rows) - 0.035
				var centers: Array = [-0.375, -0.125, 0.125, 0.375] \
					if row % 2 == 0 else [-0.44, -0.25, 0.0, 0.25, 0.44]
				for ci in centers.size():
					var off: float = centers[ci]
					var bw := 0.11 if absi(int(off * 100.0)) == 44 else 0.215
					var hv := float(_hash2(x * 7 + ci * 13 + dir2.x * 3,
						y * 11 + row * 17 + dir2.y * 5, 97) % 100) / 100.0
					var bcol := brick_base.lightened(hv * 0.16 - 0.05)
					if hv > 0.82:
						bcol = bcol.darkened(0.18)
					var bp: Vector3 = p + face_off * 1.02 + tang * off + Vector3(0, by, 0)
					if dir2.y != 0:
						_box(holder, bp, Vector3(bw, bh, 0.03), bcol)
					else:
						_box(holder, bp, Vector3(0.03, bh, bw), bcol)
		for row in range(1, 4) if is_metal else []:
			var ly := 0.28 + float(row) * (wall_h - 0.28) / 4.0
			if dir2.y != 0:
				_box(holder, p + face_off + Vector3(0, ly, 0),
					Vector3(0.98, 0.035, 0.03), course)
			else:
				_box(holder, p + face_off + Vector3(0, ly, 0),
					Vector3(0.03, 0.035, 0.98), course)
			var joff := 0.25 if (row + x + y) % 2 == 0 else -0.25
			_box(holder, p + face_off + tang * joff + Vector3(0, ly - 0.16, 0),
				Vector3(0.035 if dir2.y != 0 else 0.03, 0.30,
					0.03 if dir2.y != 0 else 0.035), course)
		_box(holder, p + face_off + Vector3(0, 0.10, 0),
			Vector3(0.98 if dir2.y != 0 else 0.04, 0.20,
				0.04 if dir2.y != 0 else 0.98), Color(0.10, 0.09, 0.08, 0.35))
	# Cornice / eave trim on the wall top (the default building
	# finish: no inferred roof, see _detect_buildings). Exterior and
	# courtyard faces get a layered ledge protruding outward only,
	# so the interior stays open; interior faces get a flush rim.
	var eave_cols := [Color(0.72, 0.34, 0.26), Color(0.36, 0.44, 0.62),
		Color(0.55, 0.38, 0.26), Color(0.42, 0.52, 0.44)]
	var eave_col: Color = eave_cols[absi(bid) % eave_cols.size()] if bid >= 0 \
		else Color(0.55, 0.38, 0.26)
	if bid >= 0:
		var ec := String(_buildings[bid].get("eave_color", ""))
		if ec == "":
			ec = String(_buildings[bid].get("roof_color", ""))
		if ec != "":
			eave_col = Color.html(ec)
		else:
			# Eave tone from the wall chip itself, not a candy palette.
			eave_col = _pal(pal_x, pal_y, eave_col, -1, 0.7) if pal_x >= 0 \
				else _pal_entry(secret_entry, eave_col, -1, 0.7)
	if is_metal:
		eave_col = Color(0.45, 0.47, 0.51)
	for dir_v in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		var dir: Vector2i = dir_v
		var nx := x + dir.x
		var ny := y + dir.y
		if _part_at(nx, ny) in WALL_PARTS:
			continue
		var nidx := ny * _map_w + nx
		var is_interior := bid >= 0 and nx >= 0 and ny >= 0 \
			and nx < _map_w and ny < _map_h \
			and (_buildings[bid]["interior"] as Dictionary).has(nidx)
		if is_interior:
			_eave_segment(holder, p, dir, wall_h, timber, true)
		elif nx < 0 or ny < 0 or nx >= _map_w or ny >= _map_h \
				or _exterior_cells.has(nidx) \
				or (bid >= 0 and (_buildings[bid]["courtyard"] as Dictionary).has(nidx)):
			_eave_segment(holder, p, dir, wall_h, eave_col, false,
				_part_at(nx + dir.x, ny + dir.y) in WALL_PARTS)
	# Door / window panels face the exposed side (exterior first):
	# real houses have doors and windows on every side, and a panel
	# fixed to the south face ends up inside the room or in the wall.
	# Plain wall cells get no invented windows: in real data the
	# window terrain (|) is the window.
	var face := _exposed_face(x, y, bid)
	if part in ["door", "door_open", "locked_door"]:
		var dh := Node3D.new()
		dh.position = p
		dh.rotation_degrees.y = face
		holder.add_child(dh)
		var door_col := _pal(x, y, Color(0.45, 0.30, 0.18), 0, 0.6)
		if part == "door_open":
			var leaf := _box(dh, Vector3(-0.42, 0.62, 0.72),
				Vector3(0.52, 1.24, 0.06), door_col)
			leaf.rotation_degrees.y = 62.0
			_box(dh, Vector3(0.05, 0.62, 0.5), Vector3(0.42, 1.24, 0.03),
				Color(0.10, 0.08, 0.07))
		else:
			_box(dh, Vector3(0, 0.62, 0.5), Vector3(0.52, 1.24, 0.07), door_col)
		_box(dh, Vector3(0, 1.28, 0.52), Vector3(0.66, 0.1, 0.06), timber)
		for py in [0.32, 0.62, 0.92]:
			_box(dh, Vector3(0, py, 0.545), Vector3(0.44, 0.03, 0.02),
				door_col.darkened(0.30))
		if part == "locked_door":
			# Keyhole plate + padlock body so locked reads at a glance.
			_box(dh, Vector3(0.17, 0.62, 0.55), Vector3(0.12, 0.20, 0.04),
				Color(0.78, 0.64, 0.28))
			_box(dh, Vector3(0.17, 0.50, 0.58), Vector3(0.16, 0.16, 0.07),
				Color(0.42, 0.43, 0.47))
			_sphere(dh, Vector3(0.17, 0.64, 0.58), 0.035, Color(0.10, 0.09, 0.08))
		else:
			_sphere(dh, Vector3(0.17, 0.62, 0.56), 0.045,
				Color(0.85, 0.70, 0.30))
		_box(dh, Vector3(0, 0.04, 0.62), Vector3(0.7, 0.08, 0.3), Color(0.62, 0.60, 0.58))
	elif part == "window_wall":
		var wh := Node3D.new()
		wh.position = p
		wh.rotation_degrees.y = face
		holder.add_child(wh)
		_window_panel(wh, Vector3(0, 0.95, 0.5), 0.0)
	# Secret doors also get the upper windows a plain wall would:
	# any difference at all would be a clue.
	if stories > 1 and not (part in ["door", "door_open", "locked_door"]):
		var uy := wall_h - 0.52
		if not (_part_at(x, y + 1) in WALL_PARTS):
			_window_panel(holder, p + Vector3(0, uy, 0.5), 0.0)
		if not (_part_at(x, y - 1) in WALL_PARTS):
			_window_panel(holder, p + Vector3(0, uy, -0.5), 180.0)
		if not (_part_at(x + 1, y) in WALL_PARTS):
			_window_panel(holder, p + Vector3(0.5, uy, 0), 90.0)
		if not (_part_at(x - 1, y) in WALL_PARTS):
			_window_panel(holder, p + Vector3(-0.5, uy, 0), 90.0)


func _register_wall_holder(holder: Node3D, x: int, y: int) -> void:
	add_child(holder)
	var bid: int = _cell_building[y * _map_w + x]
	if bid >= 0:
		(_buildings[bid]["wall_nodes"] as Dictionary)[y * _map_w + x] = holder


func _compute_rock_depth() -> void:
	# Distance (in cells) from each rock-mass cell to the nearest
	# non-rock cell, by BFS. The mountain profile falls off toward
	# the rim using this, so a rock range reads as a mountain mass
	# with slopes and a rounded ridge, not a flat-topped block
	# (user request 2026-12-22).
	_rock_depth.clear()
	_rock_depth.resize(_map_w * _map_h)
	var queue: Array = []
	for y in _map_h:
		for x in _map_w:
			var i: int = y * _map_w + x
			if _part_grid[i] in ["rock_wall", "cliff", "rock"]:
				_rock_depth[i] = 999
			else:
				_rock_depth[i] = 0
				queue.append(Vector2i(x, y))
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		var cd: int = int(_rock_depth[c.y * _map_w + c.x])
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = c.x + d.x
			var ny: int = c.y + d.y
			if nx < 0 or ny < 0 or nx >= _map_w or ny >= _map_h:
				continue
			var ni: int = ny * _map_w + nx
			if int(_rock_depth[ni]) > cd + 1:
				_rock_depth[ni] = cd + 1
				queue.append(Vector2i(nx, ny))


func _rock_depth_at(wx: float, wz: float) -> float:
	# Bilinear depth at a world point (cell-centre coordinates), so
	# the profile is smooth across cell boundaries.
	if _rock_depth.size() != _map_w * _map_h:
		return 3.0
	var x0 := clampi(int(floor(wx)), 0, _map_w - 1)
	var y0 := clampi(int(floor(wz)), 0, _map_h - 1)
	var x1 := mini(x0 + 1, _map_w - 1)
	var y1 := mini(y0 + 1, _map_h - 1)
	var fx := clampf(wx - float(x0), 0.0, 1.0)
	var fz := clampf(wz - float(y0), 0.0, 1.0)
	var top := lerpf(float(_rock_depth[y0 * _map_w + x0]),
		float(_rock_depth[y0 * _map_w + x1]), fx)
	var bot := lerpf(float(_rock_depth[y1 * _map_w + x0]),
		float(_rock_depth[y1 * _map_w + x1]), fx)
	return lerpf(top, bot, fz)


func _rock_height(wx: float, wz: float, part: String) -> float:
	# Continuous height field for a rock mass, in cell coordinates.
	# Neighbouring cells sample the same function along their shared
	# edge, so the top surface joins up with no step and no per-cell
	# dome sitting on the mass (user request 2026-12-22: the top
	# read as round stones piled on the mountain; make it one
	# continuous rock from face to top).
	var base_h := 2.3 if part == "cliff" else 1.9
	var wave := 0.5 + 0.5 * sin(wx * 0.37 + 1.3) * cos(wz * 0.31 - 0.8) \
		+ 0.25 * sin((wx + wz) * 0.21 + 2.0)
	var fine := 0.035 * sin(wx * 1.63 + wz * 1.21 + 0.7) \
		+ 0.025 * sin(wz * 2.11 - wx * 0.83)
	# Mountain profile: shave the flat top down toward the rim.
	# Height rises with depth into the mass and levels into a
	# rounded ridge, instead of a plateau ending in a block edge.
	var depth := _rock_depth_at(wx, wz)
	var f := 1.0 - exp(-maxf(depth - 0.35, 0.0) / 1.35)
	return 0.85 + (base_h + wave * 0.36 - 0.85) * f + fine * f


func _rock_color(base: Color, wx: float, wy: float, wz: float) -> Color:
	# Vertex colour for the rock mass: gentle world-space tone drift
	# plus strata bands keyed to absolute height (gently waved), so
	# a band runs unbroken across cells and continues from the face
	# up over the top surface instead of stopping at the rim.
	var drift := 1.0 + 0.05 * sin(wx * 0.53 + wz * 0.31) \
		+ 0.03 * sin(wz * 0.47 - wx * 0.23 + 1.7)
	var c := Color(base.r * drift, base.g * drift, base.b * drift, base.a)
	var phase := (wy + 0.06 * sin(wx * 0.9) + 0.04 * sin(wz * 1.1)) / 0.5
	var frac := phase - floorf(phase)
	if frac < 0.16:
		c = c.lerp(c.darkened(0.30), 0.75 * (1.0 - frac / 0.16))
	# Vertex colours are read as sRGB, while the palette colours
	# here are linear; convert back or the rock renders near-black.
	return c.linear_to_srgb()


func _rock_mat() -> StandardMaterial3D:
	if _mats.has("__rock"):
		return _mats["__rock"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _grain_texture()
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.6, 0.6, 0.6)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 1.0
	_mats["__rock"] = m
	return m


func _rock_wall_cell(p: Vector3, x: int, y: int, part: String) -> void:
	# Dungeon rock / field cliff: no eave, no window. One continuous
	# rock mass per cell, built as a height-field top whose edge
	# heights come from the shared world-space height function, so
	# adjacent cells join into a single mountain surface; exposed
	# sides drop from that same top edge to below ground, with the
	# strata vertex colours continuing from face to top. No dome,
	# no cap stone, no flush block underneath. Registered as a wall
	# node so the camera-facing side can ghost while the player is
	# in a pocket (dungeon corridor visibility).
	var holder := Node3D.new()
	_register_wall_holder(holder, x, y)
	var col := _pal(x, y, Color(0.45, 0.42, 0.40), 0, 0.8)
	if part == "cliff":
		col = _pal(x, y, Color(0.52, 0.47, 0.42), 0, 0.8)
	var n := 8  # top grid subdivisions per cell edge
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Top surface: subdivided height field over the cell footprint.
	for j in n:
		for i in n:
			var quad: Array = []
			for corner in [Vector2i(i, j), Vector2i(i + 1, j),
					Vector2i(i, j + 1), Vector2i(i + 1, j + 1)]:
				var u := float(corner.x) / float(n) - 0.5
				var v := float(corner.y) / float(n) - 0.5
				var wx := float(x) + u
				var wz := float(y) + v
				var hy := _rock_height(wx, wz, part)
				var dhx := (_rock_height(wx + 0.05, wz, part)
					- _rock_height(wx - 0.05, wz, part)) / 0.1
				var dhz := (_rock_height(wx, wz + 0.05, part)
					- _rock_height(wx, wz - 0.05, part)) / 0.1
				quad.append([Vector3(u, hy, v),
					_rock_color(col, wx, hy, wz),
					Vector3(-dhx, 1.0, -dhz).normalized()])
			for idx in [0, 2, 1, 1, 2, 3]:
				st.set_color(quad[idx][1])
				st.set_normal(quad[idx][2])
				st.add_vertex(quad[idx][0])
	# Exposed sides: strips from the top edge down below ground.
	# Traversal direction per side keeps the outward normal facing
	# away from the mass; rows at absolute heights carry the strata
	# colours down the face.
	var sides := [
		[Vector2i(0, 1), Vector2(-0.5, 0.5), Vector2(1, 0)],
		[Vector2i(0, -1), Vector2(0.5, -0.5), Vector2(-1, 0)],
		[Vector2i(1, 0), Vector2(0.5, 0.5), Vector2(0, -1)],
		[Vector2i(-1, 0), Vector2(-0.5, -0.5), Vector2(0, 1)],
	]
	var levels := [99.0, 1.85, 1.6, 1.35, 1.1, 0.85, 0.6, 0.35, 0.1, -0.35]
	for side in sides:
		var d: Vector2i = side[0]
		if _part_at(x + d.x, y + d.y) in ["rock_wall", "cliff"]:
			continue
		var start: Vector2 = side[1]
		var step: Vector2 = side[2]
		for i in n:
			var cols: Array = []
			for k in 2:
				var t := float(i + k) / float(n)
				var ex := start.x + step.x * t
				var ez := start.y + step.y * t
				var wx := float(x) + ex
				var wz := float(y) + ez
				var top := _rock_height(wx, wz, part)
				var column: Array = []
				for level in levels:
					var vy := minf(level, top)
					column.append([Vector3(ex, vy, ez),
						_rock_color(col, wx, vy, wz),
						Vector3(d.x, 0, d.y)])
				cols.append(column)
			for r in levels.size() - 1:
				var quad := [cols[0][r], cols[0][r + 1],
					cols[1][r], cols[1][r + 1]]
				for idx in [0, 1, 2, 2, 1, 3]:
					st.set_color(quad[idx][1])
					st.set_normal(quad[idx][2])
					st.add_vertex(quad[idx][0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = p
	mi.material_override = _rock_mat()
	# No self-shadowing: the height-field top shadowed itself into
	# a near-black slab under the directional light.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)


func _glass_wall_cell(p: Vector3, x: int, y: int) -> void:
	# Glass terrain (=): one big square crystal block filling the
	# cell (user instruction 2026-12-22), not thin panels joined
	# together. Translucent pale crystal with a brighter inner core
	# and diagonal reflection streaks on the exposed faces, so the
	# faces read with different brightness like cut crystal. Still
	# no roof or eave on top of it.
	var holder := Node3D.new()
	_register_wall_holder(holder, x, y)
	var glass_col := _pal(x, y, Color(0.62, 0.82, 0.92, 0.42), 0, 0.7)
	glass_col.a = 0.42
	var cube := _box(holder, p + Vector3(0, 0.78, 0),
		Vector3(0.96, 1.56, 0.96), glass_col)
	cube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Inner core: a smaller, brighter crystal inside, offset a
	# little so the block has internal depth instead of reading as
	# an empty transparent box.
	var core_col := glass_col.lightened(0.35)
	core_col.a = 0.35
	var core := _box(holder, p + Vector3(0.05, 0.74, -0.04),
		Vector3(0.58, 1.24, 0.58), core_col)
	core.rotation_degrees.y = 12.0
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Bright top face inlay and diagonal reflection streaks on the
	# exposed side faces.
	var top_col := glass_col.lightened(0.45)
	top_col.a = 0.5
	var top := _box(holder, p + Vector3(0, 1.565, 0),
		Vector3(0.9, 0.02, 0.9), top_col)
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for d_v in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		var d: Vector2i = d_v
		if _part_at(x + d.x, y + d.y) == "glass_wall":
			continue
		for k in 2:
			var along := -0.18 + float(k) * 0.36
			var pos := p + Vector3(d.x * 0.485 + d.y * along,
				0.95 - float(k) * 0.42, d.y * 0.485 + d.x * along)
			var streak := _box(holder, pos,
				Vector3(0.42 if d.y != 0 else 0.015, 0.10,
					0.015 if d.y != 0 else 0.42),
				Color(1, 1, 1, 0.40), 0.25)
			streak.rotation_degrees = Vector3(0, 0, -32) if d.y != 0 \
				else Vector3(32, 0, 0)
			streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _fence_segments(x: int, y: int, part: String) -> Array:
	# Half-cell segments from this cell's centre post toward each
	# connected neighbour. A fence cell is a line, not a filled block:
	# only the directions that actually continue (same fence/bars
	# terrain, or an anchor wall the line runs into) get a segment, so
	# corners turn, T junctions branch, and a gap in the line stays a
	# gate opening instead of being bridged. A lone terminal cell gets
	# a short stub toward the opening with an end post; an isolated
	# cell gets one east-west panel.
	var dirs: Array = []
	var anchors: Array = []
	for d_v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var d: Vector2i = d_v
		var np := _part_at(x + d.x, y + d.y)
		if np in ["fence", "bars"]:
			dirs.append(d)
		elif np in ["wall", "window_wall", "glass_wall", "rock_wall", "cliff"]:
			anchors.append(d)
	var segs: Array = []
	for d in dirs:
		segs.append({"dir": d, "len": 0.5, "end_post": false})
	for d in anchors:
		segs.append({"dir": d, "len": 0.5, "end_post": false})
	if segs.is_empty():
		segs.append({"dir": Vector2i(1, 0), "len": 0.46, "end_post": true})
		segs.append({"dir": Vector2i(-1, 0), "len": 0.46, "end_post": true})
	elif dirs.size() + anchors.size() == 1:
		var only: Vector2i = (dirs + anchors)[0]
		segs.append({"dir": -only, "len": 0.30, "end_post": true})
	return segs


func _beam(parent: Node, a: Vector3, b: Vector3, thick: float,
		color: Color) -> void:
	# Box stretched between two points (rails, sagging chain links).
	var mid := (a + b) / 2.0
	var mi := _box(parent, mid, Vector3(thick, thick, a.distance_to(b)), color)
	if a.distance_squared_to(b) > 0.0001:
		mi.look_at_from_position(mid, b, Vector3.UP)


func _iron_post(holder: Node3D, pos: Vector3, stone: Color,
		dark: Color, orb: bool = false) -> void:
	# Frame post where grille panels meet, turn a corner, or
	# terminate at an opening. Its pale stone shaft, base and cap
	# keep the reading of the original chip's stone pillars, while
	# the panel between posts is a jail grille rather than a chain.
	_box(holder, pos + Vector3(0, 0.06, 0), Vector3(0.24, 0.12, 0.24),
		stone.darkened(0.14))
	_box(holder, pos + Vector3(0, 0.79, 0), Vector3(0.15, 1.34, 0.15), stone)
	_box(holder, pos + Vector3(0, 1.38, 0), Vector3(0.19, 0.07, 0.19), dark)
	_box(holder, pos + Vector3(0, 1.51, 0), Vector3(0.23, 0.10, 0.23),
		stone.lightened(0.10))
	if orb:
		# TownMap / Town_Night chips cap their pillars with a blue orb.
		_sphere(holder, pos + Vector3(0, 1.66, 0), 0.095,
			Color(0.16, 0.34, 0.95), Vector3.ONE, 0.35)


func _bars_variant() -> String:
	# The same terrain is drawn differently by different chip sheets,
	# and the 3D part follows the sheet in use (user principle
	# 2026-12-22: if a chip's design was altered, match that design).
	# Most town/field sheets show pale stone pillars with dark iron
	# between them; Dun/Town_Gray/Snow/default show a heavy framed
	# grille; Castle/Prison/Modern show a metal gate panel;
	# TownMap/Town_Night cap the pillars with blue orbs.
	match _chip_sheet:
		"dun.bmp", "town_gray.bmp", "snow_field.bmp", "default.bmp":
			return "frame"
		"castle.bmp", "prison.bmp", "modern.bmp":
			return "gate"
		"townmap.bmp", "town_night.bmp":
			return "orb"
		_:
			return "frame" if _map_style == "dungeon" else "pillar"


func _bars_cell(p: Vector3, x: int, y: int) -> void:
	# Terrain I is iron bars in every mapset. The town chip reads as
	# pale stone pillars with dark iron between them; keep that
	# motif, but even in a village this terrain is also used for a
	# jail, so the span is not a sagging chain fence. It is thick,
	# closely spaced vertical iron bars held by three horizontal
	# rails, as tall as a wall. Panels
	# follow only connected directions, so corners turn, T junctions
	# branch, wall anchors close the line, and a missing cell remains
	# an opening. The panel form follows the chip sheet (see
	# _bars_variant), so a sheet whose design was altered keeps
	# its own reading instead of one generic grille.
	var holder := Node3D.new()
	_register_wall_holder(holder, x, y)
	var segs := _fence_segments(x, y, "bars")
	# Keep the sampled chip tone as a faint influence only; the bars
	# themselves stay iron grey in every mapset.
	var variant := _bars_variant()
	var framed := variant in ["frame", "gate"]
	var iron := _pal(x, y, Color(0.36, 0.38, 0.42), 0,
		0.55 if framed else 0.22)
	var dark := iron.darkened(0.30)
	var bar_col := iron.lightened(0.10)
	# Pillar tone follows the sheet: Darkness pillars are blue-grey,
	# Autumn reddish, Gloomy/Graveyard grey-green, the rest pale stone.
	var stone_base := Color(0.64, 0.62, 0.57)
	match _chip_sheet:
		"darkness.bmp":
			stone_base = Color(0.42, 0.46, 0.72)
		"autumn.bmp":
			stone_base = Color(0.72, 0.52, 0.46)
		"gloomy.bmp", "graveyard.bmp":
			stone_base = Color(0.52, 0.56, 0.50)
		"desolate.bmp", "ruin.bmp":
			stone_base = Color(0.68, 0.63, 0.54)
	var stone := _vary(_pal(x, y, stone_base, 1, 0.35), x, y, 0.04)
	if framed:
		stone = dark
	_iron_post(holder, p, stone, dark, variant == "orb")
	for seg in segs:
		var d: Vector2i = seg["dir"]
		var dv := Vector3(d.x, 0, d.y)
		var len: float = seg["len"]
		# Three flat rails: sill, waist, and head. Their centres are
		# on the panel line, so a corner reads as one welded frame.
		var rail_h := 0.13 if framed else 0.09
		var rail_d := 0.11 if framed else 0.075
		for h in [0.14, 0.78, 1.44]:
			var rail_pos := p + dv * (len * 0.5) + Vector3(0, h, 0)
			var rail_size := Vector3(len, rail_h, rail_d) if d.x != 0 \
				else Vector3(rail_d, rail_h, len)
			_box(holder, rail_pos, rail_size, dark)
		if variant == "gate":
			# Castle/Prison/Modern chips read as a metal gate: a solid
			# kick plate and header behind the bars, centre seam kept.
			for spec in [[0.30, 0.44], [1.27, 0.26]]:
				var plate_pos := p + dv * (len * 0.5) + Vector3(0, spec[0], 0)
				var plate_size := Vector3(len, spec[1], 0.04) if d.x != 0 \
					else Vector3(0.04, spec[1], len)
				_box(holder, plate_pos, plate_size, iron.darkened(0.12))
		# Four thick round bars in each half-cell gives eight bars
		# per full cell at a uniform 0.125 pitch across cell joins.
		# The centre post occupies the remaining pitch position.
		var off := 0.0625
		while off < len:
			_cylinder(holder, p + dv * off + Vector3(0, 0.77, 0),
				0.038, 1.42, bar_col)
			off += 0.125
		if seg["end_post"]:
			_iron_post(holder, p + dv * len, stone, dark, variant == "orb")


func _eave_segment(holder: Node3D, p: Vector3, dir: Vector2i,
		wall_h: float, col: Color, interior_rim: bool,
		narrow_alley: bool = false) -> void:
	# One cell-wide cornice segment on the face pointing `dir`.
	# Layers (bottom to top): dark frieze band, dentil row, main
	# ledge, lighter cap. The ledge protrudes outward from the wall
	# face and stops inside the wall cell, never over the room.
	# Interior faces get only a flush timber rim at the wall top.
	var layers: Array
	if interior_rim:
		layers = [[0.47, wall_h + 0.14, 1.0, 0.08, 0.12, col]]
	else:
		# Tangential width stays within the cell (no corner overlap
		# z-fighting on L-shaped houses); over a 1-cell alley facing
		# another wall the ledge pulls back so opposing eaves do not
		# overlap above the alley.
		var shrink := 0.07 if narrow_alley else 0.0
		layers = [
			[0.505 - shrink, wall_h + 0.02, 1.0, 0.14, 0.07, col.darkened(0.32)],
			[0.46 - shrink, wall_h + 0.17, 1.0, 0.11, 0.30 - shrink * 2.0, col],
			[0.43 - shrink, wall_h + 0.255, 1.0, 0.07, 0.24 - shrink * 2.0, col.lightened(0.14)],
		]
	for layer in layers:
		var off: float = layer[0]
		var yy: float = layer[1]
		var tang: float = layer[2]
		var hh: float = layer[3]
		var dep: float = layer[4]
		var c: Color = layer[5]
		if dir.y != 0:
			_box(holder, p + Vector3(0, yy, dir.y * off),
				Vector3(tang, hh, dep), c)
		else:
			_box(holder, p + Vector3(dir.x * off, yy, 0),
				Vector3(dep, hh, tang), c)
	# No dentil teeth: per-cell blocks under the ledge read as
	# Minecraft trim. The layered ledge alone finishes the wall.



func _window_panel(parent: Node, pos: Vector3, rot_y: float) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = rot_y
	parent.add_child(holder)
	_box(holder, Vector3.ZERO, Vector3(0.46, 0.56, 0.06), Color(0.42, 0.30, 0.20))
	_box(holder, Vector3(0, 0, 0.02), Vector3(0.36, 0.46, 0.04),
		Color(1.0, 0.82, 0.45), 0.55)
	_box(holder, Vector3(0, 0, 0.045), Vector3(0.05, 0.46, 0.02), Color(0.42, 0.30, 0.20))
	_box(holder, Vector3(0, 0, 0.045), Vector3(0.36, 0.05, 0.02), Color(0.42, 0.30, 0.20))


func _tree(p: Vector3, x: int, y: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _hash2(x, y, 51)
	var s := rng.randf_range(0.78, 1.08)
	# Slight position jitter and trunk tilt break the lattice feel
	# without moving the tree out of its cell.
	var off := Vector3(rng.randf_range(-0.09, 0.09), 0, rng.randf_range(-0.09, 0.09))
	var trunk := _cylinder(self, p + off + Vector3(0, 0.42 * s, 0), 0.11 * s, 0.84 * s, Color(0.45, 0.32, 0.20))
	trunk.rotation_degrees = Vector3(rng.randf_range(-3.0, 3.0), 0, rng.randf_range(-3.0, 3.0))
	var greens := [Color(0.24, 0.52, 0.26), Color(0.30, 0.60, 0.28), Color(0.20, 0.46, 0.30)]
	var g: Color = _pal(x, y, greens[_hash2(x, y, 53) % greens.size()], -1, 0.75)
	# Rounded canopy from overlapping spheres of varied size and
	# squash, never a cube of leaves.
	for i in 5:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(0.0, 0.30) * s
		var blob := _sphere(self,
			p + off + Vector3(cos(a) * r, (1.08 + rng.randf_range(0.0, 0.34)) * s, sin(a) * r),
			rng.randf_range(0.34, 0.54) * s,
			g.lightened(rng.randf_range(-0.05, 0.10)),
			Vector3(rng.randf_range(0.9, 1.1), rng.randf_range(0.78, 0.95), rng.randf_range(0.9, 1.1)))
		blob.rotation_degrees.y = rng.randf_range(0.0, 180.0)


func _rock(p: Vector3, x: int, y: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _hash2(x, y, 61)
	var base_col := _vary(_pal(x, y, Color(0.55, 0.56, 0.60)), x, y, 0.05)
	for i in 4:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(0.0, 0.24) if i > 0 else 0.0
		var lump := _sphere(self,
			p + Vector3(cos(a) * r, rng.randf_range(0.10, 0.24), sin(a) * r),
			rng.randf_range(0.20, 0.44) if i == 0 else rng.randf_range(0.14, 0.26),
			base_col.darkened(rng.randf_range(0.0, 0.10)),
			Vector3(rng.randf_range(0.85, 1.15), rng.randf_range(0.6, 0.85), rng.randf_range(0.8, 1.1)))
		lump.rotation_degrees = Vector3(rng.randf_range(-8.0, 8.0),
			rng.randf_range(0.0, 180.0), rng.randf_range(-8.0, 8.0))


func _wood_post(holder: Node, pos: Vector3, wood: Color) -> void:
	_box(holder, pos + Vector3(0, 0.39, 0), Vector3(0.14, 0.78, 0.14), wood)
	_box(holder, pos + Vector3(0, 0.81, 0), Vector3(0.19, 0.07, 0.19),
		wood.darkened(0.15))


func _fence(p: Vector3, x: int, y: int) -> void:
	# Wooden fence (barrier terrain shown as a fence, and the sample
	# town chip): centre post + two rails + pickets, drawn only along
	# the connected directions so the line turns corners, ends at
	# gates, and stays see-through. Wood colour leans toward the
	# chip's sampled tone without losing the brown.
	var holder := Node3D.new()
	add_child(holder)
	var wood := _vary(_pal(x, y, Color(0.58, 0.43, 0.28), 0, 0.35), x, y, 0.06)
	var rail := wood.lightened(0.10)
	_wood_post(holder, p, wood)
	for seg in _fence_segments(x, y, "fence"):
		var d: Vector2i = seg["dir"]
		var dv := Vector3(d.x, 0, d.y)
		var len: float = seg["len"]
		for h in [0.62, 0.34]:
			_beam(holder, p + Vector3(0, h, 0),
				p + dv * len + Vector3(0, h, 0), 0.085, rail)
		for off in [0.15, 0.30, 0.45]:
			if off < len:
				var pp: Vector3 = p + dv * float(off)
				_box(holder, pp + Vector3(0, 0.35, 0),
					Vector3(0.07, 0.70, 0.07), wood.lightened(0.04))
				_cone(holder, pp + Vector3(0, 0.75, 0), 0.055, 0.11,
					wood.lightened(0.04))
		if seg["end_post"]:
			_wood_post(holder, p + dv * len, wood)


func _bridge_cell(p: Vector3, x: int, y: int) -> void:
	_water_surface(p, x, y, false)
	var wood := Color(0.60, 0.45, 0.29)
	for i in 4:
		var dz := -0.375 + float(i) * 0.25
		_box(self, p + Vector3(0, 0.1, dz), Vector3(1.02, 0.09, 0.22),
			wood.lightened(0.05 * float(i % 2)))
	for side in [-0.46, 0.46]:
		for dx in [-0.42, 0.42]:
			_box(self, p + Vector3(dx, 0.38, side), Vector3(0.09, 0.56, 0.09), wood.darkened(0.1))
		_box(self, p + Vector3(0, 0.62, side), Vector3(1.02, 0.07, 0.07), wood)


func _stairs(p: Vector3) -> void:
	# Ascends toward north (-z) up to the 0.45 terrace.
	for i in 4:
		var h := 0.1125 * float(i + 1)
		var dz := 0.375 - float(i) * 0.25
		_box(self, p + Vector3(0, h / 2.0, dz), Vector3(0.9, h, 0.26),
			Color(0.50, 0.48, 0.46).lightened(0.03 * float(i)))


func _well(p: Vector3) -> void:
	_cylinder(self, p + Vector3(0, 0.26, 0), 0.36, 0.52, Color(0.58, 0.57, 0.60))
	_cylinder(self, p + Vector3(0, 0.5, 0), 0.29, 0.06, Color(0.15, 0.28, 0.40))
	for dx in [-0.34, 0.34]:
		_box(self, p + Vector3(dx, 0.75, 0), Vector3(0.08, 1.0, 0.08), Color(0.45, 0.32, 0.20))
	_prism(p + Vector3(0, 1.22, 0), 1.0, 0.85, 0.34, true, Color(0.72, 0.34, 0.26))


func _lamp(p: Vector3) -> void:
	_cylinder(self, p + Vector3(0, 0.55, 0), 0.05, 1.1, Color(0.25, 0.26, 0.30))
	_sphere(self, p + Vector3(0, 1.22, 0), 0.14, Color(1.0, 0.85, 0.5), Vector3.ONE, 0.9)
	_cone(self, p + Vector3(0, 1.42, 0), 0.22, 0.18, Color(0.25, 0.26, 0.30))


func _signpost(p: Vector3) -> void:
	_box(self, p + Vector3(0, 0.5, 0), Vector3(0.09, 1.0, 0.09), Color(0.48, 0.35, 0.22))
	var board := _box(self, p + Vector3(0.14, 0.88, 0), Vector3(0.62, 0.2, 0.05),
		Color(0.72, 0.55, 0.34))
	board.rotation_degrees.y = -18.0
	var board2 := _box(self, p + Vector3(-0.12, 0.64, 0), Vector3(0.55, 0.18, 0.05),
		Color(0.66, 0.50, 0.31))
	board2.rotation_degrees.y = 24.0


func _crate(p: Vector3) -> void:
	var wood := Color(0.66, 0.50, 0.32)
	_box(self, p + Vector3(-0.12, 0.26, 0), Vector3(0.52, 0.52, 0.52), wood)
	_box(self, p + Vector3(-0.12, 0.26, 0.27), Vector3(0.54, 0.1, 0.03), wood.darkened(0.15))
	_box(self, p + Vector3(0.3, 0.2, 0.18), Vector3(0.4, 0.4, 0.4), wood.lightened(0.07))
	_cylinder(self, p + Vector3(0.32, 0.3, -0.28), 0.2, 0.6, Color(0.55, 0.40, 0.26))


# ---------------------------------------------------------------- roofs

func _build_roofs() -> void:
	# One roof per inferred building, split into slope / gable panels
	# so entry fade and dollhouse cutaway can address each face.
	# Panels are built for every building but stay invisible in the
	# default eaves mode unless the building is table-marked.
	var roof_colors := [
		Color(0.72, 0.34, 0.26), Color(0.36, 0.44, 0.62),
		Color(0.55, 0.38, 0.26), Color(0.42, 0.52, 0.44)]
	for b in _buildings:
		if String(b["roof_style"]) == "none":
			continue
		var min_x: int = b["min_x"]
		var max_x: int = b["max_x"]
		var min_y: int = b["min_y"]
		var max_y: int = b["max_y"]
		var w := float(max_x - min_x + 1)
		var dpt := float(max_y - min_y + 1)
		var center := (_cell_pos(min_x, min_y) + _cell_pos(max_x, max_y)) / 2.0
		var ridge_along_x := w >= dpt
		var span := dpt if ridge_along_x else w
		var roof_h := float(b["roof_h"])
		if roof_h <= 0.0:
			roof_h = clampf(span * 0.34, 0.7, 1.5) * float(b["roof_h_scale"])
		var col: Color = roof_colors[int(b["id"]) % roof_colors.size()]
		if String(b["roof_color"]) != "":
			col = Color.html(String(b["roof_color"]))
		var root := Node3D.new()
		add_child(root)
		b["roof_root"] = root
		var wall_h := float(b["wall_h"])
		_roof_panels(b, root, center + Vector3(0, wall_h + 0.30, 0),
			w + 0.55, dpt + 0.55, roof_h, ridge_along_x, col)
		# Chimney on bigger houses (normal zero: fades with the whole
		# roof on entry, stays in cutaway).
		if w >= 4.0:
			var holder := Node3D.new()
			root.add_child(holder)
			var ch := center + Vector3(w * 0.28, wall_h + 0.22 + roof_h * 0.88, 0)
			_box(holder, ch, Vector3(0.34, 0.85, 0.34), Color(0.62, 0.42, 0.36))
			_box(holder, ch + Vector3(0, 0.48, 0), Vector3(0.44, 0.12, 0.44),
				Color(0.55, 0.50, 0.48))
			(b["panels"] as Array).append(
				{"node": holder, "normal": Vector2.ZERO, "alpha": 1.0})


func _roof_panels(b: Dictionary, root: Node3D, center: Vector3,
		w: float, d: float, h: float, ridge_along_x: bool,
		color: Color) -> void:
	var x0 := center.x - w / 2.0
	var x1 := center.x + w / 2.0
	var z0 := center.z - d / 2.0
	var z1 := center.z + d / 2.0
	var y0 := center.y
	var y1 := center.y + h
	var a := Vector3(x0, y0, z0)
	var bb := Vector3(x1, y0, z0)
	var c := Vector3(x1, y0, z1)
	var dd := Vector3(x0, y0, z1)
	# [triangles, outward horizontal normal]
	var faces: Array = []
	if ridge_along_x:
		var e := Vector3(x0, y1, center.z)
		var f := Vector3(x1, y1, center.z)
		faces = [
			[[[dd, c, f], [dd, f, e]], Vector2(0, 1)],    # south slope
			[[[a, e, f], [a, f, bb]], Vector2(0, -1)],    # north slope
			[[[a, dd, e]], Vector2(-1, 0)],               # west gable
			[[[bb, f, c]], Vector2(1, 0)],                # east gable
		]
	else:
		var e := Vector3(center.x, y1, z0)
		var f := Vector3(center.x, y1, z1)
		faces = [
			[[[a, e, dd], [dd, e, f]], Vector2(-1, 0)],   # west slope
			[[[bb, c, f], [bb, f, e]], Vector2(1, 0)],    # east slope
			[[[a, bb, e]], Vector2(0, -1)],               # north gable
			[[[dd, f, c]], Vector2(0, 1)],                # south gable
		]
	for face in faces:
		var mi := _tri_mesh(root, face[0], color)
		(b["panels"] as Array).append(
			{"node": mi, "normal": face[1], "alpha": 1.0})
	# Ridge beam (normal zero, like the chimney).
	var ridge := Node3D.new()
	root.add_child(ridge)
	if ridge_along_x:
		_box(ridge, Vector3(center.x, y1 + 0.02, center.z),
			Vector3(w + 0.06, 0.09, 0.16), color.darkened(0.18))
	else:
		_box(ridge, Vector3(center.x, y1 + 0.02, center.z),
			Vector3(0.16, 0.09, d + 0.06), color.darkened(0.18))
	(b["panels"] as Array).append(
		{"node": ridge, "normal": Vector2.ZERO, "alpha": 1.0})


func _tri_mesh(parent: Node, tris: Array, color: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri in tris:
		# Godot front faces wind clockwise seen from outside.
		for v in [tri[2], tri[1], tri[0]]:
			st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	# Double-sided: in cutaway the far slope is seen from underneath
	# (ceiling side); single-sided it would vanish and leave the
	# ridge beam floating.
	var mat := _mat(color).duplicate() as StandardMaterial3D
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _prism(center: Vector3, w: float, d: float, h: float,
		ridge_along_x: bool, color: Color) -> void:
	# Whole prism for small props (well roof); buildings use panels.
	var x0 := center.x - w / 2.0
	var x1 := center.x + w / 2.0
	var z0 := center.z - d / 2.0
	var z1 := center.z + d / 2.0
	var y0 := center.y
	var y1 := center.y + h
	var a := Vector3(x0, y0, z0)
	var b := Vector3(x1, y0, z0)
	var c := Vector3(x1, y0, z1)
	var dd := Vector3(x0, y0, z1)
	var tris: Array = []
	if ridge_along_x:
		var e := Vector3(x0, y1, center.z)
		var f := Vector3(x1, y1, center.z)
		tris = [[dd, c, f], [dd, f, e], [a, e, f], [a, f, b], [a, dd, e], [b, f, c]]
	else:
		var e := Vector3(center.x, y1, z0)
		var f := Vector3(center.x, y1, z1)
		tris = [[a, e, dd], [dd, e, f], [b, c, f], [b, f, e], [a, b, e], [dd, f, c]]
	_tri_mesh(self, tris, color)
	if ridge_along_x:
		_box(self, Vector3(center.x, y1 + 0.02, center.z),
			Vector3(w + 0.06, 0.09, 0.16), color.darkened(0.18))
	else:
		_box(self, Vector3(center.x, y1 + 0.02, center.z),
			Vector3(0.16, 0.09, d + 0.06), color.darkened(0.18))


# ---------------------------------------------------------------- objects
## phi.od objects: graphic name + direction -> procedural 3D part via
## data/object_parts.json. On furniture sheets the fixed direction
## letter (B/R/F/L) selects the variant row, so the table keys on
## "gra:DIR" first, then "gra", then glob patterns. Compass dirs
## (N/E/S/W) normalize to B/R/F/L for the variant and rotate the
## solid. Person objects and unknown graphics fall back to the same
## front/back inflate solid as characters (never vanish); a missing
## graphic becomes a crate.

var _object_table: Dictionary = {}


func _build_objects(sample: Dictionary) -> void:
	_object_table = _load_json("res://data/object_parts.json")
	for obj_v in sample.get("objects", []):
		_build_object(obj_v)


func _object_entry(graphic: String, dir_letter: String) -> Dictionary:
	var entries: Dictionary = _object_table.get("entries", {})
	if entries.has(graphic + ":" + dir_letter):
		return entries[graphic + ":" + dir_letter]
	if entries.has(graphic):
		return entries[graphic]
	for pat_v in _object_table.get("patterns", []):
		var pat: Dictionary = pat_v
		if graphic.match(String(pat.get("match", ""))):
			return pat
	return _object_table.get("fallback", {"part": "inflate"})


func _build_object(obj: Dictionary) -> void:
	var x := int(obj.get("x", 0))
	var y := int(obj.get("y", 0))
	var graphic := String(obj.get("graphic", ""))
	var dir2 := String(obj.get("dir", "FD"))
	var letter := dir2.substr(0, 1)
	var debu := dir2.length() > 1 and dir2.substr(1, 1) == "D"
	var variant: String = {"N": "B", "E": "R", "S": "F", "W": "L"}.get(letter, letter)
	var entry := _object_entry(graphic, variant)
	var part := String(entry.get("part", "inflate"))
	var root := Node3D.new()
	root.position = _cell_pos(x, y) \
		+ Vector3(0, maxf(_terrain_h_at(x, y), 0.0), 0)
	root.rotation_degrees.y = {"F": 0.0, "S": 0.0, "R": 90.0, "E": 90.0,
		"B": 180.0, "N": 180.0, "L": -90.0, "W": -90.0}.get(letter, 0.0)
	add_child(root)
	var col := Color.html(String(entry.get("color", "#8a6a44")))
	print("PHIA object: ", graphic, " ", dir2, " -> ", part)
	if part == "person" or part == "inflate":
		var actor := {"graphic": graphic, "debu": debu, "dir": "S",
			"name": String(obj.get("name", graphic))}
		if _build_voxel_actor(root, actor):
			return
		part = "crate_goods"
	match part:
		"table_round": _obj_table_round(root, col)
		"table_long": _obj_table_long(root, col)
		"counter": _obj_counter(root, col)
		"chair": _obj_chair(root, col)
		"stool": _obj_stool(root, col)
		"bed": _obj_bed(root, col)
		"bookshelf": _obj_bookshelf(root, col)
		"cabinet": _obj_cabinet(root, col)
		"barrel": _obj_barrel(root, col)
		"crate_goods": _crate_at(root)
		"chest": _obj_chest(root, col)
		"stele": _obj_stele(root, col)
		"statue": _obj_statue(root)
		"rockpile": _rock_at(root)
		"stairs_obj": _stairs_at(root)
		"stove": _obj_stove(root)
		"fireplace": _obj_fireplace(root, col)
		"flowers": _obj_flowers(root, col)
		"torch": _obj_torch(root)
		"lantern": _obj_lantern(root)
		"fountain": _obj_fountain(root)
		"magic_circle": _obj_magic_circle(root, col)
		"flag": _obj_flag(root)
		"crystal": _obj_crystal(root, col)
		"cabbage": _obj_cabbage(root)
		"carrot": _obj_carrot(root)
		"door_panel": _obj_door_panel(root, col)
		"clock": _obj_clock(root)
		"basket": _obj_basket(root)
		"gate": _obj_gate(root, col)
		"banner": _obj_banner(root, col)
		"signboard": _signpost_at(root)
		"water_tub": _obj_water_tub(root)
		"pot": _obj_pot(root)
		"crystal_table": _obj_crystal_table(root)
		"stone_wall": _obj_stone_wall(root)
		_: _crate_at(root)


func _obj_table_round(r: Node3D, _col: Color) -> void:
	var wood := Color(0.62, 0.47, 0.30)
	_cylinder(r, Vector3(0, 0.5, 0), 0.46, 0.07, wood)
	_cylinder(r, Vector3(0, 0.25, 0), 0.09, 0.5, wood.darkened(0.15))
	_cylinder(r, Vector3(0, 0.04, 0), 0.3, 0.08, wood.darkened(0.2))


func _obj_table_long(r: Node3D, _col: Color) -> void:
	var wood := Color(0.66, 0.50, 0.32)
	_box(r, Vector3(0, 0.52, 0), Vector3(0.95, 0.07, 0.62), wood)
	for dx in [-0.4, 0.4]:
		for dz in [-0.24, 0.24]:
			_box(r, Vector3(dx, 0.25, dz), Vector3(0.08, 0.5, 0.08), wood.darkened(0.18))


func _obj_counter(r: Node3D, col: Color) -> void:
	_box(r, Vector3(0, 0.42, 0), Vector3(0.98, 0.84, 0.55), col.darkened(0.08))
	_box(r, Vector3(0, 0.88, 0), Vector3(1.02, 0.07, 0.62), col.lightened(0.12))
	_box(r, Vector3(0, 0.45, 0.29), Vector3(0.86, 0.6, 0.03), col.darkened(0.22))


func _obj_chair(r: Node3D, col: Color) -> void:
	var wood := Color(0.58, 0.43, 0.28)
	_box(r, Vector3(0, 0.34, 0), Vector3(0.46, 0.06, 0.44), col)
	for dx in [-0.19, 0.19]:
		for dz in [-0.18, 0.18]:
			_box(r, Vector3(dx, 0.17, dz), Vector3(0.06, 0.34, 0.06), wood)
	_box(r, Vector3(0, 0.72, -0.2), Vector3(0.46, 0.72, 0.06), wood)
	_box(r, Vector3(0, 0.78, -0.16), Vector3(0.38, 0.4, 0.04), col.lightened(0.05))


func _obj_stool(r: Node3D, col: Color) -> void:
	_cylinder(r, Vector3(0, 0.4, 0), 0.27, 0.09, col)
	for a in 4:
		var t := TAU * float(a) / 4.0 + 0.4
		_box(r, Vector3(cos(t) * 0.19, 0.18, sin(t) * 0.19),
			Vector3(0.06, 0.37, 0.06), Color(0.55, 0.42, 0.28))


func _obj_bed(r: Node3D, col: Color) -> void:
	var wood := Color(0.52, 0.38, 0.24)
	_box(r, Vector3(0, 0.22, 0), Vector3(0.82, 0.3, 1.45), wood)
	_box(r, Vector3(0, 0.42, 0.05), Vector3(0.76, 0.16, 1.36), col)
	_box(r, Vector3(0, 0.5, 0.28), Vector3(0.78, 0.1, 0.85), Color(0.55, 0.65, 0.85))
	_box(r, Vector3(0, 0.52, -0.52), Vector3(0.6, 0.12, 0.34), Color(0.97, 0.96, 0.94))
	_box(r, Vector3(0, 0.55, -0.74), Vector3(0.86, 0.95, 0.08), wood.darkened(0.1))
	_box(r, Vector3(0, 0.32, 0.74), Vector3(0.86, 0.5, 0.08), wood.darkened(0.1))


func _obj_bookshelf(r: Node3D, _col: Color) -> void:
	var wood := Color(0.48, 0.34, 0.20)
	_box(r, Vector3(0, 0.75, -0.16), Vector3(0.95, 1.5, 0.08), wood.darkened(0.15))
	for dx in [-0.46, 0.46]:
		_box(r, Vector3(dx, 0.75, 0), Vector3(0.07, 1.5, 0.4), wood)
	var book_cols := [Color(0.72, 0.3, 0.28), Color(0.3, 0.45, 0.75),
		Color(0.35, 0.62, 0.38), Color(0.85, 0.68, 0.3), Color(0.55, 0.38, 0.68)]
	for shelf in 3:
		var y := 0.12 + float(shelf) * 0.46
		_box(r, Vector3(0, y, 0), Vector3(0.95, 0.06, 0.4), wood)
		var bx := -0.4
		var i := 0
		while bx < 0.38:
			var bw := 0.07 + 0.03 * float((shelf * 7 + i * 3) % 3)
			_box(r, Vector3(bx + bw / 2.0, y + 0.2, 0.02),
				Vector3(bw, 0.34, 0.26), book_cols[(shelf + i) % book_cols.size()])
			bx += bw + 0.015
			i += 1
	_box(r, Vector3(0, 1.53, 0), Vector3(1.0, 0.07, 0.44), wood.lightened(0.08))


func _obj_cabinet(r: Node3D, col: Color) -> void:
	_box(r, Vector3(0, 0.65, 0), Vector3(0.9, 1.3, 0.45), col)
	_box(r, Vector3(-0.22, 0.68, 0.24), Vector3(0.4, 1.1, 0.03), col.darkened(0.15))
	_box(r, Vector3(0.22, 0.68, 0.24), Vector3(0.4, 1.1, 0.03), col.darkened(0.15))
	_sphere(r, Vector3(-0.05, 0.68, 0.28), 0.035, Color(0.85, 0.7, 0.3))
	_sphere(r, Vector3(0.05, 0.68, 0.28), 0.035, Color(0.85, 0.7, 0.3))
	_box(r, Vector3(0, 1.34, 0), Vector3(0.96, 0.08, 0.5), col.lightened(0.1))


func _obj_barrel(r: Node3D, _col: Color) -> void:
	var wood := Color(0.58, 0.42, 0.26)
	_cylinder(r, Vector3(0, 0.34, 0), 0.3, 0.68, wood)
	_cylinder(r, Vector3(0, 0.34, 0), 0.325, 0.3, wood.lightened(0.06))
	for y in [0.12, 0.56]:
		_cylinder(r, Vector3(0, y, 0), 0.315, 0.05, Color(0.35, 0.33, 0.36))
	_cylinder(r, Vector3(0, 0.69, 0), 0.27, 0.03, wood.lightened(0.15))


func _crate_at(r: Node3D) -> void:
	var wood := Color(0.66, 0.50, 0.32)
	_box(r, Vector3(0, 0.27, 0), Vector3(0.55, 0.55, 0.55), wood)
	_box(r, Vector3(0, 0.27, 0.29), Vector3(0.57, 0.1, 0.03), wood.darkened(0.15))
	_box(r, Vector3(0.18, 0.68, -0.1), Vector3(0.4, 0.28, 0.4), wood.lightened(0.07))


func _obj_chest(r: Node3D, col: Color) -> void:
	_box(r, Vector3(0, 0.26, 0), Vector3(0.85, 0.52, 0.55), col)
	_box(r, Vector3(0, 0.58, 0), Vector3(0.88, 0.14, 0.58), col.darkened(0.12))
	_box(r, Vector3(0, 0.42, 0.29), Vector3(0.14, 0.2, 0.04), Color(0.85, 0.7, 0.3))
	for dx in [-0.36, 0.36]:
		_box(r, Vector3(dx, 0.36, 0), Vector3(0.08, 0.72, 0.58), Color(0.4, 0.38, 0.4))


func _obj_stele(r: Node3D, col: Color) -> void:
	_box(r, Vector3(0, 0.08, 0), Vector3(0.8, 0.16, 0.5), col.darkened(0.12))
	_box(r, Vector3(0, 0.62, 0), Vector3(0.62, 1.0, 0.22), col)
	var cap := _cylinder(r, Vector3(0, 1.12, 0), 0.31, 0.22, col)
	cap.rotation_degrees.x = 90.0
	_box(r, Vector3(0, 0.68, 0.12), Vector3(0.44, 0.62, 0.02), col.lightened(0.1))


func _obj_statue(r: Node3D) -> void:
	var stone := Color(0.62, 0.63, 0.66)
	_box(r, Vector3(0, 0.14, 0), Vector3(0.7, 0.28, 0.7), stone.darkened(0.1))
	_cone(r, Vector3(0, 0.75, 0), 0.34, 0.95, stone)
	_sphere(r, Vector3(0, 1.32, 0), 0.2, stone.lightened(0.05))
	_box(r, Vector3(0.3, 0.95, 0.1), Vector3(0.09, 0.6, 0.09), stone)


func _rock_at(r: Node3D) -> void:
	_sphere(r, Vector3(0, 0.2, 0), 0.42, Color(0.55, 0.56, 0.6), Vector3(1, 0.72, 0.85))
	_sphere(r, Vector3(0.34, 0.1, 0.26), 0.2, Color(0.5, 0.51, 0.55), Vector3(1, 0.7, 0.9))


func _stairs_at(r: Node3D) -> void:
	for i in 5:
		var h := 0.18 * float(i + 1)
		_box(r, Vector3(0, h / 2.0, 0.4 - float(i) * 0.2),
			Vector3(0.9, h, 0.22), Color(0.64, 0.62, 0.6).lightened(0.02 * float(i)))


func _obj_stove(r: Node3D) -> void:
	var brick := Color(0.62, 0.4, 0.34)
	_box(r, Vector3(0, 0.4, 0), Vector3(0.85, 0.8, 0.7), brick)
	_box(r, Vector3(0, 0.32, 0.36), Vector3(0.44, 0.44, 0.03), Color(0.16, 0.12, 0.1))
	_sphere(r, Vector3(0, 0.3, 0.38), 0.13, Color(1.0, 0.55, 0.2), Vector3(1, 0.8, 0.4), 0.8)
	_cylinder(r, Vector3(0.24, 1.05, -0.15), 0.11, 0.55, Color(0.5, 0.48, 0.5))
	_cylinder(r, Vector3(-0.18, 0.88, 0.05), 0.2, 0.16, Color(0.3, 0.3, 0.34))


func _obj_fireplace(r: Node3D, col: Color) -> void:
	_box(r, Vector3(0, 0.65, -0.18), Vector3(0.95, 1.3, 0.4), col)
	_box(r, Vector3(0, 0.42, 0.03), Vector3(0.55, 0.7, 0.06), Color(0.14, 0.1, 0.09))
	_cone(r, Vector3(0, 0.42, 0.08), 0.2, 0.55, Color(1.0, 0.6, 0.22))
	_box(r, Vector3(0, 1.36, -0.1), Vector3(1.02, 0.1, 0.55), Color(0.5, 0.38, 0.26))
	_box(r, Vector3(0, 0.05, 0.2), Vector3(0.95, 0.1, 0.5), col.darkened(0.15))


func _obj_flowers(r: Node3D, col: Color) -> void:
	_box(r, Vector3(0, 0.09, 0), Vector3(0.9, 0.18, 0.9), Color(0.4, 0.32, 0.22))
	var cols := [col, Color(0.95, 0.5, 0.6), Color(0.98, 0.85, 0.35), Color(0.95, 0.95, 0.95)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for i in 14:
		var off := Vector3(rng.randf_range(-0.38, 0.38), 0.3, rng.randf_range(-0.38, 0.38))
		_cylinder(r, off + Vector3(0, -0.08, 0), 0.02, 0.22, Color(0.3, 0.55, 0.28))
		_sphere(r, off + Vector3(0, 0.06, 0), 0.07, cols[i % cols.size()])


func _obj_torch(r: Node3D) -> void:
	_cylinder(r, Vector3(0, 0.5, 0), 0.045, 1.0, Color(0.32, 0.26, 0.2))
	_cone(r, Vector3(0, 1.08, 0), 0.13, 0.2, Color(0.4, 0.36, 0.34))
	_cone(r, Vector3(0, 1.32, 0), 0.11, 0.34, Color(1.0, 0.62, 0.22))
	_sphere(r, Vector3(0, 1.24, 0), 0.08, Color(1.0, 0.85, 0.45), Vector3.ONE, 0.9)


func _obj_lantern(r: Node3D) -> void:
	_box(r, Vector3(0, 0.3, 0), Vector3(0.34, 0.6, 0.34), Color(0.3, 0.3, 0.34))
	_box(r, Vector3(0, 0.32, 0), Vector3(0.26, 0.42, 0.26),
		Color(1.0, 0.85, 0.5), 0.7)
	_cone(r, Vector3(0, 0.72, 0), 0.3, 0.24, Color(0.3, 0.3, 0.34))


func _obj_fountain(r: Node3D) -> void:
	_cylinder(r, Vector3(0, 0.22, 0), 0.48, 0.44, Color(0.6, 0.6, 0.63))
	_cylinder(r, Vector3(0, 0.42, 0), 0.4, 0.06, Color(0.2, 0.5, 0.8))
	_cylinder(r, Vector3(0, 0.62, 0), 0.09, 0.5, Color(0.62, 0.62, 0.65))
	_cylinder(r, Vector3(0, 0.9, 0), 0.24, 0.08, Color(0.6, 0.6, 0.63))
	_sphere(r, Vector3(0, 1.05, 0), 0.1, Color(0.55, 0.78, 0.95), Vector3(1, 1.3, 1))


func _obj_magic_circle(r: Node3D, col: Color) -> void:
	_cylinder(r, Vector3(0, 0.03, 0), 0.48, 0.05, col.darkened(0.25))
	_cylinder(r, Vector3(0, 0.06, 0), 0.4, 0.02, col)
	var glow := _cylinder(r, Vector3(0, 0.075, 0), 0.3, 0.015, col.lightened(0.35))
	glow.material_override = _mat(col.lightened(0.35), 0.5)


func _obj_flag(r: Node3D) -> void:
	_cylinder(r, Vector3(0, 0.65, 0), 0.035, 1.3, Color(0.45, 0.36, 0.26))
	var flag := _box(r, Vector3(0.24, 1.12, 0), Vector3(0.48, 0.3, 0.03),
		Color(0.92, 0.78, 0.25))
	flag.rotation_degrees.y = -12.0


func _obj_crystal(r: Node3D, col: Color) -> void:
	var cols := [col, Color(0.6, 0.85, 0.95), Color(0.85, 0.6, 0.95)]
	for i in 3:
		var c := _cone(r, Vector3(-0.2 + 0.2 * float(i), 0.34 - 0.07 * float(i % 2), 0.05 * float(i - 1)),
			0.16, 0.72 - 0.14 * float(i % 2), cols[i])
		c.rotation_degrees.z = -14.0 + 14.0 * float(i)
		c.material_override = _mat(cols[i], 0.35)


func _obj_cabbage(r: Node3D) -> void:
	_box(r, Vector3(0, 0.07, 0), Vector3(0.92, 0.14, 0.92), Color(0.42, 0.33, 0.23))
	for dx in [-0.26, 0.26]:
		for dz in [-0.26, 0.26]:
			_sphere(r, Vector3(dx, 0.24, dz), 0.21, Color(0.45, 0.72, 0.4),
				Vector3(1, 0.8, 1))


func _obj_carrot(r: Node3D) -> void:
	_box(r, Vector3(0, 0.07, 0), Vector3(0.92, 0.14, 0.92), Color(0.42, 0.33, 0.23))
	for dx in [-0.3, 0.0, 0.3]:
		for dz in [-0.26, 0.26]:
			_cone(r, Vector3(dx, 0.3, dz), 0.09, 0.34, Color(0.35, 0.65, 0.32))
			_sphere(r, Vector3(dx, 0.16, dz), 0.07, Color(0.92, 0.52, 0.22))


func _obj_door_panel(r: Node3D, col: Color) -> void:
	_box(r, Vector3(0, 0.72, 0), Vector3(0.78, 1.44, 0.09), col)
	_box(r, Vector3(0, 1.48, 0), Vector3(0.9, 0.12, 0.14), col.darkened(0.2))
	for dx in [-0.42, 0.42]:
		_box(r, Vector3(dx, 0.72, 0), Vector3(0.1, 1.5, 0.14), col.darkened(0.15))
	_sphere(r, Vector3(0.26, 0.72, 0.08), 0.05, Color(0.85, 0.7, 0.3))
	var brace := _box(r, Vector3(0, 0.72, 0.06), Vector3(0.95, 0.13, 0.03),
		col.darkened(0.18))
	brace.rotation_degrees.z = 38.0


func _obj_clock(r: Node3D) -> void:
	var wood := Color(0.45, 0.32, 0.2)
	_box(r, Vector3(0, 0.8, 0), Vector3(0.5, 1.6, 0.34), wood)
	var face := _cylinder(r, Vector3(0, 1.32, 0.18), 0.19, 0.05, Color(0.96, 0.93, 0.85))
	face.rotation_degrees.x = 90.0
	_box(r, Vector3(0, 1.38, 0.22), Vector3(0.03, 0.14, 0.02), Color(0.2, 0.18, 0.16))
	var hand := _box(r, Vector3(0.05, 1.3, 0.22), Vector3(0.12, 0.03, 0.02),
		Color(0.2, 0.18, 0.16))
	hand.rotation_degrees.z = -30.0
	_box(r, Vector3(0, 0.55, 0.18), Vector3(0.3, 0.7, 0.03), wood.darkened(0.2))
	_sphere(r, Vector3(0, 0.42, 0.2), 0.09, Color(0.85, 0.7, 0.3))


func _obj_basket(r: Node3D) -> void:
	_cylinder(r, Vector3(0, 0.24, 0), 0.32, 0.48, Color(0.72, 0.58, 0.38))
	_cylinder(r, Vector3(0, 0.48, 0), 0.34, 0.06, Color(0.62, 0.48, 0.3))
	_sphere(r, Vector3(-0.12, 0.54, 0.05), 0.13, Color(0.85, 0.4, 0.35))
	_sphere(r, Vector3(0.14, 0.54, -0.06), 0.13, Color(0.95, 0.75, 0.35))


func _obj_gate(r: Node3D, col: Color) -> void:
	for dx in [-0.44, 0.44]:
		_box(r, Vector3(dx, 0.8, 0), Vector3(0.14, 1.6, 0.14), col.darkened(0.1))
	_box(r, Vector3(0, 1.62, 0), Vector3(1.05, 0.16, 0.2), col)
	_box(r, Vector3(0, 1.28, 0), Vector3(0.95, 0.1, 0.14), col.lightened(0.08))


func _obj_banner(r: Node3D, col: Color) -> void:
	_cylinder(r, Vector3(0, 0.85, 0), 0.04, 1.7, Color(0.4, 0.32, 0.24))
	_box(r, Vector3(0, 1.18, 0.03), Vector3(0.52, 0.85, 0.03), col)
	_sphere(r, Vector3(0, 1.3, 0.06), 0.13, Color(0.95, 0.85, 0.4), Vector3(1, 1, 0.3))
	_box(r, Vector3(0, 0.78, 0.03), Vector3(0.52, 0.1, 0.035), Color(0.95, 0.85, 0.4))


func _signpost_at(r: Node3D) -> void:
	_box(r, Vector3(0, 0.5, 0), Vector3(0.09, 1.0, 0.09), Color(0.48, 0.35, 0.22))
	_box(r, Vector3(0.05, 0.88, 0), Vector3(0.66, 0.24, 0.05), Color(0.72, 0.55, 0.34))


func _obj_water_tub(r: Node3D) -> void:
	_cylinder(r, Vector3(0, 0.3, 0), 0.38, 0.6, Color(0.55, 0.42, 0.28))
	_cylinder(r, Vector3(0, 0.58, 0), 0.33, 0.05, Color(0.25, 0.52, 0.78))
	_cylinder(r, Vector3(0, 0.14, 0), 0.4, 0.05, Color(0.35, 0.33, 0.36))


func _obj_pot(r: Node3D) -> void:
	_sphere(r, Vector3(0, 0.3, 0), 0.34, Color(0.3, 0.3, 0.34), Vector3(1, 0.82, 1))
	_cylinder(r, Vector3(0, 0.56, 0), 0.26, 0.06, Color(0.85, 0.62, 0.35))
	for dx in [-0.36, 0.36]:
		_sphere(r, Vector3(dx, 0.42, 0), 0.07, Color(0.3, 0.3, 0.34))


func _obj_crystal_table(r: Node3D) -> void:
	_cylinder(r, Vector3(0, 0.42, 0), 0.44, 0.5, Color(0.55, 0.42, 0.72))
	_cylinder(r, Vector3(0, 0.68, 0), 0.47, 0.06, Color(0.45, 0.34, 0.62))
	var ball := _sphere(r, Vector3(0, 0.92, 0), 0.2, Color(0.45, 0.65, 0.95))
	ball.material_override = _mat(Color(0.45, 0.65, 0.95), 0.45)
	_cylinder(r, Vector3(0, 0.74, 0), 0.12, 0.08, Color(0.85, 0.7, 0.3))


func _obj_stone_wall(r: Node3D) -> void:
	var stone := Color(0.58, 0.59, 0.62)
	_box(r, Vector3(0, 0.55, 0), Vector3(1.0, 1.1, 0.34), stone)
	for row in 3:
		_box(r, Vector3(0, 0.28 + 0.36 * float(row), 0.18),
			Vector3(1.0, 0.04, 0.02), stone.darkened(0.18))
	_box(r, Vector3(0, 1.14, 0), Vector3(1.04, 0.09, 0.42), stone.lightened(0.08))


# ---------------------------------------------------------------- actors

func _build_actor(actor: Dictionary, is_player: bool = false) -> void:
	var x := int(actor.get("x", 0))
	var y := int(actor.get("y", 0))
	var p := _cell_pos(x, y)
	var base := 0.12 if _part_at(x, y) == "bridge" \
		else maxf(_terrain_h_at(x, y), 0.0)
	var root := Node3D.new()
	root.position = p + Vector3(0, base, 0)
	var dir := String(actor.get("dir", "S"))
	root.rotation_degrees.y = {"S": 0.0, "E": 90.0, "N": 180.0, "W": -90.0}.get(dir, 0.0)
	add_child(root)
	if is_player:
		_player_root = root
		_player_cell = Vector2i(x, y)
		_player_pos = root.position
		_player_dir = dir
	var col := Color.html(String(actor.get("color", "#888888")))
	if _build_voxel_actor(root, actor):
		_actor_label(root, actor)
		return
	# Fallback body: capsule tunic, belt, head, hair cap, nose to show facing.
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.21
	cap.height = 0.78
	cap.radial_segments = 12
	body.mesh = cap
	body.position.y = 0.48
	body.material_override = _mat(col)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(body)
	_cylinder(root, Vector3(0, 0.42, 0), 0.215, 0.09, Color(0.35, 0.25, 0.16))
	_sphere(root, Vector3(0, 1.02, 0), 0.19, Color(0.96, 0.80, 0.66))
	_sphere(root, Vector3(0, 1.10, -0.03), 0.195, col.darkened(0.35), Vector3(1, 0.72, 1))
	_cone(root, Vector3(0, 0.98, 0.2), 0.05, 0.12, Color(0.96, 0.80, 0.66))
	_actor_label(root, actor)


func _actor_label(root: Node3D, actor: Dictionary) -> void:
	var label := Label3D.new()
	label.text = String(actor.get("name", ""))
	label.position.y = 1.48
	label.font_size = 56
	label.pixel_size = 0.006
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color.WHITE
	label.outline_size = 12
	label.outline_modulate = Color(0.1, 0.12, 0.18, 0.9)
	root.add_child(label)


# ------------------------------------------------------- voxel characters
## Character graphics are NOT bundled: they are read at runtime from a
## graphics folder (same rule as NeoPHI). Search order:
##   --graphics=<dir> / $PHI3D_GRAPHICS_DIR,
##   <project>/../phi-option-data/chara_* (local prototype layout),
##   <executable>/graphics/chara_*, user://graphics/chara_*.
## A graphic sheet is 96x160: rows B/R/F/L, each row
## [small 16px frame x2][large 32px frame x2], teal (0,128,128) key.
## The solid is inferred from the front (F) and back (B) sprites
## only; the side sprites (R/L) are not used for shape or colour.
## (A visual-hull version built from the side sprite was tried and
## dropped 2026-12-22: a side sprite is a symbol, not a
## cross-section, so the figure looked wrong from the side.)
## Each horizontal run of the F/B union silhouette is inflated to
## an elliptical cross-section whose depth follows the run width.
## Facing is the solid's rotation, not a sprite-row swap. The front
## keeps the sprite's fine detail (eyes, mouth); the back is
## simplified into large colour planes (majority filter), and side
## / top / bottom colours are sampled a few px inside the
## silhouette (never the black outline) and wrap from back to
## front, so the side reads as hair / cheek / clothing bands and
## no face detail ever appears on it.

const PX := 0.036                 # world units per sprite pixel
const DEPTH_SCALE := 0.92         # depth px are slightly compressed
const DEPTH_RATIO := 1.0          # max depth / run width when inflating
const MIN_HALF_DEPTH := 0.9       # px; thin parts keep some thickness
const KEY_COLOR := Color(0.0, 128.0 / 255.0, 128.0 / 255.0)


func _graphics_candidates() -> Array:
	var dirs: Array = []
	if _graphics_dir != "":
		dirs.append(_graphics_dir)
	var env := OS.get_environment("PHI3D_GRAPHICS_DIR")
	if env != "":
		dirs.append(env)
	var roots := [
		ProjectSettings.globalize_path("res://").path_join("../phi-option-data"),
		OS.get_executable_path().get_base_dir().path_join("graphics"),
		OS.get_executable_path().get_base_dir().path_join("../../phi-option-data"),
		ProjectSettings.globalize_path("user://graphics"),
	]
	for root_v in roots:
		var root := String(root_v).simplify_path()
		dirs.append(root)
		var da := DirAccess.open(root)
		if da != null:
			for sub in da.get_directories():
				if sub.begins_with("chara"):
					dirs.append(root.path_join(sub))
	return dirs


func _find_graphic(name: String) -> String:
	if name == "":
		return ""
	for dir_v in _graphics_candidates():
		var dir := String(dir_v)
		for file in [name + ".bmp", name + ".BMP"]:
			var path := dir.path_join(file)
			if FileAccess.file_exists(path):
				return path
		# Case-insensitive fallback within the folder.
		var da := DirAccess.open(dir)
		if da != null:
			for file in da.get_files():
				if file.to_lower() == (name + ".bmp").to_lower():
					return dir.path_join(file)
	return ""


func _build_voxel_actor(root: Node3D, actor: Dictionary) -> bool:
	var graphic := String(actor.get("graphic", ""))
	var path := _find_graphic(graphic)
	if path == "":
		if graphic != "":
			push_warning("PHIA: graphic not found, capsule fallback: " + graphic)
		return false
	var img := Image.load_from_file(path)
	if img == null or img.get_width() < 96 or img.get_height() < 128:
		push_warning("PHIA: graphic unreadable, capsule fallback: " + path)
		return false
	var dir := String(actor.get("dir", "S"))
	var debu := bool(actor.get("debu", false))
	var centers := _voxel_centers(img, debu)
	var frames: Array = []
	for frame in 2:
		var key := "%s|inflate2|%s|%d" % [graphic, str(debu), frame]
		if not _voxel_cache.has(key):
			_voxel_cache[key] = _voxel_mesh(img, debu, frame, centers)
		var mi := MeshInstance3D.new()
		mi.mesh = _voxel_cache[key]
		mi.material_override = _voxel_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.visible = frame == 0
		root.add_child(mi)
		frames.append(mi)
	_walk_actors.append({
		"frames": frames,
		"phase": float(abs(hash(String(actor.get("name", "")))) % 10) * 0.07,
	})
	print("PHIA voxel actor: ", actor.get("name", ""), " graphic=", graphic,
		" dir=", dir, " debu=", debu, " tris=",
		(frames[0] as MeshInstance3D).mesh.get_faces().size() / 3)
	return true


func _voxel_material() -> StandardMaterial3D:
	if _mats.has("__voxel"):
		return _mats["__voxel"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.92
	_mats["__voxel"] = m
	return m


func _sprite_grid(img: Image, row: int, debu: bool, frame: int) -> Array:
	# Colour grid (null = transparent) for one sprite frame.
	var w := 32 if debu else 16
	var ox := (32 + frame * 32) if debu else (frame * 16)
	var oy := row * 32
	var cols: Array = []
	cols.resize(w * 32)
	for y in 32:
		for x in w:
			var c := img.get_pixel(ox + x, oy + y)
			var opaque := c.a > 0.5 and not (
				absf(c.r - KEY_COLOR.r) < 0.02 and
				absf(c.g - KEY_COLOR.g) < 0.02 and
				absf(c.b - KEY_COLOR.b) < 0.02)
			cols[y * w + x] = c if opaque else null
	return cols


func _voxel_centers(img: Image, debu: bool) -> Vector2:
	# Bbox centre x of the F/B union silhouette, unioned over both
	# walk frames so the solid does not wobble between frames. The
	# depth centre is the middle of the depth grid: the inflated
	# solid is symmetric front-to-back around it.
	var w := 32 if debu else 16
	var lo := 999.0
	var hi := -999.0
	for frame in 2:
		var f := _sprite_grid(img, 2, debu, frame)
		var b := _sprite_grid(img, 0, debu, frame)
		for y in 32:
			for x in w:
				if _union_at(f, b, w, x, y):
					lo = minf(lo, float(x))
					hi = maxf(hi, float(x))
	if hi < lo:
		return Vector2(float(w - 1) / 2.0, float(w - 1) / 2.0)
	return Vector2((lo + hi) / 2.0, float(w - 1) / 2.0)


func _eff_row(grid: Array, w: int, y: int) -> int:
	# Nearest row that has any opaque pixel. Front/side silhouettes
	# occasionally disagree by one row (hair tip, feet); borrowing the
	# nearest row keeps the figure from losing that slice entirely.
	for dy in 32:
		if y - dy >= 0 and _row_any(grid, w, y - dy):
			return y - dy
		if y + dy < 32 and _row_any(grid, w, y + dy):
			return y + dy
	return -1


func _row_any(grid: Array, w: int, y: int) -> bool:
	for x in w:
		if grid[y * w + x] != null:
			return true
	return false


func _sample(grid: Array, w: int, x: int, y: int) -> Color:
	# Colour at (x, y), borrowing the nearest opaque pixel in the row
	# when the exact spot is transparent (rounded corners, row borrow).
	var ry := _eff_row(grid, w, y)
	if ry < 0:
		return Color(0.5, 0.5, 0.5)
	x = clampi(x, 0, w - 1)
	if grid[ry * w + x] != null:
		return grid[ry * w + x]
	for dx in w:
		if x - dx >= 0 and grid[ry * w + x - dx] != null:
			return grid[ry * w + x - dx]
		if x + dx < w and grid[ry * w + x + dx] != null:
			return grid[ry * w + x + dx]
	return Color(0.5, 0.5, 0.5)


func _is_dark_outline(grid: Array, w: int, x: int, y: int) -> bool:
	var c: Variant = grid[y * w + x]
	if c == null:
		return false
	if (c as Color).get_luminance() >= 0.18:
		return false
	for off in [Vector2i(1, 0), Vector2i(-1, 0),
			Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = x + off.x
		var ny: int = y + off.y
		if nx < 0 or nx >= w or ny < 0 or ny >= 32 \
				or grid[ny * w + nx] == null:
			return true
	return false


func _lift_side_colour(c: Color) -> Color:
	# Side faces get a luminance floor: genuinely dark hair or cloth
	# stays dark and keeps its hue, but never reads as a black slab
	# when the side faces away from the sun.
	var lum := c.get_luminance()
	if lum >= 0.24:
		return c
	var scale := minf(4.0, 0.24 / maxf(lum, 0.03))
	return Color(minf(1.0, c.r * scale), minf(1.0, c.g * scale),
		minf(1.0, c.b * scale))


func _interior_sample(grid: Array, w: int, x: int, y: int) -> Color:
	# Colour for wrap-around (side) faces. Sampling the silhouette
	# edge itself picks up the sprite's black outline, which made
	# whole sides black; instead step a few px inward toward the
	# figure centre and take the interior hair / skin / clothing
	# colour there, so the side reads as the character's colour
	# bands (hair mass, cheek, armour) with no face detail.
	var ry := _eff_row(grid, w, y)
	if ry < 0:
		return Color(0.5, 0.5, 0.5)
	x = clampi(x, 0, w - 1)
	var step := 1 if float(x) < float(w - 1) / 2.0 else -1
	for off in [2, 3, 1, 4, 0, 5]:
		var xx: int = x + step * off
		if xx < 0 or xx >= w:
			continue
		var c: Variant = grid[ry * w + xx]
		if c != null and not _is_dark_outline(grid, w, xx, ry):
			return _lift_side_colour(c as Color)
	return _lift_side_colour(_sample(grid, w, x, y))


func _simplify_grid(grid: Array, w: int) -> Array:
	# Majority filter over a 5x5 window, colours bucketed coarsely
	# (8 steps per channel) so shading stripes merge into one plane.
	# Small detail (eyes, mouth, buckles) is outvoted by the large
	# hair / skin / clothing areas around it. Dark outline pixels
	# (dark and touching transparency) are kept as they are and do
	# not vote: otherwise the black outline floods inward and the
	# whole figure darkens, especially on the narrow side sprites.
	# Transparency is preserved; callers sample the result with
	# _sample exactly like a raw sprite grid.
	var outline: Array = []
	outline.resize(w * 32)
	outline.fill(false)
	for y in 32:
		for x in w:
			var c: Variant = grid[y * w + x]
			if c == null:
				continue
			var col := c as Color
			if col.get_luminance() >= 0.165:
				continue
			for off in [Vector2i(1, 0), Vector2i(-1, 0),
					Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + off.x
				var ny: int = y + off.y
				if nx < 0 or nx >= w or ny < 0 or ny >= 32 \
						or grid[ny * w + nx] == null:
					outline[y * w + x] = true
					break
	var out: Array = []
	out.resize(w * 32)
	for y in 32:
		for x in w:
			var c: Variant = grid[y * w + x]
			if c == null or outline[y * w + x]:
				out[y * w + x] = c
				continue
			var sums: Dictionary = {}   # bucket key -> [r, g, b, n]
			for yy in range(maxi(0, y - 2), mini(32, y + 3)):
				for xx in range(maxi(0, x - 2), mini(w, x + 3)):
					var n: Variant = grid[yy * w + xx]
					if n == null or outline[yy * w + xx]:
						continue
					var nc := n as Color
					var key := (mini(7, int(nc.r * 8.0)) << 6) \
						| (mini(7, int(nc.g * 8.0)) << 3) \
						| mini(7, int(nc.b * 8.0))
					if sums.has(key):
						var s: Array = sums[key]
						s[0] += nc.r
						s[1] += nc.g
						s[2] += nc.b
						s[3] += 1
					else:
						sums[key] = [nc.r, nc.g, nc.b, 1]
			if sums.is_empty():
				out[y * w + x] = c
				continue
			var col := c as Color
			var center_key := (mini(7, int(col.r * 8.0)) << 6) \
				| (mini(7, int(col.g * 8.0)) << 3) \
				| mini(7, int(col.b * 8.0))
			var best_key := center_key
			var best_n := 0
			for key in sums:
				var n := int((sums[key] as Array)[3])
				if n > best_n:
					best_n = n
					best_key = key
			# Ties go to the centre pixel's own bucket, so large
			# colour divisions stay where the sprite put them.
			if sums.has(center_key) \
					and int((sums[center_key] as Array)[3]) == best_n:
				best_key = center_key
			var s: Array = sums[best_key]
			var inv := 1.0 / float(s[3])
			out[y * w + x] = Color(s[0] * inv, s[1] * inv, s[2] * inv)
	return out


func _voxel_mesh(img: Image, debu: bool, frame: int, centers: Vector2) -> ArrayMesh:
	var w := 32 if debu else 16
	var h := 32
	var grid_f := _sprite_grid(img, 2, debu, frame)   # front
	var grid_b := _sprite_grid(img, 0, debu, frame)   # back
	# The side sprites (R/L) are deliberately not used at all, neither
	# for shape nor colour: a side sprite is a symbol for "seen from
	# the side", not a cross-section, so building the solid from it
	# made the figure look wrong whenever its side was visible.
	# Instead the solid is inferred from the front and back sprites:
	# each horizontal run of the F/B union silhouette is inflated to
	# an elliptical cross-section whose depth follows the run width
	# (head near-spherical, torso an elliptical column, arms and
	# legs thin cylinders). Depth is smoothed vertically so rows do
	# not step abruptly where the silhouette width changes.
	var flat_f := _simplify_grid(grid_f, w)
	var flat_b := _simplify_grid(grid_b, w)
	var max_hd_cap := 9.5 if debu else 7.0
	var hd_map: Array = []       # half-depth in px per (x, y), 0 = empty
	hd_map.resize(w * h)
	hd_map.fill(0.0)
	var u_map: Array = []        # -1..1 across the run, for normals
	u_map.resize(w * h)
	u_map.fill(0.0)
	for y in h:
		var x := 0
		while x < w:
			if not _union_at(grid_f, grid_b, w, x, y):
				x += 1
				continue
			var x0 := x
			while x + 1 < w and _union_at(grid_f, grid_b, w, x + 1, y):
				x += 1
			var x1 := x
			var rw := float(x1 - x0 + 1)
			var cx := float(x0 + x1) / 2.0
			var rx := maxf(rw / 2.0, 0.5)
			var max_hd := clampf(rx * DEPTH_RATIO, MIN_HALF_DEPTH, max_hd_cap)
			for xx in range(x0, x1 + 1):
				var u := clampf((float(xx) - cx) / rx, -1.0, 1.0)
				var shape := sqrt(maxf(0.0, 1.0 - u * u))
				hd_map[y * w + xx] = maxf(MIN_HALF_DEPTH, max_hd * shape)
				u_map[y * w + xx] = u
			x += 1
	# Vertical smoothing of the half-depth (opaque neighbours only).
	var hd_smooth: Array = hd_map.duplicate()
	var weights := [1.0, 2.0, 3.0, 2.0, 1.0]
	for y in h:
		for x in w:
			if float(hd_map[y * w + x]) <= 0.0:
				continue
			var sum := 0.0
			var wsum := 0.0
			for k in 5:
				var yy := y + k - 2
				if yy < 0 or yy >= h:
					continue
				var v := float(hd_map[yy * w + x])
				if v <= 0.0:
					continue
				sum += v * weights[k]
				wsum += weights[k]
			if wsum > 0.0:
				hd_smooth[y * w + x] = maxf(MIN_HALF_DEPTH, sum / wsum)
	hd_map = hd_smooth
	# Occupancy on the depth grid, plus a wrap parameter t per voxel
	# (0 = back surface, 1 = front surface) for colour blending.
	var dc := float(w - 1) / 2.0
	var occ: Array = []
	occ.resize(w * h * w)
	occ.fill(false)
	var t_map: Array = []
	t_map.resize(w * h * w)
	t_map.fill(-1.0)
	for y in h:
		for x in w:
			var hd := float(hd_map[y * w + x])
			if hd <= 0.0:
				continue
			var d_lo := w
			var d_hi := -1
			for d in w:
				if absf(float(d) - dc) < hd or d == int(floor(dc)) \
						or d == int(ceil(dc)):
					occ[(y * w + x) * w + d] = true
					d_lo = mini(d_lo, d)
					d_hi = maxi(d_hi, d)
			for d in range(d_lo, d_hi + 1):
				t_map[(y * w + x) * w + d] = \
					float(d - d_lo) / float(maxi(1, d_hi - d_lo))
	# Colours. Front keeps the sprite's fine detail; back is
	# simplified. Side / top / bottom colours wrap smoothly from the
	# simplified back colour to the simplified front colour along t,
	# so hair / skin / clothing planes flow around the figure and no
	# face detail ever appears on the side.
	var col_f: Array = []
	var col_b: Array = []
	var col_side_f: Array = []
	var col_side_b: Array = []
	for y in h:
		for x in w:
			col_f.append(_sample(grid_f, w, x, y))
			col_b.append(_sample(flat_b, w, w - 1 - x, y))
			# Wrap colours come from a few px inside the silhouette,
			# never from the black outline at the edge.
			col_side_f.append(_interior_sample(flat_f, w, x, y))
			col_side_b.append(_interior_sample(flat_b, w, w - 1 - x, y))
	var col_wrap: Array = []
	col_wrap.resize(w * h * w)
	for y in h:
		for x in w:
			var back_c: Color = col_side_b[y * w + x]
			var front_c: Color = col_side_f[y * w + x]
			for d in w:
				var t := float(t_map[(y * w + x) * w + d])
				if t >= 0.0:
					# Hold the back colour (hair mass) and the front
					# colour (cheek / clothing front) as zones, and
					# blend only through the middle of the side.
					var s := clampf((t - 0.18) / 0.64, 0.0, 1.0)
					s = s * s * (3.0 - 2.0 * s)
					col_wrap[(y * w + x) * w + d] = back_c.lerp(front_c, s)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	# Front (+z) faces, merged into horizontal same-colour runs.
	# Normals tilt with the elliptical cross-section so the shading
	# reads as a rounded surface rather than stacked boxes.
	for y in h:
		for d in w:
			var x := 0
			while x < w:
				if not _face_z(occ, w, x, y, d, 1):
					x += 1
					continue
				var c: Color = col_f[y * w + x]
				var x1 := x
				while x1 + 1 < w and _face_z(occ, w, x1 + 1, y, d, 1) \
						and (col_f[y * w + x1 + 1] as Color).is_equal_approx(c):
					x1 += 1
				var u_avg := (float(u_map[y * w + x]) \
					+ float(u_map[y * w + x1])) / 2.0
				var z := _z_edge(d + 1, centers.y)
				_quad(verts, normals, colors,
					Vector3(_x_edge(x, centers.x), _y_edge(y + 1), z),
					Vector3(_x_edge(x1 + 1, centers.x), _y_edge(y + 1), z),
					Vector3(_x_edge(x1 + 1, centers.x), _y_edge(y), z),
					Vector3(_x_edge(x, centers.x), _y_edge(y), z),
					Vector3(u_avg * 0.9, 0, 1).normalized(), c)
				x = x1 + 1
	# Back (-z) faces, simplified colours.
	for y in h:
		for d in w:
			var x := 0
			while x < w:
				if not _face_z(occ, w, x, y, d, -1):
					x += 1
					continue
				var c: Color = col_b[y * w + x]
				var x1 := x
				while x1 + 1 < w and _face_z(occ, w, x1 + 1, y, d, -1) \
						and (col_b[y * w + x1 + 1] as Color).is_equal_approx(c):
					x1 += 1
				var u_avg := (float(u_map[y * w + x]) \
					+ float(u_map[y * w + x1])) / 2.0
				var z := _z_edge(d, centers.y)
				_quad(verts, normals, colors,
					Vector3(_x_edge(x1 + 1, centers.x), _y_edge(y + 1), z),
					Vector3(_x_edge(x, centers.x), _y_edge(y + 1), z),
					Vector3(_x_edge(x, centers.x), _y_edge(y), z),
					Vector3(_x_edge(x1 + 1, centers.x), _y_edge(y), z),
					Vector3(u_avg * 0.9, 0, -1).normalized(), c)
				x = x1 + 1
	# Right (+x) and left (-x) faces: wrap colours, merged along depth.
	for side in [1, -1]:
		for y in h:
			for x in w:
				var d := 0
				while d < w:
					if not _face_x(occ, w, x, y, d, side):
						d += 1
						continue
					var c: Color = col_wrap[(y * w + x) * w + d]
					var d1 := d
					while d1 + 1 < w and _face_x(occ, w, x, y, d1 + 1, side) \
							and (col_wrap[(y * w + x) * w + d1 + 1] as Color).is_equal_approx(c):
						d1 += 1
					var t_avg := (float(t_map[(y * w + x) * w + d]) \
						+ float(t_map[(y * w + x) * w + d1])) / 2.0
					var normal := Vector3(float(side), 0,
						(t_avg - 0.5) * 1.2).normalized()
					var xe := _x_edge(x + 1 if side > 0 else x, centers.x)
					if side > 0:
						_quad(verts, normals, colors,
							Vector3(xe, _y_edge(y + 1), _z_edge(d1 + 1, centers.y)),
							Vector3(xe, _y_edge(y + 1), _z_edge(d, centers.y)),
							Vector3(xe, _y_edge(y), _z_edge(d, centers.y)),
							Vector3(xe, _y_edge(y), _z_edge(d1 + 1, centers.y)),
							normal, c)
					else:
						_quad(verts, normals, colors,
							Vector3(xe, _y_edge(y + 1), _z_edge(d, centers.y)),
							Vector3(xe, _y_edge(y + 1), _z_edge(d1 + 1, centers.y)),
							Vector3(xe, _y_edge(y), _z_edge(d1 + 1, centers.y)),
							Vector3(xe, _y_edge(y), _z_edge(d, centers.y)),
							normal, c)
					d = d1 + 1
	# Top (+y) and bottom (-y) faces, wrap colours slightly shaded.
	for top_side in [1, -1]:
		for y in h:
			for d in w:
				var x := 0
				while x < w:
					var exposed := _occ_at(occ, w, x, y, d) and not _occ_at(
						occ, w, x, y - 1 if top_side > 0 else y + 1, d)
					if not exposed:
						x += 1
						continue
					var shade := 0.05 if top_side > 0 else 0.30
					var c: Color = (col_wrap[(y * w + x) * w + d] as Color).darkened(shade)
					var x1 := x
					while x1 + 1 < w and _occ_at(occ, w, x1 + 1, y, d) \
							and not _occ_at(occ, w, x1 + 1,
								y - 1 if top_side > 0 else y + 1, d) \
							and (col_wrap[(y * w + x1 + 1) * w + d] as Color).darkened(shade).is_equal_approx(c):
						x1 += 1
					if top_side > 0:
						_quad(verts, normals, colors,
							Vector3(_x_edge(x, centers.x), _y_edge(y), _z_edge(d + 1, centers.y)),
							Vector3(_x_edge(x1 + 1, centers.x), _y_edge(y), _z_edge(d + 1, centers.y)),
							Vector3(_x_edge(x1 + 1, centers.x), _y_edge(y), _z_edge(d, centers.y)),
							Vector3(_x_edge(x, centers.x), _y_edge(y), _z_edge(d, centers.y)),
							Vector3(0, 1, 0), c)
					else:
						_quad(verts, normals, colors,
							Vector3(_x_edge(x, centers.x), _y_edge(y + 1), _z_edge(d, centers.y)),
							Vector3(_x_edge(x1 + 1, centers.x), _y_edge(y + 1), _z_edge(d, centers.y)),
							Vector3(_x_edge(x1 + 1, centers.x), _y_edge(y + 1), _z_edge(d + 1, centers.y)),
							Vector3(_x_edge(x, centers.x), _y_edge(y + 1), _z_edge(d + 1, centers.y)),
							Vector3(0, -1, 0), c)
					x = x1 + 1
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _union_at(grid_f: Array, grid_b: Array, w: int, x: int, y: int) -> bool:
	# Front sprite, or back sprite mirrored into model x.
	return grid_f[y * w + x] != null or grid_b[y * w + (w - 1 - x)] != null


func _occ_at(occ: Array, w: int, x: int, y: int, d: int) -> bool:
	if x < 0 or x >= w or y < 0 or y >= 32 or d < 0 or d >= w:
		return false
	return occ[(y * w + x) * w + d]


func _face_z(occ: Array, w: int, x: int, y: int, d: int, dir: int) -> bool:
	return _occ_at(occ, w, x, y, d) and not _occ_at(occ, w, x, y, d + dir)


func _face_x(occ: Array, w: int, x: int, y: int, d: int, dir: int) -> bool:
	return _occ_at(occ, w, x, y, d) and not _occ_at(occ, w, x + dir, y, d)


func _x_edge(i: int, center: float) -> float:
	# World x of the left edge of pixel column i (i may be w).
	return (float(i) - center - 0.5) * PX


func _z_edge(i: int, center: float) -> float:
	return (float(i) - center - 0.5) * PX * DEPTH_SCALE


func _y_edge(i: int) -> float:
	# World y of the top edge of sprite row i (i may be 32 = feet).
	return float(32 - i) * PX


func _quad(verts: PackedVector3Array, normals: PackedVector3Array,
		colors: PackedColorArray, a: Vector3, b: Vector3, c: Vector3,
		d: Vector3, normal: Vector3, color: Color) -> void:
	# Godot front faces wind clockwise seen from the normal side.
	for v in [a, c, b, a, d, c]:
		verts.append(v)
		normals.append(normal)
		colors.append(color)


# ---------------------------------------------------------------- meshes

func _grain_texture() -> ImageTexture:
	# Procedural multi-octave grain (not a chip BMP): multiplied into
	# every procedural part's albedo via triplanar mapping, so flat
	# faces get a stone/plaster/wood-ish tooth at world scale and
	# the same place always shows the same pattern.
	if _mats.has("__grain"):
		return _mats["__grain"]
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261222
	var coarse: Array = []
	for i in 16 * 16:
		coarse.append(rng.randf())
	for yy in size:
		for xx in size:
			var cx := float(xx) / size * 15.0
			var cy := float(yy) / size * 15.0
			var x0 := int(cx) % 16
			var y0 := int(cy) % 16
			var fx: float = cx - floor(cx)
			var fy: float = cy - floor(cy)
			var v00: float = coarse[y0 * 16 + x0]
			var v10: float = coarse[y0 * 16 + (x0 + 1) % 16]
			var v01: float = coarse[((y0 + 1) % 16) * 16 + x0]
			var v11: float = coarse[((y0 + 1) % 16) * 16 + (x0 + 1) % 16]
			var smooth: float = lerpf(lerpf(v00, v10, fx), lerpf(v01, v11, fx), fy)
			var fine := float(_hash2(xx, yy, 167) % 100) / 100.0
			var v: float = 0.93 + smooth * 0.055 + fine * 0.015
			img.set_pixel(xx, yy, Color(v, v, v))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_mats["__grain"] = tex
	return tex


func _mat(color: Color, emission: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f" % [color.to_html(), emission]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = _grain_texture()
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.6, 0.6, 0.6)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 1.0
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m


func _box(parent: Node, pos: Vector3, size: Vector3, color: Color,
		emission: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = _mat(color, emission)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _cylinder(parent: Node, pos: Vector3, radius: float, height: float,
		color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = _mat(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _cone(parent: Node, pos: Vector3, radius: float, height: float,
		color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = _mat(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _sphere(parent: Node, pos: Vector3, radius: float, color: Color,
		scale_v: Vector3 = Vector3.ONE, emission: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 8
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scale_v
	mi.material_override = _mat(color, emission)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi
