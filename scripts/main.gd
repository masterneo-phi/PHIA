extends Node3D

const VERSION := PhiVersion.VERSION
const PhiCombatFx := preload("res://scripts/combat_fx.gd")
## PHIA (PHI Advance): dedicated 3D display client prototype.
## Builds one town screen as a 3D diorama from a cell array
## (mapset name + chip id per cell), exactly the shape the server
## map frame delivers. No map chip BMPs are used: every part is
## procedural low-poly geometry generated in code.
## Chip -> part mapping lives in data/chip_parts.json.
## Sample screen lives in data/sample_town.json.

const WALL_H := 1.32
const WATER_Y := -0.20  # water surface height (was -0.12; lowered 2026-12-25 user proposal)
# Per-chip replacements viewed cell by cell across all 81 local
# sheets (contact sheet per chip index, 2026-12-23 user order:
# compare every cell, not the overall colour/mood; a plate may
# be a bed, bars may be sky/shelves/a hedge, a rock may be a
# barrel/fire/machine).  Key: sheet name (lowercase) ->
# category id -> part.  Categories: 1 plate, 4 window, 5 glass,
# 6 door, 7 locked door, 10 bars, 13 tree, 14 rock, 17 grass,
# 18 flower, 19 circle, 20 locked circle.  Sheets not listed
# keep the base part, recoloured from their own chip; generic
# feature detectors in _setup_board cover unseen sheets.
const CHIP_VARIANTS := {
	"base": {10: "chain_fence"},
	"default": {10: "chain_fence"},
	"astral01": {0: "sky_void", 1: "explosion", 4: "coral", 10: "coral", 13: "coral"},
	"universe01": {0: "sky_void", 1: "vortex", 10: "space_flag", 13: "coral", 14: "planet"},
	"universe02": {0: "sky_void", 1: "vortex", 10: "space_flag", 13: "coral"},
	"invadership01": {3: "panel_wall", 10: "chain_fence", 13: "potted", 14: "wall_monitor", 19: "wall_monitor", 20: "wall_monitor"},
	"invadership02": {3: "panel_wall", 10: "chain_fence", 13: "wall_monitor", 14: "wall_monitor", 19: "wall_monitor", 20: "wall_monitor"},
	"spaceship01": {3: "panel_wall", 10: "chain_fence", 13: "potted", 14: "wall_monitor", 19: "wall_monitor", 20: "wall_monitor"},
	"spaceship02": {3: "panel_wall", 10: "chain_fence", 13: "wall_monitor", 14: "wall_monitor", 19: "wall_monitor", 20: "wall_monitor"},
	"spaceship03": {3: "panel_wall", 10: "chain_fence", 13: "wall_monitor", 14: "wall_monitor", 19: "wall_monitor", 20: "wall_monitor"},
	"cyber": {14: "device"},
	"kaitei": {1: "pond", 10: "rail_fence", 13: "coral", 14: "crystal", 17: "seaweed"},
	"library": {10: "rail_fence", 13: "signpost", 19: "machine", 20: "machine"},
	"phantom": {1: "carpet", 10: "rail_fence", 13: "pillar", 14: "brick_block"},
	"sandland": {1: "carpet", 10: "rail_fence", 13: "cactus"},
	"ship": {1: "carpet", 10: "shelf", 13: "pillar"},
	"shiro": {1: "carpet", 10: "lattice", 14: "painting"},
	"gehenna": {1: "cross_plate", 5: "skull_torch", 10: "statue", 13: "flame", 14: "fire"},
	"gloomy": {1: "cross_plate", 10: "hedge", 13: "lamp_post", 14: "brick_block"},
	"graveyard": {1: "cross_plate", 10: "hedge", 14: "hedge"},
	"mansion": {1: "bed", 10: "wood_wall", 13: "potted", 14: "cabinet", 4: "barrel"},
	"library_m": {10: "wood_wall", 13: "potted", 14: "cabinet"},
	"residence": {10: "shelf", 13: "potted", 14: "cabinet"},
	"modern2": {1: "stool", 10: "white_wall", 13: "hedge", 14: "window_block"},
	"saloon": {1: "stool", 10: "white_wall", 13: "hedge", 14: "window_block", 5: "checker_floor"},
	"dungeon": {10: "pipes", 13: "mushroom", 14: "cobble_block", 18: "mushroom"},
	"greenland": {14: "hedge"},
	"nature": {10: "hedge", 14: "bush"},
	"field": {10: "hedge"},
	"vivid": {10: "hedge"},
	"cemetery": {10: "gravestone", 14: "cobble_block"},
	"desert": {13: "cactus"},
	"desolate": {13: "dead_tree"},
	"nightmare": {10: "lamp_post", 13: "dead_tree", 19: "cauldron", 20: "cauldron"},
	"ryur": {10: "lamp_post"},
	"town_v": {10: "fountain"},
	"yu_rei": {10: "bamboo", 13: "cage"},
	"winphi32": {13: "mushroom"},
	"tbase": {13: "bush"},
	"autumn": {14: "stump"},
	"townmap": {10: "flowerbed"},
	"town_night": {10: "flowerbed"},
	"tile_roofed": {10: "rock", 14: "stone_lantern", 5: "wood_wall"},
	"field2": {10: "tree", 4: "tower"},
	"field3": {1: "pond", 10: "mountain", 19: "house_mini", 20: "house_mini"},
	"field4": {1: "pond", 10: "mountain", 19: "house_mini", 20: "house_mini"},
	"galley": {13: "lamp_post", 14: "barrel"},
	"prison": {14: "brick_block"},
	"relics": {10: "statue", 14: "wood_wall"},
	"stairs_heaven": {10: "sky_void", 14: "crystal"},
	"sky1": {10: "rail_fence", 14: "sky_void"},
	"sky2": {10: "sky_void"},
	"sky3": {10: "sky_void"},
	"dun": {5: "crystal", 10: "shelf"},
	"obsolete": {10: "rail_fence", 14: "cobble_block"},
	"panorama": {10: "rail_fence", 13: "twin_tree", 14: "rock"},
	"twilight": {10: "rail_fence"},
	"volcano": {10: "rail_fence"},
	"default-r": {10: "posts", 13: "bush", 14: "cliff"},
	"shiro2": {14: "mountain"},
	"modern": {10: "window_block"},
	"castle": {14: "brick_block"},
	"ruin": {14: "cobble_block"},
	"snow_field": {14: "snow_mound"},
	"x'mas": {10: "rail_fence", 14: "snow_mound", 19: "sofa", 20: "sofa"},
	"night": {19: "sofa", 20: "sofa"},
}

# Second viewed table: every sheet x every chip index contact
# sheets (2026-12-23 user order: compare all cells of all map
# chip data, no reuse; colour and shape from the BMP).  Keys are
# terrain categories as above; this table overrides the first.
const CHIP_VARIANTS2 := {
	"astral01": {0: "sky_void", 1: "coral", 4: "coral", 10: "coral", 13: "coral"},
	"universe01": {0: "sky_void", 1: "vortex", 10: "chain_fence", 13: "coral", 14: "planet", 19: "planet", 20: "planet"},
	"universe02": {0: "sky_void", 1: "vortex", 5: "space_flag", 6: "device", 7: "device", 10: "space_flag", 13: "coral", 14: "planet", 19: "planet", 20: "planet"},
	"kaitei": {1: "pond", 4: "brick_block", 5: "brick_block", 6: "brick_block", 7: "brick_block", 10: "ladder_shelf", 13: "coral", 17: "seaweed", 18: "anemone", 19: "tank_monitor", 20: "capsule_tank"},
	"obsolete": {10: "rail_fence", 14: "cobble_block", 17: "tall_grass", 18: "tall_grass"},
	"phantom": {1: "carpet", 4: "window_block", 5: "checker_floor", 6: "arch_door", 7: "statue", 10: "rail_fence", 13: "pillar", 14: "brick_block", 17: "carpet", 18: "coral", 19: "console", 20: "book"},
	"library": {1: "book", 4: "arch_door", 5: "cabinet", 10: "rail_fence", 13: "signpost", 14: "book_stand", 17: "carpet", 19: "book", 20: "book"},
	"ship": {1: "carpet", 4: "window_round", 7: "cabinet", 10: "cage", 13: "pillar", 17: "carpet", 18: "carpet"},
	"mansion": {1: "bed", 4: "barrel", 10: "wood_wall", 13: "potted", 14: "cabinet", 15: "carpet", 22: "barrel"},
	"library_m": {4: "lamp_post", 10: "wood_wall", 13: "potted", 14: "cabinet", 15: "carpet"},
	"residence": {4: "lamp_post", 10: "shelf", 13: "potted", 14: "cabinet", 15: "carpet"},
	"saloon": {1: "stool", 5: "checker_floor", 7: "cage", 10: "white_wall", 13: "hedge", 14: "window_block", 15: "carpet", 22: "carpet"},
	"modern2": {1: "stool", 6: "pillar", 7: "cage", 10: "white_wall", 13: "hedge", 14: "window_block", 22: "statue"},
	"modern": {6: "pillar", 7: "cage", 10: "window_block"},
	"castle": {14: "brick_block"},
	"prison": {5: "window_block", 14: "brick_block"},
	"cemetery": {5: "hedge", 6: "chain_fence", 7: "chain_fence", 10: "gravestone", 14: "cobble_block"},
	"cyber": {1: "device", 5: "panel_wall", 6: "device", 7: "device", 10: "lattice", 13: "conifer", 14: "device", 19: "cube_lamp", 20: "cube_lamp", 32: "teleport_pad"},
	"default-r": {6: "arch_door", 7: "arch_door", 10: "fence_wood", 13: "hedge"},
	"dun": {1: "plaque", 5: "crystal", 6: "rock", 7: "candles", 10: "cage", 13: "dead_tree", 18: "gems"},
	"dungeon": {10: "rail_fence", 13: "mushroom", 18: "mushroom"},
	"desert": {4: "panel_wall", 5: "crystal", 13: "cactus", 18: "bone"},
	"sandland": {1: "carpet", 10: "rail_fence", 13: "cactus"},
	"desolate": {13: "dead_tree"},
	"nightmare": {4: "window_round", 6: "arch_door", 10: "lamp_post", 13: "dead_tree", 14: "cauldron", 15: "pond", 19: "cauldron", 20: "urn"},
	"galley": {4: "window_block", 13: "lamp_post", 14: "barrel", 18: "table_top"},
	"gloomy": {1: "cross_plate", 10: "chain_fence", 13: "lamp_post", 14: "brick_block", 22: "cobble_block"},
	"gehenna": {1: "cross_plate", 5: "skull_torch", 6: "candles", 7: "candles", 10: "skull_stone", 13: "flame", 14: "fire", 32: "carpet"},
	"graveyard": {1: "cross_plate", 4: "hedge", 10: "hedge", 14: "hedge", 18: "bush"},
	"field": {4: "cobble_block", 5: "tall_grass", 6: "pond", 10: "chain_fence", 13: "forest"},
	"field2": {4: "tower", 10: "hedge", 13: "forest", 22: "tall_grass"},
	"field3": {1: "pond", 6: "rock", 7: "rock", 10: "mountain", 13: "forest", 18: "forest", 19: "village", 20: "house_mini", 22: "tall_grass", 32: "village"},
	"field4": {1: "pond", 6: "pond", 7: "pond", 10: "mountain", 13: "forest", 18: "forest", 19: "village", 20: "house_mini", 22: "tall_grass", 32: "village"},
	"invadership01": {3: "panel_wall", 4: "window_block", 6: "arch_door", 7: "arch_door", 10: "chain_fence", 13: "potted", 14: "wall_monitor", 15: "carpet", 19: "window_block", 20: "wall_monitor"},
	"invadership02": {3: "panel_wall", 4: "window_block", 6: "arch_door", 7: "arch_door", 10: "chain_fence", 13: "wall_monitor", 14: "wall_monitor", 15: "carpet", 19: "wall_monitor", 20: "wall_monitor"},
	"spaceship01": {3: "panel_wall", 4: "window_round", 6: "device", 7: "device", 10: "chain_fence", 13: "potted", 14: "wall_monitor", 19: "shelf", 20: "device"},
	"spaceship02": {3: "panel_wall", 4: "wall_monitor", 5: "wall_monitor", 6: "device", 7: "device", 10: "chain_fence", 13: "wall_monitor", 14: "wall_monitor", 19: "shelf", 20: "device"},
	"spaceship03": {3: "panel_wall", 4: "wall_monitor", 5: "wall_monitor", 6: "device", 7: "device", 10: "chain_fence", 13: "wall_monitor", 14: "wall_monitor", 19: "shelf", 20: "device"},
	"stairs_heaven": {1: "stone_steps", 4: "crystal", 10: "sky_void", 14: "crystal"},
	"sky1": {14: "sky_void"},
	"sky2": {10: "sky_void"},
	"sky3": {4: "rock", 10: "sky_void"},
	"shiro": {1: "carpet", 4: "shutter", 5: "wood_wall", 6: "window_round", 7: "window_round", 10: "lattice", 13: "twin_tree", 14: "painting", 15: "tall_grass", 19: "console", 20: "book", 32: "carpet"},
	"shiro2": {4: "window_round", 6: "arch_door", 10: "rail_fence", 13: "round_tree", 14: "mountain", 19: "console"},
	"yu_rei": {4: "window_block", 10: "cage", 13: "tower", 14: "statue", 19: "console", 20: "statue"},
	"kb_ruin": {4: "cage", 5: "window_block", 6: "shutter", 7: "shutter", 10: "pillar", 19: "wall_seal", 20: "wall_seal", 22: "carpet"},
	"primordial": {4: "arch_door", 6: "shelf", 7: "shelf", 10: "panel_wall", 14: "rock", 19: "cobble_block", 20: "fence_wood"},
	"relics": {5: "skull_torch", 6: "panel_wall", 7: "fire", 10: "statue", 14: "wood_wall"},
	"panorama": {1: "checker_floor", 6: "arch_door", 10: "rail_fence", 13: "twin_tree", 14: "rock"},
	"town_v": {5: "carpet", 10: "fountain", 13: "coral", 32: "panel_wall"},
	"townmap": {10: "flowerbed"},
	"town_night": {10: "flowerbed"},
	"tile_roofed": {5: "wood_wall", 10: "rock", 14: "stone_lantern"},
	"winphi32": {5: "panel_wall", 6: "carpet", 7: "panel_wall", 10: "rail_fence", 13: "bush", 19: "device", 20: "device"},
	"x'mas": {10: "sky_void", 14: "snow_mound", 19: "sofa", 20: "sofa"},
	"night": {10: "rail_fence", 19: "console", 20: "sofa"},
	"tbase": {7: "plaque", 10: "rail_fence", 13: "bush", 19: "sofa", 20: "sofa"},
	"snow_field": {10: "rail_fence", 14: "snow_mound"},
	"autumn": {14: "stump"},
	"greenland": {10: "rail_fence", 14: "hedge"},
	"nature": {4: "hedge", 10: "chain_fence", 14: "bush"},
	"vivid": {10: "chain_fence"},
	"ryur": {10: "lamp_post"},
	"cemetery2": {},
	"default": {10: "rail_fence", 13: "conifer"},
	"default2": {10: "rail_fence", 13: "conifer"},
	"default3": {10: "rail_fence", 13: "conifer"},
	"defsnow1": {6: "arch_door", 7: "arch_door", 10: "rail_fence", 13: "conifer"},
	"defsnow2": {6: "arch_door", 7: "arch_door", 10: "rail_fence", 13: "conifer"},
	"snowland": {6: "arch_door", 7: "arch_door", 10: "rail_fence", 13: "conifer"},
	"sandhill": {15: "sand"},
	"volcano": {10: "rail_fence"},
	"twilight": {10: "rail_fence"},
	"obsolete2": {},
	# Chip 9 of these sheets is the same framed rail fence as
	# default (white/light frame, ground showing through the
	# openings), recoloured per sheet -- not iron bars, not a
	# shelf (2026-12-23 live report: the white part is the
	# fence and behind it is just ground).
	"2syoku": {10: "rail_fence"},
	"sakura": {10: "rail_fence"},
}
const WALL_PARTS := ["wall", "metal_wall", "door", "locked_door", "secret_door_metal",
	"secret_door_brick", "window_wall", "rock_wall", "cliff",
	"glass_wall", "bars", "panel_wall", "brick_block", "cobble_block",
	"window_block", "white_wall", "wood_wall", "lattice", "shelf", "rail_fence",
	"cabinet", "hedge"]

var _mats: Dictionary = {}
var _part_grid: Array = []        # part name per cell, row-major
var _ground_h: Array = []         # walk surface height per cell
var _terrain_h: Array = []        # natural terrain height per cell
var _map_w := 0
var _map_h := 0
var _water_nodes: Array = []
var _time := 0.0

var _camera: Camera3D
var _yaw := 0.0                   # degrees, 0 = camera south, looking north (NeoPHI north-fix)
var _yaw_target := 0.0
var _camera_fixed := false        # menu option: lock to north view
var _auto_camera_returning := false  # FIX only: ease back north on move start
var _camera_guide: Label
var _camera_fix_menu_items: Array = []
const BASE_PITCH := 45.0  # user choice 2026-12-24: base pitch 45 degrees
var _pitch := BASE_PITCH
var _dist := 25.5
var _dist_target := 25.5
var _dragging := false
var _shot_path := ""
var _focus := Vector3(0.0, 0.4, 0.0)
var _graphics_dir := ""
var _graphics_cli := false
var _voxel_cache: Dictionary = {}
var _walk_actors: Array = []      # {frames: [Node3D, Node3D], phase: float}
var _view_actors: Array = []      # front/side view-blend entries (all voxel actors)
var _zzz_frames: Array = []        # sleeping Zzz: [frame0, frame1] node pairs
var _items_tex_cache: Texture2D = null
var _items_tex_tried := false
var _items_cell_cache: Dictionary = {}
var _chip_opts_grid: Array = []   # chip mapping entry per cell
var _buildings: Array = []        # inferred buildings (see _detect_buildings)
var _cell_building: Array = []    # building index per cell, -1 = none
var _roof_config: Dictionary = {}
var _roof_mode := "eaves"         # eaves (default) | auto | cutaway | always
var _void_style := "hatchtrans"  # out-of-view: hatchtrans (default) | black | trans | hatch
var _void_cli := false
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
var _cell_palette_grid: Array = []  # sampled palette per cell (multi-mapset)
var _cell_space_part_grid: Array = []
var _cell_sheet_grid: Array = []
var _board_profile: Dictionary = {}  # sampled sheet design profile
var _cell_profile_grid: Array = []  # per-cell sheet profile (multi-mapset)
var _ctx_profile: Dictionary = {}  # profile of the cell being built
var _stairs_dir_grid: Array = []  # "up" / "down" / "" per cell
var _gate_cells: Dictionary = {}  # cell index -> magic-circle gate object
var _lava_nodes: Array = []
var _tab_drag_id := -1
var _tab_drag_start_x := 0.0
var _tab_dragging := false
var _menu_font_size := 20
var _window_width := 1280
var _window_height := 1024
var _tab_font_size := 20
var _palette_icon_size := 0
# NeoPHI map zoom (map_view.gd): integer zoom 1..8.  Mode 0 fits
# the window (largest integer zoom that fits; growth is one step
# per external size/map change, shrink is immediate), mode 1 is a
# fixed zoom regardless of board size.  In 3D the zoom sets the
# camera distance inversely (dist = 24 / zoom), so switching
# 21x15 -> 11x11 raises the zoom a step and the cells grow
# instead of the whole board simply shrinking.
var _map_zoom := 4
var _map_zoom_mode := 0
var _map_zoom_fixed := 3
var _map_zoom_grow := false
var _map_zoom_grow_until := 0
var _camera_zoom_factor := 1.0
var _last_window_size := Vector2i.ZERO
var _rock_depth: Array = []  # distance into a rock mass per cell

# --- server session (PHIA online mode) ---
var _net: PhiNet = null
var _online := false
var _self_name := ""
var _mapset := ""
var _mapset_defines: Dictionary = {}  # slot -> chip sheet name
var _world_name := ""
var _area_name := ""
var _board_sig := ""
var _actor_nodes: Dictionary = {}  # char key -> {root, cell, dir, gra}
var _env_node: WorldEnvironment
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _ui_layer: CanvasLayer
var _fx_overlay: Control
var _map_mask: ColorRect
# The navy mask outside the board outline is HARD (user
# correction 2026-12-24: no fade on the outer mask, it stays
# as it was).  What fades is the black of out-of-view cells
# INSIDE the map: a cell turning '?' (0x3F) crossfades from
# its previous geometry to the black slab, and a '?' cell
# becoming visible crossfades back, over about 0.20 s with
# smoothstep (user estimate 2026-12-24), so the black does
# not pop in and out while walking.  Keyed by absolute cell
# coordinate: {black 0..1, target 0/1, other holder,
# other_built_origin}.  The current holder lives in
# _cell_holders; "other" is the outgoing holder kept alive
# only for the crossfade.
const VIS_FADE_SEC := 0.20
var _vis_fades: Dictionary = {}
var _buff_auras: Array = []
var _fx_cell_cache: Dictionary = {}
var _log_label: RichTextLabel
var _status_label: Label
var _chat_edit: TextEdit
var _connect_panel: PanelContainer
var _host_edit: LineEdit
var _port_edit: LineEdit
var _id_edit: LineEdit
var _connect_btn: Button
var _tod_mode := "off"
var _tod_sec := 12 * 3600
var _tod_phase := "day"
var _auto_connect := {}  # from --connect=host:port --id=... (tests)
var _test_walk := ""     # from --test-walk=NNES... (tests)
var _test_chat := ""
var _test_done := false
var _frames_online := 0
var _palette_cache: Dictionary = {}
var _last_actor_root: Node3D
var _held_dirs: Array = []       # held movement dirs, press order
var _held_since_msec := 0
var _last_repeat_msec := 0
var _last_step_dir := ""
var _perf_frames := 0
var _perf_dt_sum := 0.0
var _perf_dt_max := 0.0
var _perf_rebuilds := 0
var _perf_rebuild_ms_sum := 0.0
var _perf_rebuild_ms_max := 0.0
var _perf_rebuild_list: Array = []
var _perf_steps := 0
var _test_fast := 0
var _test_pace_ms := 60
var _origin := Vector2i.ZERO     # absolute coords of board cell (0,0)
var _cell_holders: Dictionary = {}  # abs key -> {holder, sig, wall, water, built_origin}
var _obj_holders: Dictionary = {}
var _obj_accent := Color(0.85, 0.70, 0.30)  # BMP accent of current object
var _obj_dark := Color(0.35, 0.26, 0.18)  # BMP dark tone of current object
var _obj_light := Color(0.92, 0.90, 0.85)  # BMP light tone of current object
var _obj_pal_cache: Dictionary = {}
var _last_origin_delta := Vector2i.ZERO  # origin shift of latest rebuild
var _roof_nodes: Array = []
var _edge_nodes: Array = []
var _slab_nodes: Array = []
var _slab_dims := Vector2i.ZERO
var _fast_mode := false
var _step_times: Array = []
var _last_step_msec := 0
var _prev_chip_ids: Array = []
var _prev_board_w := 0
var _prev_board_h := 0
var _chip_mapping_cache: Dictionary = {}
var _prof: Dictionary = {}
var _part_cache: Dictionary = {}       # rebuild section ms sums
var _fast_forced := -1           # -1 auto, 0 off, 1 on (--fast=)
var _test_fast_next_msec := 0
var _test_fast_sent := 0
var _pending_step_msec := 0
var _latency_list: Array = []
var _graphic_cache: Dictionary = {}
var _graphic_index: Dictionary = {}  # lower bmp name -> [[dir_idx, path], ...]
var _pending_map: Dictionary = {}  # latest map event, applied once per frame
var _reapply_pending := false
var _tab_save_dirty := false
var _tab_save_msec := 0
var _log_pending_bbcode := ""
var _log_pending_was_bottom := true
var _candidates_cache: Array = []
var _mesh_cache: Dictionary = {}
var _roof_sig := ""
var _roof_built_origin := Vector2i.ZERO
var _roof_built_dims := Vector2i.ZERO
var _roof_color_cache: Dictionary = {}  # abs wall key -> palette index
var _edge_sig := ""
var _edge_built_origin := Vector2i.ZERO
var _edge_built_dims := Vector2i.ZERO
var _roof_panels_cache: Array = []
var _overlay_nodes: Array = []
var _overlay_sig := ""
var _board_cells: Dictionary = {}  # abs "x,y" -> true (signboard overlay)
var _overlay_built_origin := Vector2i.ZERO
var _overlay_built_dims := Vector2i.ZERO
var _sample_overlays: Array = []
var _no_ui := false
var _show_menu := false
var _eagle_window: PhiEagleWindow
var _pets: Dictionary = {}        # owner name -> pet entry
var _fx_nodes: Array = []         # {node, ttl}
var _tod_anchor_msec := 0
var _tod_fade_ms := 0
var _tod_flow: Dictionary = {}
var _hp_text := ""
var _cond_text := ""
# v0.1.1 feature bundle (NeoPHI functions)
var _config := {}
var _config_file_path := "user://phia.ini"
var _log_dir_path := "user://logs"
var _screenshot_dir_path := "user://screenshots"
var _character_dir_path := "user://characters"
var _unew_root_path := "user://"
var _file_dialog: FileDialog
var _file_dialog_callback: Callable
var _view_size := 315
var _upgrade_requested := false
var _login_announced_name := ""
var _last_map_reply := 0
var _map_reply_count := 0
var _m315_frame_count := 0
var _login_notice_count := 0
var _debug_log_path := ""
var _bigmap_pending_since := 0
var _bigmap_attempts := 0
var _bigmap_watch_since := 0
var _bigmap_fell_back := false
var _newmap_fell_back := false
var _map_w_now := 0
var _map_h_now := 0
var _tod_enabled := true
var _bgm_enabled := true
var _bgm_deactivate := false
var _bgm_focus_paused := false
var _bgm_paused_position := 0.0
# NeoPHI BGM gate (stage 74/80): while receive activity is flowing
# (connect/login/transfer flood) BGM stays paused, and only starts
# BGM_SETTLE_MSEC after the flow stops, so the first note is not
# stretched into a long tone by the login processing.
const BGM_BUSY_EVENTS := 30
const BGM_SETTLE_MSEC := 1200
var _bgm_busy_until := 0
var _bgm_gate_paused := false
var _net_events_this_frame := 0
var _se_enabled := true
var _automap_enabled := true
var _smooth_scroll := true
var _scroll_duration := 0.17
var _scroll_interval_ema := 0.0
# Self character visual position: glides with the board scroll
# (NeoPHI form: the character stays centred while the map
# slides).  Snapping it to the authoritative cell each frame
# made it teleport one cell against the terrain, then slide
# back as the camera caught up (2026-12-24 live report).
var _player_visual_pos := Vector3.ZERO
var _player_visual_valid := false
var _last_board_msec := 0
var _map_align := 0
var _log_image_enabled := true
var _disp_magic_enabled := true
var _history: Array = []
var _history_idx := -1
var _log_lines: Array = []
var _log_scroll := true
var _pin_bottom_pending := false
var _stick_log_bottom_until := 0.0
var _log_time := true
var _list_panel: PanelContainer
var _list_box: ItemList
var _list_header: Label
var _automap_panel: PanelContainer
var _automap_rect: TextureRect
var _automap_cells: Dictionary = {}
var _automap_world := ""
var _compass_label: Label
var _fx_rect: ColorRect
var _fx_label: Label
var _fx_image: TextureRect
var _fx_until := 0.0
var _shake_until := 0.0
var _shake_amp := 0.0
var _bgm_player: AudioStreamPlayer
var _se_players: Array = []
var _se_next := 0
var _bgm_area := ""
var _bgm_override := ""
var _bgm_current := ""
var _bgm_missing := ""  # last track name not found; do not rescan/relog
var _fx_img_asm := {}
var _fx_img_wait := {}
var _register_state := {}
var _reg_name_edit: LineEdit
var _reg_mail_edit: LineEdit
var _image_panel: PanelContainer
var _image_rect: TextureRect
var _image_http: HTTPRequest
var _pending_image_url := ""
var _mouse_press_pos := Vector2.ZERO
var _mouse_press_msec := 0
var _preview_idx := 0
var _test_features := false
var _no_graphics := false
var _test_register := ""
var _test_fx := false
var _char_option: OptionButton
var _tabs: Array = []
var _active_tab := 0
var _next_tab_id := 1
var _tab_bar: HBoxContainer
var _menu_actions: Array = []
var _connect_target_tab_id := -1
var _connect_characters: Array = []
var _register_panel: PanelContainer
var _register_world_select: OptionButton
var _register_address_edit: LineEdit
var _register_comment: Label
var _register_help: Label
var _register_url_button: Button
var _register_worlds: Array = []
var _register_url := ""
var _character_menu_popup: PopupMenu
var _character_menu_entries: Array = []
var _character_entries_cache: Array = []
var _character_entries_cache_msec := -1000000
var _character_entries_dirty := true
var _master_menu_button: MenuButton
var _menu_check_items: Dictionary = {}
var _current_exp := -1
var _graphics_status_text := ""
var _character_diagnostics: Array = []
var _asset_bases_cache: Array = []
var _test_tabs := false
var _graphic_guidance_shown := false
# v0.1.2 NeoPHI-complete bundle
var _test_v012 := false
var _bench_board := ""
var _stress_7 := 0
var _show_connect := false
var _show_register := false
var _show_paths := false
var _show_chip := false
var _chip_batch_dir := ""
var _audit_graphics_path := ""
var _show_chara := false
var _chara_sample_path := ""
var _front_sample := false
var _front_pitch := 10.0
var _front_movie_dir := ""
var _front_holder: Node3D = null
var _show_sizes := false
var _log_panel: PanelContainer
var _chat_panel: PanelContainer
var _log_title: Label
var _chat_title: Label
var _log_font_btn: Button
var _chat_font_btn: Button
var _log_bottom_btn: Button
var _float_drag: PanelContainer = null
var _float_resize: PanelContainer = null
var _float_offset := Vector2.ZERO
var _float_start_size := Vector2.ZERO
var _float_start_mouse := Vector2.ZERO
var _log_rect_cfg := Rect2()
var _chat_rect_cfg := Rect2()
var _log_font_manual := 0
var _chat_font_manual := 0
var _history_boundary := 0
var _last_sent_text := ""
var _loud := false
var _talk_add := ""
var _talk_button: Button
var _talk_dragging := false
var _talk_moved := false
var _talk_offset := Vector2.ZERO
var _toolbar_panel: PanelContainer
var _toolbar_rows: VBoxContainer
var _toolbar_buttons: Array = []
var _button_icon_cache: Dictionary = {}
var _toolbar_dragging := false
var _toolbar_resizing := false
var _toolbar_offset := Vector2.ZERO
var _toolbar_start_w := 0.0
var _toolbar_start_mouse := Vector2.ZERO
var _toolbar_cols := 0
var _status_panel: PanelContainer
var _status_detail: Label
var _area_bar_label: Label
var _hp_bar: ProgressBar
var _mp_bar: ProgressBar
var _hp_bar_label: Label
var _mp_bar_label: Label
var _status_line_label: Label
var _status_values: Dictionary = {}
var _layout_v := 0
var _compass_panel: PanelContainer
var _compass_view: Control
var _cursor_cache: Dictionary = {}
var _cursor_now := ""
var _title_overlay: Control
var _title_logo: TextureRect
var _explicit_map := false
var _roof_cli := false
var _list_lines_v012: Array = []
var _list_selected := 0
var _list_checks: Dictionary = {}
var _list_active := false
var _suppress_lists := 0
var _held_moves: Array = []
var _held_base_msec := 0
var _held_last_send := 0
var _held_repeat_started := false
var _held_seq_sent := false
var _held_gate := false
var _held_map_since_send := false
var _held_last_dir := ""
var _move_repeat_ms := 60
var _mouse_move_queue: Array = []
var _menu_popup_open := false
var _mouse_move_next_msec := 0
var _move_repeat_start_ms := 200
var _shortcut_f: Array = ["", "", "", "", ""]
var _shortcut_cancel: Array = [0, 0, 0, 0, 0]
var _list_shortcut_f: Array = [".", ".", ".", ".", "."]
var _magic_f: Array = ["", "", "", "", "", "", ""]
var _func_magic_fix := false
var _alt_g_word := "hi"
var _party_ctrl := true
var _loud_asterisk := 0
var _master_always := false
var _log_html := true
var _log_filter_on := true
var _log_autosave := false
var _log_filter_res: Array = []
var _image_refs: Array = []
var _users: Array = []
var _priv_history: Array = []
var _priv_window: PhiPrivWindow = null
var _medit_window: PhiMEditWindow = null
var _occl_alpha: Dictionary = {}
var _roof_tick_accum := 0.0
var _appr_item: PhiAppraisal
var _appr_magic: PhiAppraisal
var _appr_bound_name := ""
var _detect_list_window: PhiAppraisalWindow
var _analyze_list_window: PhiAppraisalWindow
var _bubbles: Dictionary = {}
var _bubble_faced_anchor: Node3D = null
var _in_more := false  # #more..#end-more (board search / documents): never speech
var _name_plates: Array = []
var _search_hint_name := true  # NeoPHI [Map] SearchHintName
var _hover_hint: PanelContainer
var _hover_hint_label: Label
var _door_metal_cache: Dictionary = {}  # abs cell -> bool, stable door material
var _bgm_speed := 100
var _bgm_path := ""
var _http: HTTPRequest
var _http_kind := ""
var _update_http: HTTPRequest
var _update_busy := false
var _update_manual := false
var _update_retried := false
var _unew_items: Array = []
var _unew_pending: Dictionary = {}
var _generic_panel: PanelContainer
var _generic_box: VBoxContainer
var _generic_title: Label
var _generic_band: PanelContainer
var _ask_dialog: ConfirmationDialog
var _ask_edit: LineEdit
var _ask_edit2: LineEdit
var _ask_callback: Callable
var _automap_store: Dictionary = {}
var _automap_dirty := false
var _automap_image_pending := false
var _automap_image_msec := 0
var _automap_save_msec := 0
var _preview_root: Node3D = null
var _update_checked := false
var _sign_edit: TextEdit
var _sign_preview: RichTextLabel
var _font_spin: SpinBox
var _font_target_log := true


var _shadow_enabled := true
var _connecting := false
var _chrome_visible := false
var _menu_bar_panel: PanelContainer
var _menu_buttons: Array = []
var _menu_popups: Array = []
var _toolbar_title: Label
var _toolbar_moved := false
var _toolbar_pos_cfg := Vector2(-1, -1)
var _status_view: StatusPanel
var _automap_size_px := 256
var _automap_north: Label
var _log_entries: Array = []
var _log_filter_obj: PhiLogFilter
var _log_tag_colors: Dictionary = {}
var _log_css: Dictionary = {}
var _log_delete_tag := false
var _log_save_time := true
var _log_autosave_buffer: Array = []
var _log_save_failed_once := false
var _assets: GameAssets
var _sound_engine: PhiSoundEngine
var _unew_window: PhiUnewPanel
var _chip_window: PhiChipViewer
var _chara_window: PhiCharaViewer
var _sound_window: PhiSoundTestWindow
var _master_items: Dictionary = {}
var _master_next_id := 0
var _pet_sheet_img: Image
var _pet_mesh_cache: Dictionary = {}
var _camera_focus_abs := Vector2i.ZERO
var _camera_focus_valid := false
var _last_board_dims := Vector2i.ZERO
var _last_self_abs := Vector2i(-99999, -99999)
var _talk_pos_cfg := Vector2(-1, -1)
var _generic_dragging := false
var _generic_offset := Vector2.ZERO
var _panel_drag: PanelContainer
var _panel_offset := Vector2.ZERO
var _self_pet: Dictionary = {}
var _self_job := ""
var _jobs_by_chr: Dictionary = {}
var _caster_tracker = PhiCombatFx.CasterTracker.new()
var _self_sex := ""
var _cond_flags: Dictionary = {}
var _mode_attack := false
var _mode_magic := false
var _dragged_panels: Dictionary = {}
var _test_ui_shot := ""
var _show_eagle := false

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			_shot_path = arg.trim_prefix("--shot=")
		elif arg.begins_with("--yaw="):
			_yaw = float(arg.trim_prefix("--yaw="))
			_yaw_target = _yaw
		elif arg.begins_with("--pitch="):
			_pitch = clampf(float(arg.trim_prefix("--pitch=")), 15.0, 90.0)
		elif arg.begins_with("--dist="):
			_dist = float(arg.trim_prefix("--dist="))
			_dist_target = _dist
		elif arg == "--noroof":
			_roof_mode = "eaves"
			_roof_cli = true
		elif arg.begins_with("--roof-mode="):
			_roof_mode = arg.trim_prefix("--roof-mode=")
			_roof_cli = true
			if _roof_mode == "off":
				_roof_mode = "eaves"
			if not (_roof_mode in ["eaves", "auto", "cutaway", "always"]):
				_roof_mode = "eaves"
		elif arg.begins_with("--void-style="):
			_void_style = arg.trim_prefix("--void-style=")
			_void_cli = true
			if not (_void_style in ["black", "trans", "hatch", "hatchtrans"]):
				_void_style = "hatchtrans"
		elif arg.begins_with("--player="):
			var pp := arg.trim_prefix("--player=").split(",")
			if pp.size() == 2:
				_player_cell = Vector2i(int(pp[0]), int(pp[1]))
		elif arg.begins_with("--graphics="):
			_graphics_dir = arg.trim_prefix("--graphics=")
			_graphics_cli = true
		elif arg.begins_with("--map="):
			_map_path = arg.trim_prefix("--map=")
			_explicit_map = true
		elif arg.begins_with("--focus="):
			var parts := arg.trim_prefix("--focus=").split(",")
			if parts.size() == 2:
				_focus_cell = Vector2i(int(parts[0]), int(parts[1]))
				_focus_locked = true
		elif arg.begins_with("--connect="):
			var hp := arg.trim_prefix("--connect=").rsplit(":", true, 1)
			if hp.size() == 2:
				_auto_connect = {"host": hp[0], "port": int(hp[1])}
		elif arg.begins_with("--id="):
			_auto_connect["id"] = arg.trim_prefix("--id=")
		elif arg.begins_with("--test-walk="):
			_test_walk = arg.trim_prefix("--test-walk=")
		elif arg.begins_with("--test-chat="):
			_test_chat = arg.trim_prefix("--test-chat=")
		elif arg.begins_with("--test-fast="):
			_test_fast = int(arg.trim_prefix("--test-fast="))
		elif arg.begins_with("--test-pace="):
			_test_pace_ms = maxi(1, int(arg.trim_prefix("--test-pace=")))
		elif arg == "--noui":
			_no_ui = true
		elif arg == "--menu":
			_show_menu = true
		elif arg.begins_with("--fast="):
			var fv := arg.trim_prefix("--fast=")
			_fast_forced = 1 if fv == "on" else (0 if fv == "off" else -1)
		elif arg == "--features":
			_test_features = true
		elif arg == "--nographics":
			_no_graphics = true
		elif arg.begins_with("--test-register="):
			_test_register = arg.trim_prefix("--test-register=")
		elif arg == "--test-fx":
			_test_fx = true
		elif arg == "--test-tabs":
			_test_tabs = true
		elif arg == "--test-v012":
			_test_v012 = true
		elif arg.begins_with("--bench-board="):
			_bench_board = arg.trim_prefix("--bench-board=")
		elif arg.begins_with("--stress-7"):
			_stress_7 = int(arg.trim_prefix("--stress-7=")) \
				if arg.contains("=") else 240
		elif arg == "--show-connect":
			_show_connect = true
		elif arg == "--show-register":
			_show_register = true
		elif arg == "--show-paths":
			_show_paths = true
		elif arg == "--show-chip":
			_show_chip = true
		elif arg.begins_with("--audit-graphics="):
			_audit_graphics_path = arg.trim_prefix("--audit-graphics=")
		elif arg.begins_with("--chip-batch="):
			_chip_batch_dir = arg.trim_prefix("--chip-batch=")
			_show_chip = true
		elif arg.begins_with("--show-chip="):
			_show_chip = true
			_mapset = arg.trim_prefix("--show-chip=")
		elif arg == "--show-chara":
			_show_chara = true
		elif arg.begins_with("--chara-sample="):
			_chara_sample_path = arg.trim_prefix("--chara-sample=")
		elif arg.begins_with("--front-movie="):
			_front_movie_dir = arg.trim_prefix("--front-movie=")
			_chara_sample_path = _front_movie_dir.path_join("frame_000.png")
			_front_sample = true
		elif arg.begins_with("--front-pitch="):
			_front_pitch = float(arg.trim_prefix("--front-pitch="))
		elif arg.begins_with("--front-sample="):
			_chara_sample_path = arg.trim_prefix("--front-sample=")
			_front_sample = true
		elif arg == "--show-sizes":
			_show_sizes = true
		elif arg == "--show-eagle":
			_show_eagle = true
		elif arg.begins_with("--test-ui-shot="):
			_test_ui_shot = arg.trim_prefix("--test-ui-shot=")
		elif arg.begins_with("--view="):
			_view_size = 121 if int(arg.trim_prefix("--view=")) == 121 else 315
	Engine.physics_ticks_per_second = 120
	_config_file_path = _initial_config_path()
	_apply_default_paths()
	_load_config(_config_file_path)
	_apply_saved_window_size()
	var last_cfg := String(_config.get("last_config_path", ""))
	if last_cfg != "" and last_cfg != "user://phia.ini" and last_cfg != _config_file_path and FileAccess.file_exists(last_cfg):
		_load_config(last_cfg)
	for arg2 in OS.get_cmdline_user_args():
		if arg2.begins_with("--view="):
			_view_size = 121 if int(arg2.trim_prefix("--view=")) == 121 else 315
		elif arg2.begins_with("--fast="):
			var fv2 := arg2.trim_prefix("--fast=")
			_fast_forced = 1 if fv2 == "on" else (0 if fv2 == "off" else -1)
	var sample := _load_json(_map_path)
	_build_environment(String(sample.get("style", "")))
	_build_camera()
	_build_ui()
	_apply_config_to_ui()
	_v012_init()
	_refresh_connection_chrome()
	if _test_features:
		_chrome_visible = true
		_refresh_connection_chrome()
		if _automap_panel != null:
			_automap_panel.visible = _automap_enabled
	if _no_ui and _ui_layer != null:
		_ui_layer.visible = false
	if _show_connect:
		_show_connect_dialog(-1)
	if _show_register:
		_show_register_dialog()
	if _show_paths:
		_show_paths_panel()
	if _show_chip:
		_show_chip_viewer()
	if _show_chara:
		_show_chara_viewer()
	if _show_sizes:
		_show_display_size_setting()
	if _show_eagle:
		var ecells: Array = []
		for y in 25:
			for x in 25:
				var byte := 0x20
				if x == 0 or y == 0 or x == 24 or y == 24:
					byte = 0x23
				elif x >= 16 and x <= 20 and y >= 4 and y <= 8:
					byte = 0x5F
				elif (x * 7 + y * 13) % 29 == 0:
					byte = 0x54
				ecells.append({"chip": byte,
					"attr": 0x58 if x == 12 and y == 12 else 0})
		_apply_eagle({"w": 25, "h": 25, "cells": ecells,
			"self": {"x": 12, "y": 12}})
	var mapping := _load_json("res://data/chip_parts.json")
	_build_town(sample, mapping)
	if _test_fx:
		_apply_fx({"kind": "dark", "args": "35 3000 0"})
		_apply_fx({"kind": "text", "args": "C 36 3000 FXテスト"})
	_debug_log("PHIA v" + VERSION + " start")
	_log_message("system", "PHIA " + VERSION)
	if _graphics_status().contains("見つかりません"):
		_log_message("error", _graphics_status())
	if _auto_connect.is_empty() and _test_register == "":
		_log_message("system", "接続待ちです。キャラクターメニューから接続してください")
	if _test_register != "":
		var rp := _test_register.split(":")
		if rp.size() >= 2:
			_host_edit.text = String(_auto_connect.get("host", "127.0.0.1"))
			_port_edit.text = str(int(_auto_connect.get("port", 20119)))
			_reg_name_edit.text = rp[0]
			_reg_mail_edit.text = rp[2] if rp.size() >= 3 else ""
			_on_register_pressed()
	elif not _auto_connect.is_empty() and _auto_connect.has("id"):
		_host_edit.text = String(_auto_connect.get("host", "127.0.0.1"))
		_port_edit.text = str(int(_auto_connect.get("port", 20017)))
		_id_edit.text = String(_auto_connect.get("id", ""))
		_on_connect_pressed()
		if _test_tabs:
			_run_test_tabs()
	if _audit_graphics_path != "":
		_run_audit_graphics(_audit_graphics_path)
		get_tree().quit()
	elif _chara_sample_path != "":
		if _front_sample:
			_build_front_sample()
		else:
			_build_chara_sample()
		if _front_movie_dir != "" and _front_holder != null:
			DirAccess.make_dir_recursive_absolute(_front_movie_dir)
			for fi in 36:
				_front_holder.rotation_degrees.y = float(fi) * 10.0
				# Settle the view crossfade at this angle.
				for vent_v in _view_actors:
					_apply_view_blend(vent_v, 1.0)
				var walk_on := (fi / 3) % 2 == 0
				for went_v in _walk_actors:
					var wframes: Array = (went_v as Dictionary).get("frames", [])
					if wframes.size() >= 2:
						(wframes[0] as Node3D).visible = walk_on
						(wframes[1] as Node3D).visible = not walk_on
						(wframes[1] as Node3D).position.y = 0.0 if walk_on else 0.045
						(wframes[1] as Node3D).rotation_degrees.x = 0.0 if walk_on else -3.0
				await get_tree().process_frame
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var fimg := get_viewport().get_texture().get_image()
				fimg.save_png(_front_movie_dir.path_join("frame_%03d.png" % fi))
			print("PHIA front movie frames saved: ", _front_movie_dir)
			get_tree().quit()
			return
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var simg := get_viewport().get_texture().get_image()
		simg.save_png(_chara_sample_path)
		print("PHIA chara sample saved: ", _chara_sample_path, " ", simg.get_size())
		get_tree().quit()
	elif _chip_batch_dir != "":
		DirAccess.make_dir_recursive_absolute(_chip_batch_dir)
		for entry_v in _scan_chip_sheets():
			_mapset = String((entry_v as Array)[0])
			_show_chip_viewer()
			await get_tree().process_frame
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var bimg := get_viewport().get_texture().get_image()
			bimg.save_png(_chip_batch_dir.path_join(_mapset + ".png"))
			print("PHIA chip batch: ", _mapset)
		get_tree().quit()
	elif _shot_path != "" and _auto_connect.is_empty() and not _test_v012:
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		print("PHIA screenshot saved: ", _shot_path, " ", img.get_size())
		get_tree().quit()


func _notification(what: int) -> void:
	# NeoPHI/Philly PlayBgmDeactivate: pause BGM while the app is
	# inactive unless the setting says to keep playing.  This also
	# keeps tempo steady when the OS throttles a background window.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_held_moves.clear()
		if _bgm_enabled and not _bgm_deactivate and _bgm_current != "":
			if _bgm_player != null and _bgm_player.playing:
				_bgm_player.stream_paused = true
				_bgm_focus_paused = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if _bgm_focus_paused:
			_bgm_focus_paused = false
			if _bgm_player != null:
				_bgm_player.stream_paused = false


func _physics_process(_delta: float) -> void:
	# 120Hz: held-key repeat pacing independent of render fps
	# and board rebuild cost.
	_repeat_ticks()


func _process(delta: float) -> void:
	if _pin_bottom_pending:
		_pin_bottom_pending = false
		_pin_log_bottom()
	elif _log_scroll and _time < _stick_log_bottom_until:
		_pin_log_bottom()
	_time += delta
	_flush_log_buffer()
	if not _pending_map.is_empty():
		var pending := _pending_map
		_pending_map = {}
		_reapply_pending = false
		_apply_map(pending)
	elif _reapply_pending:
		_reapply_pending = false
		_do_reapply_last_map()
	if _tab_save_dirty and Time.get_ticks_msec() - _tab_save_msec >= 250:
		_save_active_tab()
	# Mouse-click movement steps are queued one at a time at
	# the move-repeat interval; sending every step in the
	# click frame teleported the character (2026-12-23 report).
	if not _mouse_move_queue.is_empty() \
			and Time.get_ticks_msec() >= _mouse_move_next_msec:
		var step: Vector2i = _mouse_move_queue.pop_front()
		_move_player(step.x, step.y,
			"E" if step.x > 0 else "W" if step.x < 0 else "S" if step.y > 0 else "N")
		_mouse_move_next_msec = Time.get_ticks_msec() \
			+ maxi(_move_repeat_ms, 60)
	# 120fps while connected: recorded BGM removed the
	# realtime synthesis load, so the old 30fps cap (which
	# read as frame drops in 3D scroll, 2026-12-24 live
	# report) goes up past 60 (2026-12-24 user request);
	# vsync still caps the displayed rate at the panel.
	# 15fps on the idle title; background tabs poll only.
	var want_fps := 120 if (_menu_popup_open or _online or _connecting \
			or not _held_moves.is_empty()) else 15
	if Engine.max_fps != want_fps:
		Engine.max_fps = want_fps
	_refresh_mouse_cursor()
	var aura_pulse := 0.5 + 0.25 * sin(_time * 3.0)
	for i in range(_buff_auras.size() - 1, -1, -1):
		if is_instance_valid(_buff_auras[i]):
			(_buff_auras[i] as StandardMaterial3D).albedo_color.a = aura_pulse
		else:
			_buff_auras.remove_at(i)
	if absf(_yaw - float(get_meta("compass_yaw", 9999.0))) > 0.05:
		set_meta("compass_yaw", _yaw)
		_update_compass()
	if _fx_rect != null and _fx_until > 0.0 and _time > _fx_until:
		_fx_rect.visible = false
		_fx_label.visible = false
		_fx_image.visible = false
		_fx_until = 0.0
	if _online:
		_perf_frames += 1
		_perf_dt_sum += delta
		_perf_dt_max = maxf(_perf_dt_max, delta)
		_poll_held_repeat()
	_v012_process(delta)
	_check_bigmap_watchdog()
	if _online:
		_update_fast_mode()
	if _automap_image_pending and _automap_enabled \
			and Time.get_ticks_msec() - _automap_image_msec >= (700 if _fast_mode else 200):
		_automap_image_pending = false
		_automap_image_msec = Time.get_ticks_msec()
		_update_automap_image()
	_bgm_gate_tick()
	for tab_v in _tabs:
		var tab_net: PhiNet = (tab_v as Dictionary)["net"]
		if tab_net != null:
			# Background tabs get a small slice: each tab used to
			# spend its own 8ms/120-line budget in the same frame,
			# so a gate flood plus other tabs stacked up.
			if tab_net == _net:
				tab_net.poll()
			else:
				tab_net.poll(2, 30)
	if _tabs.is_empty() and _net != null:
		_net.poll()
	if _online:
		_frames_online += 1
		_run_test_walk()
	_apply_tod(delta)
	for lava_v in (_lava_nodes if _online else []):
		var lava: Dictionary = lava_v
		var node := lava.get("node") as Node3D
		if node != null and is_instance_valid(node):
			var ph := float(lava.get("phase", 0.0))
			node.position.y = float(lava.get("base_y", 0.0)) \
				+ 0.018 * (0.5 + 0.5 * sin(_time * 2.1 + ph))
			var bs := 0.85 + 0.30 * (0.5 + 0.5 * sin(_time * 1.7 + ph * 1.3))
			node.scale = Vector3(bs, bs * 0.62, bs)
	if _online:
		_update_pets(delta)
		_update_fx(delta)
	# One glide clock for board, actors and self: mismatched
	# speeds read as judder against the terrain.  The delta is
	# clamped so a single heavy rebuild frame cannot jump the
	# scroll several cells at once; any remainder is completed
	# when the next board arrives (lag never accumulates).
	var scroll_delta := minf(delta, 0.034)
	for key in (_actor_nodes if _online else {}):
		var entry: Dictionary = _actor_nodes[key]
		var root := entry["root"] as Node3D
		if is_instance_valid(root):
			root.position = entry["pos"] if not _smooth_scroll else root.position.move_toward(entry["pos"], scroll_delta / _scroll_duration)
	_drive_map_zoom_growth()
	var win_size := get_window().size
	if win_size != _last_window_size:
		var first_size := _last_window_size == Vector2i.ZERO
		_last_window_size = win_size
		if not first_size:
			# Fit mode must re-fit on window resize even when
			# the visible rect is unchanged (aspect-preserving
			# enlarge only raises the content scale, so
			# size_changed never fires): request growth and
			# update, else fit stays at fixed 1x (2026-12-24
			# live report).
			_request_map_zoom_growth()
			if _map_w_now > 0 and _map_h_now > 0:
				_update_map_zoom(Vector2i(_map_w_now, _map_h_now))
			else:
				_apply_map_zoom_distance()
			# Snap, do not lerp: during a resize drag the map
			# must not visibly grow and then shrink back.
			# (First observation must not override the
			# sample / viewer camera distance.)
			_dist = _dist_target
	_update_auto_camera(delta)
	_yaw = lerpf(_yaw, _yaw_target, minf(1.0, delta * 7.0))
	_dist = lerpf(_dist, _dist_target, minf(1.0, delta * 7.0))
	_focus = _focus_target if not _smooth_scroll else _focus.move_toward(_focus_target, scroll_delta / _scroll_duration)
	if _player_root != null and is_instance_valid(_player_root):
		# Self character glides WITH the board: its visual
		# target carries the same scroll lag as the camera
		# focus, so on screen it stays centred while the
		# terrain slides (NeoPHI smooth-scroll form).  The
		# old snap to the authoritative cell teleported it
		# one cell against the terrain every step, worst on
		# 7-cell boards where cells are largest on screen
		# (2026-12-24 live report: instant adjacent-cell move,
		# motion-sick judder, smooth scroll seemingly gone).
		if not _smooth_scroll or not _player_visual_valid:
			_player_visual_pos = _player_pos
			_player_visual_valid = true
		else:
			var visual_target := _player_pos + (_focus - _focus_target)
			_player_visual_pos = _player_visual_pos.move_toward(
				visual_target, scroll_delta / _scroll_duration)
		_player_root.position = _player_visual_pos
	_update_camera()
	_update_map_mask(delta)
	_update_vis_fades(delta)
	_roof_tick_accum += delta
	if _roof_tick_accum >= 0.1:
		_update_roofs(_roof_tick_accum)
		_roof_tick_accum = 0.0
	for i in range((_water_nodes.size() if _online else 0) - 1, -1, -1):
		if not is_instance_valid(_water_nodes[i]):
			_water_nodes.remove_at(i)
			continue
		var n: Node3D = _water_nodes[i]
		if not n.has_meta("base_y"):
			n.set_meta("base_y", n.position.y)
		# Phase from world position, not cell index: neighbouring
		# water cells stay level with each other (no cell seams).
		n.position.y = float(n.get_meta("base_y")) \
			+ sin(_time * 1.6 + (n.position.x + n.position.z) * 0.8) * 0.008
	_update_view_blends(delta)
	# Walk animation: toggle the two sprite frames.
	for i in range((_walk_actors.size() if _online else 0) - 1, -1, -1):
		var entry: Dictionary = _walk_actors[i]
		var frames: Array = entry["frames"]
		if frames.size() < 2 or not is_instance_valid(frames[0]) \
				or not is_instance_valid(frames[1]):
			_walk_actors.remove_at(i)
			continue
		var on := int((_time + float(entry["phase"])) / 0.30) % 2 == 0
		(frames[0] as Node3D).visible = on
		(frames[1] as Node3D).visible = not on
		if bool(entry.get("bob", false)):
			# Proposal walk bob + slight forward tilt on frame 1,
			# now live for every character (2026-12-24).
			var f1 := frames[1] as Node3D
			f1.position.y = 0.0 if on else 0.045
			f1.rotation_degrees.x = 0.0 if on else -3.0
	if _online:
		_update_zzz()


func _update_zzz() -> void:
	# NeoPHI sleeping icon: Items.bmp cells 14/15 alternate every
	# 500ms (anim = int(now * 2) % 2 in map_view.gd).  Stops when
	# disconnected because _process only calls this while online
	# and the markers are cleared with the board.
	var frame := int(_time * 2.0) % 2
	for i in range(_zzz_frames.size() - 1, -1, -1):
		var pair: Array = _zzz_frames[i]
		if pair.size() < 2 or not is_instance_valid(pair[0]) \
				or not is_instance_valid(pair[1]):
			_zzz_frames.remove_at(i)
			continue
		(pair[0] as Node3D).visible = frame == 0
		(pair[1] as Node3D).visible = frame == 1


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_camera(1.08)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_camera(1.0 / 1.08)
		elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
			if mb.pressed:
				_mouse_press_pos = mb.position
				_mouse_press_msec = Time.get_ticks_msec()
			elif mb.button_index == MOUSE_BUTTON_LEFT and mb.position.distance_to(_mouse_press_pos) < 6.0 and Time.get_ticks_msec() - _mouse_press_msec < 400:
				_mouse_move_to(mb.position)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_rotate_camera(-mm.relative.x * 0.35, mm.relative.y * 0.2)


# ---------------------------------------------------------------- setup

func _build_environment(style: String = "") -> void:
	for old in [_env_node, _sun, _fill]:
		if old != null and is_instance_valid(old):
			old.queue_free()
	var we := WorldEnvironment.new()
	var env := Environment.new()
	# Surroundings: a muted sky gradient matched to the 40-degree
	# north view (deep navy up, blue-grey horizon), cheap to draw
	# and dark enough that the board does not float on bright blue.
	var dungeon := style == "dungeon"
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.05, 0.09, 0.20) if dungeon else Color(0.03, 0.06, 0.16)
	sky_mat.sky_horizon_color = Color(0.08, 0.09, 0.13) if dungeon else Color(0.05, 0.09, 0.20)
	sky_mat.ground_bottom_color = Color(0.03, 0.04, 0.07)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sky_mat.sun_angle_max = 12.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_energy_multiplier = 0.75
	# Dungeon boards get a dark backdrop/ambient so rock and stone
	# floors do not wash out to pale blue-grey under daylight.
	# Overall light levels are kept low (2026-12-22 user note): with
	# chip-sampled colours the scene read much brighter than the
	# original chips, so ambient/sun/fill and exposure are pulled
	# down toward the chips' own luminance.
	env.background_color = Color(0.08, 0.09, 0.13) if dungeon else Color(0.03, 0.06, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.65, 0.76) if dungeon else Color(0.94, 0.93, 0.90)
	env.ambient_light_energy = 0.90 if dungeon else 0.96
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.12
	# Match chip brightness/saturation (2026-12-23 report:
	# default ground colour/brightness/saturation differed and
	# the whole scene read dark): do not simply raise exposure,
	# which clipped pale ground while south faces stayed dark.
	# Ambient + south fill carry more of the light and the sun
	# less, so top faces stay at the chip colour and vertical
	# faces come up toward it.  Saturation is pulled slightly
	# back so sampled colours do not read denser than the BMP.
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	# v0.1.87 texture pass: a whisper more contrast/saturation
	# so the richer surface detail reads photoreal instead of
	# washed; chip hues themselves are untouched.
	env.adjustment_contrast = 1.045
	env.adjustment_saturation = 0.96
	# Subtle bloom so emissive things (magic circle, lava,
	# lamps, orbs) glow photorealistically instead of reading
	# as flat bright paint.  Threshold keeps ordinary chip
	# colours untouched.
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_strength = 0.8
	env.glow_bloom = 0.04
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.09, 0.13) if dungeon else Color(0.05, 0.09, 0.20)
	env.fog_density = 0.004
	we.environment = env
	_env_node = we
	add_child(we)
	# Far dark ground plane under the board: outside the map reads
	# as dark surroundings at the same angle, not a green frame.
	# (A same-angle wallpaper plane was considered; a textured
	# plane large enough to fill the view would need repeat/tiling
	# care and reads as a floor anyway, so the cheap dark plane +
	# fog is the adopted form.)
	var far := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(240, 240)
	far.mesh = plane
	far.position = Vector3(0, -0.42, 0)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color.BLACK
	fm.roughness = 1.0
	far.material_override = fm
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	we.add_child(far)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.80
	sun.shadow_blur = 2.3
	sun.light_color = Color(1.0, 0.98, 0.94)
	# Always keep shadow_enabled=true (see _apply_shadow): in the
	# Compatibility renderer a shadow-enabled light is drawn
	# brighter (sRGB light path), so toggling shadow_enabled off
	# darkened the whole scene (measured ground ratio ~0.70).
	# Shadow OFF is shadow_opacity=0 instead, which keeps the
	# brightness identical to ON.
	sun.shadow_enabled = true
	_sun = sun
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	_apply_shadow()
	# Soft fill aimed at the faces the camera sees.  Yaw +38
	# sends light travelling north-west, lighting south/east
	# faces; the old yaw 142 travelled south-west and lit the
	# far side, so visible walls stayed dark however strong it
	# was.  A shallow pitch (-18) puts the fill on vertical
	# faces without lifting top faces past the chip colour
	# (measured: ground median already matches the BMP, wall
	# faces were ~0.75x).  2026-12-23 colour reports.
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18.0, 38.0, 0.0)
	fill.light_energy = 0.85
	fill.light_color = Color(0.96, 0.95, 0.93)
	fill.shadow_enabled = false
	_fill = fill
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
	_camera.h_offset = [0.0, -2.2, 2.2][clampi(_map_align, 0, 2)]
	_camera.position = center + offset
	if _time < _shake_until:
		_camera.position += Vector3(sin(_time * 91.0),
			cos(_time * 113.0), sin(_time * 79.0)) * _shake_amp
	if _pitch >= 89.5:
		# Zenith: north stays at the top of the screen.
		_camera.look_at(center, Vector3(0, 0, -1))
	else:
		_camera.look_at(center, Vector3.UP)


func _build_map_mask() -> void:
	# Black map-area mask (2026-12-24 user instruction): like
	# NeoPHI's fixed map rectangle, everything outside the
	# board outline is masked black, for 7x7 / 11x11 / 21x15
	# alike.  Without it the board's outer shape itself
	# shakes up/down/left/right while scrolling (glide lag,
	# dead-zone offset, edge cells popping in and out, tall
	# objects protruding past the slab), which read as the
	# whole screen juddering even after the scroll glide was
	# fixed.  The mask quad is the board rectangle projected
	# from the REST camera (board centre, current yaw/pitch/
	# distance), recomputed every frame, so rotating or
	# tilting the 3D camera reshapes the mask with the board
	# (trapezoid, diamond, near-rectangle at zenith) while
	# scroll lag never moves it.  A fragment shader tests
	# point-in-convex-quad, so any angle works.
	_map_mask = ColorRect.new()
	_map_mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_mask.color = Color.BLACK
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform vec2 q0 = vec2(0.0);
uniform vec2 q1 = vec2(1.0, 0.0);
uniform vec2 q2 = vec2(1.0);
uniform vec2 q3 = vec2(0.0, 1.0);
uniform float aspect = 1.0;
uniform sampler2D wallpaper : source_color, filter_linear_mipmap;
float edge_dist(vec2 a, vec2 b, vec2 p) {
	vec2 e = (b - a) * vec2(aspect, 1.0);
	vec2 d = (p - a) * vec2(aspect, 1.0);
	return (e.x * d.y - e.y * d.x) / max(length(e), 0.0001);
}
float quad_dist(vec2 a, vec2 b, vec2 c, vec2 d, vec2 p) {
	float d0 = edge_dist(a, b, p);
	float d1 = edge_dist(b, c, p);
	float d2 = edge_dist(c, d, p);
	float d3 = edge_dist(d, a, p);
	float inside = min(min(d0, d1), min(d2, d3));
	float inside_rev = min(min(-d0, -d1), min(-d2, -d3));
	return max(inside, inside_rev);
}
void fragment() {
	vec2 p = UV;
	float dist_in = quad_dist(q0, q1, q2, q3, p);
	// Hard edge: the outer mask never fades or feathers
	// (user correction 2026-12-24).
	float a = 1.0 - smoothstep(-0.0012, 0.0012, dist_in);
	// Outside the hole is the wallpaper plate, darkened so
	// the board stays the subject (NeoPHI form, user
	// proposal 2026-12-24), with a thin frame line on the
	// cut edge.
	float wp_aspect = 1.7778;
	vec2 cover = aspect > wp_aspect
		? vec2(1.0, wp_aspect / aspect)
		: vec2(aspect / wp_aspect, 1.0);
	vec2 wp_uv = (UV - 0.5) * cover + 0.5;
	// Deep navy like NeoPHI (red wallpaper is too harsh,
	// user instruction 2026-12-24): keep only the wallpaper
	// luminance as a faint texture over the navy.
	float lum = dot(texture(wallpaper, wp_uv).rgb,
		vec3(0.299, 0.587, 0.114));
	vec3 col = vec3(0.035, 0.065, 0.17) * (0.72 + 0.55 * lum);
	float frame = 1.0 - smoothstep(0.0012, 0.0024, abs(dist_in));
	col = mix(col, vec3(0.30, 0.38, 0.58), frame * 0.85);
	COLOR = vec4(col, max(a, frame));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("wallpaper",
		load("res://assets/wallpaper/wallpaper_1920x1080.png"))
	_map_mask.material = mat
	_map_mask.visible = false
	_ui_layer.add_child(_map_mask)


func _map_mask_quad() -> PackedVector2Array:
	# Board rectangle corners projected from the rest camera:
	# centre on the board centre, current yaw/pitch/distance,
	# no scroll lag and no dead-zone offset, so the outline
	# is fixed on screen while terrain glides inside it.
	var quad := PackedVector2Array()
	if _camera == null or _map_w_now <= 0 or _map_h_now <= 0:
		return quad
	var center := Vector3(0, 0.55, 0)
	if _time < _shake_until:
		center += Vector3(sin(_time * 91.0), cos(_time * 113.0),
			sin(_time * 79.0)) * _shake_amp
	var yr := deg_to_rad(_yaw)
	var pr := deg_to_rad(_pitch)
	var offset := Vector3(sin(yr) * cos(pr), sin(pr),
		cos(yr) * cos(pr)) * _dist
	var saved_pos := _camera.position
	var saved_basis := _camera.global_transform.basis
	_camera.position = center + offset
	if _pitch >= 89.5:
		_camera.look_at(center, Vector3(0, 0, -1))
	else:
		_camera.look_at(center, Vector3.UP)
	var hw := float(_map_w_now) / 2.0
	var hh := float(_map_h_now) / 2.0
	for corner in [Vector3(-hw, 0, -hh), Vector3(hw, 0, -hh),
			Vector3(hw, 0, hh), Vector3(-hw, 0, hh)]:
		quad.append(_camera.unproject_position(corner))
	_camera.position = saved_pos
	_camera.global_transform.basis = saved_basis
	return quad


func _update_map_mask(_delta := 0.0) -> void:
	# Hard outer mask: shown/hidden instantly with the board,
	# shape follows the rest camera (rotation/tilt/zoom) but
	# never animates on walk steps, size changes, transfer or
	# connect/disconnect (user correction 2026-12-24: the
	# fade belongs to the black out-of-view cells inside the
	# map, not to this outer plate).
	if _map_mask == null:
		return
	var show := _online and _map_w_now > 0 and _map_h_now > 0
	var size := get_viewport().get_visible_rect().size
	var quad := PackedVector2Array()
	if show and size.x > 0.0 and size.y > 0.0:
		var raw := _map_mask_quad()
		if raw.size() == 4:
			for pt in raw:
				quad.append(pt / size)
	if quad.size() != 4:
		_map_mask.visible = false
		return
	_map_mask.visible = true
	var mat := _map_mask.material as ShaderMaterial
	for i in 4:
		mat.set_shader_parameter("q%d" % i, quad[i])
	mat.set_shader_parameter("aspect",
		size.x / size.y if size.y > 0.0 else 1.0)


func _holder_offset(built_origin: Vector2i,
		built_dims: Vector2i) -> Vector3:
	# Offset for a reused holder whose children were built at
	# board coordinates of a (possibly different-sized) board.
	# _cell_pos centres on the board, so the origin shift alone
	# is not enough: on the 7x7 -> 11x11 promotion after a gate
	# transfer the reused ground sat 2 cells south-east of its
	# cell, leaving the north-west strip missing over the black
	# base slab (2026-12-25 live report: ground plate missing
	# at the same place, redrawn after moving away and back).
	# The centre difference must come back out.
	var dims := built_dims if built_dims.x > 0 \
		else Vector2i(_map_w, _map_h)
	return Vector3(
		float(built_origin.x - _origin.x)
			- float(_map_w - dims.x) / 2.0, 0.0,
		float(built_origin.y - _origin.y)
			- float(_map_h - dims.y) / 2.0)


func _vis_fade_apply(key: String) -> void:
	# Apply one out-of-view crossfade at its current blackness:
	# the black side gets smoothstep(black), the visible side
	# the rest.  The black holder sits 0.012 above the visible
	# one so the coplanar ground/black slab tops do not
	# z-fight while both are translucent.
	var f: Dictionary = _vis_fades.get(key, {})
	if f.is_empty():
		return
	var entry: Dictionary = _cell_holders.get(key, {})
	if entry.is_empty() or not is_instance_valid(entry.get("holder")):
		if is_instance_valid(f.get("other")):
			(f["other"] as Node).free()
		_vis_fades.erase(key)
		return
	var b := clampf(float(f["black"]), 0.0, 1.0)
	var sm := b * b * (3.0 - 2.0 * b)
	var target := float(f["target"])
	var main_holder := entry["holder"] as Node3D
	main_holder.position.y = 0.012 if target > 0.5 else 0.0
	_set_alpha(main_holder, sm if target > 0.5 else 1.0 - sm, true)
	var other := f.get("other") as Node3D
	if other != null and is_instance_valid(other):
		var built: Vector2i = f["other_built_origin"]
		other.position = _holder_offset(built,
			f.get("other_built_dims", Vector2i.ZERO))
		other.position.y = 0.0 if target > 0.5 else 0.012
		_set_alpha(other, 1.0 - sm if target > 0.5 else sm, true)


func _update_vis_fades(delta: float) -> void:
	if _vis_fades.is_empty():
		return
	for key in _vis_fades.keys():
		var f: Dictionary = _vis_fades[key]
		var target := float(f["target"])
		var b := move_toward(float(f["black"]), target,
			maxf(delta, 0.0) / VIS_FADE_SEC)
		f["black"] = b
		_vis_fade_apply(key)
		if b == target and _vis_fades.has(key):
			# Done: the current holder is back to the plain
			# opaque state (original materials restored by
			# _set_alpha at alpha 1) and the outgoing holder
			# goes away, so sig reuse sees a normal cell.
			var entry: Dictionary = _cell_holders.get(key, {})
			if not entry.is_empty() \
					and is_instance_valid(entry.get("holder")):
				(entry["holder"] as Node3D).position.y = 0.0
				_set_alpha(entry["holder"], 1.0, true)
			if is_instance_valid(f.get("other")):
				(f["other"] as Node).free()
			_vis_fades.erase(key)


func _clear_vis_fades() -> void:
	# Transfer / board-size change / disconnect: snap to the
	# plain state instead of fading across the jump.
	for key in _vis_fades.keys():
		var f: Dictionary = _vis_fades[key]
		var entry: Dictionary = _cell_holders.get(key, {})
		if not entry.is_empty() \
				and is_instance_valid(entry.get("holder")):
			(entry["holder"] as Node3D).position.y = 0.0
			_set_alpha(entry["holder"], 1.0, true)
		if is_instance_valid(f.get("other")):
			(f["other"] as Node).free()
	_vis_fades.clear()

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	add_child(_ui_layer)
	_build_map_mask()
	_fx_overlay = preload("res://scripts/fx_overlay.gd").new()
	_ui_layer.add_child(_fx_overlay)
	var label := Label.new()
	# NeoPHI new-style menu bar and tabs are always visible; display
	# menu items are limited to the 3D-relevant set.
	_camera_guide = label
	_camera_guide.visible = false
	_refresh_camera_guide()
	label.position = Vector2(16, 704)
	label.visible = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var settings := LabelSettings.new()
	settings.font_size = 15
	settings.font_color = Color.WHITE
	settings.outline_size = 6
	settings.outline_color = Color(0.1, 0.12, 0.18, 0.85)
	label.label_settings = settings
	_ui_layer.add_child(label)
	_status_label = Label.new()
	_status_label.label_settings = settings
	_status_label.text = "PHIA v" + VERSION + " offline (sample town)"
	var status_band := UiStyle.title_band(_status_label)
	status_band.position = Vector2(16, 104)
	status_band.visible = false
	_ui_layer.add_child(status_band)
	_build_title_overlay()
	_build_log_chat_windows()
	_compass_label = Label.new()
	_compass_label.position = Vector2(1130, 380)
	_compass_label.label_settings = settings
	_ui_layer.add_child(_compass_label)
	_fx_rect = ColorRect.new()
	_fx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_rect.color = Color(0, 0, 0, 0)
	_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_rect.visible = false
	_ui_layer.add_child(_fx_rect)
	_fx_image = TextureRect.new()
	_fx_image.position = Vector2(340, 90)
	_fx_image.size = Vector2(600, 450)
	_fx_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fx_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_fx_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_image.visible = false
	_ui_layer.add_child(_fx_image)
	_fx_label = Label.new()
	_fx_label.position = Vector2(240, 300)
	_fx_label.size = Vector2(800, 120)
	_fx_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fx_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var fx_settings := LabelSettings.new()
	fx_settings.font_size = 36
	fx_settings.font_color = Color.WHITE
	fx_settings.outline_size = 8
	fx_settings.outline_color = Color(0, 0, 0, 0.9)
	_fx_label.label_settings = fx_settings
	_fx_label.visible = false
	_ui_layer.add_child(_fx_label)
	_bgm_player = AudioStreamPlayer.new()
	add_child(_bgm_player)
	for i in 4:
		var player := AudioStreamPlayer.new()
		player.volume_db = -12.0
		add_child(player)
		_se_players.append(player)
	_image_http = HTTPRequest.new()
	_image_http.request_completed.connect(_on_image_http_completed)
	add_child(_image_http)
	_build_menu_bar()
	_build_connect_panel()
	_build_feature_panels()
	_refresh_presets(false)
	_refresh_characters()
	_ensure_tab()
	_refresh_tab_bar()


func _dialog_row(parent: Container, caption: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var lab := Label.new()
	lab.text = caption
	lab.custom_minimum_size = Vector2(64, 0)
	lab.add_theme_font_size_override("font_size", 17)
	row.add_child(lab)
	return row


func _dialog_title(parent: Container, text: String,
		panel: Control = null) -> void:
	var lab := Label.new()
	lab.text = text
	lab.add_theme_font_size_override("font_size", 20)
	lab.add_theme_color_override("font_color", Color.WHITE)
	# NeoPHI blue title band on every dialog (2026-12-23 report:
	# many menus had no blue band).
	var band := UiStyle.title_band(lab)
	parent.add_child(band)
	if panel != null:
		_make_title_draggable(band, panel)


func _make_title_draggable(handle: Control, panel: Control) -> void:
	# NeoPHI dialogs move by their title band.  PHIA connect /
	# register / generic dialogs are panels, so drag the panel
	# itself, clamped inside the window.
	handle.mouse_filter = Control.MOUSE_FILTER_STOP
	var state := {"dragging": false, "offset": Vector2.ZERO}
	handle.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				state["dragging"] = mb.pressed
				if mb.pressed:
					state["offset"] = panel.position - mb.global_position
					panel.move_to_front()
		elif event is InputEventMouseMotion and bool(state["dragging"]):
			var mm := event as InputEventMouseMotion
			var want: Vector2 = mm.global_position + (state["offset"] as Vector2)
			var view := get_viewport().get_visible_rect().size
			want.x = clampf(want.x, -panel.size.x + 80.0, view.x - 80.0)
			want.y = clampf(want.y, 0.0, view.y - 40.0)
			panel.position = want)


func _build_connect_panel() -> void:
	# NeoPHI connect dialog shape: registered character / host /
	# port / ID, then connect or cancel. PHI IDs are issued with
	# the password included, so there is no password field.
	_connect_panel = PanelContainer.new()
	_connect_panel.position = Vector2(450, 245)
	_connect_panel.size = Vector2(380, 0)
	_connect_panel.visible = false
	var bg := UiStyle.window_plate_stylebox()
	bg.bg_color.a = 0.97
	bg.content_margin_left = 16
	bg.content_margin_right = 16
	bg.content_margin_top = 12
	bg.content_margin_bottom = 12
	_connect_panel.add_theme_stylebox_override("panel", bg)
	_ui_layer.add_child(_connect_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_connect_panel.add_child(vb)
	_dialog_title(vb, "接続", _connect_panel)
	var chara_row := _dialog_row(vb, "登録済み")
	_char_option = OptionButton.new()
	_char_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_char_option.clip_text = true
	_char_option.item_selected.connect(_on_connect_chara_selected)
	chara_row.add_child(_char_option)
	var host_row := _dialog_row(vb, "ホスト")
	_host_edit = LineEdit.new()
	_host_edit.text = "127.0.0.1"
	_host_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_row.add_child(_host_edit)
	var port_row := _dialog_row(vb, "ポート")
	_port_edit = LineEdit.new()
	_port_edit.text = "20017"
	_port_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_port_edit.text_changed.connect(func(_t: String) -> void:
		_port_edit.text = _to_half_digits(_port_edit.text))
	port_row.add_child(_port_edit)
	var id_row := _dialog_row(vb, "ID")
	_id_edit = LineEdit.new()
	_id_edit.text = ""
	_id_edit.placeholder_text = "パスワード込みのID"
	_id_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_id_edit.text_submitted.connect(func(_t: String) -> void:
		_on_connect_pressed())
	id_row.add_child(_id_edit)
	var note := Label.new()
	note.text = "IDはパスワード込みで発行されます。パスワードを分けて入力する必要はありません。"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 14)
	note.add_theme_color_override("font_color", Color(0.85, 0.88, 0.95))
	vb.add_child(note)
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 6)
	vb.add_child(btn_row)
	_connect_btn = Button.new()
	UiStyle.apply_metal_button(_connect_btn)
	_connect_btn.text = "接続"
	_connect_btn.custom_minimum_size = Vector2(96, 36)
	_connect_btn.pressed.connect(_on_connect_pressed)
	btn_row.add_child(_connect_btn)
	var cancel_btn := Button.new()
	UiStyle.apply_metal_button(cancel_btn)
	cancel_btn.text = "やめる"
	cancel_btn.custom_minimum_size = Vector2(96, 36)
	cancel_btn.pressed.connect(func() -> void:
		_connect_panel.visible = false)
	btn_row.add_child(cancel_btn)
	_build_register_panel()


func _to_half_digits(text: String) -> String:
	var out := ""
	for i in text.length():
		var c := text.unicode_at(i)
		if c >= 0xFF10 and c <= 0xFF19:
			out += char(c - 0xFF10 + 0x30)
		else:
			out += text.substr(i, 1)
	return out


func _show_connect_dialog(target_tab_id: int = -1) -> void:
	_connect_target_tab_id = target_tab_id
	_refresh_characters()
	_char_option.select(0)
	var tab: Dictionary = {}
	if target_tab_id >= 0:
		tab = _tab_by_id(target_tab_id)
	if not tab.is_empty() and String(tab.get("host", "")) != "":
		_host_edit.text = String(tab["host"])
		_port_edit.text = str(int(tab["port"]))
		_id_edit.text = String(tab.get("char_id", ""))
	else:
		if String(_config.get("host", "")) != "":
			_host_edit.text = String(_config["host"])
		if String(_config.get("port", "")) != "":
			_port_edit.text = String(_config["port"])
		_id_edit.text = ""
	_connect_panel.visible = true
	_connect_panel.move_to_front()
	_id_edit.grab_focus()


func _on_connect_chara_selected(index: int) -> void:
	if index <= 0 or index - 1 >= _connect_characters.size():
		return
	var entry: Dictionary = _connect_characters[index - 1]
	_host_edit.text = String(entry.get("host", ""))
	_port_edit.text = str(int(entry.get("port", 20017)))
	_id_edit.text = String(entry.get("id", ""))


const REGISTER_HELP_NAME := "ゲーム内のキャラクターの名前です。\n使える文字は半角英数のみ、文字数は2～31文字です。\nPHIでは他の人の名前と重複することがあります。\n重複を必要以上に恐れる必要はありません。\n他のプレイヤーの名前には、英語、造語、ローマ字など様々な物があります。\n名前は一度作成したら変更することはできません。"
const REGISTER_HELP_MAIL := "メールアドレスの入力は必要ありません。\n入力しておくと、キャラクターのIDを紛失してしまった場合の本人確認に有効です。\nメールアドレスは一般のプレイヤーには公開されません。\nメールアドレスは後から変更することも可能です。"
const REGISTER_HELP_ADDRESS := "世界のアドレス、ポート番号を入力します。\n入力形式は「アドレス:ポート番号」です。アドレスにはIPアドレスのほかドメイン名も使えます。"


func _build_register_panel() -> void:
	# NeoPHI new-character dialog shape. The password is generated
	# automatically and issued inside the ID; it is never typed.
	_register_panel = PanelContainer.new()
	_register_panel.position = Vector2(360, 92)
	_register_panel.size = Vector2(560, 0)
	_register_panel.visible = false
	var bg := UiStyle.window_plate_stylebox()
	bg.bg_color.a = 0.97
	bg.content_margin_left = 16
	bg.content_margin_right = 16
	bg.content_margin_top = 12
	bg.content_margin_bottom = 12
	_register_panel.add_theme_stylebox_override("panel", bg)
	_ui_layer.add_child(_register_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	_register_panel.add_child(vb)
	_dialog_title(vb, "PHIキャラクターの新規作成", _register_panel)
	var world_row := _dialog_row(vb, "世界")
	_register_world_select = OptionButton.new()
	_register_world_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_register_world_select.clip_text = true
	_register_world_select.item_selected.connect(_on_register_world_selected)
	world_row.add_child(_register_world_select)
	var address_row := _dialog_row(vb, "アドレス")
	_register_address_edit = LineEdit.new()
	_register_address_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_register_address_edit.focus_entered.connect(func() -> void:
		_register_help.text = REGISTER_HELP_ADDRESS)
	address_row.add_child(_register_address_edit)
	_register_url_button = Button.new()
	UiStyle.apply_metal_button(_register_url_button)
	_register_url_button.text = "ホームページを開く"
	_register_url_button.pressed.connect(func() -> void:
		if _register_url.begins_with("http://") or _register_url.begins_with("https://"):
			OS.shell_open(_register_url))
	vb.add_child(_register_url_button)
	_register_comment = Label.new()
	_register_comment.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_register_comment.custom_minimum_size = Vector2(500, 58)
	_register_comment.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	vb.add_child(_register_comment)
	var name_row := _dialog_row(vb, "名前")
	_reg_name_edit = LineEdit.new()
	_reg_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reg_name_edit.focus_entered.connect(func() -> void:
		_register_help.text = REGISTER_HELP_NAME)
	name_row.add_child(_reg_name_edit)
	var mail_row := _dialog_row(vb, "メール")
	_reg_mail_edit = LineEdit.new()
	_reg_mail_edit.text = "@"
	_reg_mail_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reg_mail_edit.focus_entered.connect(func() -> void:
		_register_help.text = REGISTER_HELP_MAIL)
	mail_row.add_child(_reg_mail_edit)
	_register_help = Label.new()
	_register_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_register_help.custom_minimum_size = Vector2(500, 104)
	_register_help.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_register_help.modulate = Color(0.78, 0.78, 0.78)
	vb.add_child(_register_help)
	var note := Label.new()
	note.text = "パスワードは自動で生成され、発行される ID に含まれます。"
	vb.add_child(note)
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 6)
	vb.add_child(btn_row)
	var create_btn := Button.new()
	UiStyle.apply_metal_button(create_btn)
	create_btn.text = "作成"
	create_btn.custom_minimum_size = Vector2(96, 36)
	create_btn.pressed.connect(_on_register_pressed)
	btn_row.add_child(create_btn)
	var cancel_btn := Button.new()
	UiStyle.apply_metal_button(cancel_btn)
	cancel_btn.text = "キャンセル"
	cancel_btn.custom_minimum_size = Vector2(110, 36)
	cancel_btn.pressed.connect(func() -> void:
		_register_panel.visible = false)
	btn_row.add_child(cancel_btn)


func _register_world_list() -> Array:
	# NeoPHI component (phi_resist.gd): resist.ini worlds, with the
	# address-input world last (default 127.0.0.1:20017).
	var roots: Array = [_app_dir(), _graphics_dir,
		OS.get_executable_path().get_base_dir(),
		ProjectSettings.globalize_path("user://")]
	roots.append_array(_asset_bases())
	return PhiResist.load_worlds(roots)


func _show_register_dialog() -> void:
	_register_worlds = _register_world_list()
	_register_world_select.clear()
	for world_v in _register_worlds:
		_register_world_select.add_item(String((world_v as Dictionary).get("name", "")))
	_register_world_select.select(0)
	_reg_name_edit.text = ""
	_reg_mail_edit.text = "@"
	_on_register_world_selected(0)
	_register_help.text = REGISTER_HELP_NAME
	_register_panel.visible = true
	_register_panel.move_to_front()
	_reg_name_edit.grab_focus()


func _on_register_world_selected(index: int) -> void:
	if index < 0 or index >= _register_worlds.size():
		return
	var world: Dictionary = _register_worlds[index]
	_register_address_edit.text = "%s:%d" % [String(world.get("address", "")),
		int(world.get("port", 20017))]
	_register_address_edit.editable = bool(world.get("address_input", false))
	_register_comment.text = String(world.get("comment", ""))
	_register_url = String(world.get("url", ""))
	_register_url_button.disabled = not (_register_url.begins_with("http://") or _register_url.begins_with("https://"))

func _debug_log_path_resolved() -> String:
	if _debug_log_path != "":
		return _debug_log_path
	var dir := _app_dir().path_join("Logs")
	DirAccess.make_dir_recursive_absolute(dir)
	_debug_log_path = dir.path_join("phia_debug.log")
	return _debug_log_path

func _debug_log(text: String) -> void:
	var path := _debug_log_path_resolved()
	var f := FileAccess.open(path, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line(Time.get_datetime_string_from_system() + " " + text)
		f.close()
	print("PHIA debug: ", text)

func _log_prefix(channel: String) -> String:
	match channel:
		"talk": return "[発言] "
		"party": return "[パーティ] "
		"priv": return "[priv] "
		"system", "error": return "[お知らせ] "
	return ""


func _log_css_color(css_class: String, fallback: String) -> String:
	var classes: Dictionary = _log_css.get("classes", {})
	var decls: Dictionary = classes.get(css_class, {})
	var col: Variant = SkinFiles.parse_css_color(String(decls.get("color", "")))
	if col is Color:
		return "#" + (col as Color).to_html(false)
	return fallback


func _load_log_css() -> void:
	_log_css = {}
	_log_tag_colors = {}
	for root_v in _asset_bases():
		var root := String(root_v)
		var skins := _child_dir_ci(root, "Skins")
		if skins == "":
			continue
		var names: Array = ["Mine"]
		var da := DirAccess.open(skins)
		if da != null:
			for skin in da.get_directories():
				if not names.has(skin):
					names.append(skin)
		for skin_v in names:
			var skin_dir := _child_dir_ci(skins, String(skin_v))
			var style := _child_dir_ci(skin_dir, "Style") if skin_dir != "" else ""
			var path := _child_file_ci(style, "Log.css") if style != "" else ""
			if path != "":
				_log_css = SkinFiles.parse_log_css(SkinFiles.decode_text_file(FileAccess.get_file_as_bytes(path)))
				_log_tag_colors = SkinFiles.tag_colors_from_css(_log_css)
				return


func _log_entry_bbcode(entry: Dictionary) -> String:
	var fs := _log_label.get_theme_font_size("normal_font_size") if _log_label != null else 16
	if fs <= 0:
		fs = 16
	var out := ""
	if _log_time and String(entry.get("time", "")) != "":
		out += "[font_size=%d][color=%s][lb]%s[rb] [/color][/font_size]" % [maxi(1, int(round(float(fs) * 0.9))), _log_css_color("class_time", "#008080"), String(entry["time"])]
	var prefix := String(entry.get("prefix", ""))
	var channel := String(entry.get("channel", "log"))
	var raw := String(entry.get("raw", ""))
	var plain := String(entry.get("plain", ""))
	var body := ""
	if raw != plain and raw.contains("/*"):
		body = PhiTags.to_bbcode(PhiTags.tagged_text(raw), fs, _log_tag_colors)
		# URL linkify only outside already-generated url tags.
		var url_re := RegEx.new()
		url_re.compile("(https?://[^\\s<>\"']+)")
		body = url_re.sub(body, "[url=$1][color=#5599ff][u]$1[/u][/color][/url]", true)
	else:
		body = _log_bbcode(plain)
	if channel == "system" or channel == "error":
		var col := _log_css_color("class_system_ok" if channel == "system" else "class_system_ng", "#008080" if channel == "system" else "#ff0000")
		out += "[color=%s]%s%s[/color]" % [col, _bb_escape(prefix), body]
	else:
		out += _bb_escape(prefix) + body
	return out


func _flush_log_buffer() -> void:
	if _log_pending_bbcode == "" or _log_label == null:
		_log_pending_bbcode = ""
		return
	var text := _log_pending_bbcode
	_log_pending_bbcode = ""
	_log_label.scroll_following = _log_scroll
	_log_label.append_text(text)
	if _log_pending_was_bottom and _log_scroll:
		_pin_bottom_pending = true


func _rebuild_log_view(keep_ratio: bool = true) -> void:
	if _log_label == null:
		return
	_log_pending_bbcode = ""  # rebuilt from entries below
	var bar := _log_label.get_v_scroll_bar()
	var ratio := 1.0
	var at_bottom := true
	if bar != null and bar.max_value > bar.page:
		ratio = clampf((bar.value - bar.min_value) / maxf(1.0, bar.max_value - bar.page - bar.min_value), 0.0, 1.0)
		at_bottom = bar.value >= bar.max_value - bar.page - 2.0
	_log_label.clear()
	for entry_v in _log_entries:
		_log_label.append_text(_log_entry_bbcode(entry_v) + "
")
	_log_label.scroll_following = _log_scroll
	if bar != null:
		if at_bottom and _log_scroll:
			_pin_bottom_pending = true
			_stick_log_bottom_until = _time + 1.5
		elif keep_ratio:
			var saved_ratio := ratio
			call_deferred("_restore_log_ratio", saved_ratio)


func _log_message(channel: String, plain: String, raw: String = "") -> void:
	if raw == "":
		raw = plain
	# Physical lines are separate entries, as in NeoPHI.  PHI /*br*/
	# has already become a newline in plain; split raw on real
	# newlines only and keep each raw line for copy/save.
	var plain_lines := plain.split("
")
	var raw_lines := raw.split("
")
	for i in plain_lines.size():
		var p_line := String(plain_lines[i])
		var r_line := String(raw_lines[i]) if i < raw_lines.size() else p_line
		if _log_filter_on and channel in ["log", "talk", "priv"] and _log_filtered(p_line):
			continue
		var dt := Time.get_time_dict_from_system()
		var entry := {
			"channel": channel,
			"prefix": _log_prefix(channel),
			"plain": p_line,
			"raw": r_line,
			"display": _log_prefix(channel) + p_line,
			"time": "%02d:%02d" % [int(dt.hour), int(dt.minute)],
			"save_time": "%02d:%02d:%02d" % [int(dt.hour), int(dt.minute), int(dt.second)],
		}
		_log_entries.append(entry)
		_log_lines.append(String(entry["display"]))
		while _log_entries.size() > 2000:
			_log_entries.pop_front()
			_log_lines.pop_front()
		if _log_label != null:
			# Batch RichText appends to once per frame: a gate /
			# login flood is hundreds of lines, and append_text
			# plus a console print per line stalled the main
			# thread (2026-12-25 gate freeze report).
			if _log_pending_bbcode == "":
				var bar := _log_label.get_v_scroll_bar()
				_log_pending_was_bottom = true
				if bar != null and bar.max_value > bar.page:
					_log_pending_was_bottom = bar.value >= bar.max_value - bar.page - 36.0
			_log_pending_bbcode += _log_entry_bbcode(entry) + "\n"
		if _log_autosave:
			_autosave_log_entry(entry)


func _classify_server_line(raw: String) -> Dictionary:
	var plain := PhiTags.plain_text(raw)
	var probe := plain
	if probe.begins_with("/**/"):
		probe = probe.substr(4)
	var priv_re := RegEx.new()
	priv_re.compile("^\\[([^\\]]+)\\] >(.*)$")
	var pm := priv_re.search(probe)
	if pm != null:
		return {"channel": "priv", "from": pm.get_string(1), "body": pm.get_string(2).strip_edges(), "plain": plain}
	var talk_re := RegEx.new()
	talk_re.compile("^(.+?) >(.*)$")
	var tm := talk_re.search(probe)
	if tm != null:
		var sender := tm.get_string(1).strip_edges()
		for u_v in _users:
			if String((u_v as Dictionary).get("name", "")) == sender:
				return {"channel": "talk", "from": sender, "body": tm.get_string(2).strip_edges(), "plain": plain}
	return {"channel": "log", "from": "", "body": plain, "plain": plain}


func _log_server_line(raw: String) -> void:
	var c := _classify_server_line(raw)
	var plain := String(c["plain"])
	_feed_v012_server_line(raw, plain)
	_log_message(String(c["channel"]), plain, raw)
	# SE/appraisal/bubble are independent of the deletion filter.
	_play_se_for_line(plain)
	_maybe_log_image(raw)
	_feed_register(plain)
	if String(c["channel"]) in ["talk", "priv"] and String(c["from"]) != "":
		_show_bubble(String(c["from"]), String(c["body"]))
	if String(c["channel"]) == "priv" and String(c["from"]) != _self_name:
		_priv_history.append(plain)
		if _sound_engine != null:
			_sound_engine.play_se_entry("sound/se/priv.wav", false)


func _log(text: String, from_server: bool = false) -> void:
	# Compatibility wrapper: server text is classified; local text
	# is a system notice.  Command/chat echo is never routed here.
	if from_server:
		_log_server_line(text)
	else:
		_log_message("system", PhiTags.plain_text(text), text)


func _on_chat_submitted(text: String) -> void:
	_submit_chat_text(text, false)


func _load_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_error("PHIA: failed to load " + path)
	return {}


# ---------------------------------------------------------------- town

func _setup_board(sample: Dictionary, mapping: Dictionary) -> void:
	_map_w = int(sample.get("width", 0))
	_map_h = int(sample.get("height", 0))
	var cells: Array = sample.get("cells", [])
	var mapset := String(sample.get("mapset", ""))
	var tables: Dictionary = mapping.get("mapsets", {})
	var table: Dictionary = tables.get(mapset, {})
	var fallback: Dictionary = mapping.get("fallback", {"part": "grass"})
	var cell_mapsets: Array = sample.get("cell_mapsets", [])
	var cell_palettes: Array = sample.get("cell_palettes", [])
	var cell_sheets: Array = sample.get("cell_sheets", [])
	var stairs_dirs: Array = sample.get("stairs_dirs", [])
	_part_grid.clear()
	_ground_h.clear()
	_chip_opts_grid.clear()
	_chip_id_grid.clear()
	_cell_palette_grid.clear()
	_cell_profile_grid.clear()
	_cell_space_part_grid.clear()
	_cell_sheet_grid.clear()
	_stairs_dir_grid.clear()
	_lava_nodes.clear()
	_palette = sample.get("palette", {})
	_board_profile = _profile_of(_palette)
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
	_sample_overlays = sample.get("overlays", [])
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
		var cell_table := table
		var cell_palette: Dictionary = _palette
		var cell_sheet := String(sample.get("chip_sheet", "")).to_lower()
		if i < cell_mapsets.size() and String(cell_mapsets[i]) != "":
			cell_table = tables.get(String(cell_mapsets[i]), table)
		if i < cell_palettes.size() and cell_palettes[i] is Dictionary \
				and not (cell_palettes[i] as Dictionary).is_empty():
			cell_palette = cell_palettes[i]
		if i < cell_sheets.size() and String(cell_sheets[i]) != "":
			cell_sheet = String(cell_sheets[i]).to_lower()
		var entry: Dictionary = cell_table.get(str(int(cells[i])), fallback)
		var part := String(entry.get("part", "grass"))
		var part_key := cell_sheet + "|" + str(int(cells[i]))
		var part_cached := String(_part_cache.get(part_key, ""))
		if part_cached != "":
			part = part_cached
		# A mapset whose water chip is painted as lava (hot red /
		# orange representative colour) is lava in 3D too.  Plain
		# and deep water share the same sampled palette here, so
		# the two stay indistinguishable from each other.
		if part in ["bars", "fence"]:
			# Some sheets paint the bars chip as sky (e.g.
			# Stairs_Heaven idx9 is bright blue cloud): the
			# impassable cell is open sky beside the platform,
			# not iron bars (2026-12-23 live report).  Judge by
			# the visual chip colour in this cell's own sheet.
			var bentry: Dictionary = cell_palette.get("10", {})
			var bbase: Array = bentry.get("base", [])
			# Tightened 2026-12-23: pale-blue fence/glass chips
			# on ordinary sheets were all turning into sky.
			# Sky chips are saturated blue, fill the whole cell,
			# and belong to sky-named sheets.
			var sky_sheet := "sky" in cell_sheet or "heaven" in cell_sheet \
				or "universe" in cell_sheet or "astral" in cell_sheet
			if sky_sheet and bbase.size() >= 3 and float(bbase[2]) > 0.62 \
					and float(bbase[2]) - float(bbase[0]) > 0.25 \
					and float(bbase[1]) > float(bbase[0]) \
					and float(bentry.get("cover", 0.0)) > 0.80:
				part = "sky_void"
		# Per-chip replacement: this sheet's own chip may be a
		# different thing from the base terrain (bed, shelves,
		# hedge, sky...).  Viewed table first, then feature
		# detectors for sheets not in the table.  Indistinguishable
		# terrains (secret/deep/barrier/storehouse) never enter
		# here: their categories are not in the table.
		var cid := int(cells[i])
		if cid == 0 and part in ["grass", "flower_grass", "cobble", "floor_stone"]:
			# Chip 0 is ordinary (space) ground, never grass:
			# a cell whose visual terrain is ordinary ground
			# over a functional barrier (intelligent beings
			# may enter, grass does not grow there) arrives
			# as space and must stay light-brown ordinary
			# ground, with no grass colour or tufts
			# (2026-12-23 live report).  Grass is chip 17.
			var sentry: Dictionary = cell_palette.get("0", {})
			var sbase: Array = sentry.get("base", [])
			# 2syoku is default in black and white: its chip 0
			# is white because the sheet has no colour, not
			# because the ground is snow -- it is ordinary dirt
			# ground (2026-12-23 live report).
			var mono_sheet := bool((cell_palette.get("_sheet", {}) as Dictionary).get("mono", false))
			if not mono_sheet and sbase.size() >= 3 and float(sbase[0]) > 0.78 \
					and float(sbase[1]) > 0.78 and float(sbase[2]) > 0.78:
				part = "snow"
			elif sbase.size() >= 3 and ((float(sbase[0]) > 0.62 \
					and float(sbase[1]) > 0.52 and float(sbase[2]) < 0.42) \
					or _is_pale_sand(Color(float(sbase[0]),
						float(sbase[1]), float(sbase[2])))):
				# Base chip 0 (214,211,158) is almost sand in
				# the BMP, not green ground (2026-12-23 report).
				part = "sand"
			else:
				part = "dirt"
		if cid in [2, 3] and part in ["rock_wall", "cliff"]:
			# Visual terrain wins over the style table: a
			# dungeon-classified sheet (Castle) whose wall
			# chips are built stone walls must not become
			# rock wall / cliff just because the mapset is
			# RealDungeon (2026-12-23 live report: walls
			# were wrong too, review everything).  Only a
			# wall chip actually designed as masonry /
			# plank / panel becomes a wall; foliage or
			# plain rock chips stay cliff.
			var wdesigns: Array = (cell_palette.get("_sheet", {}) as Dictionary).get("designs", [])
			var widx := 7 if cid == 2 else 8
			if widx < wdesigns.size() and String(wdesigns[widx]) in \
					["brick", "block", "tile", "plank", "panel",
					"shelf", "stripes", "foliage"]:
				part = "wall" if cid == 2 else "metal_wall"
		# 2syoku is default in black and white, so it takes
		# default's part shapes wholesale and only the colours
		# are monochromed (2026-12-23 user instruction).
		# Darkness is Base in dark blue (2026-12-23 user
		# instruction, same form as 2syoku = default in
		# black and white): Base shapes, Darkness colours.
		var variant_sheet := "default" if cell_sheet == "2syoku" \
			else ("base" if cell_sheet == "darkness" else cell_sheet)
		var vtab: Dictionary = CHIP_VARIANTS.get(variant_sheet, {})
		var vtab2: Dictionary = CHIP_VARIANTS2.get(variant_sheet, {})
		if vtab2.has(cid):
			part = String(vtab2[cid])
		elif vtab.has(cid):
			part = String(vtab[cid])
		if cid in [19, 20] and part in ["machine", "device", "console",
				"wall_monitor", "sofa", "book", "statue", "cobble_block",
				"fence_wood", "wall_seal"] and not (cell_sheet in [
				"cyber", "invadership01", "invadership02", "spaceship01",
				"spaceship02", "spaceship03", "kaitei"]):
			# Circle chips are treasure chests (user decision
			# 2026-12-22); several sheets had them assigned to
			# TV/machine/sofa/book parts and read as televisions
			# (2026-12-23 live report).  Only the user-confirmed
			# cube-lamp / wall-monitor / tank sheets keep theirs.
			part = "circle" if cid == 19 else "circle_locked"
		elif part in ["bars", "fence"]:
			var gentry: Dictionary = cell_palette.get("10", {})
			var gbase: Array = gentry.get("base", [])
			if gbase.size() >= 3 and float(gbase[1]) > float(gbase[0]) + 0.12 \
					and float(gbase[1]) > float(gbase[2]) + 0.08:
				part = "hedge"
		elif part == "tree":
			var tentry: Dictionary = cell_palette.get("13", {})
			var tbase: Array = tentry.get("base", [])
			if tbase.size() >= 3:
				var tr := float(tbase[0]); var tg := float(tbase[1])
				var tb := float(tbase[2])
				if tb > tg + 0.10 and tb > tr + 0.10:
					part = "coral"
				elif tr > tg + 0.10 and tb > tg and tr > 0.35:
					part = "coral"
				elif float(tentry.get("cover", 1.0)) < 0.30 \
						and int(tentry.get("bw", 32)) <= 18:
					part = "potted"
		if part in ["water", "deep_water"]:
			var wentry: Dictionary = cell_palette.get("15", {})
			var wbase: Array = wentry.get("base", [])
			if wbase.size() >= 3 and float(wbase[0]) > 0.55 \
					and float(wbase[1]) < 0.38 and float(wbase[2]) < 0.28:
				part = "lava"
		if part_cached != "":
			part = part_cached
		else:
			_part_cache[part_key] = part
		_part_grid.append(part)
		_chip_opts_grid.append(entry)
		_chip_id_grid.append(int(cells[i]))
		_cell_palette_grid.append(cell_palette)
		_cell_profile_grid.append(_profile_of(cell_palette))
		_cell_space_part_grid.append(String((cell_table.get("0", {}) as Dictionary).get("part", "cobble")))
		_cell_sheet_grid.append(cell_sheet)
		_stairs_dir_grid.append(String(stairs_dirs[i]) if i < stairs_dirs.size() else "")
		_ground_h.append(0.0)
	_compute_terrain_heights()
	var heights: Array = sample.get("heights", [])
	for i in mini(heights.size(), _terrain_h.size()):
		# Server height steps (height=1): 1 step = 8px in 2D.
		_terrain_h[i] = float(_terrain_h[i]) + float(int(heights[i])) * 0.16
	_compute_rock_depth()
	if _roof_config.is_empty():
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
	# (slab + cells are built by the caller: full build offline,
	# diff build online)


func _build_town(sample: Dictionary, mapping: Dictionary) -> void:
	_setup_board(sample, mapping)
	# Diorama base slab.
	# Board base is dark surroundings, never a green frame
	# (repeated live reports, incl. 11x11 after Eagle Eye).
	var slab_col := Color(0.03, 0.04, 0.07)
	var rim_col := Color(0.04, 0.06, 0.11)
	_box(self, Vector3(0, -0.56, 0), Vector3(_map_w + 1.2, 0.55, _map_h + 1.2), slab_col)
	# Slab tops below the lowered water surface (WATER_Y),
	# so the diorama base never covers water cells.
	_box(self, Vector3(0, -0.33, 0), Vector3(_map_w + 1.2, 0.14, _map_h + 1.2), rim_col)
	for y in _map_h:
		for x in _map_w:
			_build_cell(x, y, _chip_opts_grid[y * _map_w + x])
	_build_roofs()
	_build_overlays(_sample_overlays)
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
	var idx := y * _map_w + x
	if idx < 0 or idx >= _part_grid.size():
		return ""
	return String(_part_grid[idx])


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
	for y in _map_h:
		for x in _map_w:
			# Relief amplitude from this cell's own sheet style,
			# not the centre sheet (mixed indoor/outdoor boards).
			var amp := 0.0
			match String(_mapset_style(_cell_sheet_at(x, y))["style"]):
				"field":
					amp = 0.38
				"town":
					amp = 0.20
				_:
					amp = 0.0   # dungeon floors stay flat
			var part := _part_at(x, y)
			if part in ["water", "deep_water"]:
				_terrain_h.append(WATER_Y)
				continue
			if part in ["cliff", "rock_wall"]:
				_terrain_h.append(0.55)
				continue
			if amp <= 0.0 or not (part in NATURAL_PARTS):
				_terrain_h.append(0.0)
				continue
			var fx := float(x + _origin.x)
			var fy := float(y + _origin.y)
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
					if np == "" or np == "invisible":
						# Out-of-view '?' cells must not flatten the
						# visible ground toward them: that dip plus a
						# flat black slab read as a hole / band in the
						# field (2026-12-25 live image).  The black
						# sheet follows this same height field.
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
	# Out-of-view '?' cells inherit the surrounding height field
	# by diffusion from visible neighbours, instead of sitting at
	# h=0 while the grass undulates around them.  With the black
	# sheet built from _terrain_h_smooth (same field as the
	# terrain tiles) the black meets the visible ground flush at
	# every shared edge: no step, no vertical slab side, no pit.
	# A board that is all '?' stays at 0.
	var has_visible := false
	for i in _terrain_h.size():
		if _part_at(i % _map_w, i / _map_w) != "invisible":
			has_visible = true
			break
	if has_visible:
		for pass_i in 96:
			var changed := 0.0
			for y in _map_h:
				for x in _map_w:
					if _part_at(x, y) != "invisible":
						continue
					var sum := 0.0
					var n := 0
					for d in [Vector2i(1, 0), Vector2i(-1, 0),
							Vector2i(0, 1), Vector2i(0, -1)]:
						var nx: int = x + d.x
						var ny: int = y + d.y
						if nx < 0 or ny < 0 or nx >= _map_w or ny >= _map_h:
							continue
						sum += float(_terrain_h[ny * _map_w + nx])
						n += 1
					if n == 0:
						continue
					var idx := y * _map_w + x
					var nv := sum / float(n)
					changed = maxf(changed, absf(nv - float(_terrain_h[idx])))
					_terrain_h[idx] = nv
			if changed < 0.0005:
				break


func _terrain_h_at(x: int, y: int) -> float:
	if _terrain_h.size() != _map_w * _map_h or _map_w <= 0:
		return 0.0
	var cx := clampi(x, 0, _map_w - 1)
	var cy := clampi(y, 0, _map_h - 1)
	return float(_terrain_h[cy * _map_w + cx])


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


func _terrain_h_smooth(fx: float, fy: float) -> float:
	# Continuous height at a fractional cell position: smoothstep
	# bilinear over cell-centre heights.  Per-cell plateau heights
	# (only corners averaged) read as tiled steps with seams as
	# soon as the camera tilts (2026-12-23 live report); a shared
	# continuous field meets exactly at every cell boundary.
	var x0 := int(floor(fx))
	var y0 := int(floor(fy))
	var tx := fx - float(x0)
	var ty := fy - float(y0)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var h00 := _terrain_h_at(x0, y0)
	var h10 := _terrain_h_at(x0 + 1, y0)
	var h01 := _terrain_h_at(x0, y0 + 1)
	var h11 := _terrain_h_at(x0 + 1, y0 + 1)
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), ty)


func _neighbor_ground_color(x: int, y: int) -> Color:
	# Base ground colour of a neighbouring cell for edge blending.
	# Alpha 0 = do not blend (walls, water, objects...).  Barrier /
	# storehouse cells blend as the space ground they imitate, so
	# blending never reveals them.
	var part := _part_at(x, y)
	match part:
		"grass", "flower_grass":
			# No edge blend toward grass: it painted a green
			# fringe/frame on the dirt cells around water
			# (2026-12-23 live report, repeated).  Grass cells
			# themselves stay green; the boundary is the sheet
			# edge, not a green bleed into neighbouring ground.
			return Color(0, 0, 0, 0)
		"tree", "rock", "fence", "signpost", "crate", "stairs", \
				"stairs_up", "stairs_down":
			return _ordinary_ground_color(x, y)
		"dirt":
			return _ordinary_ground_color(x, y)
		"sand":
			return _sand_color(x, y)
		"cobble", "floor_stone":
			return _pal(x, y, Color(0.50, 0.51, 0.56))
		"snow":
			return _pal(x, y, Color(0.92, 0.94, 0.97))
		"mist_floor":
			return _pal(x, y, Color(0.55, 0.58, 0.62))
		"barrier_monster", "barrier_intelligent", "barrier_astral", \
				"antimagic", "storehouse":
			return _ordinary_ground_color(x, y)
	return Color(0, 0, 0, 0)


func _flat_pattern(p: Vector3, x: int, y: int, base_col: Color) -> void:
	# Pattern of the flat chip itself (brick floor, wood planks,
	# tile, checker, stripes, cobble, panel, speckle), judged
	# from that chip's pixels in this sheet.  A flat sampled
	# colour alone read as a different chip on Galley/Mansion/
	# Castle/sky/shiro grounds (all-sheets comparison).
	var part := _part_at(x, y)
	if not (part in ["grass", "flower_grass", "dirt", "sand", "cobble",
			"snow", "floor_stone", "mist_floor"]):
		return
	var cidx := y * _map_w + x
	if cidx < 0 or cidx >= _chip_id_grid.size():
		return
	var cid := int(_chip_id_grid[cidx])
	var sheet_idx := cid - 100 if cid >= 100 else -1
	if sheet_idx < 0:
		var rev := {0: 0, 17: 1, 18: 2, 15: 4, 1: 5}
		sheet_idx = int(rev.get(cid, -1))
	if sheet_idx < 0:
		return
	var designs: Array = _ctx_profile.get("designs", [])
	if sheet_idx >= designs.size():
		return
	var design := String(designs[sheet_idx])
	if part in ["dirt", "sand"] and design in ["brick", "block", "tile"]:
		# Ordinary ground is not cobblestone paving, however
		# its chip pattern is judged (2026-12-23 live report:
		# Castle ordinary ground read as stone paving).
		design = "plain"
	var dark := _pal(x, y, base_col.darkened(0.35), -1, 1.0)
	var light := _pal(x, y, base_col.lightened(0.30), 1, 1.0)
	if part in ["dirt", "sand"]:
		# Speckle from the (sand-compensated) base itself: the
		# sampled dark/light of a pale sand chip reintroduced
		# its green speckle over the whole cell.
		dark = base_col.darkened(0.12)
		light = base_col.lightened(0.10)
	var yy := _terrain_h_at(x, y) + 0.012
	# Unrotated pattern pieces merge into one vertex-coloured
	# mesh per cell instead of up to 26 box nodes (draw calls
	# were a frame-drop cause at high-speed movement).
	var merged: Array = []
	var merge_ok := design in ["tatami", "brick", "block", "tile",
		"plank", "stripes", "panel", "foliage", "plain", "shelf"]
	var line := func(off: Vector3, size: Vector3, col: Color) -> MeshInstance3D:
		if merge_ok:
			merged.append([off, size, col])
			return null
		var b := _box(self, p + off + Vector3(0, yy, 0), size, col)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.set_meta("no_fade", true)
		return b
	match design:
		"tatami":
			# Tatami mat: pale green woven bands with a dark
			# cloth edge (heri) along one side, alternating
			# direction by cell parity like real tatami layout.
			for r in 11:
				line.call(Vector3(0, 0, -0.455 + float(r) * 0.091),
					Vector3(0.96, 0.012, 0.082),
					light if r % 2 == 0 else base_col)
			var heri := 0.44 if (x + y) % 2 == 0 else -0.44
			line.call(Vector3(heri, 0.004, 0), Vector3(0.10, 0.014, 0.98), dark)
			line.call(Vector3(0, 0.004, 0.47), Vector3(0.98, 0.014, 0.05), dark)
		"skull_ground":
			var bone2 := Color(0.45, 0.40, 0.33).srgb_to_linear()
			for i in 3:
				var hv4 := float(_hash2(x * 13 + i * 7, y * 17 + i * 5, 151) % 100) / 100.0
				var hv5 := float(_hash2(x * 7 + i * 11, y * 5 + i * 13, 157) % 100) / 100.0
				var sp := Vector3(-0.30 + hv4 * 0.60, 0.006, -0.30 + hv5 * 0.60)
				var disc: MeshInstance3D = line.call(sp,
					Vector3(0.18, 0.016, 0.21), bone2)
				disc.rotation_degrees.y = hv4 * 60.0 - 30.0
				line.call(sp + Vector3(-0.055, 0.008, 0.03),
					Vector3(0.055, 0.018, 0.07), dark)
				line.call(sp + Vector3(0.055, 0.008, 0.03),
					Vector3(0.055, 0.018, 0.07), dark)
		"cracked":
			# Cracked dry earth (Desolate chip 0): pale plates
			# split by dark jagged cracks running cell to cell.
			for i in 5:
				var hv := float(_hash2(x * 13 + i * 7, y * 17 + i * 3, 131) % 100) / 100.0
				var hv2 := float(_hash2(x * 7 + i * 11, y * 5 + i * 13, 137) % 100) / 100.0
				var seg: MeshInstance3D = line.call(Vector3(-0.42 + hv * 0.84, 0.002, -0.42 + hv2 * 0.84),
					Vector3(0.34 + hv2 * 0.30, 0.014, 0.030), dark)
				seg.rotation_degrees.y = hv * 150.0 - 75.0
				var seg2: MeshInstance3D = line.call(Vector3(-0.42 + hv2 * 0.84, 0.004, -0.42 + hv * 0.84),
					Vector3(0.22 + hv * 0.24, 0.014, 0.024), dark)
				seg2.rotation_degrees.y = hv2 * 170.0 - 85.0
			for i in 4:
				var hv3 := float(_hash2(x * 19 + i * 5, y * 23 + i * 7, 139) % 100) / 100.0
				line.call(Vector3(-0.36 + hv3 * 0.72, 0.001, -0.36 + float(i) * 0.24),
					Vector3(0.16, 0.010, 0.12), light)
		"diamond":
			# Diamond paving (Castle chip 0): darker corner
			# triangles, a dark diagonal outline touching the
			# edge midpoints, lighter diamond centre.  Adjacent
			# cells share the corner triangles, so the paving
			# tiles continuously.
			for cx3 in [-0.36, 0.36]:
				for cz3 in [-0.36, 0.36]:
					var tri: MeshInstance3D = line.call(Vector3(cx3, 0, cz3),
						Vector3(0.30, 0.010, 0.30), dark)
					tri.rotation_degrees.y = 45.0
			var cen: MeshInstance3D = line.call(Vector3.ZERO,
				Vector3(0.70, 0.014, 0.70), light)
			cen.rotation_degrees.y = 45.0
			for sgn in [[-0.25, -0.25, 45.0], [0.25, -0.25, -45.0],
					[-0.25, 0.25, -45.0], [0.25, 0.25, 45.0]]:
				var edge: MeshInstance3D = line.call(
					Vector3(float(sgn[0]), 0.004, float(sgn[1])),
					Vector3(0.74, 0.016, 0.045), dark)
				edge.rotation_degrees.y = float(sgn[2])
		"brick", "block":
			# Like the wall face (2026-12-25 user request: ground
			# / plate finer pattern, "壁みたいな感じで"): mortar
			# bed, then individual bricks with per-brick tone
			# steps and staggered courses, not groove lines only.
			line.call(Vector3(0, -0.002, 0), Vector3(1.0, 0.010, 1.0), dark)
			var rows := 7 if design == "brick" else 4
			for r in rows:
				var cz := -0.5 + (float(r) + 0.5) / float(rows)
				var bh := 1.0 / float(rows) - 0.028
				var centers: Array = [-0.375, -0.125, 0.125, 0.375] \
					if r % 2 == 0 else [-0.44, -0.25, 0.0, 0.25, 0.44]
				if design == "block":
					centers = [-0.25, 0.25] if r % 2 == 0 else [-0.44, 0.0, 0.44]
				for ci in centers.size():
					var off: float = centers[ci]
					var bw := 0.11 if absi(int(off * 100.0)) == 44 \
						else (0.46 if design == "block" else 0.215)
					var hv := float(_hash2((x + _origin.x) * 7 + ci * 13,
						(y + _origin.y) * 11 + r * 17, 97) % 100) / 100.0
					var bcol := base_col.lightened(hv * 0.26 - 0.10)
					if hv > 0.80:
						bcol = bcol.darkened(0.22)
					elif hv < 0.14:
						bcol = bcol.lightened(0.10)
					line.call(Vector3(off, 0.002 + hv * 0.004, cz),
						Vector3(bw, 0.012, bh), bcol)
		"tile":
			# 6x6 individual tiles with per-tile tone over a
			# grout bed, same construction as the wall tiles.
			line.call(Vector3(0, -0.002, 0), Vector3(1.0, 0.010, 1.0), dark)
			for r in 6:
				for ci in 6:
					var hv2 := float(_hash2((x + _origin.x) * 3 + ci,
						(y + _origin.y) * 5 + r, 101) % 100) / 100.0
					var tcol := base_col.lightened(hv2 * 0.20 - 0.07)
					if hv2 > 0.85:
						tcol = tcol.darkened(0.16)
					line.call(Vector3(-0.5 + (float(ci) + 0.5) / 6.0,
						0.002 + hv2 * 0.003,
						-0.5 + (float(r) + 0.5) / 6.0),
						Vector3(1.0 / 6.0 - 0.022, 0.012, 1.0 / 6.0 - 0.022),
						tcol)
		"plank":
			# Wood plank floor: horizontal boards with dark
			# seams, staggered butt joints and grain streaks.
			for r in 5:
				var pz := -0.4 + float(r) * 0.2
				line.call(Vector3(0, 0, pz), Vector3(1.0, 0.012, 0.17),
					light.lightened(0.10) if r % 2 == 0 else base_col.lightened(0.06))
				line.call(Vector3(0, 0.004, pz - 0.10),
					Vector3(1.0, 0.014, 0.028), dark)
				var joint := -0.25 if (r + x + y) % 2 == 0 else 0.22
				line.call(Vector3(joint, 0.004, pz),
					Vector3(0.028, 0.014, 0.18), dark)
				for gi2 in 6:
					var gx2 := float(_hash2(x * 11 + r * 7 + gi2 * 13, y * 7 + r, 233) % 60) / 100.0 - 0.30
					line.call(Vector3(gx2, 0.002, pz - 0.065 + float(gi2) * 0.026),
						Vector3(0.24 + float(gi2 % 3) * 0.12, 0.010, 0.009), dark)
		"stripes":
			for r in 9:
				line.call(Vector3(0, 0, -0.444 + float(r) / 9.0),
					Vector3(1.0, 0.012, 0.052),
					light if r % 2 == 0 else dark)
		"panel":
			# Sub-panels with per-panel tone and rivet dots,
			# like the wall panel face, inside the outer frame.
			for r in 3:
				for ci in 3:
					var hv3 := float(_hash2((x + _origin.x) * 5 + ci,
						(y + _origin.y) * 7 + r, 103) % 100) / 100.0
					line.call(Vector3(-0.30 + float(ci) * 0.30, 0,
						-0.30 + float(r) * 0.30),
						Vector3(0.27, 0.012, 0.27),
						base_col.lightened(hv3 * 0.16 - 0.05))
					for rx in [-0.11, 0.11]:
						for rz in [-0.11, 0.11]:
							line.call(Vector3(-0.30 + float(ci) * 0.30 + rx,
								0.004, -0.30 + float(r) * 0.30 + rz),
								Vector3(0.028, 0.014, 0.028), dark)
			line.call(Vector3(0, 0.002, -0.44), Vector3(0.92, 0.012, 0.04), dark)
			line.call(Vector3(0, 0.002, 0.44), Vector3(0.92, 0.012, 0.04), dark)
			line.call(Vector3(-0.44, 0.002, 0), Vector3(0.04, 0.012, 0.92), dark)
			line.call(Vector3(0.44, 0.002, 0), Vector3(0.04, 0.012, 0.92), dark)
		"foliage", "plain", "shelf":
			# Fine surface detail like the BMP's pixel speckle:
			# many small light/dark grains, not a flat wash
			# (2026-12-23: surface design far finer in BMP,
			# texture quality low, especially ground; 2026-12-25:
			# finer still, like the wall).  Two grain sizes:
			# coarse patches plus a dense fine speckle.
			for i in 14:
				var h1 := float(_hash2(x * 7 + i * 3, y * 11 + i, 227) % 100) / 100.0
				var h2 := float(_hash2(x * 5 + i, y * 13 + i * 7, 229) % 100) / 100.0
				var gs := 0.05 + float(i % 4) * 0.022
				line.call(Vector3(-0.44 + h1 * 0.88, 0, -0.44 + h2 * 0.88),
					Vector3(gs * 1.5, 0.012, gs),
					light if i % 3 == 0 else dark)
			for i in 44:
				var h3 := float(_hash2(x * 17 + i * 7, y * 19 + i * 3, 231) % 100) / 100.0
				var h4 := float(_hash2(x * 13 + i * 5, y * 23 + i * 11, 233) % 100) / 100.0
				var gs2 := 0.018 + float(i % 3) * 0.010
				line.call(Vector3(-0.46 + h3 * 0.92, 0.002, -0.46 + h4 * 0.92),
					Vector3(gs2 * 1.4, 0.012, gs2),
					light if i % 4 == 0 else dark)
	_flat_merged(p, yy, merged)


func _flat_merged(p: Vector3, yy: float, merged: Array) -> void:
	if merged.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece in merged:
		var off: Vector3 = piece[0]
		var size: Vector3 = piece[1]
		var col: Color = _adapt_color(piece[2]).linear_to_srgb()
		var cy := yy + off.y + size.y * 0.5
		var x0 := off.x - size.x * 0.5
		var x1 := off.x + size.x * 0.5
		var z0 := off.z - size.z * 0.5
		var z1 := off.z + size.z * 0.5
		for v in [Vector3(x0, cy, z0), Vector3(x1, cy, z1),
				Vector3(x1, cy, z0), Vector3(x0, cy, z0),
				Vector3(x0, cy, z1), Vector3(x1, cy, z1)]:
			st.set_normal(Vector3.UP)
			st.set_color(col)
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = p
	if not _mats.has("__flat"):
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		_apply_surface_texture(mat, 1.25)
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(2.60, 2.60, 2.60)
		mat.roughness = 1.0
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["__flat"] = mat
	mi.material_override = _mats["__flat"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_fade", true)
	add_child(mi)


func _terrain_tile(p: Vector3, x: int, y: int, color_in: Color,
		keep_green: bool = false) -> void:
	# Ground colour is the chip's own sampled colour, green
	# included: capping green turned green-chip sheets into
	# dirt and hid which chip the cell was (2026-12-23).
	var color := _adapt_color(color_in)
	# Subdivided ground quad with vertex colours from smooth
	# world-space noise, so tone drifts continuously across cell
	# boundaries and no chip lattice shows. Skirt underneath so
	# slopes never gap; board-edge skirt blends into the dark
	# background (no bright green frame / hakoniwa look).
	# Grid vertices are computed once and shared by the quads
	# around them (the old form recomputed every corner four
	# times, with five noise calls each: the largest single
	# cost of a step at a 20ms repeat pace, 2026-12-24).
	var n := 6
	var verts: Array = []
	var stain_scale := 0.35 if color.get_luminance() > 0.72 and color.s < 0.28 else 1.0
	var ncol_e := _neighbor_ground_color(x + 1, y)
	var ncol_w := _neighbor_ground_color(x - 1, y)
	var ncol_s := _neighbor_ground_color(x, y + 1)
	var ncol_n := _neighbor_ground_color(x, y - 1)
	for j in n + 1:
		for i in n + 1:
			var fx := -0.5 + float(i) / float(n)
			var fz := -0.5 + float(j) / float(n)
			var wx := float(x + _origin.x) + fx
			var wy := float(y + _origin.y) + fz
			var wave := sin(wx * 1.1 + wy * 0.8) * 0.5 \
				+ sin(wy * 1.6 - wx * 0.6 + 1.7) * 0.35 \
				+ sin((wx + wy) * 2.6) * 0.15
			var f := 1.0 + wave * 0.022
			f += _value_noise(wx, wy, 3.7, 911) * 0.055
			f += _value_noise(wx, wy, 1.35, 919) * 0.038
			f += _value_noise(wx, wy, 0.62, 943) * 0.020
			f *= 1.0 + 0.024 * sin(wx * 7.3 + sin(wy * 5.1) * 2.0) \
				* sin(wy * 6.1 + sin(wx * 4.3) * 2.0)
			var stain := clampf((_value_noise(wx, wy, 2.3, 929) - 0.16) / 0.55, 0.0, 1.0)
			stain = stain * stain * (3.0 - 2.0 * stain) * stain_scale
			var worn := clampf((-_value_noise(wx, wy, 2.9, 937) - 0.30) / 0.55, 0.0, 1.0)
			worn = worn * worn * (3.0 - 2.0 * worn)
			var vcol := Color(
				color.r * f * (1.0 - stain * 0.10 + worn * 0.035),
				color.g * f * (1.0 - stain * 0.13 + worn * 0.025),
				color.b * f * (1.0 - stain * 0.17 + worn * 0.010))
			if absf(fx) >= 0.24:
				var ncol := ncol_e if fx > 0.0 else ncol_w
				if ncol.a > 0.0:
					ncol = _adapt_color(ncol)
					vcol = vcol.lerp(Color(ncol.r * f, ncol.g * f, ncol.b * f),
						0.16 if absf(fx) > 0.49 else 0.06)
			if absf(fz) >= 0.24:
				var ncol2 := ncol_s if fz > 0.0 else ncol_n
				if ncol2.a > 0.0:
					ncol2 = _adapt_color(ncol2)
					vcol = vcol.lerp(Color(ncol2.r * f, ncol2.g * f, ncol2.b * f),
						0.16 if absf(fz) > 0.49 else 0.06)
			var vh := _terrain_h_smooth(float(x) + fx, float(y) + fz) \
				+ _value_noise(wx, wy, 0.55, 941) * 0.0032 \
				+ _value_noise(wx, wy, 0.23, 947) * 0.0018
			var gx := _terrain_h_smooth(float(x) + fx + 0.08, float(y) + fz) \
				- _terrain_h_smooth(float(x) + fx - 0.08, float(y) + fz)
			var gz := _terrain_h_smooth(float(x) + fx, float(y) + fz + 0.08) \
				- _terrain_h_smooth(float(x) + fx, float(y) + fz - 0.08)
			verts.append([Vector3(fx, vh, fz),
				vcol.linear_to_srgb(),
				Vector3(-gx / 0.16, 1.0, -gz / 0.16).normalized()])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			for idx in [a, a + n + 2, a + 1, a, a + n + 1, a + n + 2]:
				st.set_normal(verts[idx][2])
				st.set_color(verts[idx][1])
				st.add_vertex(verts[idx][0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = p
	if not _mats.has("__terrain"):
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		_apply_surface_texture(mat, 1.25)
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(2.60, 2.60, 2.60)
		mat.roughness = 1.0
		# Double-sided: the Eagle Eye top-down shot must not lose
		# the ground to back-face culling.
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["__terrain"] = mat
	mi.material_override = _mats["__terrain"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_fade", true)
	add_child(mi)
	# Thickness: the terrain sheet was a paper-thin plate, so
	# where water sits 0.12 lower the bright green edge of the
	# sheet showed around it (2026-12-23 live report).  A slab
	# of the same terrain colour fills the height underneath.
	# Top follows the lowest corner of the undulating sheet so
	# the slab never pokes through a slope, and it reaches
	# 0.34 below that so region boundaries / lowered water
	# never show a gap or a paper edge.
	var corner_low := _terrain_h_at(x, y)
	for cfx in [-0.5, 0.5]:
		for cfz in [-0.5, 0.5]:
			corner_low = minf(corner_low,
				_terrain_h_smooth(float(x) + cfx, float(y) + cfz))
	# The plate's side is the same colour as the plate
	# (2026-12-23 user instruction: terrain plate, rock,
	# floor, everything alike).  Only a slight darkening for
	# the cut face; no substitute earth/green colour.  At a
	# step such as lowered water this side face of the
	# neighbouring terrain is what must be visible.
	var side_col := _vary(color.darkened(0.12), x, y, 0.05)
	# Slab top stays below the sheet's lowest corner: at
	# corner_low + 0.01 it poked through slopes as a rim
	# frame around the cell (the green frame at water edges).
	var thick := _box(self,
		p + Vector3(0, corner_low - 0.175, 0),
		Vector3(1.0, 0.34, 1.0), side_col)
	thick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	thick.set_meta("no_fade", true)
	_flat_pattern(p, x, y, color)
	var edge := x <= 0 or y <= 0 or x >= _map_w - 1 or y >= _map_h - 1
	if edge:
		var lowest := _terrain_h_at(x, y)
		var skirt := _box(self, p + Vector3(0, lowest - 0.58, 0),
			Vector3(0.96, 0.50, 0.96), Color(0.03, 0.05, 0.10))
		skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skirt.set_meta("no_fade", true)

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
				"courtyard": {}, "atrium": {}, "balcony": {},
				"rooftop": {}, "pocket_types": {},
				"wall_nodes": {}, "wall_alpha": {}, "roofable": {},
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
			# Pocket reading (roof ON only; the board carries no
			# storey data, so this is a display inference and never
			# feeds back into game information):
			# - outdoor only = courtyard, or balcony when it is
			#   edged with bars / windows (a railed opening);
			# - floor + outdoor mixed = atrium (roofed ring, open
			#   middle is handled by the roof rectangles);
			# - floor only with stairs = rooftop access pocket;
			# - otherwise interior.
			var railed := false
			var has_stairs := false
			for cidx in cells:
				var cx2 := int(cidx) % _map_w
				var cy2 := int(cidx) / _map_w
				if _part_at(cx2, cy2) in ["stairs", "stairs_up", "stairs_down"]:
					has_stairs = true
				for d2 in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					if _part_at(cx2 + d2[0], cy2 + d2[1]) in ["bars", "window_wall"]:
						railed = true
			var key := "interior"
			if floors == 0 and outdoors > 0:
				key = "balcony" if railed else "courtyard"
			elif floors > 0 and outdoors > 0:
				key = "atrium"
			elif floors > 0 and has_stairs and cells.size() <= 12:
				key = "rooftop"
			var pocket_id := _pocket_serial
			_pocket_serial += 1
			# Roofable pocket (2026-12-23 live report: roofs over
			# streets / plaza): a street or plaza network enclosed
			# by house walls and doors reads as a floor pocket, but
			# it is outdoors.  Only a modest pocket with few door
			# openings is a room that may carry a roof; a large or
			# many-doored pocket, or a big pocket cut by the board
			# edge, gets no roof.  Missing a roof is the lesser
			# error than roofing the town square.
			# Strict form (2026-12-23 user: roofs are hard; prefer
			# no roof over a wrong roof).  Ambiguous inference gets
			# no roof at all: only a small, fully enclosed, mostly
			# rectangular floor pocket with at most two door
			# openings, not cut by the board edge, and ringed by
			# a continuous wall on every perimeter side may
			# carry one (user proposal 2026-12-23: no continuous
			# wall enclosure, no roof).
			var door_n := 0
			var edge_touch := false
			var perim := 0
			var perim_wall := 0
			var pmin_x := _map_w
			var pmax_x := -1
			var pmin_y := _map_h
			var pmax_y := -1
			for cidx2 in cells:
				var px := int(cidx2) % _map_w
				var py := int(cidx2) / _map_w
				pmin_x = mini(pmin_x, px); pmax_x = maxi(pmax_x, px)
				pmin_y = mini(pmin_y, py); pmax_y = maxi(pmax_y, py)
				if px <= 0 or py <= 0 or px >= _map_w - 1 or py >= _map_h - 1:
					edge_touch = true
				for d3 in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					var nx3: int = px + int(d3[0])
					var ny3: int = py + int(d3[1])
					if _part_at(nx3, ny3) in ["door", "locked_door"]:
						door_n += 1
					if not cells.has(ny3 * _map_w + nx3):
						perim += 1
						if _part_at(nx3, ny3) in WALL_PARTS:
							perim_wall += 1
			var bbox_area := maxi((pmax_x - pmin_x + 1) * (pmax_y - pmin_y + 1), 1)
			var roofable := key in ["interior", "rooftop"] \
				and cells.size() >= 4 and cells.size() <= 36 \
				and door_n >= 1 and door_n <= 2 \
				and not edge_touch \
				and floors >= cells.size() * 3 / 4 \
				and float(cells.size()) / float(bbox_area) >= 0.55 \
				and perim > 0 and perim_wall == perim
			for idx in cells:
				(b[key] as Dictionary)[idx] = true
				if roofable:
					(b["roofable"] as Dictionary)[idx] = true
				_cell_building[idx] = best
				if key in ["interior", "atrium", "rooftop"]:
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
	for group in ["walls", "interior", "atrium", "rooftop"]:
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
	# Majority vote, never first-found: dictionary iteration order
	# changes as the board window moves, and first-found made the
	# roof colour / style flip while walking (2026-12-23 report).
	var color_votes: Dictionary = {}
	var style_votes: Dictionary = {}
	var eave_votes: Dictionary = {}
	for idx in b["walls"]:
		var opts: Dictionary = _chip_opts_grid[idx]
		stories = maxi(stories, int(opts.get("stories", 1)))
		wall_h = maxf(wall_h, float(opts.get("wall_height", 0.0)))
		roof_h = maxf(roof_h, float(opts.get("roof_height", 0.0)))
		for pair in [[color_votes, "roof_color"], [style_votes, "roof_style"],
				[eave_votes, "eave_color"]]:
			var v := String(opts.get(pair[1], ""))
			if v != "":
				(pair[0] as Dictionary)[v] = int((pair[0] as Dictionary).get(v, 0)) + 1
		# Explicit correspondence-table marking only; a roof_color or
		# a storey count alone does not imply a roof.
		if opts.get("roof", false) == true \
				or String(opts.get("roof_style", "")) not in ["", "none"]:
			roof_specified = true
		# Glass / rock / cliff entries carry no_roof: such a building
		# never gets a roof in any mode (no glass roof).
		if opts.get("no_roof", false) == true:
			no_roof = true
	for pair2 in [[color_votes, "roof_color"], [style_votes, "roof_style"],
			[eave_votes, "eave_color"]]:
		var best_v := ""
		var best_c := -1
		var vote_keys: Array = (pair2[0] as Dictionary).keys()
		vote_keys.sort()
		for vk in vote_keys:
			if int((pair2[0] as Dictionary)[vk]) > best_c:
				best_c = int((pair2[0] as Dictionary)[vk])
				best_v = String(vk)
		if pair2[1] == "roof_color":
			roof_color = best_v
		elif pair2[1] == "roof_style":
			roof_style = best_v
		else:
			eave_color = best_v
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
	if (b.get("roofable", {}) as Dictionary).is_empty():
		# No room-like pocket: a wall ring, town wall, cliff mass
		# or street-enclosing wall network is not a house and
		# never gets a roof, in any mode.
		roof_style = "none"
		roof_specified = false
		b["roof_specified"] = false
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
	if idx < 0 or idx >= _cell_building.size():
		return -1
	var bid: int = _cell_building[idx]
	if bid < 0 or bid >= _buildings.size():
		return -1
	var b: Dictionary = _buildings[bid]
	if (b["interior"] as Dictionary).has(idx) \
			or (b.get("atrium", {}) as Dictionary).has(idx) \
			or (b.get("rooftop", {}) as Dictionary).has(idx) \
			or _part_at(_player_cell.x, _player_cell.y) == "door":
		return bid
	return -1


func _move_player(dx: int, dy: int, dir: String) -> void:
	if _online and _net != null:
		_player_dir = dir
		if _player_root != null and is_instance_valid(_player_root):
			_player_root.rotation_degrees.y = \
				{"S": 0.0, "E": 90.0, "N": 180.0, "W": -90.0}.get(dir, 0.0)
		_note_movement_started()
		_net.send_line("go " + dir)
		_perf_steps += 1
		_last_step_dir = dir
		_last_step_msec = Time.get_ticks_msec()
		_step_times.append(_last_step_msec)
		if _pending_step_msec == 0:
			_pending_step_msec = _last_step_msec
		while _step_times.size() > 0 and _last_step_msec - int(_step_times[0]) > 1000:
			_step_times.pop_front()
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
	_note_movement_started()
	_last_step_msec = Time.get_ticks_msec()
	_player_cell = Vector2i(nx, ny)
	var base := 0.12 if _part_at(nx, ny) == "bridge" \
		else maxf(_terrain_h_at(nx, ny), 0.0)
	_player_pos = _cell_pos(nx, ny) + Vector3(0, base, 0)
	if not _focus_locked:
		_focus_target = _player_pos + Vector3(0, 0.55, 0)


func _set_alpha(node_v: Variant, alpha: float, force := false) -> void:
	if not is_instance_valid(node_v):
		return
	var node := node_v as Node
	# no_fade (floor/ground) is exempt from occlusion and
	# wall ghosting; the out-of-view black crossfade forces
	# it, or the ground would pop while the walls dissolve.
	if node.has_meta("no_fade") and not force:
		return
	var alpha_q := int(round(alpha * 20.0))
	if int(node.get_meta("alpha_q", -1)) == alpha_q:
		return
	node.set_meta("alpha_q", alpha_q)
	# GeometryInstance3D.transparency alone does not fade the opaque
	# shared materials here, so swap in a cached alpha duplicate of
	# the original material (quantised, so fades reuse a few copies).
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if not mi.has_meta("orig_cast"):
			# First fade touch captures the pre-fade state, so
			# completion restores the exact original shadow /
			# visibility (ground slabs cast nothing, hidden
			# parts stay hidden).
			mi.set_meta("orig_cast", mi.cast_shadow)
			mi.set_meta("orig_visible", mi.visible)
		var cur_mat: Material = mi.material_override
		# A node reused across board rebuilds may still carry
		# an alpha duplicate; capturing that as the original
		# made the part stay missing after the fade ended
		# (2026-12-23 live report).  Recover the true original
		# recorded on the duplicate.  A different plain
		# material means the node was repurposed, so recapture.
		if cur_mat != null and cur_mat.has_meta("phia_orig_mat"):
			cur_mat = cur_mat.get_meta("phia_orig_mat")
		if not mi.has_meta("orig_mat") \
				or (cur_mat != null
					and cur_mat != mi.get_meta("orig_mat")
					and alpha > 0.98):
			mi.set_meta("orig_mat", cur_mat)
		var orig: Material = mi.get_meta("orig_mat")
		if alpha > 0.98 or orig == null:
			mi.material_override = orig
			mi.transparency = 0.0
		elif orig is ShaderMaterial:
			# Water / cloud / character / contact-shadow parts
			# carry ShaderMaterials.  duplicate() cast to
			# StandardMaterial3D is null for them, and touching
			# it aborted the fade mid-holder (script error,
			# children skipped, alpha_q already latched).
			# Per-instance transparency fades shader parts
			# without touching the shared material.
			mi.material_override = orig
			mi.transparency = clampf(1.0 - alpha, 0.0, 1.0)
		elif orig is StandardMaterial3D:
			mi.transparency = 0.0
			var key := "%d|%d" % [orig.get_instance_id(),
				int(round(alpha * 20.0))]
			if not _alpha_mats.has(key):
				if _alpha_mats.size() > 4000:
					# Bound the cache on long walks; nodes
					# still using a duplicate keep it alive
					# through material_override.
					_alpha_mats.clear()
				var dup := (orig as StandardMaterial3D).duplicate() \
					as StandardMaterial3D
				if dup != null:
					dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					dup.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
					dup.albedo_color.a *= alpha
					dup.set_meta("phia_orig_mat", orig)
					_alpha_mats[key] = dup
			if _alpha_mats.has(key):
				mi.material_override = _alpha_mats[key]
			else:
				mi.transparency = clampf(1.0 - alpha, 0.0, 1.0)
		else:
			mi.material_override = orig
			mi.transparency = clampf(1.0 - alpha, 0.0, 1.0)
		mi.cast_shadow = int(mi.get_meta("orig_cast")) \
			if alpha > 0.5 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = bool(mi.get_meta("orig_visible", true)) \
			and alpha > 0.02
	elif node is Label3D:
		var lab := node as Label3D
		if not lab.has_meta("orig_modulate"):
			lab.set_meta("orig_modulate", lab.modulate)
		var lc: Color = lab.get_meta("orig_modulate")
		lc.a *= clampf(alpha, 0.0, 1.0)
		lab.modulate = lc
		lab.visible = alpha > 0.02
	elif node is Sprite3D:
		var spr := node as Sprite3D
		if not spr.has_meta("orig_modulate"):
			spr.set_meta("orig_modulate", spr.modulate)
		var sc: Color = spr.get_meta("orig_modulate")
		sc.a *= clampf(alpha, 0.0, 1.0)
		spr.modulate = sc
		spr.visible = alpha > 0.02
	for child in node.get_children():
		_set_alpha(child, alpha, force)


func _update_roofs(delta: float) -> void:
	if _camera == null or not is_instance_valid(_camera) \
			or _map_w <= 0 or _map_h <= 0:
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
		for panel_i in range((b["panels"] as Array).size() - 1, -1, -1):
			var panel: Dictionary = (b["panels"] as Array)[panel_i]
			if not is_instance_valid(panel.get("node")):
				(b["panels"] as Array).remove_at(panel_i)
				continue
			var normal: Vector2 = panel["normal"]
			var target := 1.0
			match _roof_mode:
				"eaves":
					# Roof OFF (default): eaves/cornice only, no roof
					# even on correspondence-marked buildings.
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
		for idx in (b["wall_nodes"] as Dictionary).keys():
			if not is_instance_valid((b["wall_nodes"] as Dictionary)[idx]):
				(b["wall_nodes"] as Dictionary).erase(idx)
				continue
			var cx := int(idx) % _map_w
			var cy := int(idx) / _map_w
			var rel := Vector2(float(cx) - center2.x, float(cy) - center2.y)
			var facing := rel.length() > 0.01 \
				and rel.normalized().dot(cam_dir) > 0.2
			# Ghost only walls of the player's own pocket (shared-wall
			# neighbours and the far side of a dungeon mass stay solid)
			# and only near the player, between camera and player.
			var near_player := false
			if int(b["id"]) == player_b and _player_cell.x >= 0 \
					and _player_cell.y >= 0 \
					and _player_cell.x < _map_w \
					and _player_cell.y < _map_h \
					and _cell_pocket.size() == _map_w * _map_h:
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
			if _part_at(cx, cy) in ["bars", "fence", "rail_fence", "glass_wall",
					"window_wall"]:
				target = 1.0
			elif _roof_mode in ["eaves", "auto"] \
					and int(b["id"]) == player_b and facing and near_player:
				target = 0.34
			elif _roof_mode == "cutaway" and has_interior and facing:
				target = 0.26
			var cur := float((b["wall_alpha"] as Dictionary).get(idx, 1.0))
			cur = lerpf(cur, target, k)
			(b["wall_alpha"] as Dictionary)[idx] = cur
			# A cell mid out-of-view crossfade keeps the fade's
			# alpha; wall ghosting resumes on the next tick
			# after the fade completes.
			if not _vis_fades.has("%d,%d" % [_origin.x + cx,
					_origin.y + cy]):
				_set_alpha((b["wall_nodes"] as Dictionary)[idx], cur)


	# Occlusion fade: walls / trees / rocks between the camera and
	# the player (south side at north view, whichever side the
	# camera rotated to) go translucent so the character stays
	# visible. Restores as the camera/player moves.
	if _player_cell.x >= 0:
		var pp := _cell_pos(_player_cell.x, _player_cell.y)
		var to_cam := Vector2(_camera.position.x - pp.x,
			_camera.position.z - pp.z)
		to_cam = to_cam.normalized() if to_cam.length() > 0.01 else Vector2(0, 1)
		for key in _cell_holders.keys():
			var parts := String(key).split(",")
			if parts.size() != 2:
				continue
			var cx := int(parts[0]) - _origin.x
			var cy := int(parts[1]) - _origin.y
			if cx < 0 or cy < 0 or cx >= _map_w or cy >= _map_h:
				continue
			if _vis_fades.has(key):
				continue
			var part := _part_at(cx, cy)
			if part in ["bars", "fence", "rail_fence", "glass_wall", "window_wall"]:
				continue
			if not (part in WALL_PARTS or part in ["tree", "rock", "cliff", "rock_wall"]):
				continue
			var rel := Vector2(float(cx - _player_cell.x),
				float(cy - _player_cell.y))
			var dist := rel.length()
			var target := 1.0
			if dist > 0.01 and dist <= 5.5 \
					and rel.normalized().dot(to_cam) > 0.35:
				target = 0.34
			var cur := float(_occl_alpha.get(key, 1.0))
			if absf(cur - target) < 0.01 and target >= 0.99:
				continue
			cur = lerpf(cur, target, k)
			if target >= 0.99 and cur > 0.99:
				cur = 1.0
				_occl_alpha.erase(key)
			else:
				if _occl_alpha.size() > 2048:
					_occl_alpha.clear()
				_occl_alpha[key] = cur
			var entry: Dictionary = _cell_holders[key]
			var node: Variant = entry.get("wall")
			if node == null or not is_instance_valid(node):
				node = entry.get("holder")
			if is_instance_valid(node):
				_set_alpha(node, cur)

func _cell_pos(x: int, y: int) -> Vector3:
	return Vector3(float(x) - float(_map_w - 1) / 2.0, 0.0,
		float(y) - float(_map_h - 1) / 2.0)


func _hash2(x: int, y: int, salt: int) -> int:
	var h := ((x + _origin.x) * 73856093) ^ ((y + _origin.y) * 19349663) ^ (salt * 83492791)
	return absi(h)


func _value_noise(wx: float, wy: float, scale: float, salt: int) -> float:
	# Smooth world-space value noise in -1..1 (absolute coords, so
	# patches stay put while the board scrolls and meet across cell
	# boundaries).  Used for the large light/dark drift, dirt stains
	# and worn patches the user asked for (2026-12-24: ground and
	# structures read too clean / straight / uniform).
	var gx := wx / scale
	var gy := wy / scale
	var ix := int(floor(gx))
	var iy := int(floor(gy))
	var fx := gx - float(ix)
	var fy := gy - float(iy)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var v00 := float(absi((ix * 73856093) ^ (iy * 19349663) ^ (salt * 83492791)) % 10000) / 9999.0
	var v10 := float(absi(((ix + 1) * 73856093) ^ (iy * 19349663) ^ (salt * 83492791)) % 10000) / 9999.0
	var v01 := float(absi((ix * 73856093) ^ ((iy + 1) * 19349663) ^ (salt * 83492791)) % 10000) / 9999.0
	var v11 := float(absi(((ix + 1) * 73856093) ^ ((iy + 1) * 19349663) ^ (salt * 83492791)) % 10000) / 9999.0
	return lerpf(lerpf(v00, v10, fx), lerpf(v01, v11, fx), fy) * 2.0 - 1.0


func _vary(color: Color, x: int, y: int, amount: float) -> Color:
	# Smooth low-frequency variation in world space: neighbouring
	# cells get nearly the same factor, so large ground / wall areas
	# drift in tone instead of stepping at every cell boundary
	# (per-cell hash variation read as tile seams / Minecraft blocks).
	var fx := float(x + _origin.x)
	var fy := float(y + _origin.y)
	var wave := sin(fx * 0.53 + fy * 0.31) * 0.6 \
		+ sin(fy * 0.47 - fx * 0.23 + 1.7) * 0.4
	var f := 1.0 + wave * amount
	return Color(color.r * f, color.g * f, color.b * f, color.a)


# ------------------------------------------------------------- palette
func _profile_of(palette: Dictionary) -> Dictionary:
	var prof: Dictionary = palette.get("_sheet", {})
	return prof


func _adapt_color(color: Color) -> Color:
	# Only a black-and-white sheet (2syoku, viewed: only white
	# and near-black pixels) forces every terrain part into
	# black / white / grey, because hardcoded part colours
	# (trunk, chest wood) would otherwise stay coloured there.
	# No sheet-wide hue or saturation tint: that pulled every
	# warm colour in a blue/purple-dominant sheet (Astral01:
	# peach plain wall, brown doors, black space ground) to
	# purple, so neither wall nor ground matched its chip
	# (2026-12-23 live report, BMP/model side by side).  Sheet
	# design comes from each chip's own sampled colours.
	if _ctx_profile.is_empty():
		return color
	if bool(_ctx_profile.get("mono", false)):
		var lum := color.get_luminance()
		lum = clampf((lum - 0.32) * 1.55 + 0.5, 0.02, 0.98)
		return Color(lum, lum, lum, color.a)
	return color

## Chip-feel palette: representative colours sampled from the mapset
## chip BMP (converter embeds them in the crop JSON; the BMP itself is
## never bundled). Procedural parts blend toward the sampled colour
## and add the motif (plank lines, cobble joints, rock strata), so a
## Basic town, a Snow_field forest and a Dun dungeon keep their own
## colour and texture feel instead of generic grass/stone/wood.
func _pal(x: int, y: int, fallback: Color, shade: int = 0,
		blend: float = 0.92) -> Color:
	if x < 0 or y < 0 or x >= _map_w or y >= _map_h or _palette.is_empty():
		return fallback
	var cell_palette: Dictionary = _palette
	var cidx := y * _map_w + x
	if cidx < _cell_palette_grid.size() and _cell_palette_grid[cidx] is Dictionary \
			and not (_cell_palette_grid[cidx] as Dictionary).is_empty():
		cell_palette = _cell_palette_grid[cidx]
	var cid := int(_chip_id_grid[cidx])
	# Chip-confirmation cells carry 100+sheet index so each
	# part samples its own sheet chip (sign 18, orb 19,
	# plaque 20, water variants 24-30 included), not the
	# terrain category it was borrowed from.
	var entry: Dictionary = cell_palette.get(
		"sheet%d" % (cid - 100) if cid >= 100 else str(cid), {})
	if entry.is_empty():
		return fallback
	var key := "base" if shade == 0 else ("dark" if shade < 0 else "light")
	var arr: Array = entry.get(key, [])
	if arr.size() < 3:
		return fallback
	# A near-black sampled chip is that sheet's design (dark panel
	# walls, black unknown chip), not a missing sample.
	var c := Color(float(arr[0]), float(arr[1]), float(arr[2]), fallback.a).srgb_to_linear()
	return fallback.lerp(c, blend)


func _pal_ground(fallback: Color) -> Color:
	var entry: Dictionary = _palette.get("ground", {})
	var arr: Array = entry.get("base", [])
	if arr.size() < 3 or float(arr[0]) + float(arr[1]) + float(arr[2]) < 0.09:
		# Missing / unsampled palette reads near-black; keep the
		# fallback colour instead of a black board (Eagle Eye
		# offline synthetic, 2026-12-23).
		return fallback
	var sampled := Color(float(arr[0]), float(arr[1]), float(arr[2]))
	if sampled.get_luminance() > 0.72 and sampled.s < 0.32:
		# Snow sheet grass/space chip: clean snow, not blue-pink
		# camouflage patches (2026-12-23 report).
		return Color(0.93, 0.95, 0.98).lerp(sampled.srgb_to_linear(), 0.25)
	return sampled.srgb_to_linear()


func _pal_accent(x: int, y: int, fallback: Color) -> Color:
	if x < 0 or y < 0 or x >= _map_w or y >= _map_h or _palette.is_empty():
		return fallback
	var cidx := y * _map_w + x
	var cell_palette: Dictionary = _palette
	if cidx < _cell_palette_grid.size() and _cell_palette_grid[cidx] is Dictionary \
			and not (_cell_palette_grid[cidx] as Dictionary).is_empty():
		cell_palette = _cell_palette_grid[cidx]
	var cid := int(_chip_id_grid[cidx])
	var entry: Dictionary = cell_palette.get(
		"sheet%d" % (cid - 100) if cid >= 100 else str(cid), {})
	var arr: Array = entry.get("accent", [])
	if arr.size() < 3:
		return fallback
	return Color(float(arr[0]), float(arr[1]), float(arr[2]),
		fallback.a).srgb_to_linear()


func _pal_fence(x: int, y: int, fallback: Color, shade: int = 0) -> Color:
	# Frame colour of this sheet's chip 9 (see _sample_palette):
	# the fence itself, separated from the ground showing
	# through its openings.
	if x < 0 or y < 0 or x >= _map_w or y >= _map_h or _palette.is_empty():
		return fallback
	var cidx := y * _map_w + x
	var cell_palette: Dictionary = _palette
	if cidx < _cell_palette_grid.size() and _cell_palette_grid[cidx] is Dictionary \
			and not (_cell_palette_grid[cidx] as Dictionary).is_empty():
		cell_palette = _cell_palette_grid[cidx]
	var entry: Dictionary = cell_palette.get("fence", {})
	if entry.is_empty():
		return fallback
	return _pal_entry(entry, fallback, shade, 1.0)


func _pal_entry(entry: Dictionary, fallback: Color, shade: int = 0,
		blend: float = 0.92) -> Color:
	var key := "base" if shade == 0 else ("dark" if shade < 0 else "light")
	var arr: Array = entry.get(key, [])
	if arr.size() < 3:
		return fallback
	var c := Color(float(arr[0]), float(arr[1]), float(arr[2]), fallback.a).srgb_to_linear()
	return fallback.lerp(c, blend)


func _cell_pal_entry(x: int, y: int, key: String,
		fallback_entry: Dictionary) -> Dictionary:
	# Palette entry from this cell's own sheet, not the centre
	# sheet: a Mansion room looking out at Town_Night sea took
	# the centre (Mansion) water entry, whose water chip is a
	# red carpet, so the sea rendered red (2026-12-25 live
	# report).  Slot defines were correct; the colour source
	# was centre-fixed.
	var cidx := y * _map_w + x
	if cidx >= 0 and cidx < _cell_palette_grid.size() \
			and _cell_palette_grid[cidx] is Dictionary:
		var pal: Dictionary = _cell_palette_grid[cidx]
		if pal.has(key):
			return pal[key]
	return fallback_entry


func _cell_sheet_at(x: int, y: int) -> String:
	var cidx := y * _map_w + x
	if cidx >= 0 and cidx < _cell_sheet_grid.size() \
			and String(_cell_sheet_grid[cidx]) != "":
		return String(_cell_sheet_grid[cidx])
	return _chip_sheet.replace(".bmp", "")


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
	var soft := Color(col.r, col.g, col.b, 0.16)
	for off in [-0.25, 0.25]:
		_no_fade(_box(self, p + Vector3(0, 0.006, off), Vector3(1.0, 0.012, 0.018), soft))
	var stagger := 0.25 if y % 2 == 0 else -0.25
	for off in [-0.25, 0.25]:
		var vx: float = clampf(stagger + off, -0.48, 0.48)
		_no_fade(_box(self, p + Vector3(vx, 0.006, 0), Vector3(0.018, 0.012, 1.0), soft))

func _preview_marker(p: Vector3, color: Color) -> void:
	# Chip-confirmation only: translucent outline volume for
	# chips that are indistinguishable / invisible in game
	# (barrier, storehouse, unknown), so all 32 kinds are
	# visible in the confirmation window.  Never in game.
	var box := _box(self, p + Vector3(0, 0.45, 0),
		Vector3(0.86, 0.9, 0.86), color)
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box.set_meta("no_fade", true)


func _is_pale_sand(c: Color) -> bool:
	# Pale yellow ground whose red and green are almost equal
	# and blue is well below both (Base chip 0: 214,211,158):
	# in the BMP it reads as almost sand, but the blue ambient
	# + fill light pushed green above red in 3D and the whole
	# ground read olive-green (2026-12-23 live report).
	return c.r > 0.68 and c.g > 0.60 and c.b > 0.38 and c.b < 0.78 \
		and c.r - c.b > 0.13 and absf(c.r - c.g) < 0.08


func _sand_color(x: int, y: int) -> Color:
	# Sand from chip 0 goes through the ordinary-ground colour
	# (with its pale-sand compensation); a sand variant on
	# another chip keeps that chip's own sampled colour.
	var idx := y * _map_w + x
	if idx >= 0 and idx < _chip_id_grid.size() \
			and int(_chip_id_grid[idx]) == 0:
		return _ordinary_ground_color(x, y)
	return _pal(x, y, Color(0.86, 0.76, 0.55))


func _ordinary_ground_color(x: int, y: int) -> Color:
	# Ordinary (space) ground is chip 0 of this sheet, sampled
	# as-is: pale dirt on Base, black starfield on Astral01,
	# grey on cyber, white on 2syoku.  Forcing light brown
	# (and the sheet hue tint) made Astral01 ground purple
	# and every non-base sheet the same dirt (2026-12-23).
	var idx := y * _map_w + x
	var pal: Dictionary = _space_pal_entry
	if idx < _cell_palette_grid.size() and _cell_palette_grid[idx] is Dictionary:
		pal = (_cell_palette_grid[idx] as Dictionary).get("0", pal)
	if pal.is_empty():
		return Color(0.62, 0.48, 0.34)
	# No pale-sand compensation: lifting/warming chip 0 made
	# default ground render (253,240,190) against the BMP's
	# masked mean (209,204,152) -- clipped cream instead of
	# the pale yellow-green dirt in the chip (2026-12-23
	# report).  With neutral ambient/fill the sampled colour
	# itself keeps red above green on Base/default sand.
	return _pal_entry(pal, Color(0.62, 0.48, 0.34), 0, 1.0)


func _space_ground_cell(p: Vector3, x: int, y: int) -> void:
	# Render exactly like the space terrain of this mapset.
	# Barriers (.. / !! / a / ** antimagic) are blank in 2D and
	# the storehouse (ss) uses the space chip, so in 3D they must
	# be indistinguishable from plain ground: no pane, no posts,
	# no chest, no colour clue (user principle 2026-12-22: do not
	# break what the original PHI keeps indistinguishable).
	var space_part := _space_part
	var space_pal: Dictionary = _space_pal_entry
	var sidx := y * _map_w + x
	if sidx < _cell_space_part_grid.size():
		space_part = String(_cell_space_part_grid[sidx])
	if sidx < _cell_palette_grid.size() and _cell_palette_grid[sidx] is Dictionary:
		space_pal = (_cell_palette_grid[sidx] as Dictionary).get("0", space_pal)
	match space_part:
		"cobble":
			_terrain_tile(p, x, y, _ordinary_ground_color(x, y)
				if String(_mapset_style(_cell_sheet_at(x, y))["style"]) != "dungeon" else _pal_entry(space_pal,
				Color(0.50, 0.51, 0.56)))
		"floor_stone":
			_terrain_tile(p, x, y, _ordinary_ground_color(x, y))
		"snow":
			_terrain_tile(p, x, y, _pal_entry(space_pal,
				Color(0.92, 0.94, 0.97)))
		"sand":
			_terrain_tile(p, x, y, _pal_entry(space_pal,
				Color(0.86, 0.76, 0.55)))
		_:
			_terrain_tile(p, x, y, _ordinary_ground_color(x, y))


func _underlay_color(x: int, y: int) -> Color:
	if bool(get_meta("chip_preview", false)):
		# Chip confirmation: every chip's background in the BMP
		# is that sheet's chip 0 ground (white snow on defsnow2,
		# sand on Desert, cracked tan on Desolate, grey on
		# cyber).  Neighbour-majority underlay turned the whole
		# top row grey/brown because walls and plates outvoted
		# the ground (2026-12-23 live reports: snow grey,
		# desert brown, wasteland dark).
		return _ordinary_ground_color(x, y)
	# Underlay for standing parts (tree/rock/bars/sign/...): in
	# every BMP the chip's background is the same ground as the
	# surrounding map, so the cell under a standing part must be
	# that ground's own sampled colour, never a generic brown/
	# green square (2026-12-23 live report: tree and rock cells
	# showed brown patches on green ground).  Take the dominant
	# neighbouring ground part and sample ITS chip colour.
	var counts := {}
	var sample_at := {}
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var nx := x + dx
			var ny := y + dy
			var np := _part_at(nx, ny)
			var key := ""
			match np:
				"water", "deep_water", "water_edge": key = "water"
				"plate", "cobble", "floor_stone", "stone_floor", \
						"wall", "metal_wall", "door", "locked_door", \
						"window": key = "stone"
				"grass", "flower_grass": key = "grass"
				"snow": key = "snow"
				"sand": key = "sand"
				"dirt", "space", "tree", "rock", "bars", "signpost": key = "ordinary"
			if key != "":
				counts[key] = int(counts.get(key, 0)) + 1
				if not sample_at.has(key):
					sample_at[key] = Vector2i(nx, ny)
	var best := "ordinary"
	var best_n := 0
	for k in counts:
		if int(counts[k]) > best_n:
			best_n = int(counts[k])
			best = String(k)
	var at: Vector2i = sample_at.get(best, Vector2i(x, y))
	match best:
		"water": return _pal(at.x, at.y, Color(0.10, 0.28, 0.48), 0, 1.0)
		"stone": return _pal(at.x, at.y, Color(0.52, 0.52, 0.55), 0, 1.0)
		"grass": return _pal(at.x, at.y, Color(0.30, 0.48, 0.26), 0, 1.0)
		"snow": return _pal(at.x, at.y, Color(0.90, 0.92, 0.96), 0, 1.0)
		"sand": return _sand_color(at.x, at.y)
	return _ordinary_ground_color(x, y)


func _void_mat() -> Material:
	# Shared material for out-of-view cells, in the style the
	# user picked in the display menu (2026-12-26 trial):
	#   black: pure black (the original, NeoPHI's black square)
	#   trans: translucent black, the board base shows through
	#   hatch: black / grey checker mesh (amigake)
	#   hatchtrans: the same checker, translucent (the
	#     default since v0.1.104, user decision 2026-12-26:
	#     "網掛け半透明の合わせ技")
	# Unshaded and fog-free so lighting / fog cannot lift it,
	# double-sided so the top-down Eagle Eye shot keeps it.
	# The crossfade multiplies alpha on top of either form
	# (_set_alpha duplicates StandardMaterial3D, and uses
	# per-instance transparency for the hatch shader).
	var key := "__void_" + _void_style
	if not _mats.has(key):
		if _void_style in ["hatch", "hatchtrans"]:
			var sh := Shader.new()
			var alpha_line := "  ALPHA = 0.35;\n" \
				if _void_style == "hatchtrans" else ""
			var depth_mode := ", depth_prepass_alpha" \
				if _void_style == "hatchtrans" else ""
			sh.code = "shader_type spatial;\n" \
				+ "render_mode unshaded, cull_disabled, fog_disabled, blend_mix" + depth_mode + ";\n" \
				+ "varying vec3 wp;\n" \
				+ "void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }\n" \
				+ "void fragment() {\n" \
				+ "  vec2 g = abs(NORMAL.y) > 0.5 ? wp.xz : wp.xy;\n" \
				+ "  float c = mod(floor(g.x * 8.0) + floor(g.y * 8.0), 2.0);\n" \
				+ "  ALBEDO = mix(vec3(0.0), vec3(0.38), c);\n" \
				+ alpha_line \
				+ "}\n"
			var smat := ShaderMaterial.new()
			smat.shader = sh
			_mats[key] = smat
		else:
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.disable_fog = true
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			if _void_style == "trans":
				mat.albedo_color = Color(0, 0, 0, 0.50)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			else:
				mat.albedo_color = Color.BLACK
			_mats[key] = mat
	return _mats[key]


func _set_void_style(style: String) -> void:
	if not (style in ["black", "trans", "hatch", "hatchtrans"]):
		return
	_void_style = style
	_board_sig = ""
	_log("視界外の表示: " + {"black": "黒", "trans": "透過黒",
		"hatch": "網掛け（黒と灰色）",
		"hatchtrans": "網掛け半透明（黒と灰色）"}[style])
	_save_config()
	_refresh_menu_checks()


func _invisible_cell(p: Vector3, x: int, y: int) -> void:
	# Out-of-view '?' cell: a black sheet following the same
	# continuous height field as the terrain tiles
	# (_terrain_h_smooth, with '?' heights diffused from the
	# visible neighbours), not a flat box.  The old flat slab
	# (top at +0.12, vertical sides) still read as a hole / black
	# band in undulating grass (2026-12-25 live image): wherever
	# the grass surface was above or below +0.12 a step and a
	# pure-black side face showed.  A sheet on the shared field
	# meets the neighbouring ground exactly at the shared edge,
	# so the black is flush like NeoPHI's black square, at any
	# camera angle and on the trailing ring alike.
	var n := 6
	var verts: Array = []
	for j in n + 1:
		for i in n + 1:
			var fx := -0.5 + float(i) / float(n)
			var fz := -0.5 + float(j) / float(n)
			verts.append(Vector3(fx,
				_terrain_h_smooth(float(x) + fx, float(y) + fz) + 0.001,
				fz))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			for idx in [a, a + n + 2, a + 1, a, a + n + 1, a + n + 2]:
				st.set_normal(Vector3.UP)
				st.add_vertex(verts[idx])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = p
	mi.material_override = _void_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_fade", true)
	add_child(mi)
	# Skirt underneath, like the terrain slab: fills the step
	# where the black meets lowered water / a cliff / the board
	# edge, top just below the sheet's lowest corner so it never
	# pokes through the sheet or shows a side against flush
	# ground.
	var corner_low := _terrain_h_at(x, y)
	for cfx in [-0.5, 0.5]:
		for cfz in [-0.5, 0.5]:
			corner_low = minf(corner_low,
				_terrain_h_smooth(float(x) + cfx, float(y) + cfz))
	var skirt := _box(self, p + Vector3(0, corner_low - 0.265, 0),
		Vector3(1.0, 0.52, 1.0), Color.BLACK)
	skirt.material_override = _void_mat()
	if _void_style in ["trans", "hatchtrans"]:
		# Translucent pattern: no opaque skirt under the
		# sheet, or two alpha layers stack back to black.
		# The dark-navy board base shows through instead.
		skirt.visible = false
	skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skirt.set_meta("no_fade", true)


func _build_cell(x: int, y: int, _opts: Dictionary) -> void:
	var cidx0 := y * _map_w + x
	_ctx_profile = _cell_profile_grid[cidx0] \
		if cidx0 < _cell_profile_grid.size() else _board_profile
	var part := _part_at(x, y)
	var p := _cell_pos(x, y)
	if not (part in ["grass", "flower_grass", "dirt", "sand",
			"cobble", "floor_stone", "snow", "mist_floor", "tree",
			"rock", "fence", "signpost", "crate", "stairs",
			"stairs_up", "stairs_down", "storehouse",
			"barrier_monster", "barrier_intelligent",
			"barrier_astral", "antimagic", "water", "deep_water",
			"invisible"]):
		# Floor height follows terrain undulation: ground-tile
		# floors/walls/plates/circles were built at y=0 while
		# the terrain sheet undulated around them
		# (2026-12-23 live report).
		p.y += _terrain_h_at(x, y)
	if part in ["bridge"]:
		# Every model carries a part below the ground plane
		# (2026-12-23 user instruction): bridge planks get
		# thick beams reaching below ground level, same wood.
		for dz in [-0.375, -0.125, 0.125, 0.375]:
			_no_fade(_box(self, p + Vector3(0, -0.12, dz),
				Vector3(1.02, 0.36, 0.22), Color(0.55, 0.41, 0.26)))
	match part:
		"grass":
			_terrain_tile(p, x, y, _pal(x, y, Color(0.26, 0.56, 0.25), 0, 1.0), true)
			if _hash2(x, y, 11) % 3 == 0:
				_grass_tuft(p + Vector3(0, _terrain_h_at(x, y), 0), x, y)
		"flower_grass":
			_terrain_tile(p, x, y, _pal(x, y, Color(0.26, 0.56, 0.25), 0, 1.0), true)
			_flowers(p + Vector3(0, _terrain_h_at(x, y), 0), x, y)
		"dirt":
			_terrain_tile(p, x, y, _ordinary_ground_color(x, y))
		"sand":
			_terrain_tile(p, x, y, _sand_color(x, y))
		"cobble":
			_terrain_tile(p, x, y, _pal(x, y, Color(0.50, 0.51, 0.56)))
		"stone_floor":
			_no_fade(_box(self, p + Vector3(0, 0.225, 0), Vector3(1.0, 0.45, 1.0),
				_vary(Color(0.62, 0.60, 0.58), x, y, 0.05)))
			_no_fade(_box(self, p + Vector3(0, 0.465, 0), Vector3(1.0, 0.03, 1.0),
				_vary(Color(0.66, 0.64, 0.62), x, y, 0.04)))
		"water", "deep_water":
			# Deep water (^) must look exactly like plain water (_),
			# with no depth or colour clue (user decision
			# 2026-12-22): same geometry, same height, and the
			# plain water chip's palette for both. The surface sits
			# a little below the surrounding ground (top at WATER_Y
			# against ground top 0), with a wet bank strip where
			# the water meets land.
			_water_surface(p, x, y, true)
		"wall", "metal_wall", "door", "locked_door", "secret_door_metal", \
				"secret_door_brick", "door_open", "window_wall":
			_terrain_tile(p, x, y, _underlay_color(x, y))
			_wall_cell(p, x, y, part)
		"tree":
			var base: float = _ground_h[y * _map_w + x]
			if base > 0.0:
				_box(self, p + Vector3(0, 0.225, 0), Vector3(1.0, 0.45, 1.0), Color(0.62, 0.60, 0.58))
			else:
				_terrain_tile(p, x, y, _underlay_color(x, y))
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
				_terrain_tile(p, x, y, _underlay_color(x, y))
				_rock_wall_cell(p, x, y, "cliff")
			else:
				_terrain_tile(p, x, y, _underlay_color(x, y))
				_rock(p + Vector3(0, _terrain_h_at(x, y), 0), x, y)
		"fence":
			_terrain_tile(p, x, y, _underlay_color(x, y))
			_fence(p + Vector3(0, _terrain_h_at(x, y), 0), x, y)
		"bridge":
			_bridge_cell(p, x, y)
		"stairs", "stairs_up", "stairs_down":
			_terrain_tile(p, x, y, _ordinary_ground_color(x, y))
			var sdir := "down" if part == "stairs_down" else "up"
			var sdidx := y * _map_w + x
			if sdidx < _stairs_dir_grid.size() and String(_stairs_dir_grid[sdidx]) != "":
				sdir = String(_stairs_dir_grid[sdidx])
			_stairs(p, sdir)
		"well":
			_terrain_tile(p, x, y, _underlay_color(x, y))
			_well(p)
		"lamp":
			_terrain_tile(p, x, y, _underlay_color(x, y))
			_lamp(p)
		"signpost":
			_terrain_tile(p, x, y, _ordinary_ground_color(x, y))
			_signpost(p + Vector3(0, _terrain_h_at(x, y), 0), x, y)
		"crate":
			_terrain_tile(p, x, y, _ordinary_ground_color(x, y))
			_crate(p + Vector3(0, _terrain_h_at(x, y), 0))
		"wood_floor":
			_no_fade(_box(self, p + Vector3(0, -0.25, 0), Vector3(1.0, 0.5, 1.0),
				_vary(_pal(x, y, Color(0.68, 0.52, 0.34)), x, y, 0.05)))
			# Plank seams + grain, in the chip's dark tone.
			for dz in [-0.25, 0.25]:
				_no_fade(_box(self, p + Vector3(0, 0.005, dz), Vector3(1.0, 0.02, 0.045),
					_pal(x, y, Color(0.55, 0.41, 0.26), -1)))
			_no_fade(_box(self, p + Vector3(0.18, 0.005, -0.16), Vector3(0.5, 0.015, 0.03),
				_pal(x, y, Color(0.60, 0.45, 0.28), -1)))
			var frng := RandomNumberGenerator.new()
			frng.seed = _hash2(x, y, 149)
			for i in 3:
				_no_fade(_box(self, p + Vector3(frng.randf_range(-0.25, 0.25), 0.006,
					frng.randf_range(-0.4, 0.4)),
					Vector3(frng.randf_range(0.25, 0.55), 0.012, 0.025),
					_pal(x, y, Color(0.58, 0.43, 0.27), -1)))
			if _hash2(x, y, 151) % 3 == 0:
				_no_fade(_cylinder(self, p + Vector3(frng.randf_range(-0.3, 0.3), 0.008,
					frng.randf_range(-0.3, 0.3)), 0.045, 0.014,
					_pal(x, y, Color(0.45, 0.32, 0.20), -1)))
		"floor_stone":
			_terrain_tile(p, x, y, _ordinary_ground_color(x, y))
		"snow":
			_terrain_tile(p, x, y, _pal(x, y, Color(0.92, 0.94, 0.97)))
		"mist_floor":
			_terrain_tile(p, x, y, _pal(x, y, Color(0.55, 0.58, 0.62)))
		"rock_wall", "cliff":
			_terrain_tile(p, x, y, _underlay_color(x, y))
			_rock_wall_cell(p, x, y, part)
		"glass_wall":
			_terrain_tile(p, x, y, _underlay_color(x, y))
			_glass_wall_cell(p, x, y)
		"bars":
			_ground_tile(p, _vary(_underlay_color(x, y), x, y, 0.05))
			_bars_cell(p, x, y)
		"sky_void":
			# Open sky beside a floating platform: a low cloud
			# surface in the chip's sky colour, nothing standing.
			var sky_col := _pal(x, y, Color(0.45, 0.65, 0.95), 0, 1.0)
			# Saturated sky blue has low linear luminance
			# (Stairs_Heaven chip 9 measured 0.342) and was
			# falling into the black-void branch, sinking
			# out of sight -- that is why it did not look
			# like sky at all (2026-12-23 live report).
			var bright_sky := sky_col.get_luminance() > 0.12 \
				or sky_col.b > sky_col.r + 0.20
			if bright_sky:
				# A pale sampled chip read as an ice plate, not sky
				# (2026-12-23 live report, Stairs_Heaven).  Force a
				# saturated sky blue and drop it well below the
				# platform so the depth reads as open air.
				sky_col = sky_col.lerp(Color(0.16, 0.48, 0.96), 0.78)
			var cloud := _box(self, p + Vector3(0, -0.10 if bright_sky else -0.42, 0),
				Vector3(1.0, 0.10 if bright_sky else 0.24, 1.0), sky_col,
				0.35 if bright_sky else 0.0)
			cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cloud.set_meta("no_fade", true)
			# Floating city: photoreal cloud layer below the
			# platform.  Hard white ellipsoid puffs read as anime
			# clouds / snow patches (2026-12-23 live report), so
			# the sky surface itself carries soft FBM cloud
			# density with blue-grey shadowed bellies, wispy
			# alpha edges and a slow drift -- no solid blobs.
			if bright_sky:
				cloud.position.y = p.y - 0.16
				cloud.material_override = _cloud_mat(sky_col)
			else:
				# The black chip with round dots IS the sky
				# (2026-12-23 live report): open void below the
				# platform, black-blue, with clear round circles
				# (stars/planets) as drawn, not a ground plate
				# with tiny speckles.
				# Never pure black: black alone reads as mere
				# darkness, not sky (2026-12-23 live report).
				cloud.material_override = _mat(
					sky_col.lerp(Color(0.07, 0.14, 0.38), 0.85), 0.30)
				cloud.position.y -= 0.45
				var star := _pal_accent(x, y, Color(0.55, 0.75, 1.0))
				var pale := star.lerp(Color(1, 1, 1), 0.65)
				for si in 4:
					var sh1 := float(_hash2(x * 7 + si * 3, y * 11, 211) % 100) / 100.0
					var sh2 := float(_hash2(x * 13, y * 7 + si * 5, 223) % 100) / 100.0
					var rr := 0.07 + 0.035 * float((si + x + y) % 3)
					var disc := _cylinder(self, p + Vector3(
						-0.40 + sh1 * 0.80, -0.72 - 0.05 * float(si % 2),
						-0.40 + sh2 * 0.80), rr, 0.02,
						pale if si % 2 == 0 else star, 0.8)
					disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					disc.set_meta("no_fade", true)
				for si in 6:
					var sh1 := float(_hash2(x * 17 + si, y * 19, 227) % 100) / 100.0
					var sh2 := float(_hash2(x * 23, y * 29 + si, 229) % 100) / 100.0
					_sphere(self, p + Vector3(-0.45 + sh1 * 0.90, -0.78,
						-0.45 + sh2 * 0.90), 0.028, pale, Vector3(1, 0.4, 1), 0.9)
		"plate":
			# Pressure plate (o): a square plate set flush into the
			# ground, no seam around it (user decision 2026-12-22).
			# Only a shallow inset groove marks it as steppable.
			_ground_tile(p, _vary(_underlay_color(x, y), x, y, 0.04))
			var plate_col := _pal(x, y, Color(0.68, 0.64, 0.58))
			# Slightly raised stone slab embedded in the ground
			# (2026-12-25 user proposal): top at +0.055 so the
			# slab side reads, feet sink only a little.
			_no_fade(_box(self, p + Vector3(0, -0.17, 0), Vector3(1.0, 0.45, 1.0),
				plate_col))
			# Fine face pattern like the wall tiles (2026-12-25
			# user request): 4x4 inset panels with per-panel
			# tone, aligned on the cell grid so a plate field
			# reads as one continuous patterned floor.  The
			# outer-edge groove below still marks the region.
			var plate_pieces: Array = []
			for r in 4:
				for ci in 4:
					var phv := float(_hash2((x + _origin.x) * 5 + ci,
						(y + _origin.y) * 7 + r, 107) % 100) / 100.0
					plate_pieces.append([
						Vector3(-0.375 + float(ci) * 0.25, 0.002,
							-0.375 + float(r) * 0.25),
						Vector3(0.222, 0.008, 0.222),
						plate_col.lightened(phv * 0.18 - 0.06)])
			_flat_merged(p, 0.055, plate_pieces)
			# Groove only on the outer edge of a plate region, so a
			# run of plates is one flush square field with no seams
			# between cells.
			var groove := _pal(x, y, Color(0.42, 0.40, 0.38), -1)
			for d_v in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				var d: Vector2i = d_v
				if _part_at(x + d.x, y + d.y) == "plate":
					continue
				_no_fade(_box(self, p + Vector3(d.x * 0.38, 0.064, d.y * 0.38),
					Vector3(0.80 if d.y != 0 else 0.04, 0.008,
						0.04 if d.y != 0 else 0.80), groove))
		"water_edge":
			# Water-edge chips 24-30 are not recoloured water:
			# each carries its own shore bank shape (side by
			# sheet index), reproduced as geometry.
			_water_surface(p, x, y, false)
			var bank := _pal(x, y, Color(0.45, 0.36, 0.24), -1, 1.0)
			var side := x % 4
			if side == 0:
				_box(self, p + Vector3(0, -0.02, -0.38), Vector3(1.0, 0.20, 0.24), bank)
			elif side == 1:
				_box(self, p + Vector3(0, -0.02, 0.38), Vector3(1.0, 0.20, 0.24), bank)
			elif side == 2:
				_box(self, p + Vector3(-0.38, -0.02, 0), Vector3(0.24, 0.20, 1.0), bank)
			else:
				_box(self, p + Vector3(0.38, -0.02, 0), Vector3(0.24, 0.20, 1.0), bank)
		"lava":
			_lava_cell(p, x, y)
		"magic_circle":
			# Chip 17: glowing magic circle flat on plaza stone.
			_ground_tile(p, _vary(_ordinary_ground_color(x, y), x, y, 0.05))
			var holder := Node3D.new()
			holder.position = p
			add_child(holder)
			var mc_sheet := String(_cell_sheet_grid[y * _map_w + x]) \
				if y * _map_w + x < _cell_sheet_grid.size() else ""
			var mc_shape := "hex"
			if mc_sheet in ["astral01", "universe01", "universe02"]:
				mc_shape = "pent"
			elif mc_sheet in ["default", "default2", "default3", "defsnow1",
					"defsnow2", "dungeon", "greenland", "kaitei", "library",
					"nightmare", "obsolete", "panorama", "phantom", "sakura",
					"sandland", "ship", "shiro2", "sky1", "sky2", "sky3",
					"snowland", "tbase", "twilight", "volcano", "2syoku"]:
				mc_shape = "tri"
			_obj_magic_circle(holder,
				_pal_accent(x, y, Color(0.55, 0.75, 1.0)), mc_shape)
		"circle", "circle_locked":
			_ground_tile(p, _vary(_ordinary_ground_color(x, y), x, y, 0.05))
			_circle_cell(p, x, y, part == "circle_locked")
		"orb_marker":
			_ground_tile(p, _vary(_ordinary_ground_color(x, y), x, y, 0.05))
			var orb_col := _pal_accent(x, y, Color(0.85, 0.20, 0.20))
			_cylinder(self, p + Vector3(0, 0.05, 0), 0.16, 0.10,
				_pal(x, y, Color(0.40, 0.30, 0.20), -1, 1.0))
			_sphere(self, p + Vector3(0, 0.26, 0), 0.17, orb_col,
				Vector3.ONE, 0.55)
		"storehouse":
			_space_ground_cell(p, x, y)
			if bool(get_meta("chip_preview", false)):
				_preview_marker(p, Color(0.85, 0.65, 0.25, 0.45))
		"mist":
			_ground_tile(p, _vary(_ordinary_ground_color(x, y), x, y, 0.05))
			_mist_cell(p, x, y)
		"barrier_monster", "barrier_intelligent", "barrier_astral", \
				"antimagic":
			_space_ground_cell(p, x, y)
			if bool(get_meta("chip_preview", false)):
				_preview_marker(p, Color(0.55, 0.75, 1.0, 0.40))
		"invisible":
			# Unknown / '?' cells are outside the visible area and
			# are black in NeoPHI.  Tinting them from neighbouring
			# ground made a huge olive-green plane beside the map
			# (2026-12-23 live report: the invisible range is not
			# black).  Use a flush, unshaded pure-black slab so
			# lighting, fog colour and ground colour cannot lift
			# or tint it; no terrain, checker, AO or green.
			if bool(get_meta("chip_preview", false)):
				_space_ground_cell(p, x, y)
			else:
				_invisible_cell(p, x, y)
			if bool(get_meta("chip_preview", false)):
				_preview_marker(p, Color(0.9, 0.9, 0.95, 0.35))
		"bed", \
			"stool", \
			"carpet", \
			"cross_plate", \
			"pond", \
			"explosion", \
			"vortex", \
			"shelf", \
			"rail_fence", \
			"chain_fence", \
			"lamp_post", \
			"fountain", \
			"gravestone", \
			"hedge", \
			"statue", \
			"flowerbed", \
			"bamboo", \
			"cactus", \
			"coral", \
			"mushroom", \
			"potted", \
			"pillar", \
			"dead_tree", \
			"flame", \
			"console", \
			"machine", \
			"planet", \
			"barrel", \
			"fire", \
			"cabinet", \
			"crystal", \
			"stone_lantern", \
			"painting", \
			"skull_torch", "skull_stone", \
			"tower", \
			"house_mini", \
			"plaque", \
			"device", \
			"panel_wall", \
			"brick_block", \
			"cobble_block", \
			"window_block", \
			"white_wall", \
			"wood_wall", \
			"lattice", \
			"pipes", \
			"posts", \
			"cage", \
			"cauldron", \
			"sofa", \
			"snow_mound", \
			"stump", \
			"bush", \
			"twin_tree", \
			"mountain", \
			"space_flag", \
			"seaweed", \
			"checker_floor", "book", "clock", "urn", "candles", \
				"tall_grass", "village", "pool", "water_ornament", \
				"credit", "arch_door", "shutter", "fence_wood", \
				"sign_electronic", "window_round", "bone", "gems", \
				"wave", "table_top", "forest", "conifer", "round_tree", \
				"sand", "unknown_black", "cube_lamp", "teleport_pad", "wall_monitor", "anemone", "tank_monitor", "capsule_tank", "ladder_shelf", "wall_seal", "red_door", "bollard", "book_stand", "stone_steps":
			_variant_cell(p, x, y, part)
		_:
			_terrain_tile(p, x, y, _underlay_color(x, y))
	# Cheap AO: a soft dark strip where open ground meets a wall,
	# so buildings sit on the ground instead of floating on it.
	if not (part in WALL_PARTS) and not (part in ["water", "deep_water", "invisible"]):
		for d_v in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var d: Vector2i = d_v
			if _part_at(x + d.x, y + d.y) in WALL_PARTS:
				var strip := _no_fade(_box(self,
					p + Vector3(d.x * 0.43, 0.02, d.y * 0.43),
					Vector3(0.14 if d.x != 0 else 1.0, 0.012,
						0.14 if d.y != 0 else 1.0),
					Color(0.05, 0.05, 0.06, 0.15))) as MeshInstance3D
				strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ctx_profile = {}



func _variant_cell(p: Vector3, x: int, y: int, part: String) -> void:
	# One-cell replacements for sheets whose chip is a different
	# thing from the base terrain (viewed per chip index across
	# all sheets).  Colours always come from this cell's own chip
	# palette, so the design follows the sheet.
	var base := _pal(x, y, Color(0.55, 0.50, 0.45), 0, 1.0)
	var dark := _pal(x, y, Color(0.35, 0.30, 0.26), -1, 1.0)
	var light := _pal(x, y, Color(0.80, 0.76, 0.70), 1, 1.0)
	var acc := _pal_accent(x, y, Color(0.85, 0.25, 0.20))
	if part == "rail_fence" and not bool(get_meta("chip_preview", false)):
		# Behind/through the fence is just the surrounding
		# ground (2026-12-23 live report), so the cell floor
		# takes the neighbouring ground colour, not a plate.
		_ground_tile(p, _vary(_underlay_color(x, y), x, y, 0.04))
	else:
		_ground_tile(p, _vary(_ordinary_ground_color(x, y), x, y, 0.04))
	match part:
		"bed":
			_box(self, p + Vector3(0, 0.16, 0), Vector3(0.86, 0.32, 0.96), dark)
			_box(self, p + Vector3(0, 0.36, 0.10), Vector3(0.78, 0.14, 0.72), base)
			# Pillow is white (user instruction 2026-12-25):
			# the chip's light tone made it red on Mansion beds.
			_box(self, p + Vector3(0, 0.40, -0.34), Vector3(0.62, 0.16, 0.26), Color(0.97, 0.96, 0.94))
			_box(self, p + Vector3(0, 0.55, -0.46), Vector3(0.88, 0.70, 0.08), dark)
		"stool":
			_cylinder(self, p + Vector3(0, 0.34, 0), 0.30, 0.10, base)
			for sx in [-0.20, 0.20]:
				for sz in [-0.20, 0.20]:
					_box(self, p + Vector3(sx, 0.15, sz), Vector3(0.07, 0.30, 0.07), dark)
		"stone_steps":
			# Stairs_Heaven chip 5 viewed: stone-paved steps,
			# not a checkerboard.
			for i in 4:
				var sz2 := 0.36 - float(i) * 0.24
				var sh := 0.14 + float(i) * 0.15
				_box(self, p + Vector3(0, sh * 0.5, sz2),
					Vector3(0.96, sh, 0.26), base if i % 2 == 0 else light)
				for jx in [-0.24, 0.0, 0.24]:
					_box(self, p + Vector3(jx, sh + 0.006, sz2),
						Vector3(0.03, 0.012, 0.24), dark)
		"checker_floor":
			for cx4 in 4:
				for cz4 in 4:
					_no_fade(_box(self, p + Vector3(-0.375 + float(cx4) * 0.25,
						0.03, -0.375 + float(cz4) * 0.25),
						Vector3(0.25, 0.06, 0.25),
						light if (cx4 + cz4) % 2 == 0 else dark))
		"carpet":
			# Patterned indoor carpet (Mansion): muted toward
			# its mean tone -- saturated accent layers read far
			# redder than the chip (2026-12-23 live report).
			var mute := func(c: Color) -> Color:
				var lum := c.get_luminance()
				return c.lerp(Color(lum, lum, lum), 0.38)
			_no_fade(_box(self, p + Vector3(0, 0.02, 0), Vector3(0.96, 0.04, 0.96), mute.call(base)))
			_no_fade(_box(self, p + Vector3(0, 0.045, 0), Vector3(0.72, 0.02, 0.72), mute.call(light)))
			_no_fade(_box(self, p + Vector3(0, 0.06, 0), Vector3(0.44, 0.02, 0.44), mute.call(dark)))
			_no_fade(_cylinder(self, p + Vector3(0, 0.075, 0), 0.16, 0.02, mute.call(acc)))
		"cross_plate":
			_no_fade(_box(self, p + Vector3(0, 0.02, 0), Vector3(0.96, 0.04, 0.96), dark))
			_no_fade(_box(self, p + Vector3(0, 0.05, 0), Vector3(0.26, 0.03, 0.72), light))
			_no_fade(_box(self, p + Vector3(0, 0.05, 0), Vector3(0.72, 0.03, 0.26), light))
		"pond":
			_cylinder(self, p + Vector3(0, 0.03, 0), 0.44, 0.06, base)
			_cylinder(self, p + Vector3(0, 0.07, 0), 0.34, 0.03, light)
		"explosion", "fire", "flame":
			# Flame, not a mountain (Gehenna chips 3 blue /
			# 6 orange viewed): a cluster of licking tongues --
			# stretched emissive teardrops of uneven height,
			# saturated outer colour, pale core -- never one
			# smooth cone.
			var tongues := [[0.0, 0.0, 1.05, 0.30], [0.22, 0.10, 0.78, 0.22],
				[-0.24, 0.06, 0.86, 0.23], [0.12, -0.20, 0.66, 0.19],
				[-0.14, -0.18, 0.58, 0.17], [0.30, -0.12, 0.52, 0.15],
				[-0.32, -0.10, 0.48, 0.14]]
			for ti in tongues.size():
				var t: Array = tongues[ti]
				var th := float(t[2])
				var tr := float(t[3])
				var tcol: Color = acc if ti % 3 == 0 else base
				_sphere(self, p + Vector3(float(t[0]), th * 0.42, float(t[1])),
					tr, tcol, Vector3(0.72, th / (tr * 1.45), 0.72), 0.85)
				_cone(self, p + Vector3(float(t[0]) * 1.15, th * 0.92, float(t[1])),
					tr * 0.55, th * 0.42, tcol, 0.85)
			_sphere(self, p + Vector3(0, 0.30, 0.05), 0.20,
				light.lightened(0.35), Vector3(0.75, 1.7, 0.75), 1.0)
			_sphere(self, p + Vector3(0.05, 0.16, 0.08), 0.13,
				Color(1.0, 0.98, 0.92), Vector3(0.8, 1.5, 0.8), 1.0)
		"vortex":
			for i in 3:
				_cylinder(self, p + Vector3(0, 0.05 + i * 0.10, 0),
					0.44 - i * 0.11, 0.08, base if i % 2 == 0 else light)
		"shelf", "cabinet":
			_box(self, p + Vector3(0, 0.75, -0.30), Vector3(0.94, 1.50, 0.34), dark)
			for i in 3:
				var yy := 0.35 + i * 0.42
				_box(self, p + Vector3(0, yy, -0.10), Vector3(0.86, 0.06, 0.30), base)
				for j in 4:
					_box(self, p + Vector3(-0.32 + j * 0.21, yy + 0.16, -0.12),
						Vector3(0.15, 0.26, 0.20), light if (i + j) % 2 == 0 else acc)
		"rail_fence":
			_rail_fence_cell(p, x, y)
		"chain_fence":
			for sx in [-0.42, 0.42]:
				_cylinder(self, p + Vector3(sx, 0.45, 0), 0.07, 0.90, dark)
				_sphere(self, p + Vector3(sx, 0.94, 0), 0.10, light)
			for i in 5:
				var fx := -0.34 + i * 0.17
				var sag := 0.72 - 0.16 * (1.0 - pow(absf(fx) / 0.42, 2.0))
				_sphere(self, p + Vector3(fx, sag, 0), 0.045, base)
		"lamp_post":
			_cylinder(self, p + Vector3(0, 0.65, 0), 0.05, 1.30, dark)
			_sphere(self, p + Vector3(0, 1.42, 0), 0.20, light, Vector3.ONE, 0.7)
			_cone(self, p + Vector3(0, 1.66, 0), 0.26, 0.22, base)
		"fountain":
			_cylinder(self, p + Vector3(0, 0.18, 0), 0.46, 0.36, base)
			_cylinder(self, p + Vector3(0, 0.38, 0), 0.38, 0.05, light)
			_cylinder(self, p + Vector3(0, 0.62, 0), 0.10, 0.55, dark)
			_sphere(self, p + Vector3(0, 0.98, 0), 0.20, light, Vector3(1, 0.55, 1))
		"gravestone":
			_box(self, p + Vector3(0, 0.42, -0.10), Vector3(0.52, 0.84, 0.14), base)
			_cylinder(self, p + Vector3(0, 0.84, -0.10), 0.26, 0.14, base)
			_box(self, p + Vector3(0, 0.08, 0.12), Vector3(0.70, 0.16, 0.55), dark)
		"hedge":
			# Trimmed hedge wall: a squared body filling the
			# cell (below ground too) with leaf blobs on top
			# and faces, not a round dome (2026-12-23 report:
			# wall shapes were wrong).
			_box(self, p + Vector3(0, 0.42, 0), Vector3(1.0, 1.04, 1.0), base)
			for hi in 9:
				var hx := -0.34 + float(hi % 3) * 0.34
				var hz := -0.34 + float(hi / 3) * 0.34
				_sphere(self, p + Vector3(hx, 0.96, hz), 0.21,
					light if hi % 2 == 0 else base, Vector3(1, 0.62, 1), 0.0, true)
			for hi2 in 6:
				var hx2 := -0.36 + float(hi2 % 3) * 0.36
				var hy2 := 0.34 + float(hi2 / 3) * 0.38
				_sphere(self, p + Vector3(hx2, hy2, 0.48), 0.17,
					dark if hi2 % 2 == 0 else light, Vector3(1, 1, 0.55), 0.0, true)
		"bush":
			_sphere(self, p + Vector3(0, 0.48, 0), 0.50, base, Vector3(1.05, 0.95, 1.05), 0.0, true)
			_sphere(self, p + Vector3(-0.28, 0.34, 0.22), 0.34, dark, Vector3.ONE, 0.0, true)
			_sphere(self, p + Vector3(0.30, 0.38, -0.20), 0.36, light, Vector3.ONE, 0.0, true)
		"statue":
			_box(self, p + Vector3(0, 0.22, 0), Vector3(0.62, 0.44, 0.62), dark)
			_cylinder(self, p + Vector3(0, 0.85, 0), 0.20, 0.85, base)
			_sphere(self, p + Vector3(0, 1.45, 0), 0.22, light)
		"flowerbed":
			_box(self, p + Vector3(0, 0.14, 0), Vector3(0.92, 0.28, 0.92), dark)
			_sphere(self, p + Vector3(0, 0.36, 0), 0.44, base, Vector3(1.05, 0.55, 1.05), 0.0, true)
			for i in 6:
				var a := i * 1.05
				_sphere(self, p + Vector3(cos(a) * 0.28, 0.52, sin(a) * 0.28), 0.09, acc)
		"bamboo":
			for i in 5:
				var bx := -0.34 + i * 0.17
				_cylinder(self, p + Vector3(bx, 0.75, (i % 2) * 0.14 - 0.07), 0.055, 1.50, base)
				_sphere(self, p + Vector3(bx, 1.55, 0), 0.13, light, Vector3(1.4, 0.5, 1.0), 0.0, true)
		"cactus":
			_cylinder(self, p + Vector3(0, 0.62, 0), 0.20, 1.24, base)
			_sphere(self, p + Vector3(0, 1.26, 0), 0.20, light)
			_cylinder(self, p + Vector3(-0.34, 0.78, 0), 0.11, 0.55, base)
			_cylinder(self, p + Vector3(0.34, 0.92, 0), 0.11, 0.70, dark)
		"seaweed":
			# Kaitei chip 1 viewed: tall green kelp blades
			# rising from the seabed, not a tree.
			for i in 7:
				var a2 := float(i) * 0.9
				var bx2 := cos(a2) * 0.24
				var bz2 := sin(a2) * 0.24
				var bh3 := 0.85 + float(i % 3) * 0.22
				var blade := _box(self, p + Vector3(bx2, bh3 * 0.5, bz2),
					Vector3(0.11, bh3, 0.035), base if i % 2 == 0 else acc)
				blade.rotation_degrees = Vector3(sin(a2) * 14.0, a2 * 40.0, -cos(a2) * 14.0)
				_sphere(self, p + Vector3(bx2 * 1.25, bh3 + 0.06, bz2 * 1.25),
					0.075, light, Vector3(0.8, 1.5, 0.8))
		"anemone":
			# Kaitei chip 2 viewed: pale blue-white sea
			# anemone / white coral mound with tentacles.
			_sphere(self, p + Vector3(0, 0.22, 0), 0.42, base, Vector3(1.05, 0.62, 1.05))
			for i in 11:
				var a3 := float(i) * 0.57
				var r3 := 0.13 + float(i % 3) * 0.11
				var tent := _cylinder(self,
					p + Vector3(cos(a3) * r3, 0.52, sin(a3) * r3),
					0.038, 0.42, light if i % 2 == 0 else acc)
				tent.rotation_degrees = Vector3(sin(a3) * 26.0, 0, -cos(a3) * 26.0)
				_sphere(self, p + Vector3(cos(a3) * (r3 + 0.10), 0.74, sin(a3) * (r3 + 0.10)),
					0.06, light)
		"coral":
			_cylinder(self, p + Vector3(0, 0.30, 0), 0.09, 0.60, dark)
			for i in 7:
				var a := float(i) * 0.9
				var bx := cos(a) * 0.26
				var bz := sin(a) * 0.26
				var arm := _cylinder(self, p + Vector3(bx * 0.6, 0.62, bz * 0.6),
					0.055, 0.72, base if i % 2 == 0 else acc)
				arm.rotation_degrees = Vector3(sin(a) * 34.0, 0, -cos(a) * 34.0)
				_sphere(self, p + Vector3(bx, 0.92, bz), 0.10,
					light if i % 2 == 0 else base)
				_sphere(self, p + Vector3(bx * 0.55, 0.70, bz * 0.55), 0.07, acc)
			_cylinder(self, p + Vector3(0, 0.78, 0), 0.06, 0.85, acc)
			_sphere(self, p + Vector3(0, 1.24, 0), 0.11, light)
		"tank_monitor":
			# Kaitei chips 14/21 viewed: a framed tank/window
			# with blue water and a pearl inside, on a base.
			_box(self, p + Vector3(0, 0.14, 0), Vector3(0.92, 0.28, 0.70), dark)
			_box(self, p + Vector3(0, 0.72, -0.10), Vector3(0.88, 0.92, 0.42), light)
			var water_col := Color(0.35, 0.65, 0.85, 0.55).srgb_to_linear()
			_box(self, p + Vector3(0, 0.72, 0.14), Vector3(0.72, 0.76, 0.08), water_col)
			_sphere(self, p + Vector3(0.08, 0.58, 0.20), 0.17, acc)
		"capsule_tank":
			# Kaitei chips 15/22 viewed: a glass capsule with
			# a figure silhouette inside, on a machine base.
			_box(self, p + Vector3(0, 0.16, 0), Vector3(0.90, 0.32, 0.72), dark)
			_box(self, p + Vector3(0, 0.88, -0.12), Vector3(0.80, 1.30, 0.40), light)
			var cap_col := Color(0.45, 0.75, 0.90, 0.45).srgb_to_linear()
			var cap := _cylinder(self, p + Vector3(0, 0.92, 0.12), 0.30, 1.05, cap_col)
			cap.scale = Vector3(1, 1, 0.55)
			_sphere(self, p + Vector3(0, 1.28, 0.16), 0.13, base)
			_cylinder(self, p + Vector3(0, 0.88, 0.16), 0.11, 0.62, base)
			for lx in [-0.10, 0.10]:
				_cylinder(self, p + Vector3(lx, 0.52, 0.16), 0.05, 0.34, base)
		"ladder_shelf":
			# Kaitei chip 9 viewed: an orange ladder/shelf
			# frame against the wall.
			for sx2 in [-0.36, 0.36]:
				_box(self, p + Vector3(sx2, 0.80, -0.18), Vector3(0.09, 1.60, 0.12), acc)
			for i in 6:
				_box(self, p + Vector3(0, 0.22 + float(i) * 0.26, -0.18),
					Vector3(0.78, 0.07, 0.10), base if i % 2 == 0 else light)
		"mushroom":
			_cylinder(self, p + Vector3(0, 0.28, 0), 0.16, 0.56, light)
			_sphere(self, p + Vector3(0, 0.62, 0), 0.42, base, Vector3(1.1, 0.55, 1.1))
			_sphere(self, p + Vector3(0.30, 0.30, 0.24), 0.22, acc, Vector3(1.1, 0.55, 1.1))
		"potted":
			# Tapered pot with rim, soil and saucer; branching
			# stems carry layered leaf clusters, not one ball.
			_cylinder(self, p + Vector3(0, 0.03, 0), 0.34, 0.06, dark.darkened(0.15))
			_branch(self, p + Vector3(0, -0.05, 0), p + Vector3(0, 0.40, 0), 0.25, dark)
			_cylinder(self, p + Vector3(0, 0.43, 0), 0.32, 0.09, dark.lightened(0.08))
			_cylinder(self, p + Vector3(0, 0.48, 0), 0.27, 0.035, Color(0.16, 0.11, 0.07))
			for i in 5:
				var pa := float(i) * TAU / 5.0 + float(_hash2(x, y, 271) % 100) / 100.0
				var tip := p + Vector3(cos(pa) * 0.25, 0.86 + float(i % 2) * 0.13, sin(pa) * 0.25)
				_branch(self, p + Vector3(0, 0.48, 0), tip, 0.028, dark.darkened(0.25))
				_sphere(self, tip + Vector3(0, 0.08, 0), 0.19, base.lightened(float(i % 3) * 0.06), Vector3(1.05, 0.78, 1.05), 0.0, true)
			_sphere(self, p + Vector3(0, 1.04, 0), 0.27, light, Vector3(1.0, 0.82, 1.0), 0.0, true)
		"pillar":
			_box(self, p + Vector3(0, 0.12, 0), Vector3(0.66, 0.24, 0.66), dark)
			_cylinder(self, p + Vector3(0, 0.85, 0), 0.24, 1.25, base)
			_box(self, p + Vector3(0, 1.56, 0), Vector3(0.66, 0.20, 0.66), light)
		"dead_tree":
			# Gnarled dead tree: root flare, bent tapered trunk,
			# two levels of bare branches and fine twigs.
			var drng := RandomNumberGenerator.new()
			drng.seed = _hash2(x, y, 281)
			for i in 5:
				var ra := drng.randf_range(0.0, TAU)
				_branch(self, p + Vector3(0, 0.14, 0), p + Vector3(cos(ra) * 0.34, -0.13, sin(ra) * 0.34), 0.05, dark)
			var dmid := p + Vector3(drng.randf_range(-0.08, 0.08), 0.62, drng.randf_range(-0.08, 0.08))
			var dtop := p + Vector3(drng.randf_range(-0.14, 0.14), 1.24, drng.randf_range(-0.14, 0.14))
			_branch(self, p + Vector3(0, -0.12, 0), dmid, 0.15, dark)
			_branch(self, dmid, dtop, 0.09, base)
			_branch(self, dtop, dtop + Vector3(0.08, 0.34, -0.04), 0.045, base)
			for i in 7:
				var ba := drng.randf_range(0.0, TAU)
				var from_p := dmid.lerp(dtop, drng.randf_range(0.15, 1.0))
				var tip := from_p + Vector3(cos(ba) * drng.randf_range(0.28, 0.46), drng.randf_range(0.16, 0.42), sin(ba) * drng.randf_range(0.28, 0.46))
				_branch(self, from_p, tip, 0.038, base)
				for j in 2:
					var ta := ba + drng.randf_range(-0.8, 0.8)
					_branch(self, tip, tip + Vector3(cos(ta) * 0.20, drng.randf_range(0.10, 0.24), sin(ta) * 0.20), 0.018, light)
		"cube_lamp":
			# Cyber chips 14/15/21/22 viewed: a translucent
			# purple (open) / pink (locked) cube with a dark
			# frame, black lower front and one glowing orb
			# (blue open / red locked) low at the front centre.
			# It was missing from the variant dispatch list, so
			# it never drew and the neighbouring device read as
			# a TV instead (2026-12-23 live report).
			var cid2 := int(_chip_id_grid[y * _map_w + x]) \
				if y * _map_w + x < _chip_id_grid.size() else 19
			var orb_col := Color(0.95, 0.10, 0.12).srgb_to_linear() \
				if cid2 in [20, 22, 115, 122] \
				else Color(0.10, 0.15, 1.0).srgb_to_linear()
			var shell_col := Color(base.r, base.g, base.b, 0.55)
			var shell := _box(self, p + Vector3(0, 0.44, 0),
				Vector3(0.86, 0.88, 0.86), shell_col)
			shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Frame edges in the chip's saturated colour.
			for fx2 in [-0.43, 0.43]:
				for fz2 in [-0.43, 0.43]:
					_box(self, p + Vector3(fx2, 0.44, fz2),
						Vector3(0.06, 0.92, 0.06), acc)
			_box(self, p + Vector3(0, 0.90, 0), Vector3(0.92, 0.07, 0.92), acc)
			_box(self, p + Vector3(0, 0.04, 0), Vector3(0.92, 0.08, 0.92), dark)
			# Black lower front with the orb in front of it.
			_box(self, p + Vector3(0, 0.20, 0.40), Vector3(0.78, 0.40, 0.10),
				Color(0.03, 0.03, 0.05))
			_sphere(self, p + Vector3(0, 0.24, 0.46), 0.19, orb_col,
				Vector3(1, 1, 0.62), 0.85)
		"teleport_pad":
			# Cyber chip 17 viewed: not a magic circle and not
			# a device -- a flat grey pad with yellow dash
			# markings (2026-12-23 live report: the magic
			# circle looked wrong / TV-like box stood there).
			_no_fade(_box(self, p + Vector3(0, 0.03, 0),
				Vector3(0.96, 0.06, 0.96), base))
			_no_fade(_box(self, p + Vector3(0, 0.065, 0),
				Vector3(0.80, 0.02, 0.80), dark))
			for dx2 in [-0.28, -0.09, 0.09, 0.28]:
				for dz2 in [-0.24, 0.0, 0.24]:
					_no_fade(_box(self,
						p + Vector3(dx2, 0.085, dz2),
						Vector3(0.045, 0.02, 0.15), acc, 0.55))
		"wall_monitor":
			# Spaceship sheets viewed (InvaderShip01/02): the
			# monitor is embedded in a wall panel, not a TV on
			# a stand -- full-height light panel, recessed dark
			# screen with glowing graph bars, vent slits below.
			_box(self, p + Vector3(0, 0.78, -0.22), Vector3(0.96, 1.56, 0.52), light)
			_box(self, p + Vector3(0, 1.02, 0.05), Vector3(0.78, 0.72, 0.06),
				Color(0.03, 0.05, 0.07))
			var graph_cols := [Color(0.2, 1.0, 0.35), Color(1.0, 0.85, 0.2),
				Color(1.0, 0.3, 0.2), Color(0.25, 0.8, 1.0)]
			for gi in 5:
				var gh := 0.12 + float(_hash2(x * 7 + gi * 13, y * 11 + gi, 163) % 40) / 100.0
				_box(self, p + Vector3(-0.28 + float(gi) * 0.14, 0.78 + gh * 0.5, 0.09),
					Vector3(0.085, gh, 0.03),
					(graph_cols[gi % 4] as Color).srgb_to_linear(), 0.9)
			_box(self, p + Vector3(0, 1.28, 0.09), Vector3(0.66, 0.035, 0.03),
				Color(0.2, 1.0, 0.35).srgb_to_linear(), 0.9)
			for vi in 3:
				_box(self, p + Vector3(0, 0.42 - float(vi) * 0.12, 0.05),
					Vector3(0.70, 0.045, 0.05), dark)
			_sphere(self, p + Vector3(0.34, 0.58, 0.08), 0.045, acc,
				Vector3.ONE, 0.9)
		"console", "machine", "device":
			_box(self, p + Vector3(0, 0.48, 0), Vector3(0.84, 0.96, 0.70), base)
			_box(self, p + Vector3(0, 0.68, 0.37), Vector3(0.62, 0.44, 0.05), dark)
			_box(self, p + Vector3(0, 0.68, 0.40), Vector3(0.50, 0.32, 0.03), light, 0.35)
			_sphere(self, p + Vector3(0.24, 0.30, 0.38), 0.08, acc, Vector3.ONE, 0.6)
			_sphere(self, p + Vector3(-0.24, 0.30, 0.38), 0.08, acc, Vector3.ONE, 0.6)
		"planet":
			_sphere(self, p + Vector3(0, 0.62, 0), 0.46, base)
			_sphere(self, p + Vector3(-0.14, 0.78, 0.30), 0.20, light)
		"barrel":
			_cylinder(self, p + Vector3(0, 0.42, 0), 0.36, 0.84, base)
			_cylinder(self, p + Vector3(0, 0.20, 0), 0.39, 0.08, dark)
			_cylinder(self, p + Vector3(0, 0.66, 0), 0.39, 0.08, dark)
		"crystal":
			_cone(self, p + Vector3(0, 0.62, 0), 0.36, 1.25, base)
			_cone(self, p + Vector3(0.30, 0.40, 0.16), 0.22, 0.80, light)
			_cone(self, p + Vector3(-0.30, 0.32, -0.12), 0.18, 0.65, dark)
		"stone_lantern":
			_cylinder(self, p + Vector3(0, 0.30, 0), 0.13, 0.60, base)
			_box(self, p + Vector3(0, 0.72, 0), Vector3(0.44, 0.30, 0.44), light, 0.25)
			_cone(self, p + Vector3(0, 1.02, 0), 0.42, 0.32, dark)
		"painting":
			_box(self, p + Vector3(0, 0.72, -0.34), Vector3(0.90, 1.15, 0.10), dark)
			_box(self, p + Vector3(0, 0.72, -0.28), Vector3(0.72, 0.95, 0.05), base)
		"skull_stone", "skull_torch":
			# Gehenna chips 9/10 viewed: a skull set into a
			# dark stone slab; chip 10 (skull_torch) has a
			# flame burning on top of the skull.
			var bone := Color(0.78, 0.70, 0.58).srgb_to_linear()
			var bone_dark := Color(0.52, 0.44, 0.34).srgb_to_linear()
			_box(self, p + Vector3(0, 0.62, -0.18), Vector3(0.92, 1.30, 0.42), dark)
			_box(self, p + Vector3(0, 0.08, 0.05), Vector3(0.96, 0.16, 0.80), base)
			# Cranium, cheek/jaw, eye sockets, nose, teeth.
			_sphere(self, p + Vector3(0, 0.88, 0.10), 0.34, bone,
				Vector3(0.92, 1.02, 0.82))
			_box(self, p + Vector3(0, 0.52, 0.16), Vector3(0.40, 0.34, 0.30), bone_dark)
			for ex in [-0.14, 0.14]:
				_sphere(self, p + Vector3(ex, 0.90, 0.36), 0.105,
					Color(0.02, 0.01, 0.01), Vector3(1, 1.15, 0.45))
				_sphere(self, p + Vector3(ex, 0.90, 0.40), 0.035, acc,
					Vector3.ONE, 0.9)
			_cone(self, p + Vector3(0, 0.72, 0.38), 0.055, 0.14,
				Color(0.02, 0.01, 0.01))
			for tx in [-0.12, -0.04, 0.04, 0.12]:
				_box(self, p + Vector3(tx, 0.44, 0.32),
					Vector3(0.045, 0.16, 0.03), bone)
			if part == "skull_torch":
				for ft in [[0.0, 0.55], [0.13, 0.40], [-0.14, 0.44]]:
					_sphere(self, p + Vector3(float(ft[0]), 1.28, 0.05),
						0.13, acc, Vector3(0.7, float(ft[1]) / 0.19, 0.7), 0.9)
				_sphere(self, p + Vector3(0, 1.22, 0.08), 0.085,
					Color(1.0, 0.85, 0.45), Vector3(0.75, 1.8, 0.75), 1.0)
		"tower":
			_cylinder(self, p + Vector3(0, 0.80, 0), 0.40, 1.60, base)
			_cone(self, p + Vector3(0, 1.85, 0), 0.52, 0.55, dark)
			_box(self, p + Vector3(0, 0.45, 0.40), Vector3(0.24, 0.50, 0.05), dark)
		"house_mini":
			_box(self, p + Vector3(0, 0.36, 0), Vector3(0.84, 0.72, 0.80), light)
			_cone(self, p + Vector3(0, 0.95, 0), 0.62, 0.50, base)
			_box(self, p + Vector3(0, 0.30, 0.42), Vector3(0.24, 0.44, 0.05), dark)
		"plaque":
			_box(self, p + Vector3(0, 0.55, 0), Vector3(0.62, 0.34, 0.08), light)
			_box(self, p + Vector3(0, 0.24, 0), Vector3(0.10, 0.48, 0.10), dark)
		"panel_wall", "brick_block", "cobble_block", "window_block", \
				"white_wall", "wood_wall", "lattice":
			_box(self, p + Vector3(0, 0.78, 0), Vector3(1.0, 1.56, 1.0), base)
			for i in 3:
				_box(self, p + Vector3(0, 0.35 + i * 0.45, 0.51),
					Vector3(0.92, 0.07, 0.03), dark)
			_box(self, p + Vector3(0, 0.95, 0.51), Vector3(0.52, 0.52, 0.03), light)
		"pipes":
			for i in 3:
				var pipe := _cylinder(self, p + Vector3(0, 0.35 + i * 0.42, 0), 0.16, 1.0, base if i % 2 == 0 else dark)
				pipe.rotation.z = PI / 2.0
		"posts":
			for sx in [-0.36, 0.36]:
				_cylinder(self, p + Vector3(sx, 0.50, 0), 0.09, 1.0, dark)
				_sphere(self, p + Vector3(sx, 1.05, 0), 0.12, light)
		"cage":
			for sx in [-0.42, 0.42]:
				for sz in [-0.42, 0.42]:
					_box(self, p + Vector3(sx, 0.70, sz), Vector3(0.07, 1.40, 0.07), dark)
			for i in 4:
				_box(self, p + Vector3(-0.28 + i * 0.19, 0.70, 0.44), Vector3(0.045, 1.40, 0.045), base)
			_box(self, p + Vector3(0, 1.44, 0), Vector3(0.94, 0.08, 0.94), dark)
		"cauldron":
			_sphere(self, p + Vector3(0, 0.42, 0), 0.42, dark, Vector3(1, 0.85, 1))
			_cylinder(self, p + Vector3(0, 0.76, 0), 0.34, 0.08, acc)
		"sofa":
			_box(self, p + Vector3(0, 0.30, 0.08), Vector3(0.90, 0.42, 0.72), base)
			_box(self, p + Vector3(0, 0.66, -0.30), Vector3(0.90, 0.62, 0.20), dark)
			_box(self, p + Vector3(-0.42, 0.52, 0.08), Vector3(0.16, 0.55, 0.72), dark)
			_box(self, p + Vector3(0.42, 0.52, 0.08), Vector3(0.16, 0.55, 0.72), dark)
		"snow_mound":
			_sphere(self, p + Vector3(0, 0.18, 0), 0.50, light, Vector3(1.05, 0.55, 1.05))
		"stump":
			_cylinder(self, p + Vector3(0, 0.30, 0), 0.40, 0.60, base)
			_cylinder(self, p + Vector3(0, 0.62, 0), 0.34, 0.05, light)
		"twin_tree":
			for spec in [[-0.24, 0.0, 1.0, base], [0.28, 0.10, 0.76, light]]:
				var c := p + Vector3(float(spec[0]), 0, float(spec[1]))
				var ts := float(spec[2])
				var leaf: Color = spec[3]
				for i in 4:
					var ra := float(i) * TAU / 4.0 + ts
					_branch(self, c + Vector3(0, 0.10, 0), c + Vector3(cos(ra) * 0.20 * ts, -0.11, sin(ra) * 0.20 * ts), 0.035 * ts, dark)
				var ttop := c + Vector3(0.04 * ts, 0.72 * ts, -0.02)
				_branch(self, c + Vector3(0, -0.10, 0), ttop, 0.085 * ts, dark)
				for i in 5:
					var ba := float(i) * TAU / 5.0 + ts * 2.0
					var tip := ttop + Vector3(cos(ba) * 0.24 * ts, (0.14 + float(i % 2) * 0.12) * ts, sin(ba) * 0.24 * ts)
					_branch(self, ttop, tip, 0.028 * ts, dark)
					_sphere(self, tip + Vector3(0, 0.07 * ts, 0), 0.19 * ts, leaf.lightened(float(i % 3) * 0.05), Vector3(1.05, 0.8, 1.05), 0.0, true)
				_sphere(self, ttop + Vector3(0, 0.30 * ts, 0), 0.27 * ts, leaf.lightened(0.10), Vector3(1.0, 0.85, 1.0), 0.0, true)
		"mountain":
			_cone(self, p + Vector3(0, 0.65, 0), 0.52, 1.30, base)
			_cone(self, p + Vector3(0, 1.18, 0), 0.20, 0.42, light)
		"space_flag":
			_cylinder(self, p + Vector3(-0.20, 0.70, 0), 0.04, 1.40, light)
			_box(self, p + Vector3(0.08, 1.22, 0), Vector3(0.56, 0.34, 0.04), acc)
			_sphere(self, p + Vector3(0.18, 0.30, 0.18), 0.20, base, Vector3.ONE, 0.5)
		"book", "book_stand":
			# Library viewed: an OPEN book -- two cream pages
			# angled up from the centre spine with text lines,
			# cover underneath; book_stand (chip 6) is the
			# lectern with coloured book spines below.
			var page_col := Color(0.94, 0.88, 0.72).srgb_to_linear()
			var text_col := Color(0.35, 0.28, 0.20).srgb_to_linear()
			var stand_h := 0.62 if part == "book_stand" else 0.16
			if part == "book_stand":
				_box(self, p + Vector3(0, 0.30, -0.08), Vector3(0.86, 0.60, 0.58), dark)
				var spine_cols := [Color(0.75, 0.2, 0.15), Color(0.2, 0.35, 0.8),
					Color(0.2, 0.65, 0.3), Color(0.9, 0.7, 0.2), Color(0.55, 0.3, 0.7)]
				for si in 5:
					_box(self, p + Vector3(-0.30 + float(si) * 0.15, 0.28, 0.22),
						Vector3(0.11, 0.42, 0.05),
						(spine_cols[si] as Color).srgb_to_linear())
			else:
				_box(self, p + Vector3(0, 0.08, 0), Vector3(0.92, 0.16, 0.72), dark)
			for side in [-1.0, 1.0]:
				var cover := _box(self, p + Vector3(side * 0.24, stand_h + 0.10, 0),
					Vector3(0.50, 0.05, 0.68), acc)
				cover.rotation_degrees.z = -side * 16.0
				var page := _box(self, p + Vector3(side * 0.23, stand_h + 0.15, 0),
					Vector3(0.46, 0.035, 0.62), page_col)
				page.rotation_degrees.z = -side * 16.0
				for li in 4:
					var tl := _box(self, p + Vector3(side * 0.23,
						stand_h + 0.185 + absf(side) * 0.0, -0.21 + float(li) * 0.14),
						Vector3(0.34, 0.012, 0.035), text_col)
					tl.rotation_degrees.z = -side * 16.0
		"wall_seal":
			# kb_ruin chips 14/15 viewed: not a clock -- a red
			# circular seal/pattern drawn on a concrete wall.
			_box(self, p + Vector3(0, 0.78, -0.24), Vector3(0.98, 1.56, 0.48), Color(0.82, 0.78, 0.70).srgb_to_linear())
			for i in 16:
				var a4 := float(i) * TAU / 16.0
				var seg3 := _box(self, p + Vector3(cos(a4) * 0.34, 0.92 + sin(a4) * 0.34, 0.02),
					Vector3(0.14, 0.045, 0.04), acc)
				seg3.rotation_degrees.z = rad_to_deg(a4) + 90.0
			for i in 8:
				var a5 := float(i) * TAU / 8.0
				_box(self, p + Vector3(cos(a5) * 0.20, 0.92 + sin(a5) * 0.20, 0.02),
					Vector3(0.05, 0.05, 0.04), acc)
			_box(self, p + Vector3(0, 0.92, 0.02), Vector3(0.30, 0.04, 0.04), acc)
			_box(self, p + Vector3(0, 0.92, 0.02), Vector3(0.04, 0.30, 0.04), acc)
		"red_door":
			# kb_ruin chip 21 viewed: red door with blue bars.
			_box(self, p + Vector3(0, 0.78, -0.20), Vector3(0.86, 1.56, 0.44), base)
			_box(self, p + Vector3(0, 1.08, 0.04), Vector3(0.52, 0.62, 0.06), dark)
			for i in 4:
				_box(self, p + Vector3(-0.18 + float(i) * 0.12, 1.08, 0.08),
					Vector3(0.05, 0.58, 0.04), acc)
		"bollard":
			# kb_ruin chip 22 viewed: striped bollard post.
			_cylinder(self, p + Vector3(0, 0.45, 0), 0.16, 0.90, light)
			_cylinder(self, p + Vector3(0, 0.72, 0), 0.17, 0.16, acc)
			_cylinder(self, p + Vector3(0, 0.34, 0), 0.17, 0.12, acc)
		"clock":
			_cylinder(self, p + Vector3(0, 0.55, -0.18), 0.40, 0.10, light).rotation_degrees.x = 90.0
			_cylinder(self, p + Vector3(0, 0.55, -0.12), 0.34, 0.04, base).rotation_degrees.x = 90.0
			_box(self, p + Vector3(0, 0.62, -0.08), Vector3(0.04, 0.28, 0.03), dark)
			_box(self, p + Vector3(0.10, 0.55, -0.08), Vector3(0.24, 0.04, 0.03), dark)
			_box(self, p + Vector3(0, 0.10, 0), Vector3(0.60, 0.20, 0.50), dark)
		"urn":
			_sphere(self, p + Vector3(0, 0.55, 0), 0.40, base, Vector3(0.85, 1.15, 0.85))
			_cylinder(self, p + Vector3(0, 1.02, 0), 0.20, 0.16, dark)
			_cylinder(self, p + Vector3(0, 0.10, 0), 0.30, 0.20, dark)
		"candles":
			for ci in 5:
				var cx3 := -0.32 + float(ci % 3) * 0.32
				var cz3 := -0.20 + float(ci / 3) * 0.40
				_cylinder(self, p + Vector3(cx3, 0.30, cz3), 0.07, 0.60, light)
				_cone(self, p + Vector3(cx3, 0.72, cz3), 0.06, 0.24, acc)
		"tall_grass":
			for i in 14:
				var h1 := float(_hash2(x * 7 + i, y * 11, 233) % 100) / 100.0
				var h2 := float(_hash2(x * 5, y * 13 + i, 239) % 100) / 100.0
				var blade := _cone(self, p + Vector3(-0.42 + h1 * 0.84, 0.42,
					-0.42 + h2 * 0.84), 0.045, 0.85,
					base if i % 2 == 0 else light)
				blade.rotation_degrees.z = (h1 - 0.5) * 24.0
		"village":
			for spec in [[-0.26, -0.20, 0.42], [0.28, -0.24, 0.36], [0.02, 0.28, 0.48]]:
				_box(self, p + Vector3(spec[0], 0.22, spec[1]),
					Vector3(spec[2], 0.44, spec[2]), light)
				_cone(self, p + Vector3(spec[0], 0.60, spec[1]),
					spec[2] * 0.72, 0.34, base)
		"pool":
			_box(self, p + Vector3(0, 0.02, 0), Vector3(0.98, 0.10, 0.98), dark)
			var pw := _box(self, p + Vector3(0, 0.06, 0), Vector3(0.82, 0.06, 0.82), base)
			pw.material_override = _water_mat(base)
			_cylinder(self, p + Vector3(0, 0.10, 0), 0.30, 0.03, light)
		"water_ornament":
			var ow := _box(self, p + Vector3(0, 0.02, 0), Vector3(0.98, 0.10, 0.98), base)
			ow.material_override = _water_mat(base)
			_box(self, p + Vector3(0, 0.10, 0), Vector3(0.34, 0.08, 0.34), dark)
			_box(self, p + Vector3(0, 0.15, 0), Vector3(0.26, 0.04, 0.26), light)
			_box(self, p + Vector3(0, 0.17, 0), Vector3(0.04, 0.03, 0.26), dark)
			_box(self, p + Vector3(0, 0.17, 0), Vector3(0.26, 0.03, 0.04), dark)
		"credit":
			_box(self, p + Vector3(0, 0.55, -0.30), Vector3(0.92, 1.10, 0.08), light)
			for r in 4:
				_box(self, p + Vector3(0, 0.88 - float(r) * 0.22, -0.25),
					Vector3(0.72 - float(r % 2) * 0.18, 0.09, 0.03), dark)
			_box(self, p + Vector3(0, 0.05, 0), Vector3(0.98, 0.10, 0.98), base)
		"arch_door":
			_box(self, p + Vector3(0, 0.62, -0.28), Vector3(0.86, 1.24, 0.30), dark)
			_box(self, p + Vector3(0, 0.55, -0.10), Vector3(0.62, 1.10, 0.10), base)
			_cylinder(self, p + Vector3(0, 1.10, -0.10), 0.31, 0.10, base).rotation_degrees.x = 90.0
			_box(self, p + Vector3(0, 0.55, -0.03), Vector3(0.04, 1.10, 0.04), dark)
			_sphere(self, p + Vector3(0.16, 0.55, 0.0), 0.05, acc)
		"shutter":
			_box(self, p + Vector3(0, 0.70, -0.28), Vector3(0.90, 1.40, 0.24), dark)
			for r in 7:
				_box(self, p + Vector3(0, 0.18 + float(r) * 0.18, -0.14),
					Vector3(0.74, 0.12, 0.05), base if r % 2 == 0 else light)
		"fence_wood":
			for sx in [-0.42, 0.42]:
				_box(self, p + Vector3(sx, 0.45, 0), Vector3(0.10, 0.90, 0.10), dark)
			for hy in [0.68, 0.34]:
				_box(self, p + Vector3(0, hy, 0), Vector3(0.96, 0.09, 0.06), base)
			for i in 5:
				_box(self, p + Vector3(-0.36 + float(i) * 0.18, 0.42, 0.02),
					Vector3(0.07, 0.84, 0.05), light)
		"sign_electronic":
			_box(self, p + Vector3(0, 0.45, 0), Vector3(0.10, 0.90, 0.10), dark)
			_box(self, p + Vector3(0, 1.05, 0), Vector3(0.88, 0.52, 0.08), dark)
			_box(self, p + Vector3(0, 1.05, 0.05), Vector3(0.76, 0.40, 0.03), base, 0.5)
			for r in 3:
				_box(self, p + Vector3(-0.10, 1.18 - float(r) * 0.13, 0.08),
					Vector3(0.48, 0.05, 0.02), acc, 0.8)
		"window_round":
			_box(self, p + Vector3(0, 0.72, -0.30), Vector3(0.92, 1.44, 0.28), dark)
			_cylinder(self, p + Vector3(0, 0.88, -0.14), 0.34, 0.08, base).rotation_degrees.x = 90.0
			_cylinder(self, p + Vector3(0, 0.88, -0.09), 0.27, 0.04, light, 0.4).rotation_degrees.x = 90.0
			_box(self, p + Vector3(0, 0.88, -0.05), Vector3(0.05, 0.54, 0.03), dark)
			_box(self, p + Vector3(0, 0.88, -0.05), Vector3(0.54, 0.05, 0.03), dark)
		"bone":
			var bn := _cylinder(self, p + Vector3(0, 0.16, 0), 0.07, 0.72, light)
			bn.rotation_degrees = Vector3(0, 30, 90)
			for sx in [-0.34, 0.34]:
				_sphere(self, p + Vector3(sx, 0.18, sx * 0.5), 0.13, light)
		"gems":
			for i in 5:
				var h1 := float(_hash2(x * 7 + i, y * 11, 241) % 100) / 100.0
				var h2 := float(_hash2(x * 5, y * 13 + i, 251) % 100) / 100.0
				_cone(self, p + Vector3(-0.36 + h1 * 0.72, 0.22,
					-0.36 + h2 * 0.72), 0.13, 0.44, acc if i % 2 == 0 else base)
		"wave":
			var wv := _box(self, p + Vector3(0, 0.10, 0), Vector3(0.98, 0.20, 0.98), base)
			wv.material_override = _water_mat(base)
			for i in 3:
				_sphere(self, p + Vector3(-0.28 + float(i) * 0.28, 0.34,
					0.10 - float(i % 2) * 0.20), 0.24, light,
					Vector3(1.1, 0.75, 0.8))
		"table_top":
			_box(self, p + Vector3(0, 0.42, 0), Vector3(0.92, 0.10, 0.92), base)
			for sx in [-0.38, 0.38]:
				for sz in [-0.38, 0.38]:
					_box(self, p + Vector3(sx, 0.20, sz),
						Vector3(0.09, 0.40, 0.09), dark)
		"forest":
			# A stand of conifers, not five identical cones:
			# tapered trunks, root flares, four drooping tiers
			# with per-tier tone and undergrowth between them.
			for spec in [[-0.28, -0.24, 1.0], [0.30, -0.28, 0.85],
					[-0.05, 0.05, 1.15], [-0.32, 0.30, 0.8], [0.32, 0.28, 0.95]]:
				var c := p + Vector3(float(spec[0]), 0, float(spec[1]))
				var ts := float(spec[2])
				for i in 3:
					var ra := float(i) * TAU / 3.0 + ts * 3.0
					_branch(self, c + Vector3(0, 0.08, 0), c + Vector3(cos(ra) * 0.16 * ts, -0.10, sin(ra) * 0.16 * ts), 0.032 * ts, dark)
				_branch(self, c + Vector3(0, -0.10, 0), c + Vector3(0.02, 0.62 * ts, 0), 0.065 * ts, dark)
				for tier in 4:
					var tf := float(tier)
					var tier_col := base.darkened(0.16 - tf * 0.07) if tier < 3 else light
					var skirt := _cone(self, c + Vector3(0, (0.58 + tf * 0.27) * ts, 0), (0.34 - tf * 0.065) * ts, 0.52 * ts, tier_col)
					skirt.scale = Vector3(1.0, 1.0, 0.92)
					for i in 4:
						var ba := float(i) * TAU / 4.0 + tf * 0.7 + ts
						_branch(self, c + Vector3(0, (0.48 + tf * 0.27) * ts, 0), c + Vector3(cos(ba) * (0.30 - tf * 0.055) * ts, (0.40 + tf * 0.27) * ts, sin(ba) * (0.30 - tf * 0.055) * ts), 0.018 * ts, dark)
			for i in 7:
				var ua := float(i) * 0.9 + float(_hash2(x, y, 293) % 100) / 100.0
				_cone(self, p + Vector3(cos(ua) * 0.38, 0.06, sin(ua) * 0.38), 0.065, 0.15, base.darkened(0.12))
		"conifer":
			# Layered conifer: root flare, tapered trunk, drooping
			# branch stubs under five needle tiers, pale leader.
			var crng := RandomNumberGenerator.new()
			crng.seed = _hash2(x, y, 307)
			var cs := crng.randf_range(0.88, 1.06)
			for i in 5:
				var ra := crng.randf_range(0.0, TAU)
				_branch(self, p + Vector3(0, 0.12, 0), p + Vector3(cos(ra) * 0.30 * cs, -0.12, sin(ra) * 0.30 * cs), 0.045 * cs, dark)
			_branch(self, p + Vector3(0, -0.12, 0), p + Vector3(0.03, 0.72 * cs, 0), 0.11 * cs, dark)
			for tier in 5:
				var tf := float(tier)
				var tier_col := base.darkened(0.18 - tf * 0.06) if tier < 4 else light
				var skirt := _cone(self, p + Vector3(crng.randf_range(-0.02, 0.02), (0.68 + tf * 0.30) * cs, crng.randf_range(-0.02, 0.02)), (0.47 - tf * 0.075) * cs, 0.62 * cs, tier_col)
				skirt.scale = Vector3(1.0, 1.0, crng.randf_range(0.88, 1.0))
				skirt.rotation_degrees.y = crng.randf_range(0.0, 180.0)
				for i in 5:
					var ba := float(i) * TAU / 5.0 + tf * 0.65
					_branch(self, p + Vector3(0, (0.56 + tf * 0.30) * cs, 0), p + Vector3(cos(ba) * (0.42 - tf * 0.07) * cs, (0.47 + tf * 0.30) * cs, sin(ba) * (0.42 - tf * 0.07) * cs), 0.020 * cs, dark)
			_branch(self, p + Vector3(0, 1.86 * cs, 0), p + Vector3(0.03, 2.12 * cs, 0), 0.035 * cs, dark)
			_cone(self, p + Vector3(0.03, 2.06 * cs, 0), 0.13 * cs, 0.38 * cs, light)
			for i in 5:
				var ua := crng.randf_range(0.0, TAU)
				_cone(self, p + Vector3(cos(ua) * 0.40, 0.06, sin(ua) * 0.40), 0.07, 0.16, base.darkened(0.14))
		"round_tree":
			# Pruned round silhouette kept, but grown properly:
			# roots, tapered trunk, branches, dark core and
			# sunlit outer leaf clusters.
			for i in 5:
				var ra := float(i) * TAU / 5.0 + 0.4
				_branch(self, p + Vector3(0, 0.12, 0), p + Vector3(cos(ra) * 0.30, -0.12, sin(ra) * 0.30), 0.045, dark)
			var rtop := p + Vector3(0.03, 0.80, 0)
			_branch(self, p + Vector3(0, -0.12, 0), rtop, 0.12, dark)
			_sphere(self, p + Vector3(0, 1.18, 0), 0.44, base.darkened(0.18), Vector3(1.0, 0.92, 1.0), 0.0, true)
			for i in 8:
				var ba := float(i) * TAU / 8.0 + 0.25
				var tip := p + Vector3(cos(ba) * 0.38, 1.02 + float(i % 3) * 0.16, sin(ba) * 0.38)
				_branch(self, rtop, tip, 0.032, dark)
				_sphere(self, tip + Vector3(0, 0.08, 0), 0.23, (light if i % 3 == 0 else base).lightened(float(i % 2) * 0.07), Vector3(1.05, 0.82, 1.05), 0.0, true)
			for i in 4:
				var ca := float(i) * TAU / 4.0 + 0.7
				_sphere(self, p + Vector3(cos(ca) * 0.20, 1.48, sin(ca) * 0.20), 0.21, acc.lightened(0.08), Vector3(1.05, 0.78, 1.05), 0.0, true)
		"sand":
			_no_fade(_box(self, p + Vector3(0, 0.02, 0), Vector3(0.98, 0.08, 0.98), base))
			for i in 6:
				var h1 := float(_hash2(x * 7 + i, y * 11, 257) % 100) / 100.0
				_no_fade(_box(self, p + Vector3(-0.3 + h1 * 0.6, 0.07,
					-0.4 + float(i) * 0.16), Vector3(0.42, 0.02, 0.05), light))
		"unknown_black":
			_no_fade(_box(self, p + Vector3(0, 0.03, 0), Vector3(0.98, 0.06, 0.98), base))
		_:
			_box(self, p + Vector3(0, 0.40, 0), Vector3(0.80, 0.80, 0.80), base)

func _no_fade(node: Node) -> Node:
	# Floor / ground geometry never fades: occlusion and wall
	# ghosting must not punch holes in the floor (2026-12-23
	# live report, repeated).
	node.set_meta("no_fade", true)
	return node


func _ground_tile(p: Vector3, color: Color) -> void:
	# One flush slab whose top is the ground surface. No inset top
	# plate and no per-cell speckle patches: those drew a bevel and
	# a pattern break on every cell, so fields read as a grid of
	# blocks (tile seams). Tone drift comes from _vary (smooth in
	# world space) and the triplanar grain texture, both continuous
	# across cell boundaries.
	var slab := _box(self, p + Vector3(0, -0.25, 0), Vector3(1.0, 0.5, 1.0), color)
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slab.set_meta("no_fade", true)


# ---------------------------------------------------------------- parts

func _cloud_mat(sky_col: Color) -> ShaderMaterial:
	# Photoreal sky/cloud surface: world-space FBM density so
	# neighbouring sky cells form one continuous cloud field
	# with no cell lattice, soft alpha edges, shaded bellies
	# (blue-grey, never flat white) and slow drift.  Solid
	# white puffs read as snow (2026-12-23 live report).
	var key := "__cloud|%s" % sky_col.to_html()
	if _mats.has(key):
		return _mats[key]
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_schlick_ggx, depth_draw_opaque;
uniform vec4 sky_color : source_color;
uniform float fade_alpha = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.55;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(17.3, 9.1);
		a *= 0.55;
	}
	return v;
}
void fragment() {
	vec2 p = wp.xz * 0.38 + vec2(TIME * 0.008, TIME * 0.003);
	float warp = fbm(p * 1.7 + 4.7);
	float d = fbm(p + warp * 1.4);
	float detail = fbm(p * 5.5 - warp);
	float density = smoothstep(0.64, 0.88, d * 0.82 + detail * 0.30);
	float shade = clamp(d * 1.15 + detail * 0.35 - 0.25, 0.0, 1.0);
	vec3 cloud_shadow = vec3(0.34, 0.42, 0.56);
	vec3 cloud_lit = vec3(0.76, 0.79, 0.84);
	vec3 cloud = mix(cloud_shadow, cloud_lit, shade);
	vec3 sky = sky_color.rgb * (0.52 + 0.20 * fbm(p * 0.35 + 9.0));
	vec3 col = mix(sky, cloud, density * 0.92);
	ALBEDO = col;
	ALPHA = fade_alpha;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = col * 0.12;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("sky_color", sky_col)
	_mats[key] = m
	return m


func _water_mat(col: Color) -> ShaderMaterial:
	# Animated water: fine world-space caustic noise + twinkling
	# sparkle glints (TIME-driven), identical for water and deep
	# water so the two stay indistinguishable.  World-space
	# coordinates mean neighbouring cells share one continuous
	# surface with no lattice.  No streak boxes any more.
	var key := "__water|%s" % col.to_html()
	if _mats.has(key):
		return _mats[key]
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_schlick_ggx;
uniform vec4 base_color : source_color;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = wp.xz;
	float t = TIME;
	float n1 = noise(p * 3.1 + vec2(t * 0.22, t * 0.13));
	float n2 = noise(p * 6.7 - vec2(t * 0.31, -t * 0.19));
	float n3 = noise(p * 13.0 + vec2(-t * 0.45, t * 0.36));
	float caustic = pow(clamp(n1 * 0.55 + n2 * 0.35 + n3 * 0.25, 0.0, 1.15), 3.0);
	vec3 deep = base_color.rgb * 0.90;
	vec3 shallow = base_color.rgb * 1.00 + vec3(0.01, 0.02, 0.02);
	vec3 col = mix(deep, shallow, clamp(n1 * 0.7 + n2 * 0.45, 0.0, 1.0));
	col += mix(vec3(1.0), base_color.rgb * 1.7, 0.72) * caustic * 0.07;
	// Ripple normal + fresnel sky + depth drift (v0.1.87):
	// shades like water, not blue paint; identical for deep
	// water so the two stay indistinguishable.
	float e = 0.06;
	float hx = noise((p + vec2(e, 0.0)) * 6.7 - vec2(t * 0.31, -t * 0.19))
		- noise((p - vec2(e, 0.0)) * 6.7 - vec2(t * 0.31, -t * 0.19));
	float hz = noise((p + vec2(0.0, e)) * 6.7 - vec2(t * 0.31, -t * 0.19))
		- noise((p - vec2(0.0, e)) * 6.7 - vec2(t * 0.31, -t * 0.19));
	NORMAL_MAP = vec3(0.5 + hx * 0.55, 0.5 + hz * 0.55, 1.0);
	float depth_drift = noise(p * 0.55 + vec2(3.7, 8.1));
	col = mix(col * 0.82, col * 1.04, depth_drift);
	vec2 cell = floor(p * 9.0);
	float h = hash(cell);
	float twinkle = smoothstep(0.92, 1.0, sin(t * (2.0 + h * 3.0) + h * 40.0));
	vec2 fpos = fract(p * 9.0) - 0.5;
	float glint = twinkle * smoothstep(0.30, 0.0, length(fpos)) * step(0.55, h);
	col += vec3(1.0) * glint * 0.28;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	col = mix(col, vec3(0.55, 0.65, 0.80), fres * 0.38);
	ALBEDO = col;
	ROUGHNESS = 0.16;
	SPECULAR = 0.68;
	EMISSION = mix(vec3(1.0), base_color.rgb * 1.8, 0.65) * glint * 0.10;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("base_color", col)
	_mats[key] = m
	return m


func _water_surface(p: Vector3, x: int, y: int, bank: bool) -> void:
	# Water surface a little below the surrounding ground: ground
	# top is y=0, water top is y=WATER_Y. Every cell uses the same
	# smooth material and colour (deep water included, so the two
	# stay indistinguishable), hence no lattice seams. A dark wet
	# strip along land-facing edges makes the step read as a
	# shoreline.
	# Deep blue, not teal: the old (0.16,0.30,0.42) side face
	# read as a green frame around lowered water.
	_box(self, p + Vector3(0, WATER_Y - 0.13, 0), Vector3(1.0, 0.2, 1.0),
		_pal_entry(_cell_pal_entry(x, y, "15", _water_pal_entry), Color(0.05, 0.15, 0.34), -1, 1.0))
	# Water colour is the water chip's own sampled colour.
	var wcol := _pal_entry(_cell_pal_entry(x, y, "15", _water_pal_entry), Color(0.14, 0.42, 0.72), 0, 1.0)
	wcol = _adapt_color(wcol)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.0, 0.06, 1.0)
	mi.mesh = mesh
	mi.position = p + Vector3(0, WATER_Y - 0.03, 0)
	mi.material_override = _water_mat(wcol)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# No wet-bank strip: it drew a frame band around every
	# water cell (2026-12-23 live report: green frame, then
	# "only darker green").  The step to lowered water is
	# shown by the earth cut face of the neighbouring land
	# slab alone; nothing frames the water itself.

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
	if bool(_ctx_profile.get("panel", false)):
		# Cyber circle chip (viewed): a translucent purple/pink
		# box with a glowing orb inside, not a wooden chest.
		var box_col := _pal(x, y, Color(0.62, 0.35, 0.95, 0.45), 1, 0.8)
		box_col.a = 0.45
		var holder2 := Node3D.new()
		holder2.position = p
		add_child(holder2)
		_box(holder2, Vector3(0, 0.06, 0), Vector3(0.80, 0.12, 0.80),
			Color(0.05, 0.04, 0.10))
		var shell := _box(holder2, Vector3(0, 0.48, 0),
			Vector3(0.78, 0.78, 0.78), box_col)
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var orb_arr2: Array = ((_cell_pal_entry(x, y,
			"20" if locked else "19", {}) as Dictionary)
			.get("accent", []) as Array)
		var orb_col2 := Color(0.95, 0.12, 0.12) if locked \
			else Color(0.15, 0.25, 1.0)
		if orb_arr2.size() >= 3:
			orb_col2 = Color(float(orb_arr2[0]), float(orb_arr2[1]),
				float(orb_arr2[2]))
		_sphere(holder2, Vector3(0, 0.34, 0), 0.24, orb_col2,
			Vector3.ONE, 0.8)
		if not locked:
			var top_item2: Dictionary = _circle_items.get(y * _map_w + x, {})
			if not top_item2.is_empty():
				_circle_item(holder2, top_item2)
		return
	var wood := _pal(x, y, Color(0.255, 0.125, 0.060), -1, 0.85)
	var wood_light := _pal_accent(x, y, Color(0.340, 0.180, 0.090)) \
		if locked else _pal(x, y, Color(0.340, 0.180, 0.090), 1, 0.9)
	var wood_dark := wood.darkened(0.45)
	var brass := _pal(x, y, Color(0.760, 0.500, 0.165), 1, 0.75)
	# A chest chip whose saturated colour is not wood/brass
	# (default-r: red bands on a black/grey chest) keeps that
	# colour on its bands and lid instead of generic brass,
	# which read as a brown TV (2026-12-23 live report).
	var chest_acc := _pal_accent(x, y, brass)
	if chest_acc.s > 0.45:
		# Bands only: painting the whole lid the saturated
		# accent made a flat red screen (TV) of the chest.
		brass = chest_acc
	var brass_dark := brass.darkened(0.35)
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
				0.035, 0.16, _obj_dark)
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
			var gcol := Color(0.85, 0.30, 0.38) if not item.has("color") else col
			# Round gem/nut as in Items.bmp (no teardrop tip:
			# a cone on a pink sphere read as a fireball).
			_sphere(holder, Vector3(0, 0.50, 0), 0.16, gcol,
				Vector3(1, 0.72, 1), 0.15)
			_sphere(holder, Vector3(-0.06, 0.56, 0.12), 0.04,
				Color(1, 1, 1), Vector3.ONE, 0.8)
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
		"sack":
			# Tied sack (Items.bmp sprite 7): nuts / food / misc.
			# Bulging tan sack, pinched neck with a knot, and a few
			# round nuts spilled beside it so it reads as nuts.
			_sphere(holder, Vector3(0, 0.52, 0), 0.23,
				Color(0.76, 0.59, 0.37), Vector3(1, 0.92, 1))
			_sphere(holder, Vector3(0, 0.44, 0), 0.24,
				Color(0.70, 0.53, 0.33), Vector3(1, 0.62, 1))
			_cylinder(holder, Vector3(0, 0.74, 0), 0.085, 0.12,
				Color(0.60, 0.44, 0.26))
			var knot := _sphere(holder, Vector3(0.06, 0.83, 0), 0.085,
				Color(0.66, 0.49, 0.29), Vector3(1.35, 0.65, 1))
			knot.rotation_degrees.z = -24
			var knot2 := _sphere(holder, Vector3(-0.07, 0.82, 0), 0.075,
				Color(0.62, 0.46, 0.28), Vector3(1.3, 0.6, 1))
			knot2.rotation_degrees.z = 28
			for np in [Vector3(0.27, 0.40, 0.14), Vector3(0.33, 0.40, -0.05),
					Vector3(0.20, 0.40, 0.28), Vector3(-0.28, 0.40, 0.16)]:
				_sphere(holder, np, 0.055, Color(0.55, 0.38, 0.20),
					Vector3(1, 0.85, 1))
		"ring":
			var torus := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.085
			tm.outer_radius = 0.14
			torus.mesh = tm
			torus.material_override = _mat(gold)
			torus.position = Vector3(0, 0.54, 0)
			torus.rotation_degrees.x = 18
			holder.add_child(torus)
			_sphere(holder, Vector3(0, 0.68, 0.03), 0.06,
				Color(0.85, 0.30, 0.38), Vector3.ONE, 0.4)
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
			Color(_pal(x, y, Color(0.82, 0.86, 0.90), 0, 1.0),
				0.16 - float(i) * 0.025),
			Vector3(1.15, 0.42, 1.15))
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _grass_tuft(p: Vector3, x: int, y: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _hash2(x, y, 21)
	for i in 8:
		var off := Vector3(rng.randf_range(-0.38, 0.38),
			rng.randf_range(0.05, 0.10), rng.randf_range(-0.38, 0.38))
		var blade := _cone(self, p + off, rng.randf_range(0.025, 0.05),
			rng.randf_range(0.14, 0.26),
			_pal(x, y, Color(0.30, 0.58, 0.26), -1, 0.7).lightened(
				rng.randf_range(-0.10, 0.14)))
		blade.rotation_degrees = Vector3(rng.randf_range(-14.0, 14.0), 0,
			rng.randf_range(-14.0, 14.0))


func _flowers(p: Vector3, x: int, y: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _hash2(x, y, 31)
	var cols := [_pal_accent(x, y, Color(0.95, 0.45, 0.55)), _pal(x, y, Color(0.98, 0.85, 0.35), 1, 1.0), Color(0.95, 0.95, 0.95)]
	for i in 9:
		var off := Vector3(rng.randf_range(-0.38, 0.38), 0.0,
			rng.randf_range(-0.38, 0.38))
		_cylinder(self, p + off + Vector3(0, 0.05, 0), 0.012, 0.10,
			Color(0.25, 0.50, 0.24))
		_sphere(self, p + off + Vector3(0, 0.11, 0), 0.045,
			cols[i % cols.size()], Vector3(1.0, 0.65, 1.0))
		_sphere(self, p + off + Vector3(0, 0.135, 0), 0.020,
			Color(0.98, 0.85, 0.35))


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

func _resolve_door_metal(x: int, y: int, metal_n: int, brick_n: int) -> bool:
	# Stable per absolute cell: board-window shifts (entering a
	# building, 57->315 promotion, dead-zone scroll) change which
	# neighbours are visible, and a tie/flip rebuilt an iron door
	# as brick for a moment / from inside (2026-12-23 live
	# report).  First confident reading wins for that cell.
	var key := "%d,%d" % [_origin.x + x, _origin.y + y]
	if _door_metal_cache.size() > 20000:
		_door_metal_cache.clear()
	# An unambiguous reading (only one wall material around the
	# door) always wins, in both directions: a door first seen at
	# the board edge with no neighbours could be cached as metal
	# from its grey chip, and brick walls around it later must be
	# able to correct that (2026-12-23 live report: brick building,
	# grey metal door segment).  Only a mixed/ambiguous reading
	# keeps the first confident one, so scrolling the board window
	# does not flip a corner door back and forth.
	if metal_n > 0 and brick_n == 0:
		_door_metal_cache[key] = true
		return true
	if brick_n > 0 and metal_n == 0:
		_door_metal_cache[key] = false
		return false
	if _door_metal_cache.has(key):
		return bool(_door_metal_cache[key])
	var is_metal := metal_n > brick_n or (metal_n == brick_n and metal_n > 0)
	if metal_n + brick_n > 0:
		_door_metal_cache[key] = is_metal
	return is_metal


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
		secret_entry = _cell_pal_entry(x, y, "3", _metal_pal_entry)
	elif part == "secret_door_brick":
		pal_x = -1
		secret_entry = _cell_pal_entry(x, y, "2", _wall_pal_entry)
	# Metal wall (H) is grey like the original chip (user
	# decision 2026-12-22); the secret metal door (Z) uses the
	# exact same greys so it cannot be told apart.
	var is_metal := part in ["metal_wall", "secret_door_metal"]
	if part in ["door", "door_open", "locked_door", "window_wall"]:
		# A door/window cell takes the material of the wall it sits
		# in: iron-wall doors are iron, brick-wall doors are brick.
		# Building every door cell as brick put a brown brick cell
		# in iron walls (and read as brick/iron swapped).
		var metal_n := 0
		var brick_n := 0
		# Scan along both axes past other doors/windows: the wall
		# material a few cells away still says what this door sits
		# in, even when immediate neighbours are doors or off-board.
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			for step in range(1, 5):
				var np := _part_at(x + dv.x * step, y + dv.y * step)
				if np in ["metal_wall", "secret_door_metal"]:
					metal_n += 5 - step
					break
				elif np in ["wall", "secret_door_brick"]:
					brick_n += 5 - step
					break
				elif np in ["door", "door_open", "locked_door", "window_wall"]:
					continue
				else:
					break
		is_metal = _resolve_door_metal(x, y, metal_n, brick_n)
		# Look at the visible chip itself only when the neighbours
		# say nothing (door first seen at the board edge): in this
		# cell's own sheet, compare the door chip's sampled colour
		# with the plain-wall and metal-wall chips.  The door chip
		# itself is often grey (stone frame / steel leaf) even in a
		# brick building, so letting its colour override brick
		# neighbours turned whole door segments grey metal in brick
		# walls (2026-12-23 live report).  Neighbour material wins.
		var cidx := y * _map_w + x
		var cell_pal: Dictionary = _palette
		if cidx < _cell_palette_grid.size() \
				and _cell_palette_grid[cidx] is Dictionary \
				and not (_cell_palette_grid[cidx] as Dictionary).is_empty():
			cell_pal = _cell_palette_grid[cidx]
		var door_base: Array = ((cell_pal.get(
			str(int(_chip_id_grid[cidx])), {}) as Dictionary)
			.get("base", []) as Array)
		var wall_base: Array = ((cell_pal.get("2", {}) as Dictionary)
			.get("base", []) as Array)
		var metal_base: Array = ((cell_pal.get("3", {}) as Dictionary)
			.get("base", []) as Array)
		if metal_n + brick_n == 0 and door_base.size() == 3 \
				and wall_base.size() == 3 and metal_base.size() == 3:
			var dc := Color(float(door_base[0]), float(door_base[1]),
				float(door_base[2]))
			var wc2 := Color(float(wall_base[0]), float(wall_base[1]),
				float(wall_base[2]))
			var mc := Color(float(metal_base[0]), float(metal_base[1]),
				float(metal_base[2]))
			var d_metal := pow(dc.r - mc.r, 2.0) + pow(dc.g - mc.g, 2.0) + pow(dc.b - mc.b, 2.0)
			var d_wall := pow(dc.r - wc2.r, 2.0) + pow(dc.g - wc2.g, 2.0) + pow(dc.b - wc2.b, 2.0)
			if dc.s < 0.20 or d_metal < d_wall:
				is_metal = true
	# Wall colour and face design are the wall chip's own
	# (sheet7 / sheet8), sampled in every sheet: Astral01 is
	# plain peach / plain grey speckle with no brick courses,
	# Mansion is wood planks, cyber a dark circuit panel,
	# Field foliage, Base grey-brown brick.  Hardcoded grey
	# metal + brown brick for every sheet matched none of
	# them (2026-12-23 live report, BMP/model side by side).
	# Secret doors borrow the plain wall entry + design, so
	# they stay indistinguishable.
	var wcidx := y * _map_w + x
	var cell_pal2: Dictionary = _palette
	if wcidx < _cell_palette_grid.size() \
			and _cell_palette_grid[wcidx] is Dictionary \
			and not (_cell_palette_grid[wcidx] as Dictionary).is_empty():
		cell_pal2 = _cell_palette_grid[wcidx]
	var wall_entry: Dictionary = cell_pal2.get("3" if is_metal else "2", {})
	if wall_entry.is_empty():
		wall_entry = secret_entry
	var design := String(_ctx_profile.get(
		"metal_design" if is_metal else "wall_design", ""))
	if design == "":
		design = "panel" if bool(_ctx_profile.get("panel", false)) else "brick"
	var base_col := _pal_entry(wall_entry,
		Color(0.58, 0.60, 0.64) if is_metal else Color(0.62, 0.45, 0.34), 0, 1.0)
	var dark_col := _pal_entry(wall_entry, base_col.darkened(0.30), -1, 1.0)
	var light_col := _pal_entry(wall_entry, base_col.lightened(0.25), 1, 1.0)
	var accent_arr: Array = wall_entry.get("accent", [])
	var accent_col := Color(float(accent_arr[0]), float(accent_arr[1]),
		float(accent_arr[2])).srgb_to_linear() if accent_arr.size() >= 3 \
		else light_col
	# Mortar/grout body behind brick, block and tile faces is
	# the chip's light tone; other designs show the base tone.
	# Per-cell tone drift (world-space, so a long wall grades
	# light/dark instead of repeating one flat colour; secret
	# doors drift like any wall cell, so nothing gives them away).
	var plaster := _vary(light_col, x, y, 0.055) \
		if design in ["brick", "block", "tile", "cracked_wall"] else _vary(base_col, x, y, 0.055)
	if design in ["plank", "shelf"]:
		plaster = _vary(dark_col, x, y, 0.055)
	_box(holder, p + Vector3(0, 0.14, 0), Vector3(1.0, 0.28, 1.0),
		_vary(dark_col, x, y, 0.05))
	_box(holder, p + Vector3(0, wall_h / 2.0 + 0.1, 0), Vector3(1.0, wall_h, 1.0), plaster)
	# Wall-top cap in the chip's own tone (slightly darkened),
	# with a hair of per-cell size/height unevenness so the
	# roofline is not machined straight.
	var cap_hv := float(_hash2(x * 13, y * 17, 401) % 100) / 100.0
	_box(holder, p + Vector3(0, wall_h + 0.095 + cap_hv * 0.012, 0),
		Vector3(0.945 + cap_hv * 0.04, 0.05, 0.945 + (1.0 - cap_hv) * 0.04),
		_vary(base_col.darkened(0.08), x, y, 0.045))
	var timber := dark_col
	var bands := [wall_h - 0.02] if design in ["brick", "block", "plank", "cracked_wall"] else []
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
	# Face pattern on exposed sides, following the chip design.
	for dir_v2 in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		var dir2: Vector2i = dir_v2
		if _part_at(x + dir2.x, y + dir2.y) in WALL_PARTS:
			continue
		var face_off := Vector3(dir2.x * 0.5, 0, dir2.y * 0.5)
		var tang := Vector3(dir2.y, 0, dir2.x)
		var face_box := func(off: float, yy: float, wdt: float, hgt: float,
				col: Color, emit: float = 0.0, depth: float = 0.0) -> void:
			# depth: how far this face element stands proud of
			# the wall plane (bricks / boards / tiles are never
			# perfectly flush; 2026-12-24 user request).
			var bp: Vector3 = p + face_off * (1.02 + depth * 2.0) \
				+ tang * off + Vector3(0, yy, 0)
			if dir2.y != 0:
				_box(holder, bp, Vector3(wdt, hgt, 0.03), col, emit)
			else:
				_box(holder, bp, Vector3(0.03, hgt, wdt), col, emit)
		match design:
			"panel":
				# Circuit traces and glowing nodes on the panel.
				for row in 3:
					var ly2 := 0.35 + float(row) * (wall_h - 0.5) / 3.0
					var seg_off := -0.22 if (row + x + y) % 2 == 0 else 0.18
					face_box.call(seg_off, ly2, 0.52, 0.025, light_col, 0.35)
					var node_p: Vector3 = p + face_off * 1.03 \
						+ tang * (seg_off + 0.28) + Vector3(0, ly2, 0)
					_sphere(holder, node_p, 0.035, accent_col, Vector3.ONE, 0.8)
				face_box.call(0.0, wall_h - 0.06, 0.98, 0.04, dark_col)
				face_box.call(0.0, 0.16, 0.98, 0.04, dark_col)
			"cracked_wall":
				# Ruined masonry (Desolate): irregular courses,
				# missing/dark stones, stair-step cracks running
				# down the face.
				for row in 6:
					var by2 := 0.20 + (float(row) + 0.5) * (wall_h - 0.12) / 6.0
					var bh2 := (wall_h - 0.12) / 6.0 - 0.045
					var centers2: Array = [-0.375, -0.125, 0.125, 0.375] \
						if row % 2 == 0 else [-0.44, -0.25, 0.0, 0.25, 0.44]
					for ci2 in centers2.size():
						var hv7 := float(_hash2(x * 7 + ci2 * 13 + dir2.x * 3,
							y * 11 + row * 17 + dir2.y * 5, 97) % 100) / 100.0
						if hv7 > 0.88:
							continue  # fallen stone: mortar shows
						var bcol3 := base_col.lightened(hv7 * 0.22 - 0.10)
						if hv7 < 0.22:
							bcol3 = dark_col
						face_box.call(float(centers2[ci2]), by2,
							0.11 if absi(int(float(centers2[ci2]) * 100.0)) == 44 else 0.215,
							bh2, bcol3)
				for crack in 3:
					var cx0 := -0.34 + float(crack) * 0.32 + float(_hash2(x + crack * 7, y + dir2.x, 149) % 20) / 100.0
					for step_i in 7:
						face_box.call(cx0 + float(step_i % 2) * 0.055 - float(step_i) * 0.018,
							wall_h - 0.12 - float(step_i) * (wall_h - 0.30) / 7.0,
							0.035, (wall_h - 0.30) / 7.0 + 0.02,
							Color(0.05, 0.04, 0.035))
			"brick", "block":
				var rows := 7 if design == "brick" else 4
				for row in rows:
					var by := 0.20 + (float(row) + 0.5) * (wall_h - 0.12) / float(rows)
					var bh := (wall_h - 0.12) / float(rows) - 0.035
					var centers: Array = [-0.375, -0.125, 0.125, 0.375] \
						if row % 2 == 0 else [-0.44, -0.25, 0.0, 0.25, 0.44]
					if design == "block":
						centers = [-0.25, 0.25] if row % 2 == 0 else [-0.44, 0.0, 0.44]
					for ci in centers.size():
						var off: float = centers[ci]
						var bw := 0.11 if absi(int(off * 100.0)) == 44 \
							else (0.46 if design == "block" else 0.215)
						if design == "block" and absi(int(off * 100.0)) == 44:
							bw = 0.11
						var hv := float(_hash2(x * 7 + ci * 13 + dir2.x * 3,
							y * 11 + row * 17 + dir2.y * 5, 97) % 100) / 100.0
						var bcol := base_col.lightened(hv * 0.26 - 0.10)
						if hv > 0.80:
							bcol = bcol.darkened(0.22)
						elif hv < 0.14:
							bcol = bcol.lightened(0.10)
						face_box.call(off, by + (hv - 0.5) * 0.012, bw, bh,
							bcol, 0.0, hv * 0.011)
			"tile":
				for row in 4:
					for ci in 4:
						var hv2 := float(_hash2(x * 3 + ci, y * 5 + row, 101) % 100) / 100.0
						face_box.call(-0.375 + ci * 0.25,
							0.22 + (float(row) + 0.5) * (wall_h - 0.16) / 4.0,
							0.225, (wall_h - 0.16) / 4.0 - 0.03,
							base_col.lightened(hv2 * 0.22 - 0.08), 0.0, hv2 * 0.008)
			"shoji":
				# Shoji screen wall: white paper panels in a
				# dark wood lattice grid.
				face_box.call(0.0, wall_h * 0.52, 0.94, wall_h - 0.16,
					Color(0.93, 0.90, 0.82).srgb_to_linear())
				for ci3 in 5:
					face_box.call(-0.40 + float(ci3) * 0.20, wall_h * 0.52,
						0.035, wall_h - 0.12, dark_col)
				for row2 in 5:
					face_box.call(0.0, 0.22 + float(row2) * (wall_h - 0.30) / 4.0,
						0.94, 0.035, dark_col)
			"plank_h":
				# Horizontal wood boards (Galley ship walls).
				for row in 7:
					var hy := 0.18 + (float(row) + 0.5) * (wall_h - 0.10) / 7.0
					var hv7b := float(_hash2(x * 7 + row * 13 + dir2.x, y * 11 + dir2.y, 419) % 100) / 100.0
					face_box.call(0.0, hy + (hv7b - 0.5) * 0.010, 0.98,
						(wall_h - 0.10) / 7.0 - 0.025,
						base_col.lightened(hv7b * 0.24 - 0.09), 0.0, hv7b * 0.009)
					face_box.call(-0.22 if row % 2 == 0 else 0.24, hy,
						0.03, (wall_h - 0.10) / 7.0 - 0.02, dark_col)
			"plank":
				for ci in 5:
					var hv3 := float(_hash2(x * 3 + ci, y, 103) % 100) / 100.0
					face_box.call(-0.40 + ci * 0.20 + (hv3 - 0.5) * 0.012,
						wall_h / 2.0 + 0.08,
						0.175, wall_h - 0.06,
						base_col.lightened(hv3 * 0.24 - 0.09), 0.0, hv3 * 0.009)
			"stripes":
				for row in 6:
					var scol: Color = [base_col, dark_col, light_col][row % 3]
					face_box.call(0.0, 0.18 + (float(row) + 0.5) * (wall_h - 0.10) / 6.0,
						0.98, (wall_h - 0.10) / 6.0 - 0.02, scol)
			"shelf":
				for row in 3:
					var sy := 0.35 + float(row) * (wall_h - 0.5) / 3.0
					face_box.call(0.0, sy - 0.16, 0.94, 0.05, dark_col)
					for ci in 5:
						var bcol2: Color = [base_col, light_col, accent_col][(row + ci) % 3]
						face_box.call(-0.36 + ci * 0.18, sy, 0.13, 0.30, bcol2)
			"foliage":
				for i in 9:
					var hv4 := float(_hash2(x * 9 + i, y * 7, 107) % 100) / 100.0
					var off4 := -0.38 + float(i % 3) * 0.38 + (hv4 - 0.5) * 0.10
					var yy4 := 0.35 + float(i / 3) * (wall_h - 0.5) / 3.0
					var blob_p: Vector3 = p + face_off * 1.04 + tang * off4 + Vector3(0, yy4, 0)
					_sphere(holder, blob_p, 0.20,
						[base_col, dark_col, light_col][i % 3],
						Vector3(1.0, 0.9, 0.45) if dir2.y != 0 else Vector3(0.45, 0.9, 1.0),
						0.0, true)
			_:  # plain: speckle only, no courses (Astral01 etc.)
				for i in 16:
					var hv5 := float(_hash2(x * 11 + i * 3, y * 13 + i, 109) % 100) / 100.0
					var hv6 := float(_hash2(x * 5 + i, y * 17 + i * 7, 113) % 100) / 100.0
					face_box.call(-0.42 + hv5 * 0.84,
						0.25 + hv6 * (wall_h - 0.35),
						0.05 + hv6 * 0.09, 0.04 + hv5 * 0.07,
						(light_col if i % 3 == 0 else dark_col).lightened(hv5 * 0.16 - 0.08),
						0.0, hv6 * 0.006)
		# Grime / wear patches: soft translucent stains at
		# deterministic spots per face, heavier low on the wall
		# (splash dirt), odd pale worn patch higher up.  Panel /
		# shoji / shelf stay clean; secret doors match plain wall.
		if not (design in ["panel", "shoji", "shelf"]):
			for gi in 4:
				var gh1 := float(_hash2(x * 19 + gi * 7 + dir2.x * 3, y * 23 + gi * 11 + dir2.y * 5, 431) % 100) / 100.0
				var gh2 := float(_hash2(x * 29 + gi * 13, y * 31 + gi * 17, 433) % 100) / 100.0
				var gy := 0.16 + gh2 * gh2 * (wall_h - 0.30)
				var gw := 0.16 + gh1 * 0.30
				var ghgt := 0.10 + gh2 * 0.22
				var gcol := Color(0.16, 0.13, 0.10, 0.16 + gh1 * 0.14) if gi < 3 else Color(0.92, 0.90, 0.84, 0.10)
				var gp: Vector3 = p + face_off * 1.045 + tang * (-0.34 + gh1 * 0.68) + Vector3(0, gy, 0)
				var gbox: MeshInstance3D
				if dir2.y != 0:
					gbox = _box(holder, gp, Vector3(gw, ghgt, 0.012), gcol)
					gbox.rotation_degrees.z = (gh2 - 0.5) * 14.0
				else:
					gbox = _box(holder, gp, Vector3(0.012, ghgt, gw), gcol)
					gbox.rotation_degrees.x = (gh2 - 0.5) * 14.0
				gbox.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_box(holder, p + face_off + Vector3(0, 0.10, 0),
			Vector3(0.98 if dir2.y != 0 else 0.04, 0.20,
				0.04 if dir2.y != 0 else 0.98), Color(0.10, 0.09, 0.08, 0.35))
	# Cornice / eave trim in the chip's dark tone.
	var eave_col := dark_col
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
	# Panels on every exposed face, not only the exterior one:
	# from inside, the back of an iron door used to show the bare
	# wall face and read as a brick door (2026-12-23 live report
	# "outside iron, inside brick").  Iron doors get a steel leaf.
	var faces: Array = []
	for fd in [[0, 1, 0.0], [1, 0, 90.0], [0, -1, 180.0], [-1, 0, -90.0]]:
		if not (_part_at(x + int(fd[0]), y + int(fd[1])) in WALL_PARTS):
			faces.append(float(fd[2]))
	if faces.is_empty():
		faces.append(face)
	if part in ["door", "door_open", "locked_door"]:
		# Brick-wall doors get a wooden leaf.  Blending the door
		# chip palette in strongly made the leaf grey like the
		# chip's stone frame, so the door read as metal even in a
		# brick wall; keep only a slight tint from the chip.
		var panel_door := design == "panel"
		# Door leaf is the door chip's own colour in every
		# sheet (Astral01 brown double door, cyber dark panel,
		# default grey), not a generic wood/steel tint.
		var door_col := _vary(_pal(x, y, Color(0.45, 0.30, 0.18), 0, 1.0), x, y, 0.02)
		var door_dark := _pal(x, y, door_col.darkened(0.35), -1, 1.0)
		for face_v in faces:
			var dh := Node3D.new()
			dh.position = p
			dh.rotation_degrees.y = float(face_v)
			holder.add_child(dh)
			if part == "door_open":
				var leaf := _box(dh, Vector3(-0.42, 0.62, 0.72),
					Vector3(0.52, 1.24, 0.06), door_col)
				leaf.rotation_degrees.y = 62.0
				_box(dh, Vector3(0.05, 0.62, 0.5), Vector3(0.42, 1.24, 0.03),
					Color(0.10, 0.08, 0.07))
			else:
				# Double leaf with centre seam and panel insets,
				# as drawn in the door chips of most sheets.
				_box(dh, Vector3(0, 0.62, 0.485), Vector3(0.64, 1.30, 0.04), door_dark)
				for lx in [-0.155, 0.155]:
					_box(dh, Vector3(lx, 0.62, 0.51), Vector3(0.29, 1.24, 0.05), door_col)
					_box(dh, Vector3(lx, 0.92, 0.54), Vector3(0.20, 0.42, 0.02),
						door_col.lightened(0.10))
					_box(dh, Vector3(lx, 0.34, 0.54), Vector3(0.20, 0.42, 0.02),
						door_col.darkened(0.08))
			_box(dh, Vector3(0, 1.30, 0.52), Vector3(0.70, 0.1, 0.06), timber)
			if is_metal:
				for rx in [-0.18, 0.18]:
					for ry in [0.22, 1.02]:
						_sphere(dh, Vector3(rx, ry, 0.55), 0.028,
							Color(0.62, 0.66, 0.72))
			if part == "locked_door" and not panel_door:
				# Chip 12: a broad shield plate with a keyhole
				# across the upper door, in the chip's light tone.
				var shield := _sphere(dh, Vector3(0, 0.88, 0.55), 0.30,
					_pal(x, y, Color(0.72, 0.74, 0.78), 1, 1.0),
					Vector3(1.05, 0.85, 0.22))
				shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_box(dh, Vector3(0, 0.90, 0.63), Vector3(0.07, 0.16, 0.03),
					Color(0.08, 0.07, 0.06))
				_sphere(dh, Vector3(0, 0.98, 0.63), 0.045, Color(0.08, 0.07, 0.06))
			elif panel_door:
				# Cyber door chip (viewed): a glowing orb on the
				# dark panel, blue for a door, red when locked.
				var orb_arr: Array = ((_cell_pal_entry(x, y,
					"7" if part == "locked_door" else "6", {}) as Dictionary)
					.get("accent", []) as Array)
				var orb_col := Color(0.95, 0.12, 0.12) \
					if part == "locked_door" else Color(0.15, 0.25, 1.0)
				if orb_arr.size() >= 3:
					orb_col = Color(float(orb_arr[0]), float(orb_arr[1]),
						float(orb_arr[2]))
				_sphere(dh, Vector3(0, 0.72, 0.58), 0.19, orb_col,
					Vector3(1, 1, 0.55), 0.85)
			else:
				_sphere(dh, Vector3(0.17, 0.62, 0.56), 0.045,
					Color(0.85, 0.70, 0.30))
			_box(dh, Vector3(0, 0.04, 0.62), Vector3(0.7, 0.08, 0.3), Color(0.62, 0.60, 0.58))
	elif part == "window_wall":
		for face_v in faces:
			var wh := Node3D.new()
			wh.position = p
			wh.rotation_degrees.y = float(face_v)
			holder.add_child(wh)
			_window_panel(wh, Vector3(0, 0.95, 0.5), 0.0, dark_col, _pal(x, y, Color(1.0, 0.82, 0.45), 1, 0.9))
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


func _rock_color(base_in: Color, wx: float, wy: float, wz: float) -> Color:
	var base := _adapt_color(base_in)
	# Vertex colour for the rock mass: gentle world-space tone drift
	# plus strata bands keyed to absolute height (gently waved), so
	# a band runs unbroken across cells and continues from the face
	# up over the top surface instead of stopping at the rim.
	var drift := 1.0 + 0.07 * sin(wx * 0.53 + wz * 0.31) \
		+ 0.04 * sin(wz * 0.47 - wx * 0.23 + 1.7) \
		+ _value_noise(wx, wz, 1.8, 953) * 0.06
	var rstain := clampf((_value_noise(wx, wz, 2.6, 967) - 0.22) / 0.55, 0.0, 1.0)
	var c := Color(base.r * drift * (1.0 - rstain * 0.10),
		base.g * drift * (1.0 - rstain * 0.13),
		base.b * drift * (1.0 - rstain * 0.16), base.a)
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
	_apply_surface_texture(m, 1.05)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.95, 0.95, 0.95)
	m.roughness = 1.0
	# Double-sided (v0.1.88, live report 2026-12-25: rock /
	# mountain looked chipped with the polygon interior
	# showing).  The rock mass is a hollow shell (height-field
	# top + side strips); wherever a slit opened -- a taller
	# cliff neighbour, the occlusion fade -- backface culling
	# showed straight through the inside of the far wall.
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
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
		# Skip only a same-part neighbour: identical height
		# function, so the shared top edge matches exactly.
		# cliff (base 2.3) against rock_wall (1.9), or a "rock"
		# cell rendered as cliff, leaves a vertical slit into
		# the hollow shell if the side is omitted (v0.1.88).
		if _part_at(x + d.x, y + d.y) == part:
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
	var glass_col := _pal(x, y, Color(0.62, 0.82, 0.92, 0.42), 0, 1.0)
	glass_col.a = 0.55
	var cube := _box(holder, p + Vector3(0, 0.78, 0),
		Vector3(0.96, 1.56, 0.96), glass_col)
	cube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Inner core: a smaller, brighter crystal inside, offset a
	# little so the block has internal depth instead of reading as
	# an empty transparent box.
	var core_col := glass_col.lightened(0.35)
	core_col.a = 0.22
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
				Color(1, 1, 1, 0.25), 0.15)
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
		if np in ["fence", "bars", "rail_fence", "chain_fence"]:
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


func _bars_variant(x: int = -1, y: int = -1) -> String:
	# The same terrain is drawn differently by different chip sheets,
	# and the 3D part follows the sheet in use (user principle
	# 2026-12-22: if a chip's design was altered, match that design).
	# Most town/field sheets show pale stone pillars with dark iron
	# between them; Dun/Town_Gray/Snow/default show a heavy framed
	# grille; Castle/Prison/Modern show a metal gate panel;
	# TownMap/Town_Night cap the pillars with blue orbs.
	var sheet_name := _cell_sheet_at(x, y) + ".bmp" if x >= 0 else _chip_sheet
	match sheet_name:
		"dun.bmp", "town_gray.bmp", "snow_field.bmp", "default.bmp":
			return "frame"
		"castle.bmp", "prison.bmp", "modern.bmp":
			return "gate"
		"townmap.bmp", "town_night.bmp":
			return "orb"
		_:
			return "frame" if String(_mapset_style(sheet_name.replace(".bmp", ""))["style"]) == "dungeon" else "pillar"


func _rail_fence_cell(p: Vector3, x: int, y: int) -> void:
	# Chip 9 on default-family sheets is a framed rail fence:
	# pale (white on default) posts and three horizontal rails,
	# with plain ground showing through the openings -- the
	# white part is the fence and behind it is just ground
	# (2026-12-23 live report; it was built as a shelf with
	# green/white blocks, i.e. fence and ground inverted).
	# Frame colour comes from the chip itself (_pal_fence), so
	# black 2syoku, purple night, mint kaitei and cream volcano
	# keep their own fence; the floor under it is the
	# surrounding ground, laid by the caller.  Panels follow
	# only connected directions like bars/fence, so corners
	# turn and a missing cell stays an opening.  Posts reach
	# below the ground plane like every other model.
	var holder := Node3D.new()
	_register_wall_holder(holder, x, y)
	var frame := _vary(_pal_fence(x, y, Color(0.92, 0.92, 0.90)), x, y, 0.03)
	var outline := _pal_fence(x, y, Color(0.32, 0.32, 0.32), -1)
	var hi := frame.lightened(0.10)
	var post_at := func(pos: Vector3) -> void:
		_box(holder, pos + Vector3(0, 0.36, 0),
			Vector3(0.11, 1.22, 0.11), frame)
		_box(holder, pos + Vector3(0, 0.99, 0),
			Vector3(0.16, 0.07, 0.16), outline)
	for seg in _fence_segments(x, y, "rail_fence"):
		var d: Vector2i = seg["dir"]
		var dv := Vector3(d.x, 0, d.y)
		var len: float = seg["len"]
		# Three rails (low / waist / head) with the dark shadow
		# line under each that the chip draws, and a pale top
		# edge on the head rail.
		for h in [0.18, 0.50, 0.82]:
			var rail_pos := p + dv * (len * 0.5) + Vector3(0, h, 0)
			var rail_size := Vector3(len, 0.13, 0.09) if d.x != 0 \
				else Vector3(0.09, 0.13, len)
			_box(holder, rail_pos, rail_size, frame)
			var shade_pos := p + dv * (len * 0.5) + Vector3(0, h - 0.085, 0)
			var shade_size := Vector3(len, 0.04, 0.10) if d.x != 0 \
				else Vector3(0.10, 0.04, len)
			_box(holder, shade_pos, shade_size, outline)
		var top_pos := p + dv * (len * 0.5) + Vector3(0, 0.90, 0)
		var top_size := Vector3(len, 0.035, 0.11) if d.x != 0 \
			else Vector3(0.11, 0.035, len)
		_box(holder, top_pos, top_size, hi)
		# Posts at the chip's thirds: one inside this half-cell
		# and one on the boundary (drawn once, by the east /
		# south cell, or at a terminal end post).
		post_at.call(p + dv * 0.17)
		if seg["end_post"] or d.x > 0 or d.y > 0:
			post_at.call(p + dv * len)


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
	var variant := _bars_variant(x, y)
	var framed := variant in ["frame", "gate"]
	var iron := _pal(x, y, Color(0.36, 0.38, 0.42), 0, 1.0)
	var dark := iron.darkened(0.30)
	var bar_col := iron.lightened(0.10)
	# Pillar tone follows the sheet: Darkness pillars are blue-grey,
	# Autumn reddish, Gloomy/Graveyard grey-green, the rest pale stone.
	var stone_base := Color(0.64, 0.62, 0.57)
	match _cell_sheet_at(x, y) + ".bmp":
		"darkness.bmp":
			stone_base = Color(0.42, 0.46, 0.72)
		"autumn.bmp":
			stone_base = Color(0.72, 0.52, 0.46)
		"gloomy.bmp", "graveyard.bmp":
			stone_base = Color(0.52, 0.56, 0.50)
		"desolate.bmp", "ruin.bmp":
			stone_base = Color(0.68, 0.63, 0.54)
	var stone := _vary(_pal(x, y, stone_base, 1, 1.0), x, y, 0.04)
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
			[0.50 - shrink, wall_h + 0.01, 1.0, 0.10, 0.05, col.darkened(0.32)],
			[0.46 - shrink, wall_h + 0.13, 1.0, 0.09, 0.22 - shrink * 2.0, col],
			[0.44 - shrink, wall_h + 0.20, 1.0, 0.06, 0.18 - shrink * 2.0, col.lightened(0.14)],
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



func _window_panel(parent: Node, pos: Vector3, rot_y: float,
		frame_col: Color = Color(0.42, 0.30, 0.20),
		glass_col: Color = Color(1.0, 0.82, 0.45)) -> void:
	# Frame/glass follow the window chip of the sheet in use.
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = rot_y
	parent.add_child(holder)
	_box(holder, Vector3(0, -0.06, 0), Vector3(0.52, 0.62, 0.06), frame_col)
	var arch := _cylinder(holder, Vector3(0, 0.25, 0), 0.26, 0.06, frame_col)
	arch.rotation_degrees.x = 90.0
	_box(holder, Vector3(0, -0.06, 0.02), Vector3(0.42, 0.52, 0.04),
		glass_col, 0.45)
	var arch_g := _cylinder(holder, Vector3(0, 0.25, 0.02), 0.20, 0.04,
		glass_col, 0.45)
	arch_g.rotation_degrees.x = 90.0
	_box(holder, Vector3(0, 0.02, 0.045), Vector3(0.05, 0.72, 0.02), frame_col)
	_box(holder, Vector3(0, 0.08, 0.045), Vector3(0.42, 0.05, 0.02), frame_col)
	_box(holder, Vector3(0, -0.42, 0.03), Vector3(0.56, 0.07, 0.10), frame_col)


func _tree(p: Vector3, x: int, y: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _hash2(x, y, 51)
	var s := rng.randf_range(0.78, 1.08)
	var off := Vector3(rng.randf_range(-0.09, 0.09), 0, rng.randf_range(-0.09, 0.09))
	var base_p := p + off
	var bark: Color = _pal(x, y, Color(0.45, 0.32, 0.20), -1, 1.0)
	var bark_dark := bark.darkened(0.28)
	# Root flare: roots dive below the ground plane (every
	# model extends under the surface) and grip the soil.
	for i in 5:
		var ra := rng.randf_range(0.0, TAU)
		_branch(self, base_p + Vector3(0, 0.16 * s, 0),
			base_p + Vector3(cos(ra) * 0.30 * s, -0.14, sin(ra) * 0.30 * s),
			0.055 * s, bark_dark)
	# Tapered, slightly leaning trunk in two segments with a
	# knot bump, instead of a straight pole.
	var lean := Vector3(rng.randf_range(-0.07, 0.07), 0, rng.randf_range(-0.07, 0.07)) * s
	var mid_p := base_p + lean * 0.5 + Vector3(0, 0.46 * s, 0)
	var top_p := base_p + lean + Vector3(0, 0.88 * s, 0)
	_branch(self, base_p + Vector3(0, -0.12, 0), mid_p, 0.13 * s, bark)
	_branch(self, mid_p, top_p, 0.085 * s, bark)
	_sphere(self, mid_p + Vector3(0.07 * s, -0.05 * s, 0.05 * s),
		0.055 * s, bark_dark, Vector3(1.0, 0.8, 1.0))
	var greens := [Color(0.24, 0.52, 0.26), Color(0.30, 0.60, 0.28), Color(0.20, 0.46, 0.30)]
	var g: Color = _pal(x, y, greens[_hash2(x, y, 53) % greens.size()], 0, 1.0).darkened(0.22)
	# Branches reach into the canopy; each carries leaf
	# clusters at its tip so foliage hangs on structure.
	var tips: Array = []
	for i in 6:
		var a := rng.randf_range(0.0, TAU)
		var reach := rng.randf_range(0.24, 0.42) * s
		var tip := top_p + Vector3(cos(a) * reach,
			rng.randf_range(0.10, 0.42) * s, sin(a) * reach)
		tips.append(tip)
		_branch(self, top_p - Vector3(0, rng.randf_range(0.0, 0.18) * s, 0),
			tip, 0.045 * s, bark_dark)
		var twig := tip + Vector3(cos(a + 0.7) * 0.16 * s,
			0.14 * s, sin(a + 0.7) * 0.16 * s)
		_branch(self, tip, twig, 0.022 * s, bark_dark)
		tips.append(twig)
	# Layered canopy: dark inner core, mid clusters on the
	# branch tips, pale sunlit caps on top.  Faceted spheres
	# read as leaf-cluster planes, not smooth balls.
	for i in 7:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(0.0, 0.20) * s
		_sphere(self, top_p + Vector3(cos(a) * r,
			(0.22 + rng.randf_range(0.0, 0.22)) * s, sin(a) * r),
			rng.randf_range(0.16, 0.24) * s, g.darkened(rng.randf_range(0.22, 0.38)),
			Vector3(1.0, 0.82, 1.0), 0.0, true)
	for tip_v in tips:
		var tip: Vector3 = tip_v
		var blob := _sphere(self, tip + Vector3(0, 0.06 * s, 0),
			rng.randf_range(0.13, 0.21) * s,
			g.lightened(rng.randf_range(-0.10, 0.06)),
			Vector3(rng.randf_range(0.9, 1.15), rng.randf_range(0.75, 0.92),
				rng.randf_range(0.9, 1.15)), 0.0, true)
		blob.rotation_degrees.y = rng.randf_range(0.0, 180.0)
	for i in 5:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(0.02, 0.24) * s
		_sphere(self, top_p + Vector3(cos(a) * r,
			(0.52 + rng.randf_range(0.0, 0.16)) * s, sin(a) * r),
			rng.randf_range(0.11, 0.18) * s, g.lightened(rng.randf_range(0.04, 0.12)),
			Vector3(1.05, 0.78, 1.05), 0.0, true)
	# Undergrowth: grass tufts and fallen-leaf litter at the foot.
	for i in 5:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(0.24, 0.44) * s
		_cone(self, base_p + Vector3(cos(a) * r, 0.07, sin(a) * r),
			0.07 * s, 0.16 * s, g.darkened(0.10))

func _angular_rock(parent: Node, pos: Vector3, radius: float,
		color: Color, seed_v: int, scale_v: Vector3,
		rot_y: float) -> MeshInstance3D:
	# One faceted boulder: a coarse displaced sphere (9x6) with
	# flat-shaded faces, per-face tone steps and faint strata, so
	# it reads as broken rock.  Smooth spheres clustered together
	# read as potatoes (user report 2026-12-23), so no _sphere here.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var lon := 12
	var lat := 8
	var lean := rng.randf_range(-0.16, 0.16)
	var grid: Array = []
	for j in lat + 1:
		var phi := -PI / 2.0 + PI * float(j) / float(lat)
		var row: Array = []
		for i in lon:
			var th := TAU * float(i) / float(lon)
			# Gentle displacement: strong per-vertex noise
			# on a coarse sphere read as a cone / pyramid,
			# while the chip rock is a round boulder
			# (2026-12-23 live report).
			var disp := rng.randf_range(0.90, 1.08)
			if j == 0 or j == lat:
				disp = rng.randf_range(0.92, 1.0)
			var v := Vector3(cos(phi) * cos(th), sin(phi),
				cos(phi) * sin(th)) * disp
			v.x += v.y * lean
			if v.y < -0.45:
				v.y = -0.45 - (-0.45 - v.y) * 0.22
			row.append(Vector3(v.x * radius * scale_v.x,
				v.y * radius * scale_v.y, v.z * radius * scale_v.z))
		grid.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face_i := 0
	for j in lat:
		for i in lon:
			var a: Vector3 = grid[j][i]
			var b: Vector3 = grid[j][(i + 1) % lon]
			var c: Vector3 = grid[j + 1][i]
			var d: Vector3 = grid[j + 1][(i + 1) % lon]
			for tri in [[a, c, b], [b, c, d]]:
				var nrm: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0])
				if nrm.length() < 0.000001:
					continue
				nrm = nrm.normalized()
				var cen: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
				var order: Array = tri
				if nrm.dot(cen) < 0.0:
					order = [tri[0], tri[2], tri[1]]
					nrm = -nrm
				var frng := RandomNumberGenerator.new()
				frng.seed = seed_v * 131 + face_i * 17 + 7
				face_i += 1
				var f := frng.randf_range(0.78, 1.14)
				# Strata: a darker band at a fixed relative height,
				# plus a paler weathered top.
				var rel_y := cen.y / maxf(radius * scale_v.y, 0.01)
				if absf(rel_y + 0.05) < 0.16:
					f *= 0.82
				elif rel_y > 0.55:
					f *= 1.10
				elif rel_y < -0.35:
					f *= 0.86
				var fc := Color(color.r * f, color.g * f,
					color.b * f, color.a)
				for vtx in order:
					st.set_color(fc.linear_to_srgb())
					st.set_normal(nrm)
					st.add_vertex(vtx)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = pos
	mi.rotation_degrees.y = rot_y
	mi.material_override = _rock_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _rock_tone(col: Color) -> Color:
	# Chip palettes can be warm tan, the same tone as the dry
	# ground around the rock; a rock that matches the soil reads
	# as a potato.  Pull it toward grey and deepen it a little,
	# keeping the mapset's hue as a tint only.
	var lum := 0.299 * col.r + 0.587 * col.g + 0.114 * col.b
	var grey := Color(lum, lum, lum, col.a)
	return col.lerp(grey, 0.18)


func _rock(p: Vector3, x: int, y: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _hash2(x, y, 61)
	var base_col := _rock_tone(_vary(
		_pal(x, y, Color(0.55, 0.56, 0.60)), x, y, 0.05))
	# Main boulder plus two broken-off shards at its foot and a
	# couple of small angular pebbles: one rock with a silhouette,
	# not a pile of round lumps.
	var main_r := rng.randf_range(0.40, 0.47)
	_angular_rock(self,
		p + Vector3(rng.randf_range(-0.04, 0.04), main_r * 0.46,
			rng.randf_range(-0.04, 0.04)),
		main_r, base_col, _hash2(x, y, 67),
		Vector3(rng.randf_range(0.98, 1.10), rng.randf_range(0.74, 0.88),
			rng.randf_range(0.90, 1.02)),
		rng.randf_range(0.0, 360.0))
	for i in 2:
		var a := rng.randf_range(0.0, TAU)
		var rr := rng.randf_range(0.30, 0.40)
		var sr := rng.randf_range(0.13, 0.20)
		_angular_rock(self,
			p + Vector3(cos(a) * rr, sr * 0.45, sin(a) * rr),
			sr, base_col.darkened(rng.randf_range(0.0, 0.14)),
			_hash2(x, y, 71 + i),
			Vector3(1.1, 0.75, 0.9), rng.randf_range(0.0, 360.0))
	for i in 3:
		var a2 := rng.randf_range(0.0, TAU)
		var rr2 := rng.randf_range(0.34, 0.46)
		var pr := rng.randf_range(0.05, 0.09)
		_angular_rock(self,
			p + Vector3(cos(a2) * rr2, pr * 0.45, sin(a2) * rr2),
			pr, base_col.darkened(rng.randf_range(0.05, 0.20)),
			_hash2(x, y, 79 + i),
			Vector3(1.15, 0.7, 0.9), rng.randf_range(0.0, 360.0))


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


func _stairs(p: Vector3, direction: String = "up") -> void:
	# The server sends '>' and '<' as distinct bytes, so up and
	# down stairs are told apart exactly as in 2D.  Up stairs
	# climb toward the north to a raised landing; down stairs
	# descend into a dark stairwell mouth with the steps sinking
	# below ground level and a shadowed opening at the far end.
	if direction == "down":
		_box(self, p + Vector3(0, -0.30, -0.30), Vector3(0.92, 0.06, 0.42),
			Color(0.05, 0.05, 0.07))
		for i in 4:
			var top := -0.02 - 0.11 * float(i)
			var dz := 0.375 - float(i) * 0.25
			_box(self, p + Vector3(0, top - 0.05, dz), Vector3(0.9, 0.10, 0.26),
				Color(0.42, 0.41, 0.40).darkened(0.07 * float(i)))
		for dx in [-0.48, 0.48]:
			_box(self, p + Vector3(dx, 0.10, 0), Vector3(0.07, 0.28, 1.0),
				Color(0.48, 0.46, 0.44))
		return
	for i in 4:
		var h := 0.1125 * float(i + 1)
		var dz := 0.375 - float(i) * 0.25
		_box(self, p + Vector3(0, h / 2.0, dz), Vector3(0.9, h, 0.26),
			Color(0.55, 0.53, 0.50).lightened(0.03 * float(i)))
	_box(self, p + Vector3(0, 0.48, -0.44), Vector3(0.92, 0.08, 0.14),
		Color(0.62, 0.60, 0.57))


func _lava_cell(p: Vector3, x: int, y: int) -> void:
	# Lava is a chip whose picture itself carries the meaning, so
	# representative colour alone is not enough: a glowing molten
	# surface below ground level, dark crust plates drifting on
	# it, bright cracks between the plates and rising bubbles.
	# The glow pulses in _process via _lava_nodes.
	_box(self, p + Vector3(0, -0.22, 0), Vector3(1.0, 0.24, 1.0),
		Color(0.24, 0.06, 0.03))
	var glow_col := _pal(x, y, Color(0.95, 0.38, 0.08), 0, 0.55)
	var surface := _box(self, p + Vector3(0, -0.085, 0),
		Vector3(1.0, 0.05, 1.0), glow_col, 1.15)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lrng := RandomNumberGenerator.new()
	lrng.seed = _hash2(x, y, 167)
	var crust := Color(0.15, 0.09, 0.08)
	for i in 5:
		var plate := _box(self, p + Vector3(lrng.randf_range(-0.34, 0.34),
			-0.045 + 0.008 * float(i % 2), lrng.randf_range(-0.34, 0.34)),
			Vector3(lrng.randf_range(0.20, 0.42), 0.035,
				lrng.randf_range(0.16, 0.34)),
			crust.lightened(lrng.randf_range(0.0, 0.10)))
		plate.rotation_degrees.y = lrng.randf_range(-24.0, 24.0)
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 3:
		var crack := _box(self, p + Vector3(lrng.randf_range(-0.3, 0.3),
			-0.052, lrng.randf_range(-0.3, 0.3)),
			Vector3(lrng.randf_range(0.30, 0.62), 0.018, 0.045),
			Color(1.0, 0.72, 0.20), 1.5)
		crack.rotation_degrees.y = lrng.randf_range(0.0, 180.0)
		crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 3:
		var bubble := _sphere(self, p + Vector3(lrng.randf_range(-0.32, 0.32),
			-0.035, lrng.randf_range(-0.32, 0.32)), 0.055,
			Color(1.0, 0.62, 0.16), Vector3(1, 0.62, 1), 1.25)
		bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lava_nodes.append({"node": bubble, "base_y": bubble.position.y,
			"phase": lrng.randf_range(0.0, TAU)})
	# Hot rim where lava meets land.
	for d_v in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		var d: Vector2i = d_v
		if _part_at(x + d.x, y + d.y) != "lava":
			var rim := _box(self, p + Vector3(d.x * 0.45, -0.035, d.y * 0.45),
				Vector3(0.10 if d.x != 0 else 1.0, 0.07,
					0.10 if d.y != 0 else 1.0), Color(0.30, 0.16, 0.10))
			rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _well_at(root: Node3D, col: Color = Color(0.55, 0.54, 0.57)) -> void:
	# A well, not a clay pipe (2026-12-25 live report): stone
	# ring wall with a dark mouth, wooden posts, crossbar
	# with rope and bucket, pitched roof.
	var holder := Node3D.new()
	root.add_child(holder)
	_well_body(holder, Vector3.ZERO, col)


func _well_body(parent: Node, p: Vector3,
		col: Color = Color(0.55, 0.54, 0.57)) -> void:
	var stone := col
	var wood := _obj_dark.lightened(0.15)
	for layer in 3:
		for i in 10:
			var a := TAU * (float(i) + 0.5 * float(layer % 2)) / 10.0
			var blk := _box(parent,
				p + Vector3(sin(a) * 0.34, 0.09 + 0.17 * float(layer),
					cos(a) * 0.34),
				Vector3(0.23, 0.16, 0.13),
				stone.darkened(0.06 * float((i + layer) % 3)))
			blk.rotation_degrees.y = rad_to_deg(a)
	_cylinder(parent, p + Vector3(0, 0.50, 0), 0.30, 0.04,
		Color(0.05, 0.08, 0.12))
	for dx in [-0.40, 0.40]:
		_box(parent, p + Vector3(dx, 0.75, 0), Vector3(0.09, 1.5, 0.09), wood)
	var bar := _cylinder(parent, p + Vector3(0, 1.18, 0), 0.045, 0.86,
		wood.darkened(0.1))
	bar.rotation_degrees.z = 90.0
	_cylinder(parent, p + Vector3(0, 0.92, 0), 0.012, 0.52,
		Color(0.75, 0.68, 0.52))
	_cylinder(parent, p + Vector3(0, 0.60, 0), 0.11, 0.16,
		Color(0.50, 0.38, 0.24))
	for sgn in [-1.0, 1.0]:
		var roof := _box(parent,
			p + Vector3(0, 1.62, sgn * 0.24),
			Vector3(1.05, 0.05, 0.58), Color(0.62, 0.30, 0.22))
		roof.rotation_degrees.x = sgn * 38.0


func _well(p: Vector3) -> void:
	_well_body(self, p)


func _lamp(p: Vector3) -> void:
	_cylinder(self, p + Vector3(0, 0.55, 0), 0.05, 1.1, Color(0.25, 0.26, 0.30))
	_sphere(self, p + Vector3(0, 1.22, 0), 0.14, Color(1.0, 0.85, 0.5), Vector3.ONE, 0.9)
	_cone(self, p + Vector3(0, 1.42, 0), 0.22, 0.18, Color(0.25, 0.26, 0.30))


func _signpost(p: Vector3, x: int = -1, y: int = -1) -> void:
	# Board colour is the sign chip's own (Astral01 pale blue
	# sign, Base wooden sign); post is its dark tone.
	var board_col := _pal(x, y, Color(0.72, 0.55, 0.34), 0, 1.0) if x >= 0 \
		else Color(0.72, 0.55, 0.34)
	var post_col := _pal(x, y, Color(0.48, 0.35, 0.22), -1, 1.0) if x >= 0 \
		else Color(0.48, 0.35, 0.22)
	_box(self, p + Vector3(0, 0.42, 0), Vector3(0.09, 0.84, 0.09), post_col)
	_box(self, p + Vector3(0, 0.98, 0), Vector3(0.78, 0.42, 0.06), post_col)
	_box(self, p + Vector3(0, 0.98, 0.04), Vector3(0.68, 0.32, 0.03), board_col)
	for ly in [1.06, 0.98, 0.90]:
		_box(self, p + Vector3(0, ly, 0.06), Vector3(0.52, 0.035, 0.015),
			post_col)


func _crate(p: Vector3) -> void:
	var wood := Color(0.66, 0.50, 0.32)
	_box(self, p + Vector3(-0.12, 0.26, 0), Vector3(0.52, 0.52, 0.52), wood)
	_box(self, p + Vector3(-0.12, 0.26, 0.27), Vector3(0.54, 0.1, 0.03), wood.darkened(0.15))
	_box(self, p + Vector3(0.3, 0.2, 0.18), Vector3(0.4, 0.4, 0.4), wood.lightened(0.07))
	_cylinder(self, p + Vector3(0.32, 0.3, -0.28), 0.2, 0.6, Color(0.55, 0.40, 0.26))


# ---------------------------------------------------------------- roofs

func _roof_rectangles(b: Dictionary) -> Array:
	# Decompose the roofed footprint (walls + interior + rooftop,
	# never courtyard / balcony / the outdoor part of an atrium)
	# into rectangles: row runs merged vertically while the span
	# is unchanged.  An L-shaped house therefore gets two roof
	# rectangles meeting at the inside corner instead of one big
	# rectangle covering the notch.
	var cells: Dictionary = {}
	for idx in b.get("roofable", {}):
		cells[int(idx)] = true
	# Only the walls directly around a roofable room join the
	# footprint; the rest of a merged wall network (street-facing
	# walls, perimeter walls) must not be roofed over.
	var walls: Dictionary = b.get("walls", {})
	for idx in cells.keys():
		var cx := int(idx) % _map_w
		var cy := int(idx) / _map_w
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1],
				[1, 1], [1, -1], [-1, 1], [-1, -1]]:
			var nx: int = cx + int(d[0])
			var ny: int = cy + int(d[1])
			if nx >= 0 and ny >= 0 and nx < _map_w and ny < _map_h \
					and walls.has(ny * _map_w + nx):
				cells[ny * _map_w + nx] = true
	if cells.is_empty():
		return []
	var rows: Dictionary = {}
	for idx in cells:
		var y := int(idx) / _map_w
		if not rows.has(y):
			rows[y] = []
		(rows[y] as Array).append(int(idx) % _map_w)
	var rects: Array = []
	var open_rects: Dictionary = {}  # "x0-x1" -> rect being extended
	var ys: Array = rows.keys()
	ys.sort()
	for y_v in ys:
		var y := int(y_v)
		var xs: Array = rows[y]
		xs.sort()
		var runs: Array = []
		var run_start := int(xs[0])
		var prev := int(xs[0])
		for i in range(1, xs.size()):
			if int(xs[i]) == prev + 1:
				prev = int(xs[i])
			else:
				runs.append([run_start, prev])
				run_start = int(xs[i])
				prev = int(xs[i])
		runs.append([run_start, prev])
		var next_open: Dictionary = {}
		for run_v in runs:
			var run: Array = run_v
			var key := "%d-%d" % [int(run[0]), int(run[1])]
			if open_rects.has(key) and int((open_rects[key] as Dictionary)["max_y"]) == y - 1:
				var r: Dictionary = open_rects[key]
				r["max_y"] = y
				next_open[key] = r
			else:
				var r2 := {"min_x": int(run[0]), "max_x": int(run[1]),
					"min_y": y, "max_y": y}
				rects.append(r2)
				next_open[key] = r2
		open_rects = next_open
	return rects


func _roof_color_index(b: Dictionary) -> int:
	# Stable per building (2026-12-23 report: colour still changed
	# while walking).  Majority vote over cached absolute wall
	# cells, never first-found in dictionary order: when wall
	# components merge/split as the window moves, the majority
	# colour wins deterministically.  A new building hashes its
	# absolute wall centroid (quantised), not its min corner,
	# which slides with the board window.
	var walls: Dictionary = b.get("walls", {})
	var votes := [0, 0, 0, 0]
	var sum_x := 0
	var sum_y := 0
	for idx in walls:
		var ax := _origin.x + int(idx) % _map_w
		var ay := _origin.y + int(idx) / _map_w
		sum_x += ax
		sum_y += ay
		var ak := "%d,%d" % [ax, ay]
		if _roof_color_cache.has(ak):
			votes[int(_roof_color_cache[ak]) % 4] += 1
	var ci := -1
	var best := 0
	for i in 4:
		if votes[i] > best:
			best = votes[i]
			ci = i
	if ci < 0:
		var n := maxi(walls.size(), 1)
		var cx := int(round(float(sum_x) / float(n) / 4.0))
		var cy := int(round(float(sum_y) / float(n) / 4.0))
		ci = absi(cx * 73856093 ^ cy * 19349663) % 4
	if _roof_color_cache.size() > 20000:
		_roof_color_cache.clear()
	for idx in walls:
		_roof_color_cache["%d,%d" % [_origin.x + int(idx) % _map_w,
			_origin.y + int(idx) / _map_w]] = ci
	return ci


func _build_roofs() -> void:
	_ctx_profile = _board_profile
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
		# Colour adaptation (mono etc.) from this building's
		# own wall sheet, not the centre sheet.
		var bwalls: Dictionary = b.get("walls", {})
		if not bwalls.is_empty():
			var widx := int(bwalls.keys()[0])
			if widx >= 0 and widx < _cell_profile_grid.size():
				_ctx_profile = _cell_profile_grid[widx]
		var rects := _roof_rectangles(b)
		if rects.is_empty():
			continue
		var root := Node3D.new()
		add_child(root)
		b["roof_root"] = root
		var wall_h := float(b["wall_h"])
		var col: Color = roof_colors[_roof_color_index(b) % roof_colors.size()]
		if String(b["roof_color"]) != "":
			col = Color.html(String(b["roof_color"]))
		var largest: Dictionary = rects[0]
		var largest_area := 0
		for rect_v in rects:
			var rect: Dictionary = rect_v
			var rw := float(int(rect["max_x"]) - int(rect["min_x"]) + 1)
			var rd := float(int(rect["max_y"]) - int(rect["min_y"]) + 1)
			if int(rw * rd) > largest_area:
				largest_area = int(rw * rd)
				largest = rect
			var rcenter := (_cell_pos(int(rect["min_x"]), int(rect["min_y"])) \
				+ _cell_pos(int(rect["max_x"]), int(rect["max_y"]))) / 2.0
			var ridge_along_x := rw >= rd
			var span := rd if ridge_along_x else rw
			var roof_h := float(b["roof_h"])
			if roof_h <= 0.0:
				roof_h = clampf(span * 0.34, 0.7, 1.5) * float(b["roof_h_scale"])
			_roof_panels(b, root, rcenter + Vector3(0, wall_h + 0.30, 0),
				rw + 0.55, rd + 0.55, roof_h, ridge_along_x, col)
		var w := float(int(largest["max_x"]) - int(largest["min_x"]) + 1)
		var dpt := float(int(largest["max_y"]) - int(largest["min_y"]) + 1)
		var center := (_cell_pos(int(largest["min_x"]), int(largest["min_y"])) \
			+ _cell_pos(int(largest["max_x"]), int(largest["max_y"]))) / 2.0
		var roof_h := float(b["roof_h"])
		if roof_h <= 0.0:
			roof_h = clampf(minf(w, dpt) * 0.34, 0.7, 1.5) * float(b["roof_h_scale"])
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
	_ctx_profile = {}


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
## front/back inflate solid as characters (never vanish); a named
## graphic whose BMP is missing/unreadable becomes a solid "?"
## (2026-12-25 user request), never the villager default.

var _object_table: Dictionary = {}


func _build_objects(sample: Dictionary) -> void:
	if _object_table.is_empty():
		_object_table = _load_json("res://data/object_parts.json")
	for obj_v in sample.get("objects", []):
		_build_object(obj_v)


func _object_entry(graphic: String, dir_letter: String,
		debu: bool = true) -> Dictionary:
	var entries: Dictionary = _object_table.get("entries", {})
	var found: Dictionary = {}
	if entries.has(graphic + ":" + dir_letter):
		found = entries[graphic + ":" + dir_letter]
	elif entries.has(graphic):
		found = entries[graphic]
	if not found.is_empty():
		# Mixed sheets: small frame is a person, debu frame
		# is a thing (t_gate small = waitress, debu =
		# portal bowl; placed E small she rendered as the
		# bowl, 2026-12-26 live report).  small_part /
		# debu_part override the part per size.
		var override := String(found.get(
			"debu_part" if debu else "small_part", ""))
		if override != "":
			var out := found.duplicate()
			out["part"] = override
			return out
		return found
	for pat_v in _object_table.get("patterns", []):
		var pat: Dictionary = pat_v
		if graphic.match(String(pat.get("match", ""))):
			return pat
	return _object_table.get("fallback", {"part": "inflate"})


func _object_entry_explicit(graphic: String, dir_letter: String,
		debu: bool = true) -> Dictionary:
	# Same lookup as _object_entry, but {} when only the fallback
	# would match.  The character viewer lists every BMP sheet,
	# most of them person sheets with no object entry at all:
	# those must keep walking there, while a sheet the table
	# explicitly calls a thing must stand still exactly as it
	# does on the real map (2026-12-25 live report: thing-like
	# graphics walked in the viewer, which built every sheet as
	# a person and never consulted this table).
	if _object_table.is_empty():
		_object_table = _load_json("res://data/object_parts.json")
	var entries: Dictionary = _object_table.get("entries", {})
	if entries.has(graphic + ":" + dir_letter) \
			or entries.has(graphic):
		return _object_entry(graphic, dir_letter, debu)
	for pat_v in _object_table.get("patterns", []):
		var pat: Dictionary = pat_v
		if graphic.match(String(pat.get("match", ""))):
			return pat
	return {}


func _kb_safe_context(graphic: String, variant: String,
		obj_name: String) -> bool:
	# kb-set05 B is one graphic for both the Murder Club
	# manager-room safe and guide boards / signposts: in the
	# world data both are BD with an empty name, so direction
	# and name do not separate them (checked against the
	# Murder Club phi.od, 2026-12-25).  The area name does:
	# the safe stands in the manager room, the boards do not.
	# An explicit safe name also counts, for other worlds.
	if graphic != "kb-set05" or variant != "B":
		return false
	return obj_name.contains("金庫") or _area_name.contains("支配人室")


func _object_bmp_palette(graphic: String, variant: String,
		debu: bool) -> Dictionary:
	# Shared object parts used to render every design/colour
	# variant of a sheet identically (2026-12-26 user report).
	# Many sheets carry the variant in the row itself (flag
	# colours, crystal colours, magic-circle designs, tree
	# colours), so sample the actual BMP frame for this row:
	# main / accent / dark / light tones plus the silhouette
	# aspect, and let the shared part wear them.
	var key := graphic + "|" + variant + ("|D" if debu else "|S")
	if _obj_pal_cache.has(key):
		return _obj_pal_cache[key]
	var out := {}
	var path := _find_graphic(graphic)
	var img := _load_bmp_image(path) if path != "" else null
	if img != null and img.get_width() >= 96 and img.get_height() >= 128:
		var row: int = {"B": 0, "R": 1, "F": 2, "L": 3}.get(variant, 2)
		var ox := 32 if debu else 0
		var w := 32 if debu else 16
		var counts := {}
		var sums := {}
		var minx := w
		var maxx := -1
		var miny := 32
		var maxy := -1
		for yy in 32:
			for xx in w:
				var c := img.get_pixel(ox + xx, row * 32 + yy)
				if c.a < 0.5 or (c.r < 0.05 and c.g > 0.45
						and c.g < 0.56 and c.b > 0.45 and c.b < 0.56):
					continue
				minx = mini(minx, xx)
				maxx = maxi(maxx, xx)
				miny = mini(miny, yy)
				maxy = maxi(maxy, yy)
				var q := Vector3i(int(c.r * 7.0), int(c.g * 7.0),
					int(c.b * 7.0))
				counts[q] = int(counts.get(q, 0)) + 1
				sums[q] = (sums.get(q, Vector3.ZERO) as Vector3) \
					+ Vector3(c.r, c.g, c.b)
		if maxx >= 0 and not counts.is_empty():
			var clusters: Array = []
			for q in counts:
				var n := int(counts[q])
				var avg: Vector3 = (sums[q] as Vector3) / float(n)
				clusters.append([n, Color(avg.x, avg.y, avg.z)])
			clusters.sort_custom(func(a: Array, b: Array) -> bool:
				return int(a[0]) > int(b[0]))
			# Main: biggest cluster that is not the black outline,
			# weighted toward saturated mid tones.
			var main: Color = clusters[0][1]
			var best := -1.0
			for cl in clusters:
				var c2: Color = cl[1]
				var lum := c2.get_luminance()
				if lum < 0.04:
					continue
				var score := float(cl[0]) * (0.55 + c2.s)
				if score > best:
					best = score
					main = c2
			# Accent: biggest cluster far in hue/lightness from main.
			var accent := main.lightened(0.25)
			best = -1.0
			for cl in clusters:
				var c3: Color = cl[1]
				if c3.get_luminance() < 0.04:
					continue
				var dh := absf(c3.h - main.h)
				dh = minf(dh, 1.0 - dh)
				if dh < 0.08 and absf(c3.get_luminance()
						- main.get_luminance()) < 0.18:
					continue
				var score2 := float(cl[0]) * (0.4 + dh * 2.0 + c3.s)
				if score2 > best:
					best = score2
					accent = c3
			var dark: Color = clusters[0][1]
			var light: Color = clusters[0][1]
			for cl in clusters:
				var c4: Color = cl[1]
				if c4.get_luminance() < dark.get_luminance() \
						and c4.get_luminance() > 0.03:
					dark = c4
				if c4.get_luminance() > light.get_luminance():
					light = c4
			out = {"main": main, "accent": accent, "dark": dark,
				"light": light,
				"bw": float(maxx - minx + 1) * (1.0 if debu else 2.0),
				"bh": float(maxy - miny + 1)}
	_obj_pal_cache[key] = out
	return out


func _magnify_scale(magnify: Variant, debu: bool) -> Vector3:
	# Philly giant setting (#ex-obj S w h z name): w/h are
	# the drawn size in sprite pixels, replacing the source
	# frame size (small 16x32 / debu 32x32), exactly as
	# NeoPHI's _magnified_dst.  Depth follows the width.
	if magnify == null or not (magnify is Dictionary):
		return Vector3.ONE
	var m: Dictionary = magnify
	var sx := float(m.get("w", 0)) / (32.0 if debu else 16.0)
	var sy := float(m.get("h", 0)) / 32.0
	if sx <= 0.0 or sy <= 0.0:
		return Vector3.ONE
	return Vector3(sx, sy, sx)


func _magnify_lift(magnify: Variant) -> float:
	# NeoPHI dst: dy = base_y - (((h - 32) * 5) / 6 + z), so
	# the feet sit (h - 32) / 6 - z px below the normal feet;
	# in world units that is a lift of (z - (h - 32) / 6) px.
	if magnify == null or not (magnify is Dictionary):
		return 0.0
	var m: Dictionary = magnify
	return (float(m.get("z", 0))
		- (float(m.get("h", 32)) - 32.0) / 6.0) * 0.036


func _magnify_sig(magnify: Variant) -> String:
	if magnify == null or not (magnify is Dictionary):
		return ""
	var m: Dictionary = magnify
	return "%d,%d,%d" % [int(m.get("w", 0)), int(m.get("h", 0)),
		int(m.get("z", 0))]


func _build_object(obj: Dictionary) -> void:
	var x := int(obj.get("x", 0))
	var y := int(obj.get("y", 0))
	var graphic := String(obj.get("graphic", "")).strip_edges()
	var dir2 := String(obj.get("dir", "FD"))
	var letter := dir2.substr(0, 1)
	var debu := dir2.length() > 1 and dir2.substr(1, 1) == "D"
	var variant: String = {"N": "B", "E": "R", "S": "F", "W": "L"}.get(letter, letter)
	var entry := _object_entry(graphic, variant,
		debu or String(obj.get("gigant", "")) == "B"
		or bool(obj.get("big", false)))
	var part := String(entry.get("part", "inflate"))
	if _kb_safe_context(graphic, variant, String(obj.get("name", ""))):
		part = "safe"
	var default_code := int(obj.get("default", 0))
	# The server type code still says what a missing graphic is
	# when it is unambiguous: 0x81 signboard, 0x82 magic effect.
	# WM's gate signboards use graphic "signbd", which has no BMP
	# in the package; without the type code they fell through to
	# the villager default and stood there as a man
	# (2026-12-24 live report).  Graphic rule (2026-12-26 user):
	# a specified graphic with no BMP is the unknown "?" solid,
	# even when the object table knows a part for the name
	# (TrainingDummy / Butudan / LANU_Sink etc. have no BMP in
	# the package); only the unambiguous type codes keep their
	# form (0x81 signboard, 0x82 magic effect).  No graphic
	# setting at all keeps the type's initial graphic below.
	if graphic == "human" and _find_graphic(graphic) == "" \
			and default_code != 0x40:
		# Same server placeholder as actors: no graphic
		# setting, not a specified missing BMP.
		graphic = ""
	if graphic != "" and _find_graphic(graphic) == "":
		if default_code == 0x81:
			part = "signboard"
		elif default_code == 0x82:
			part = "magic_circle"
		else:
			part = "unknown_question"
	elif graphic == "" and default_code == 0x81:
		part = "signboard"
	elif graphic == "" and default_code == 0x82:
		part = "magic_circle"
	var root := Node3D.new()
	var gigant := String(obj.get("gigant", ""))
	var big := gigant == "B" or bool(obj.get("big", false))
	var root_y := maxf(_terrain_h_at(x, y), 0.0)
	if _part_at(x, y) in ["water", "deep_water", "water_edge"]:
		root_y = WATER_Y  # sit on the lowered water surface
	root.position = _cell_pos(x, y) \
		+ Vector3(0.5 if big else 0.0, root_y, 0.5 if big else 0.0)
	if graphic in ["Rg_Funsui", "Rg_Mahoujin"]:
		# 2x2 quadrant sheet (BD top-left, RD top-right, LD
		# bottom-left, FD bottom-right): build one full-size
		# part at the set centre from the BD cell only, instead
		# of four small copies (all-object check 2026-12-24).
		if variant != "B":
			add_child(root)
			return
		root.position += Vector3(0.5, 0.0, 0.5)
		root.scale = Vector3(1.9, 1.9, 1.9)
	if big:
		root.scale = Vector3(1.85, 1.85, 1.85)
	if obj.get("magnify") != null:
		# Giant setting replaces the drawn size outright
		# (NeoPHI returns the magnified dst before the 2x2
		# size), so it overrides the big scale too.
		root.scale = _magnify_scale(obj.get("magnify"), debu or big)
		root.position.y += _magnify_lift(obj.get("magnify"))
	root.rotation_degrees.y = {"F": 0.0, "S": 0.0, "R": 90.0, "E": 90.0,
		"B": 180.0, "N": 180.0, "L": -90.0, "W": -90.0}.get(letter, 0.0)
	if part in ["scroll", "book_red", "crown", "flames", "safe", "notice_board",
			"sign_inn", "sign_weapon", "sign_armor", "sign_magic",
			"sign_potion", "sign_shield", "sign_food",
			"grave_cross", "shield_sword", "altar_cross", "inflate_row",
			"altar_front", "bed_red", "stool_red", "stone_wall"]:
		# kb-set rows are variants, not facings: the row letter
		# selects which object it is (safe / shop sign / cross),
		# and in 2D it always faces the viewer, so do not turn
		# it edge-on or backwards.
		root.rotation_degrees.y = 0.0
	add_child(root)
	var obj_name := String(obj.get("name", "")).strip_edges()
	if obj_name != "" and obj_name != graphic:
		_add_name_plate(root, obj_name)
	if part == "unknown_question":
		var ubody := Node3D.new()
		root.add_child(ubody)
		_build_unknown_question(ubody)
		return
	var pal := _object_bmp_palette(graphic, variant, debu or big)
	if not pal.is_empty():
		_obj_accent = pal["accent"]
		_obj_dark = pal["dark"]
		_obj_light = pal["light"]
	var col := Color.html(String(entry.get("color", "#8a6a44")))
	if not entry.has("color") and not pal.is_empty():
		col = pal["main"]
	if not pal.is_empty() and part not in ["person", "inflate",
			"inflate_row", "corpse", "goddess_statue"] and not big \
			and obj.get("magnify") == null:
		# Reflect the BMP silhouette proportions on the shared
		# part (wide / tall variants stop looking identical).
		var sx := clampf(float(pal["bw"]) / 24.0, 0.78, 1.18)
		var sy := clampf(float(pal["bh"]) / 28.0, 0.80, 1.18)
		root.scale = root.scale * Vector3(sx, sy, sx)
	if part == "person" or part == "inflate" or part == "inflate_row" or part == "corpse":
		var lying := part == "corpse" or _is_corpse_name(graphic) \
			or _is_corpse_name(String(obj.get("name", "")))
		var body := Node3D.new()
		root.add_child(body)
		var lying_sprite := lying and _is_lying_sprite(graphic)
		if lying:
			# Flat 2D plate on the floor (v0.1.104).  A
			# lying sheet's row already is the facing, so
			# the root must not also turn by the letter;
			# a standing sheet's front picture is laid
			# down and the letter orients it.
			if lying_sprite:
				root.rotation_degrees.y = 0.0
			if _build_corpse_plate(body, graphic,
					{"B": 0, "R": 1, "F": 2, "L": 3}.get(
						variant, 2) if lying_sprite else 2):
				return
		var actor := {"graphic": graphic, "debu": debu or big, "dir": "S",
			"default_code": default_code if default_code != 0 else 1,
			"static": part != "person",
			"name": String(obj.get("name", graphic))}
		if lying_sprite:
			actor["debu"] = true
			actor["row"] = {"B": 0, "R": 1, "F": 2, "L": 3}.get(variant, 2)
		if part == "inflate_row":
			# Row-variant thing sheet: inflate only the variant
			# row's large frame (front = back = that row), still.
			# The plain inflate mixes the F and B rows, which on
			# these sheets are different things (the red/green
			# trash-bin oval, 2026-12-25).  The small frame is
			# often a person on mixed sheets, so force large.
			actor["debu"] = true
			actor["row"] = {"B": 0, "R": 1, "F": 2, "L": 3}.get(variant, 2)
		if _build_voxel_actor(body, actor):
			return
		_build_unknown_question(root)
		return
	if part == "goddess_statue":
		# t_goddess / t_goddessb (real BMP): pale stone goddess
		# with long hair and a halo ring, robe to the feet.
		# The generic statue cone+sphere read as a pawn
		# (2026-12-26 live report), so inflate the sheet itself
		# (its colours are already stone) on a pedestal and add
		# the halo the front sprite draws behind her head.
		var stone := Color(0.62, 0.63, 0.66)
		_box(root, Vector3(0, 0.09, 0), Vector3(0.72, 0.18, 0.72),
			stone.darkened(0.12))
		_box(root, Vector3(0, 0.23, 0), Vector3(0.56, 0.10, 0.56),
			stone)
		var gbody := Node3D.new()
		gbody.position = Vector3(0, 0.28, 0)
		gbody.scale = Vector3.ONE * 0.82
		root.add_child(gbody)
		# Front row large frame only: the sheet's B/R/L rows
		# are other poses with a drawn halo disc, and the
		# dual front/side switch collapsed them into a blob
		# (2026-12-26 "女神像が直ってないかも").  No extra
		# torus: the halo is already in the sprite.
		if not _build_voxel_actor(gbody, {"graphic": graphic,
				"debu": true, "row": 2, "dir": "S", "static": true,
				"name": graphic}):
			_obj_statue(root, col)
			return
		return
	if part in _SIMPLE_PARTS:
		_obj_simple(root, part, col)
		return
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
		"crate_goods": _crate_at(root, col)
		"chest": _obj_chest(root, col)
		"stele": _obj_stele(root, col)
		"safe": _obj_safe(root, col)
		"notice_board": _obj_notice_board(root, col)
		"sign_food": _obj_sign_board(root, col, "food")
		"statue": _obj_statue(root, col)
		"spirit_statue": _obj_spirit_statue(root, col)
		"rockpile": _rock_at(root, col)
		"stairs_obj": _stairs_at(root, "up", col)
		"stove": _obj_stove(root, col)
		"fireplace": _obj_fireplace(root, col)
		"flowers": _obj_flowers(root, col)
		"trash_bin": _obj_trash_bin(root, col)
		"flowers_box": _obj_flowers_box(root, col)
		"flowers_pot": _obj_flowers_pot(root, col)
		"flowers_pot_red": _obj_flowers_pot(root, col, true)
		"torch": _obj_torch(root, col)
		"lantern": _obj_lantern(root, col)
		"fountain": _obj_fountain(root, col)
		"magic_circle": _obj_magic_circle(root, col)
		"flag": _obj_flag(root, col)
		"crystal": _obj_crystal(root, col)
		"cabbage": _obj_cabbage(root)
		"carrot": _obj_carrot(root)
		"door_panel": _obj_door_panel(root, col)
		"clock": _obj_clock(root, col)
		"basket": _obj_basket(root, col)
		"gate": _obj_gate(root, col)
		"banner": _obj_banner(root, col)
		"signboard": _signpost_at(root, col)
		"well": _well_at(root, col)
		"ship": _obj_ship(root, col)
		"water_tub": _obj_water_tub(root, col)
		"pot": _obj_pot(root, col)
		"crystal_table": _obj_crystal_table(root, col)
		"stone_wall": _obj_stone_wall(root, col)
		"sign_inn": _obj_sign_board(root, col, "inn")
		"sign_weapon": _obj_sign_board(root, col, "weapon")
		"sign_armor": _obj_sign_board(root, col, "armor")
		"sign_magic": _obj_sign_board(root, col, "magic")
		"sign_potion": _obj_sign_board(root, col, "potion")
		"sign_shield": _obj_sign_board(root, col, "shield")
		"bed_red": _obj_bed(root, Color(0.72, 0.30, 0.30))
		"stool_red": _obj_stool(root, Color(0.62, 0.22, 0.24))
		"grave_cross": _obj_grave_cross(root, col)
		"shield_sword": _obj_shield_sword(root, col)
		"altar_cross": _obj_altar_cross(root, col)
		"altar_front": _obj_altar_front(root, col)
		"stairs_down_obj": _stairs_at(root, "down", col)
		"stairs_up_obj": _stairs_at(root, "up", col)
		"book_red": _obj_book(root, col)
		"scroll": _obj_scroll(root, col)
		"crown": _obj_crown(root, col)
		"flames": _obj_flames(root, col)
		"corpse": _obj_corpse_fallback(root, col)
		"arrow": _obj_arrow(root, false)
		"arrow_down": _obj_arrow(root, true)
		"pumpkin": _obj_pumpkin(root)
		"piano": _obj_piano(root, col)
		"bench": _obj_bench(root, col)
		"machine": _obj_machine(root, col)
		"trophy": _obj_trophy(root)
		"tree_obj": _obj_tree_obj(root, col)
		"fence_obj": _obj_fence_obj(root, col)
		"tower": _obj_tower(root, col)
		"banquet": _obj_banquet(root)
		"carriage": _obj_carriage(root, col)
		_: _crate_at(root, col)


const _SIMPLE_PARTS := ["portal_bowl", "mimic_chest", "gift_box", "hat",
	"bollard", "rope_coil", "anchor", "rope_railing", "field_plot",
	"gold_pile", "staff", "chalice", "panel", "stump", "rune_glyphs",
	"sword_stand", "armor_stand", "bottle", "globe", "ship_wheel",
	"framed_map", "keyhole", "mushroom", "glow_marker", "brazier",
	"brazier_unlit", "door_bars", "sink_counter", "altar_cabinet",
	"stone_altar"]


func _obj_simple(r: Node3D, part: String, col: Color) -> void:
	# Small still props from the 2026-12-25 all-object BMP
	# audit: rows that are different things get their own
	# part instead of the sheet's generic one.
	var wood := _obj_dark.lightened(0.18)
	var metal := col
	var gold := _obj_accent
	match part:
		"portal_bowl":
			_cylinder(r, Vector3(0, 0.18, 0), 0.42, 0.36, Color(0.55, 0.42, 0.20))
			_cylinder(r, Vector3(0, 0.38, 0), 0.36, 0.05, col, 1.2)
			_sphere(r, Vector3(0, 0.55, 0), 0.16, col, Vector3(1, 1.4, 1), 1.4)
		"mimic_chest":
			_obj_chest(r, col)
			for dx in [-0.16, 0.16]:
				_sphere(r, Vector3(dx, 0.48, 0.30), 0.07, Color(0.95, 0.95, 0.95))
				_sphere(r, Vector3(dx, 0.48, 0.36), 0.035, Color(0.05, 0.05, 0.05))
			for i in 5:
				_cone(r, Vector3(-0.24 + 0.12 * float(i), 0.30, 0.31),
					0.035, 0.10, Color(0.95, 0.95, 0.90))
		"gift_box":
			_box(r, Vector3(0, 0.26, 0), Vector3(0.72, 0.52, 0.72), col)
			_box(r, Vector3(0, 0.27, 0), Vector3(0.76, 0.54, 0.16),
				_obj_accent)
			_box(r, Vector3(0, 0.27, 0), Vector3(0.16, 0.54, 0.76),
				_obj_accent)
			_sphere(r, Vector3(0, 0.60, 0), 0.12, _obj_accent,
				Vector3(1.4, 0.6, 1.0))
		"hat":
			_cylinder(r, Vector3(0, 0.06, 0), 0.46, 0.05, col)
			_sphere(r, Vector3(0, 0.10, 0), 0.30, col, Vector3(1, 0.75, 1))
			_cylinder(r, Vector3(0, 0.14, 0), 0.31, 0.08, col.darkened(0.3))
		"bollard":
			_cylinder(r, Vector3(0, 0.30, 0), 0.20, 0.60, metal)
			_cylinder(r, Vector3(0, 0.62, 0), 0.24, 0.08, metal.darkened(0.15))
			for j in 3:
				var ring := MeshInstance3D.new()
				var rm := TorusMesh.new()
				rm.inner_radius = 0.20
				rm.outer_radius = 0.24
				ring.mesh = rm
				ring.material_override = _mat(_obj_accent.lightened(0.15))
				ring.position = Vector3(0, 0.18 + 0.14 * float(j), 0)
				r.add_child(ring)
		"rope_coil":
			for j in 3:
				var ring2 := MeshInstance3D.new()
				var rm2 := TorusMesh.new()
				rm2.inner_radius = 0.22 - 0.03 * float(j)
				rm2.outer_radius = 0.38 - 0.03 * float(j)
				ring2.mesh = rm2
				ring2.material_override = _mat(_obj_accent.lightened(0.15))
				ring2.position = Vector3(0, 0.07 + 0.11 * float(j), 0)
				r.add_child(ring2)
		"anchor":
			_cylinder(r, Vector3(0, 0.45, 0), 0.045, 0.90, metal.darkened(0.2))
			var cross := _cylinder(r, Vector3(0, 0.78, 0), 0.035, 0.55, metal)
			cross.rotation_degrees.z = 90.0
			for sgn in [-1.0, 1.0]:
				var arm := _box(r, Vector3(sgn * 0.22, 0.10, 0),
					Vector3(0.48, 0.07, 0.07), metal.darkened(0.2))
				arm.rotation_degrees.z = sgn * -32.0
				_cone(r, Vector3(sgn * 0.40, 0.24, 0), 0.09, 0.18, metal)
		"rope_railing":
			for dx in [-0.42, 0.42]:
				_cylinder(r, Vector3(dx, 0.35, 0), 0.05, 0.70, wood)
			for j in 2:
				var rope := _cylinder(r, Vector3(0, 0.62 - 0.22 * float(j), 0),
					0.025, 0.88, _obj_accent.lightened(0.15))
				rope.rotation_degrees.z = 90.0
		"field_plot":
			_box(r, Vector3(0, 0.05, 0), Vector3(0.96, 0.10, 0.96),
				Color(0.42, 0.32, 0.20))
			for i in 4:
				_box(r, Vector3(-0.36 + 0.24 * float(i), 0.12, 0),
					Vector3(0.13, 0.06, 0.92), Color(0.50, 0.38, 0.24))
				_sphere(r, Vector3(-0.36 + 0.24 * float(i), 0.20, 0.18),
					0.06, Color(0.35, 0.65, 0.30), Vector3(1, 0.7, 1))
		"gold_pile":
			_cone(r, Vector3(0, 0.22, 0), 0.42, 0.44, gold)
			for i in 8:
				var a := TAU * float(i) / 8.0
				_cylinder(r, Vector3(sin(a) * 0.30, 0.05, cos(a) * 0.30),
					0.09, 0.05, gold.lightened(0.15))
			_box(r, Vector3(0.10, 0.42, 0.05), Vector3(0.22, 0.10, 0.12), gold)
		"staff":
			_cylinder(r, Vector3(0, 0.55, 0), 0.035, 1.10, wood.darkened(0.1))
			_sphere(r, Vector3(0, 1.18, 0), 0.11, gold, Vector3.ONE, 0.5)
		"chalice":
			_cylinder(r, Vector3(0, 0.05, 0), 0.20, 0.06, gold)
			_cylinder(r, Vector3(0, 0.28, 0), 0.05, 0.42, gold)
			_cylinder(r, Vector3(0, 0.62, 0), 0.24, 0.30, gold)
			_cylinder(r, Vector3(0, 0.78, 0), 0.20, 0.03,
				_obj_accent, 0.4)
		"panel":
			_box(r, Vector3(0, 0.50, 0), Vector3(0.92, 1.0, 0.14), col)
			_box(r, Vector3(0, 0.50, 0.08), Vector3(0.78, 0.86, 0.02),
				_obj_accent)
			_box(r, Vector3(0, 0.50, 0.10), Vector3(0.60, 0.68, 0.01),
				_obj_light)
		"stump":
			_cylinder(r, Vector3(0, 0.22, 0), 0.34, 0.44, wood)
			_cylinder(r, Vector3(0, 0.45, 0), 0.30, 0.03,
				_obj_light)
		"rune_glyphs":
			_cylinder(r, Vector3(0, 0.02, 0), 0.44, 0.03,
				Color(0.16, 0.18, 0.24))
			for i in 10:
				var a2 := TAU * float(i) / 10.0
				var g := _box(r, Vector3(sin(a2) * 0.34, 0.05, cos(a2) * 0.34),
					Vector3(0.05, 0.02, 0.12), col, 1.2)
				g.rotation_degrees.y = rad_to_deg(a2)
		"sword_stand":
			_box(r, Vector3(0, 0.10, 0), Vector3(0.70, 0.12, 0.34), wood)
			var blade := _box(r, Vector3(0, 0.30, 0),
				Vector3(0.78, 0.05, 0.10), _obj_light)
			blade.rotation_degrees.z = 8.0
			_box(r, Vector3(-0.42, 0.24, 0), Vector3(0.16, 0.06, 0.08), wood)
		"armor_stand":
			_cylinder(r, Vector3(0, 0.45, 0), 0.05, 0.90, wood)
			_sphere(r, Vector3(0, 1.02, 0), 0.17, metal, Vector3(1, 1.1, 1))
			_box(r, Vector3(0, 0.68, 0), Vector3(0.46, 0.52, 0.30), metal)
			_box(r, Vector3(0, 0.68, 0.17), Vector3(0.36, 0.42, 0.03),
				metal.lightened(0.18))
		"bottle":
			_cylinder(r, Vector3(0, 0.28, 0), 0.17, 0.56, col)
			_cylinder(r, Vector3(0, 0.68, 0), 0.06, 0.28, col)
			_box(r, Vector3(0, 0.30, 0.16), Vector3(0.20, 0.24, 0.02),
				Color(0.92, 0.88, 0.76))
		"globe":
			_cylinder(r, Vector3(0, 0.06, 0), 0.28, 0.08, wood)
			_cylinder(r, Vector3(0, 0.24, 0), 0.05, 0.30, wood)
			_sphere(r, Vector3(0, 0.68, 0), 0.34, col)
			_sphere(r, Vector3(0.12, 0.78, 0.26), 0.13,
				_obj_accent, Vector3(1, 0.8, 0.5))
		"ship_wheel":
			var wheel := MeshInstance3D.new()
			var wm := TorusMesh.new()
			wm.inner_radius = 0.30
			wm.outer_radius = 0.37
			wheel.mesh = wm
			wheel.material_override = _mat(wood)
			wheel.position = Vector3(0, 0.62, 0)
			wheel.rotation_degrees.x = 90.0
			r.add_child(wheel)
			for i in 4:
				var spoke := _cylinder(r, Vector3(0, 0.62, 0), 0.025, 0.92, wood)
				spoke.rotation_degrees.z = 45.0 * float(i)
			_box(r, Vector3(0, 0.18, 0), Vector3(0.40, 0.36, 0.30), wood)
		"framed_map":
			_box(r, Vector3(0, 0.62, 0), Vector3(0.84, 0.68, 0.06), wood)
			_box(r, Vector3(0, 0.62, 0.04), Vector3(0.72, 0.56, 0.02),
				_obj_light)
			_box(r, Vector3(-0.10, 0.66, 0.06), Vector3(0.34, 0.20, 0.01),
				_obj_accent)
		"keyhole":
			_box(r, Vector3(0, 0.50, 0), Vector3(0.70, 1.0, 0.16),
				Color(0.16, 0.16, 0.18))
			_sphere(r, Vector3(0, 0.68, 0.10), 0.14, _obj_accent)
			_box(r, Vector3(0, 0.42, 0.10), Vector3(0.14, 0.34, 0.04),
				_obj_accent)
		"mushroom":
			_cylinder(r, Vector3(0, 0.20, 0), 0.13, 0.40,
				_obj_light)
			_sphere(r, Vector3(0, 0.46, 0), 0.34, col, Vector3(1, 0.55, 1))
		"glow_marker":
			_cylinder(r, Vector3(0, 0.03, 0), 0.36, 0.04, col, 1.5)
		"brazier", "brazier_unlit":
			_cylinder(r, Vector3(0, 0.52, 0), 0.34, 0.18, metal.darkened(0.2))
			for i in 3:
				var a3 := TAU * float(i) / 3.0
				var leg := _cylinder(r,
					Vector3(sin(a3) * 0.24, 0.22, cos(a3) * 0.24),
					0.035, 0.50, metal.darkened(0.3))
				leg.rotation_degrees.x = cos(a3) * 18.0
				leg.rotation_degrees.z = -sin(a3) * 18.0
			if part == "brazier":
				_cone(r, Vector3(0, 0.78, 0), 0.16, 0.38,
					Color(1.0, 0.60, 0.20))
				_sphere(r, Vector3(0, 0.68, 0), 0.11,
					Color(1.0, 0.85, 0.45), Vector3.ONE, 1.0)
		"door_bars":
			_box(r, Vector3(0, 0.55, -0.04), Vector3(0.86, 1.10, 0.06),
				Color(0.20, 0.20, 0.22))
			for i in 5:
				_cylinder(r, Vector3(-0.32 + 0.16 * float(i), 0.55, 0.02),
					0.028, 1.04, metal)
			for j in 2:
				_box(r, Vector3(0, 0.28 + 0.54 * float(j), 0.03),
					Vector3(0.80, 0.06, 0.05), metal)
		"sink_counter":
			_obj_counter(r, Color(0.82, 0.85, 0.87))
			_box(r, Vector3(0, 0.62, 0.05), Vector3(0.62, 0.06, 0.42),
				Color(0.62, 0.68, 0.72))
			_cylinder(r, Vector3(0, 0.82, -0.20), 0.03, 0.36, metal)
			var spout := _cylinder(r, Vector3(0, 0.99, -0.08), 0.025, 0.28, metal)
			spout.rotation_degrees.x = 90.0
		"altar_cabinet":
			_obj_cabinet(r, Color(0.35, 0.26, 0.19))
			_box(r, Vector3(0, 0.78, 0.20), Vector3(0.52, 0.62, 0.04),
				Color(0.20, 0.16, 0.12))
			for dx in [-0.16, 0.16]:
				_cylinder(r, Vector3(dx, 0.66, 0.26), 0.035, 0.22,
					Color(0.95, 0.92, 0.85))
				_sphere(r, Vector3(dx, 0.82, 0.26), 0.035,
					Color(1.0, 0.80, 0.40), Vector3.ONE, 1.2)
		"stone_altar":
			_box(r, Vector3(0, 0.16, 0), Vector3(0.90, 0.32, 0.70),
				Color(0.55, 0.54, 0.57))
			_box(r, Vector3(0, 0.44, 0), Vector3(0.72, 0.24, 0.54),
				Color(0.60, 0.59, 0.62))
			_box(r, Vector3(0, 0.62, 0), Vector3(0.52, 0.12, 0.40),
				Color(0.65, 0.64, 0.67))


func _obj_table_round(r: Node3D, col: Color) -> void:
	var wood := col
	_cylinder(r, Vector3(0, 0.5, 0), 0.46, 0.07, wood)
	_cylinder(r, Vector3(0, 0.25, 0), 0.09, 0.5, wood.darkened(0.15))
	_cylinder(r, Vector3(0, 0.04, 0), 0.3, 0.08, wood.darkened(0.2))


func _obj_table_long(r: Node3D, col: Color) -> void:
	var wood := col
	_box(r, Vector3(0, 0.52, 0), Vector3(0.95, 0.07, 0.62), wood)
	for dx in [-0.4, 0.4]:
		for dz in [-0.24, 0.24]:
			_box(r, Vector3(dx, 0.25, dz), Vector3(0.08, 0.5, 0.08), wood.darkened(0.18))


func _obj_counter(r: Node3D, col: Color) -> void:
	_box(r, Vector3(0, 0.42, 0), Vector3(0.98, 0.84, 0.55), col.darkened(0.08))
	_box(r, Vector3(0, 0.88, 0), Vector3(1.02, 0.07, 0.62), col.lightened(0.12))
	_box(r, Vector3(0, 0.45, 0.29), Vector3(0.86, 0.6, 0.03), col.darkened(0.22))


func _obj_chair(r: Node3D, col: Color) -> void:
	var wood := _obj_dark.lightened(0.15)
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
			Vector3(0.06, 0.37, 0.06), _obj_dark.lightened(0.15))


func _obj_bed(r: Node3D, col: Color) -> void:
	var wood := _obj_dark.lightened(0.12)
	_box(r, Vector3(0, 0.22, 0), Vector3(0.82, 0.3, 1.45), wood)
	_box(r, Vector3(0, 0.42, 0.05), Vector3(0.76, 0.16, 1.36), col)
	_box(r, Vector3(0, 0.5, 0.28), Vector3(0.78, 0.1, 0.85), _obj_accent)
	_box(r, Vector3(0, 0.52, -0.52), Vector3(0.6, 0.12, 0.34), Color(0.97, 0.96, 0.94))
	_box(r, Vector3(0, 0.55, -0.74), Vector3(0.86, 0.95, 0.08), wood.darkened(0.1))
	_box(r, Vector3(0, 0.32, 0.74), Vector3(0.86, 0.5, 0.08), wood.darkened(0.1))


func _obj_bookshelf(r: Node3D, col: Color) -> void:
	var wood := col
	_box(r, Vector3(0, 0.75, -0.16), Vector3(0.95, 1.5, 0.08), wood.darkened(0.15))
	for dx in [-0.46, 0.46]:
		_box(r, Vector3(dx, 0.75, 0), Vector3(0.07, 1.5, 0.4), wood)
	var book_cols := [_obj_accent, _obj_light, _obj_dark.lightened(0.35),
		col.lightened(0.25), col.darkened(0.25)]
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
	_sphere(r, Vector3(-0.05, 0.68, 0.28), 0.035, _obj_accent)
	_sphere(r, Vector3(0.05, 0.68, 0.28), 0.035, _obj_accent)
	_box(r, Vector3(0, 1.34, 0), Vector3(0.96, 0.08, 0.5), col.lightened(0.1))


func _obj_barrel(r: Node3D, col: Color) -> void:
	var wood := col
	_cylinder(r, Vector3(0, 0.34, 0), 0.3, 0.68, wood)
	_cylinder(r, Vector3(0, 0.34, 0), 0.325, 0.3, wood.lightened(0.06))
	for y in [0.12, 0.56]:
		_cylinder(r, Vector3(0, y, 0), 0.315, 0.05, _obj_dark)
	_cylinder(r, Vector3(0, 0.69, 0), 0.27, 0.03, wood.lightened(0.15))


func _crate_at(r: Node3D, col: Color = Color(0.66, 0.50, 0.32)) -> void:
	var wood := col
	_box(r, Vector3(0, 0.27, 0), Vector3(0.55, 0.55, 0.55), wood)
	_box(r, Vector3(0, 0.27, 0.29), Vector3(0.57, 0.1, 0.03), wood.darkened(0.15))
	_box(r, Vector3(0.18, 0.68, -0.1), Vector3(0.4, 0.28, 0.4), wood.lightened(0.07))


func _obj_chest(r: Node3D, col: Color) -> void:
	_box(r, Vector3(0, 0.26, 0), Vector3(0.85, 0.52, 0.55), col)
	_box(r, Vector3(0, 0.58, 0), Vector3(0.88, 0.14, 0.58), col.darkened(0.12))
	_box(r, Vector3(0, 0.42, 0.29), Vector3(0.14, 0.2, 0.04), _obj_accent)
	for dx in [-0.36, 0.36]:
		_box(r, Vector3(dx, 0.36, 0), Vector3(0.08, 0.72, 0.58), _obj_dark)


func _obj_stele(r: Node3D, col: Color) -> void:
	_box(r, Vector3(0, 0.08, 0), Vector3(0.8, 0.16, 0.5), col.darkened(0.12))
	_box(r, Vector3(0, 0.62, 0), Vector3(0.62, 1.0, 0.22), col)
	var cap := _cylinder(r, Vector3(0, 1.12, 0), 0.31, 0.22, col)
	cap.rotation_degrees.x = 90.0
	_box(r, Vector3(0, 0.68, 0.12), Vector3(0.44, 0.62, 0.02), col.lightened(0.1))


func _obj_notice_board(r: Node3D, col: Color) -> void:
	# kb-set05 B viewed whole-sheet: a dark board with pale
	# writing on it -- a notice / guide board.  It was made a
	# safe in v0.1.83 from the Murder Club manager-room use,
	# but the same graphic is the guide board and signposts
	# elsewhere, so every board became a safe (2026-12-25
	# live report).  The graphic itself is the board.
	var board := col if col != Color.html("#8a6a44") else Color(0.32, 0.32, 0.34)
	for dx in [-0.36, 0.36]:
		_box(r, Vector3(dx, 0.42, -0.04), Vector3(0.08, 0.84, 0.08),
			Color(0.40, 0.28, 0.17))
	_box(r, Vector3(0, 0.78, 0), Vector3(0.88, 0.62, 0.06), board)
	_box(r, Vector3(0, 1.11, 0), Vector3(0.94, 0.06, 0.09),
		board.darkened(0.15))
	# Pale writing lines, as drawn on the BMP board.
	for row in 3:
		var w := 0.58 - 0.10 * float(row % 2)
		_box(r, Vector3(-0.04 + 0.05 * float(row), 0.94 - 0.16 * float(row), 0.04),
			Vector3(w, 0.045, 0.015), Color(0.82, 0.83, 0.85))


func _obj_safe(r: Node3D, col: Color) -> void:
	# A dark grey metal safe box.  Local +z is the front.
	var body := col if col != Color.html("#8a6a44") else Color(0.30, 0.31, 0.34)
	_box(r, Vector3(0, 0.46, 0), Vector3(0.82, 0.92, 0.62), body)
	_box(r, Vector3(0, 0.95, 0), Vector3(0.88, 0.07, 0.68), body.lightened(0.10))
	_box(r, Vector3(0, 0.04, 0), Vector3(0.88, 0.08, 0.68), body.darkened(0.18))
	# Door face, recessed panel and glyph plate.
	_box(r, Vector3(0, 0.46, 0.32), Vector3(0.70, 0.80, 0.04), body.darkened(0.10))
	_box(r, Vector3(0, 0.52, 0.345), Vector3(0.56, 0.62, 0.02), body.lightened(0.06))
	for row in 3:
		_box(r, Vector3(-0.10, 0.68 - 0.16 * float(row), 0.36),
			Vector3(0.30, 0.05, 0.015), Color(0.78, 0.79, 0.82))
	# Dial and handle on the right of the door.
	var dial := _cylinder(r, Vector3(0.20, 0.34, 0.36), 0.09, 0.05,
		Color(0.72, 0.73, 0.76))
	dial.rotation_degrees.x = 90.0
	_sphere(r, Vector3(0.20, 0.34, 0.40), 0.035, Color(0.25, 0.25, 0.28))
	_box(r, Vector3(0.30, 0.55, 0.36), Vector3(0.05, 0.22, 0.04),
		Color(0.72, 0.73, 0.76))


func _obj_arrow(r: Node3D, down: bool) -> void:
	# point R/L: yellow direction arrow marker.
	var col := Color(0.95, 0.78, 0.20)
	_cylinder(r, Vector3(0, 0.03, 0), 0.34, 0.05, col.darkened(0.25))
	var shaft := _box(r, Vector3(0, 0.55, 0), Vector3(0.16, 0.7, 0.10), col)
	var head := _cone(r, Vector3(0, 1.05, 0), 0.30, 0.42, col)
	if down:
		shaft.position.y = 0.75
		head.position.y = 0.32
		head.rotation_degrees.x = 180.0


func _obj_pumpkin(r: Node3D) -> void:
	# LANU_Carrot large frame is pumpkins, not carrots.
	_box(r, Vector3(0, 0.07, 0), Vector3(0.92, 0.14, 0.92), Color(0.42, 0.33, 0.23))
	for dx in [-0.26, 0.26]:
		for dz in [-0.26, 0.26]:
			_sphere(r, Vector3(dx, 0.26, dz), 0.23, Color(0.90, 0.52, 0.16),
				Vector3(1, 0.78, 1))
			_cylinder(r, Vector3(dx, 0.46, dz), 0.035, 0.10, Color(0.35, 0.55, 0.28))


func _obj_piano(r: Node3D, col: Color) -> void:
	_box(r, Vector3(0, 0.62, -0.10), Vector3(0.95, 1.05, 0.34), col)
	_box(r, Vector3(0, 0.52, 0.16), Vector3(0.88, 0.08, 0.24), col.darkened(0.1))
	_box(r, Vector3(0, 0.57, 0.20), Vector3(0.80, 0.03, 0.16),
		Color(0.95, 0.94, 0.90))
	for dx in [-0.40, 0.40]:
		_box(r, Vector3(dx, 0.22, 0.10), Vector3(0.08, 0.44, 0.08), col)


func _obj_bench(r: Node3D, col: Color) -> void:
	_box(r, Vector3(0, 0.36, 0), Vector3(0.98, 0.07, 0.40), col)
	_box(r, Vector3(0, 0.68, -0.19), Vector3(0.98, 0.10, 0.05), col.darkened(0.08))
	_box(r, Vector3(0, 0.52, -0.19), Vector3(0.98, 0.08, 0.05), col.darkened(0.08))
	for dx in [-0.42, 0.42]:
		_box(r, Vector3(dx, 0.18, 0), Vector3(0.08, 0.36, 0.36), col.darkened(0.2))


func _obj_machine(r: Node3D, col: Color) -> void:
	# link (money changer) / LANU_Zbox / bm_kazari B speaker:
	# grey metal machine cabinet with a lit panel and slots.
	_box(r, Vector3(0, 0.65, 0), Vector3(0.84, 1.3, 0.55), col)
	_box(r, Vector3(0, 0.92, 0.29), Vector3(0.62, 0.42, 0.03),
		_obj_light)
	_box(r, Vector3(0, 0.48, 0.29), Vector3(0.50, 0.08, 0.03),
		Color(0.20, 0.20, 0.24))
	_sphere(r, Vector3(0.26, 0.68, 0.30), 0.045, _obj_accent)
	_sphere(r, Vector3(-0.26, 0.68, 0.30), 0.045, _obj_light)


func _obj_trophy(r: Node3D) -> void:
	# bm_komono F: deer-head trophy on a plaque.
	_box(r, Vector3(0, 0.85, -0.12), Vector3(0.62, 0.85, 0.07),
		Color(0.48, 0.34, 0.20))
	_sphere(r, Vector3(0, 0.82, 0.02), 0.20, Color(0.62, 0.48, 0.34),
		Vector3(0.85, 1.15, 0.9))
	for side in [-1.0, 1.0]:
		var antler := _cylinder(r, Vector3(0.22 * side, 1.22, -0.04),
			0.03, 0.55, Color(0.85, 0.80, 0.70))
		antler.rotation_degrees.z = -32.0 * side


func _obj_tree_obj(r: Node3D, col: Color) -> void:
	# tree sheet is a palm, not flowers.  Foliage wears the
	# BMP row colour (Yggdrasil rows are yellow/blue/green/grey).
	var trunk := _cylinder(r, Vector3(0, 0.65, 0), 0.09, 1.3,
		_obj_dark.lightened(0.2))
	trunk.rotation_degrees.z = 7.0
	for i in 7:
		var a := TAU * float(i) / 7.0
		var leaf := _box(r, Vector3(cos(a) * 0.34 + 0.08, 1.38, sin(a) * 0.34),
			Vector3(0.72, 0.04, 0.16), col)
		leaf.rotation_degrees.y = -rad_to_deg(a)
		leaf.rotation_degrees.z = -18.0


func _obj_fence_obj(r: Node3D, col: Color) -> void:
	# bm_saku: wooden fence.
	var wood := col
	for dx in [-0.42, -0.21, 0.0, 0.21, 0.42]:
		_box(r, Vector3(dx, 0.42, 0), Vector3(0.09, 0.84, 0.06), wood)
	for dy in [0.28, 0.62]:
		_box(r, Vector3(0, dy, -0.05), Vector3(0.98, 0.09, 0.05),
			wood.darkened(0.15))


func _obj_tower(r: Node3D, col: Color) -> void:
	# bm_x2_th: tower / scaffold.
	var stone := col
	_box(r, Vector3(0, 0.75, 0), Vector3(0.78, 1.5, 0.78), stone)
	_box(r, Vector3(0, 1.56, 0), Vector3(0.92, 0.12, 0.92), stone.darkened(0.12))
	_cone(r, Vector3(0, 1.92, 0), 0.58, 0.62, _obj_accent)
	_box(r, Vector3(0, 0.95, 0.40), Vector3(0.22, 0.34, 0.03),
		Color(0.25, 0.28, 0.36))


func _obj_banquet(r: Node3D) -> void:
	# LANU_Gotisou: feast table.
	_obj_table_long(r, _obj_dark.lightened(0.2))
	_box(r, Vector3(0, 0.58, 0), Vector3(0.90, 0.03, 0.56),
		_obj_light)
	for dx in [-0.30, 0.0, 0.30]:
		_cylinder(r, Vector3(dx, 0.62, 0), 0.13, 0.04,
			Color(0.88, 0.86, 0.82))
		_sphere(r, Vector3(dx, 0.68, 0), 0.09, _obj_accent,
			Vector3(1, 0.7, 1))


func _obj_carriage(r: Node3D, col: Color) -> void:
	# basha: horse carriage (cabin + big wheels).
	_box(r, Vector3(0, 0.72, 0), Vector3(0.78, 0.72, 0.95), col)
	_box(r, Vector3(0, 1.14, 0), Vector3(0.86, 0.10, 1.02),
		_obj_dark)
	_box(r, Vector3(0, 0.78, 0.49), Vector3(0.50, 0.42, 0.03),
		_obj_accent)
	for dx in [-0.44, 0.44]:
		for dz in [-0.34, 0.34]:
			var wheel := _cylinder(r, Vector3(dx, 0.30, dz), 0.30, 0.06,
				Color(0.35, 0.24, 0.16))
			wheel.rotation_degrees.z = 90.0


func _obj_statue(r: Node3D, col: Color = Color(0.62, 0.63, 0.66)) -> void:
	var stone := col
	_box(r, Vector3(0, 0.14, 0), Vector3(0.7, 0.28, 0.7), stone.darkened(0.1))
	_cone(r, Vector3(0, 0.75, 0), 0.34, 0.95, stone)
	_sphere(r, Vector3(0, 1.32, 0), 0.2, stone.lightened(0.05))
	_box(r, Vector3(0.3, 0.95, 0.1), Vector3(0.09, 0.6, 0.09), stone)


func _obj_spirit_statue(r: Node3D, col: Color = Color(0.66, 0.67, 0.70)) -> void:
	# obje (debu frames, viewed whole-sheet): grey stone statue of a
	# robed spirit on a pedestal, pouring a blue water fall from a
	# raised arm/jug in front.  Inflating it gave a striped slab
	# (front/back union of an asymmetric fountain), so it gets a
	# dedicated part.  Local +z is the front (spout side).
	var stone := col
	var stone_d := col.darkened(0.28)
	# Pedestal + basin the fall lands in.
	_box(r, Vector3(0, 0.10, 0), Vector3(0.78, 0.20, 0.78), stone_d)
	_box(r, Vector3(0, 0.26, 0), Vector3(0.62, 0.14, 0.62), stone)
	_cylinder(r, Vector3(0, 0.36, 0.30), 0.30, 0.10, stone_d)
	_cylinder(r, Vector3(0, 0.42, 0.30), 0.25, 0.03, _obj_accent)
	# Robed figure: flared robe, torso, head with long hair mass.
	_cone(r, Vector3(0, 0.78, -0.05), 0.34, 0.90, stone)
	_sphere(r, Vector3(0, 1.18, -0.05), 0.24, stone, Vector3(1.0, 1.15, 0.85))
	_sphere(r, Vector3(0, 1.52, -0.03), 0.19, stone.lightened(0.08),
		Vector3(0.92, 1.1, 0.92))
	_box(r, Vector3(0, 1.28, -0.20), Vector3(0.34, 0.62, 0.12), stone_d)
	# Raised arm + jug toward the front, water fall into the basin.
	var arm := _cylinder(r, Vector3(0.20, 1.22, 0.14), 0.055, 0.42, stone)
	arm.rotation_degrees.x = 55.0
	_sphere(r, Vector3(0.20, 1.34, 0.30), 0.11, stone_d,
		Vector3(1.0, 1.15, 1.0))
	var fall := _cylinder(r, Vector3(0.20, 0.88, 0.32), 0.045, 0.85,
		_obj_accent.lightened(0.2))
	fall.material_override = _mat(_obj_accent.lightened(0.2), 0.35)
	_sphere(r, Vector3(0.20, 0.46, 0.30), 0.10, _obj_light,
		Vector3(1.3, 0.45, 1.3), 0.25)


func _rock_at(r: Node3D, base_col: Color = Color(0.55, 0.56, 0.6)) -> void:
	# Object rockpile: same faceted boulder as terrain rock, not
	# smooth spheres (potato look, user report 2026-12-23).
	var col := _rock_tone(base_col)
	_angular_rock(r, Vector3(0, 0.22, 0), 0.42, col, 424243,
		Vector3(1.05, 0.85, 0.9), 25.0)
	_angular_rock(r, Vector3(0.34, 0.09, 0.26), 0.19,
		col.darkened(0.10), 424244, Vector3(1.1, 0.75, 0.9), 140.0)
	_angular_rock(r, Vector3(-0.36, 0.07, 0.20), 0.14,
		col.darkened(0.16), 424245, Vector3(1.1, 0.7, 0.9), 260.0)


func _stairs_at(r: Node3D, direction: String = "up", col: Color = Color(0.62, 0.62, 0.65)) -> void:
	# kb-set03 viewed whole-sheet: F is the black descending
	# stair, L the pale ascending stair.
	if direction == "down":
		_box(r, Vector3(0, 0.03, 0), Vector3(0.95, 0.06, 0.95),
			Color(0.08, 0.08, 0.10))
		for i in 5:
			var top := 0.30 - 0.07 * float(i)
			_box(r, Vector3(0, top / 2.0, 0.4 - float(i) * 0.2),
				Vector3(0.86, top, 0.22),
				Color(0.30, 0.30, 0.33).darkened(0.08 * float(i)))
		return
	for i in 5:
		var h := 0.18 * float(i + 1)
		_box(r, Vector3(0, h / 2.0, 0.4 - float(i) * 0.2),
			Vector3(0.9, h, 0.22), col.lightened(0.02 * float(i)))


func _obj_stove(r: Node3D, col: Color) -> void:
	var brick := col
	_box(r, Vector3(0, 0.4, 0), Vector3(0.85, 0.8, 0.7), brick)
	_box(r, Vector3(0, 0.32, 0.36), Vector3(0.44, 0.44, 0.03), Color(0.16, 0.12, 0.1))
	_sphere(r, Vector3(0, 0.3, 0.38), 0.13, Color(1.0, 0.55, 0.2), Vector3(1, 0.8, 0.4), 0.8)
	_cylinder(r, Vector3(0.24, 1.05, -0.15), 0.11, 0.55, _obj_dark.lightened(0.25))
	_cylinder(r, Vector3(-0.18, 0.88, 0.05), 0.2, 0.16, _obj_dark)


func _obj_fireplace(r: Node3D, col: Color) -> void:
	_box(r, Vector3(0, 0.65, -0.18), Vector3(0.95, 1.3, 0.4), col)
	_box(r, Vector3(0, 0.42, 0.03), Vector3(0.55, 0.7, 0.06), Color(0.14, 0.1, 0.09))
	_cone(r, Vector3(0, 0.42, 0.08), 0.2, 0.55, Color(1.0, 0.6, 0.22))
	_box(r, Vector3(0, 1.36, -0.1), Vector3(1.02, 0.1, 0.55), _obj_dark.lightened(0.15))
	_box(r, Vector3(0, 0.05, 0.2), Vector3(0.95, 0.1, 0.5), col.darkened(0.15))


func _obj_trash_bin(r: Node3D, col: Color) -> void:
	# Round park litter bin: wire-mesh cylinder with a rim
	# and a dark open top. The NEO bin is bm_kguk:R (phi.od
	# RD, name Gomibako; white wire mesh in the BMP), not
	# t_gomi -- fixing t_gomi alone left the red/green
	# inflated oval (the F-row flower pot) on screen
	# (2026-12-25 live report).
	var metal := col
	var dark := Color(0.10, 0.10, 0.11)
	_cylinder(r, Vector3(0, 0.03, 0), 0.34, 0.06, metal.darkened(0.25))
	_cylinder(r, Vector3(0, 0.72, 0), 0.36, 0.05, dark)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.33
	tm.outer_radius = 0.39
	rim.mesh = tm
	rim.material_override = _mat(metal.lightened(0.15))
	rim.position = Vector3(0, 0.75, 0)
	r.add_child(rim)
	for i in 16:
		var a := TAU * float(i) / 16.0
		var wire := _box(r, Vector3(sin(a) * 0.35, 0.40, cos(a) * 0.35),
			Vector3(0.018, 0.68, 0.018), metal)
		wire.rotation_degrees.y = rad_to_deg(a)
	for j in 5:
		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 0.345
		rm.outer_radius = 0.36
		ring.mesh = rm
		ring.material_override = _mat(metal)
		ring.position = Vector3(0, 0.12 + 0.15 * float(j), 0)
		r.add_child(ring)


func _flower_heads(r: Node3D, col: Color, center: Vector3,
		radius: float, count: int, seed_v: int) -> void:
	var cols := [col, col.lightened(0.25), _obj_accent, _obj_light]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for i in count:
		var off := Vector3(rng.randf_range(-radius, radius),
			rng.randf_range(-0.06, 0.10),
			rng.randf_range(-radius, radius) * 0.7)
		_sphere(r, center + off, 0.055, cols[i % cols.size()])


func _obj_flowers_box(r: Node3D, col: Color) -> void:
	# LANU_Flowers B/F rows: a long green planter box full of
	# flowers (pink in B, lavender in F; colour from entry).
	var green := _obj_dark
	_box(r, Vector3(0, 0.16, 0), Vector3(0.92, 0.32, 0.46), green)
	_box(r, Vector3(0, 0.34, 0), Vector3(0.98, 0.06, 0.52),
		green.lightened(0.12))
	_sphere(r, Vector3(0, 0.44, 0), 0.30, _obj_accent.darkened(0.15),
		Vector3(1.6, 0.55, 0.8))
	_flower_heads(r, col, Vector3(0, 0.52, 0), 0.40, 18, 777)


func _obj_flowers_pot(r: Node3D, col: Color, red_pot := false) -> void:
	# LANU_Flowers R/L rows: a round green pot with a ball of
	# flowers (pink/yellow in R, purple iris in L).
	# bm_kguk:F (Hachiue) is the same shape in a red pot.
	var green := Color(0.62, 0.20, 0.22) if red_pot else _obj_dark
	_cylinder(r, Vector3(0, 0.15, 0), 0.30, 0.30, green)
	_cylinder(r, Vector3(0, 0.32, 0), 0.34, 0.06, green.lightened(0.12))
	_sphere(r, Vector3(0, 0.58, 0), 0.34, _obj_accent.darkened(0.15),
		Vector3(1.0, 0.95, 1.0))
	_flower_heads(r, col, Vector3(0, 0.62, 0), 0.26, 20, 888)


func _obj_flowers(r: Node3D, col: Color) -> void:
	_box(r, Vector3(0, 0.09, 0), Vector3(0.9, 0.18, 0.9), _obj_dark)
	var cols := [col, _obj_accent, _obj_light, col.lightened(0.3)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for i in 14:
		var off := Vector3(rng.randf_range(-0.38, 0.38), 0.3, rng.randf_range(-0.38, 0.38))
		_cylinder(r, off + Vector3(0, -0.08, 0), 0.02, 0.22, _obj_dark.lightened(0.2))
		_sphere(r, off + Vector3(0, 0.06, 0), 0.07, cols[i % cols.size()])


func _obj_torch(r: Node3D, col: Color) -> void:
	_cylinder(r, Vector3(0, 0.5, 0), 0.045, 1.0, col)
	_cone(r, Vector3(0, 1.08, 0), 0.13, 0.2, _obj_dark)
	_cone(r, Vector3(0, 1.32, 0), 0.11, 0.34, Color(1.0, 0.62, 0.22))
	_sphere(r, Vector3(0, 1.24, 0), 0.08, Color(1.0, 0.85, 0.45), Vector3.ONE, 0.9)


func _obj_lantern(r: Node3D, col: Color) -> void:
	_box(r, Vector3(0, 0.3, 0), Vector3(0.34, 0.6, 0.34), col)
	_box(r, Vector3(0, 0.32, 0), Vector3(0.26, 0.42, 0.26),
		_obj_light, 0.7)
	_cone(r, Vector3(0, 0.72, 0), 0.3, 0.24, col.darkened(0.1))


func _obj_fountain(r: Node3D, col: Color) -> void:
	_cylinder(r, Vector3(0, 0.22, 0), 0.48, 0.44, col)
	_cylinder(r, Vector3(0, 0.42, 0), 0.4, 0.06, _obj_accent)
	_cylinder(r, Vector3(0, 0.62, 0), 0.09, 0.5, col.lightened(0.05))
	_cylinder(r, Vector3(0, 0.9, 0), 0.24, 0.08, col)
	_sphere(r, Vector3(0, 1.05, 0), 0.1, _obj_accent.lightened(0.25), Vector3(1, 1.3, 1))


func _obj_magic_circle(r: Node3D, col: Color, shape: String = "hex") -> void:
	# Gate magic circle, procedural (user reference image
	# 2026-12-23: "this kind is fine" - glowing blue-violet-pink
	# circle, runes, light rising; material not reused/copied).
	# Flat on the floor, never stacked tiers (stairs misread).
	var cyan := col
	var violet := _obj_accent
	var pink := _obj_light
	# Translucent violet disc under the rings.
	var disc := _cylinder(r, Vector3(0, 0.012, 0), 0.47, 0.012,
		Color(violet.r, violet.g, violet.b, 0.30))
	disc.material_override = _mat(Color(violet.r, violet.g, violet.b, 0.30), 0.5)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for spec in [[0.46, 0.020, cyan], [0.42, 0.012, pink],
			[0.34, 0.016, violet], [0.16, 0.012, cyan]]:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = float(spec[0]) - float(spec[1])
		tm.outer_radius = float(spec[0]) + float(spec[1])
		ring.mesh = tm
		ring.material_override = _mat(spec[2], 1.6)
		ring.position = Vector3(0, 0.03, 0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.add_child(ring)
	# Hexagram (hex) / pentagram (pent) / triangle (tri) lines,
	# following the sheet's own magic-circle chip.
	for i in (3 if shape == "hex" else 0):
		var line := _box(r, Vector3(0, 0.028, 0),
			Vector3(0.68, 0.012, 0.028), cyan, 1.2)
		line.rotation_degrees.y = float(i) * 60.0
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var star_n := 5 if shape == "pent" else 3
	var star_step := 2 if shape == "pent" else 1
	for i in star_n:
		var ang := TAU * float(i * star_step) / float(star_n) + PI / 2.0
		var a := Vector3(cos(ang) * 0.34, 0.028, sin(ang) * 0.34)
		var ang2 := TAU * float((i + 1) * star_step) / float(star_n) + PI / 2.0
		var b := Vector3(cos(ang2) * 0.34, 0.028, sin(ang2) * 0.34)
		var seg := _box(r, (a + b) * 0.5,
			Vector3(a.distance_to(b), 0.012, 0.024), pink, 1.2)
		seg.rotation_degrees.y = -rad_to_deg(atan2(b.z - a.z, b.x - a.x))
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Small circles at the four cardinal points + rune ticks.
	for i in 4:
		var ang := TAU * float(i) / 4.0
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.055
		tm.outer_radius = 0.075
		ring.mesh = tm
		ring.material_override = _mat(pink, 1.4)
		ring.position = Vector3(cos(ang) * 0.38, 0.03, sin(ang) * 0.38)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.add_child(ring)
	for i in 24:
		var ang := TAU * float(i) / 24.0
		var tick := _box(r, Vector3(cos(ang) * 0.445, 0.03, sin(ang) * 0.445),
			Vector3(0.045, 0.012, 0.02),
			cyan.lightened(0.4) if i % 2 == 0 else pink.lightened(0.3), 1.2)
		tick.rotation_degrees.y = -rad_to_deg(ang)
		tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Rising light: translucent pillars + floating sparkles.
	for i in 8:
		var ang := TAU * float(i) / 8.0
		var pillar := _cylinder(r,
			Vector3(cos(ang) * 0.36, 0.55, sin(ang) * 0.36),
			0.016, 1.1, Color(violet.r, violet.g, violet.b, 0.28))
		pillar.material_override = _mat(Color(violet.r, violet.g, violet.b, 0.28), 1.0)
		pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var core_pillar := _cylinder(r, Vector3(0, 0.7, 0), 0.05, 1.4,
		Color(cyan.r, cyan.g, cyan.b, 0.20))
	core_pillar.material_override = _mat(Color(cyan.r, cyan.g, cyan.b, 0.20), 1.0)
	core_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 10:
		var ang := TAU * float(i) / 10.0 + 0.3
		var spark := _sphere(r,
			Vector3(cos(ang) * (0.2 + 0.02 * float(i % 3)),
				0.35 + 0.11 * float(i % 5), sin(ang) * 0.3),
			0.022, pink if i % 2 == 0 else cyan)
		spark.material_override = _mat(pink if i % 2 == 0 else cyan, 1.8)
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var core := _cylinder(r, Vector3(0, 0.03, 0), 0.06, 0.015,
		Color(0.9, 0.95, 1.0))
	core.material_override = _mat(Color(0.9, 0.95, 1.0), 1.8)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _obj_flag(r: Node3D, col: Color) -> void:
	_cylinder(r, Vector3(0, 0.65, 0), 0.035, 1.3, _obj_dark.lightened(0.15))
	var flag := _box(r, Vector3(0.24, 1.12, 0), Vector3(0.48, 0.3, 0.03), col)
	flag.rotation_degrees.y = -12.0
	var emblem := _box(r, Vector3(0.24, 1.12, 0.025), Vector3(0.30, 0.16, 0.01),
		_obj_light)
	emblem.rotation_degrees.y = -12.0
	_sphere(r, Vector3(0, 1.34, 0), 0.05, _obj_accent)


func _obj_crystal(r: Node3D, col: Color) -> void:
	var cols := [col, col.lightened(0.30), _obj_accent]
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
	_sphere(r, Vector3(0.26, 0.72, 0.08), 0.05, _obj_accent)
	var brace := _box(r, Vector3(0, 0.72, 0.06), Vector3(0.95, 0.13, 0.03),
		col.darkened(0.18))
	brace.rotation_degrees.z = 38.0


func _obj_clock(r: Node3D, col: Color) -> void:
	var wood := col
	_box(r, Vector3(0, 0.8, 0), Vector3(0.5, 1.6, 0.34), wood)
	var face := _cylinder(r, Vector3(0, 1.32, 0.18), 0.19, 0.05, _obj_light)
	face.rotation_degrees.x = 90.0
	_box(r, Vector3(0, 1.38, 0.22), Vector3(0.03, 0.14, 0.02), Color(0.2, 0.18, 0.16))
	var hand := _box(r, Vector3(0.05, 1.3, 0.22), Vector3(0.12, 0.03, 0.02),
		Color(0.2, 0.18, 0.16))
	hand.rotation_degrees.z = -30.0
	_box(r, Vector3(0, 0.55, 0.18), Vector3(0.3, 0.7, 0.03), wood.darkened(0.2))
	_sphere(r, Vector3(0, 0.42, 0.2), 0.09, _obj_accent)


func _obj_basket(r: Node3D, col: Color) -> void:
	_cylinder(r, Vector3(0, 0.24, 0), 0.32, 0.48, col)
	_cylinder(r, Vector3(0, 0.48, 0), 0.34, 0.06, col.darkened(0.15))
	_sphere(r, Vector3(-0.12, 0.54, 0.05), 0.13, _obj_accent)
	_sphere(r, Vector3(0.14, 0.54, -0.06), 0.13, _obj_light)


func _obj_gate(r: Node3D, col: Color) -> void:
	for dx in [-0.44, 0.44]:
		_box(r, Vector3(dx, 0.8, 0), Vector3(0.14, 1.6, 0.14), col.darkened(0.1))
	_box(r, Vector3(0, 1.62, 0), Vector3(1.05, 0.16, 0.2), col)
	_box(r, Vector3(0, 1.28, 0), Vector3(0.95, 0.1, 0.14), col.lightened(0.08))


func _obj_banner(r: Node3D, col: Color) -> void:
	_cylinder(r, Vector3(0, 0.85, 0), 0.04, 1.7, _obj_dark.lightened(0.15))
	_box(r, Vector3(0, 1.18, 0.03), Vector3(0.52, 0.85, 0.03), col)
	_sphere(r, Vector3(0, 1.3, 0.06), 0.13, _obj_accent, Vector3(1, 1, 0.3))
	_box(r, Vector3(0, 0.78, 0.03), Vector3(0.52, 0.1, 0.035), _obj_accent)


func _obj_ship(r: Node3D, col: Color) -> void:
	# Sailing ship (t_ship / t_gship sheets viewed whole: B stern,
	# R side with bow right, F bow front, L side with bow left).
	# Local +z is the bow, matching the object facing rotation
	# (F bow south/viewer, R bow east, B bow north, L bow west).
	# Tapered bow + bowsprit make the heading readable; a plain
	# box hull read as facing the wrong way (2026-12-23 report).
	var hull := col
	var trim := _obj_accent
	var sail := _obj_light
	_box(r, Vector3(0, 0.22, -0.1), Vector3(0.62, 0.34, 2.3), hull)
	_box(r, Vector3(0, 0.42, -0.95), Vector3(0.5, 0.22, 0.55), hull.darkened(0.12))
	var bow := _cone(r, Vector3(0, 0.24, 1.28), 0.30, 0.62, hull)
	bow.rotation_degrees.x = 90.0
	bow.scale = Vector3(1.0, 1.0, 0.62)
	var sprit := _cylinder(r, Vector3(0, 0.52, 1.48), 0.025, 0.6,
		_obj_dark)
	sprit.rotation_degrees.x = 62.0
	_box(r, Vector3(0, 0.40, -0.1), Vector3(0.68, 0.07, 2.34), trim)
	for mz in [-0.62, 0.42]:
		_cylinder(r, Vector3(0, 0.95, mz), 0.035, 1.25, _obj_dark)
		for sy in [0.78, 1.12]:
			var w := 0.62 if sy < 1.0 else 0.48
			_box(r, Vector3(0, sy, mz + 0.05), Vector3(w, 0.30, 0.03), sail)
			_box(r, Vector3(0, sy + 0.17, mz), Vector3(w + 0.08, 0.035, 0.035),
				_obj_dark)
	_box(r, Vector3(0.10, 1.62, 0.42), Vector3(0.20, 0.10, 0.02),
		_obj_accent)


func _signpost_at(r: Node3D, col: Color = Color(0.72, 0.55, 0.34)) -> void:
	_box(r, Vector3(0, 0.5, 0), Vector3(0.09, 1.0, 0.09), _obj_dark.lightened(0.15))
	_box(r, Vector3(0.05, 0.88, 0), Vector3(0.66, 0.24, 0.05), col)


func _obj_water_tub(r: Node3D, col: Color) -> void:
	_cylinder(r, Vector3(0, 0.3, 0), 0.38, 0.6, col)
	_cylinder(r, Vector3(0, 0.58, 0), 0.33, 0.05, _obj_accent)
	_cylinder(r, Vector3(0, 0.14, 0), 0.4, 0.05, _obj_dark)


func _obj_pot(r: Node3D, col: Color) -> void:
	_sphere(r, Vector3(0, 0.3, 0), 0.34, col, Vector3(1, 0.82, 1))
	_cylinder(r, Vector3(0, 0.56, 0), 0.26, 0.06, _obj_accent)
	for dx in [-0.36, 0.36]:
		_sphere(r, Vector3(dx, 0.42, 0), 0.07, col)


func _obj_crystal_table(r: Node3D, col: Color) -> void:
	_cylinder(r, Vector3(0, 0.42, 0), 0.44, 0.5, col)
	_cylinder(r, Vector3(0, 0.68, 0), 0.47, 0.06, col.darkened(0.18))
	var ball := _sphere(r, Vector3(0, 0.92, 0), 0.2, _obj_accent)
	ball.material_override = _mat(_obj_accent, 0.45)
	_cylinder(r, Vector3(0, 0.74, 0), 0.12, 0.08, _obj_light)


func _obj_stone_wall(r: Node3D, col: Color) -> void:
	var stone := col
	_box(r, Vector3(0, 0.55, 0), Vector3(1.0, 1.1, 0.34), stone)
	for row in 3:
		_box(r, Vector3(0, 0.28 + 0.36 * float(row), 0.18),
			Vector3(1.0, 0.04, 0.02), stone.darkened(0.18))
	_box(r, Vector3(0, 1.14, 0), Vector3(1.04, 0.09, 0.42), stone.lightened(0.08))


func _is_corpse_name(text: String) -> bool:
	var low := text.to_lower()
	return low.contains("corpse") or low.contains("_body") \
		or low.begins_with("body") or text.contains("死体")

func _is_lying_sprite(graphic: String) -> bool:
	# Already-lying corpse sheet (mc_body1-3): only the debu
	# frames are drawn, the body lying horizontally in the
	# frame, small frames empty.  Inflating it like a standing
	# person and rotating gave a thick blob whose thickness
	# was the ellipse depth of a 30px run (2026-12-26 live
	# report: corpse unreadable).  Such a sheet is a relief:
	# inflate the variant row only and flatten the depth.
	var path := _find_graphic(graphic)
	if path == "":
		return false
	var img := Image.load_from_file(path)
	if img == null or img.get_width() < 96 or img.get_height() < 128:
		return false
	var small_n := 0
	for row in 4:
		var g := _sprite_grid(img, row, false, 0)
		for v in g:
			if v != null:
				small_n += 1
	if small_n > 40:
		return false
	var grid_f := _sprite_grid(img, 2, true, 0)
	var lo_x := 32
	var hi_x := -1
	var lo_y := 32
	var hi_y := -1
	for y in 32:
		for x in 32:
			if grid_f[y * 32 + x] != null:
				lo_x = mini(lo_x, x)
				hi_x = maxi(hi_x, x)
				lo_y = mini(lo_y, y)
				hi_y = maxi(hi_y, y)
	if hi_x < lo_x:
		return false
	return float(hi_x - lo_x + 1) > float(hi_y - lo_y + 1) * 1.35


func _build_corpse_plate(parent: Node3D, graphic: String,
		row: int) -> bool:
	# Corpse as a flat 2D plate on the floor (user decision
	# 2026-12-26: "死体は2Dのまま板にして床に置く").
	# Inflating / reliefing the lying sprite read as an
	# unreadable blob; the drawn picture itself, laid flat
	# with its top edge to the north, is exactly what the
	# 2D clients show.  A thin dark board under it keeps
	# the picture off the floor texture (no z-fighting)
	# and gives it a slight physical edge.
	var path := _find_graphic(graphic)
	if path == "":
		return false
	var img := _load_bmp_image(path, true)
	if img == null or img.get_width() < 96 \
			or img.get_height() < 128:
		return false
	var use_row := clampi(row, 0, 3)
	# Lying sheets (mc_body1-3) draw each body in a 40px
	# band (96x160 = 4 bands), not the packed 32px rows
	# of a standing sheet: cropping row*32 cut the body
	# into fragments of two neighbouring corpses, which
	# is part of why the old relief was unreadable.
	var lying_sheet := _is_lying_sprite(graphic) \
		and img.get_height() >= 160
	var band_h := 40 if lying_sheet else 32
	var grid := _sprite_grid(img, use_row, true, 0)
	var debu := lying_sheet or _grid_max_width(grid, 32) >= 4
	if not debu:
		grid = _sprite_grid(img, use_row, false, 0)
	var w := 32 if debu else 16
	var lo_x := w
	var hi_x := -1
	var lo_y := band_h
	var hi_y := -1
	if lying_sheet:
		for y in band_h:
			for x in w:
				var c := img.get_pixel(32 + x,
					use_row * band_h + y)
				if c.a > 0.5:
					lo_x = mini(lo_x, x)
					hi_x = maxi(hi_x, x)
					lo_y = mini(lo_y, y)
					hi_y = maxi(hi_y, y)
	else:
		for y in 32:
			for x in w:
				if grid[y * w + x] != null:
					lo_x = mini(lo_x, x)
					hi_x = maxi(hi_x, x)
					lo_y = mini(lo_y, y)
					hi_y = maxi(hi_y, y)
	if hi_x < lo_x:
		return false
	var ox := (32 if debu else 0) + lo_x
	var oy := use_row * band_h + lo_y
	var crop := Image.create(hi_x - lo_x + 1,
		hi_y - lo_y + 1, false, Image.FORMAT_RGBA8)
	crop.blit_rect(img, Rect2i(ox, oy, crop.get_width(),
		crop.get_height()), Vector2i.ZERO)
	var scale_px := 1.15 / 32.0 if debu else 1.15 / 16.0
	var pw := float(crop.get_width()) * scale_px
	var pd := float(crop.get_height()) * scale_px
	var board := _box(parent, Vector3(0, 0.018, 0),
		Vector3(pw + 0.05, 0.036, pd + 0.05),
		Color(0.16, 0.13, 0.11))
	board.cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = ImageTexture.create_from_image(crop)
	mat.texture_filter = \
		BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := pw / 2.0
	var hd := pd / 2.0
	var corners := [Vector3(-hw, 0.04, -hd),
		Vector3(hw, 0.04, -hd), Vector3(hw, 0.04, hd),
		Vector3(-hw, 0.04, hd)]
	var uvs := [Vector2(0, 0), Vector2(1, 0),
		Vector2(1, 1), Vector2(0, 1)]
	for idx in [0, 2, 1, 0, 3, 2]:
		st.set_normal(Vector3.UP)
		st.set_uv(uvs[idx])
		st.add_vertex(corners[idx])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("corpse_plate", true)
	parent.add_child(mi)
	parent.set_meta("corpse_plate", true)
	return true


func _obj_corpse_fallback(r: Node3D, col: Color) -> void:
	# Lying figure when no graphic is available: body along the
	# ground, head at the north end, arms at the sides.
	var body := _sphere(r, Vector3(0, 0.16, 0.05), 0.30, col,
		Vector3(0.78, 0.52, 1.55))
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sphere(r, Vector3(0, 0.18, -0.48), 0.19, Color(0.96, 0.80, 0.66))
	_sphere(r, Vector3(0, 0.24, -0.52), 0.195, col.darkened(0.35),
		Vector3(1, 0.72, 1))
	for dx in [-0.30, 0.30]:
		var arm := _cylinder(r, Vector3(dx, 0.12, 0.02), 0.07, 0.62, col.darkened(0.08))
		arm.rotation_degrees.x = 90.0


func _obj_sign_board(r: Node3D, col: Color, kind: String) -> void:
	# kb-set01 / kb-set06 viewed whole-sheet: hanging shop signs
	# (INN, weapon, armour, magic, potion, shield).  A wooden
	# board on posts with the emblem raised on its face; the
	# emblem is geometry, never copied artwork.
	var wood := Color(0.55, 0.38, 0.22) if col == Color.html("#8a6a44") else col
	for dx in [-0.42, 0.42]:
		_box(r, Vector3(dx, 0.55, -0.05), Vector3(0.09, 1.1, 0.09),
			wood.darkened(0.18))
	_box(r, Vector3(0, 1.08, -0.05), Vector3(1.0, 0.09, 0.09), wood.darkened(0.1))
	_box(r, Vector3(0, 0.72, 0), Vector3(0.92, 0.58, 0.07), wood)
	_box(r, Vector3(0, 0.72, 0.045), Vector3(0.80, 0.46, 0.02),
		wood.lightened(0.16))
	var metal := Color(0.78, 0.80, 0.84)
	match kind:
		"food":
			# kb-set05 L: pale board, red apple with a green leaf.
			_sphere(r, Vector3(-0.24, 0.80, 0.07), 0.13,
				Color(0.80, 0.16, 0.14), Vector3(1.0, 0.95, 0.45))
			_box(r, Vector3(-0.20, 0.94, 0.07), Vector3(0.12, 0.05, 0.03),
				Color(0.30, 0.62, 0.30))
			_box(r, Vector3(0.16, 0.72, 0.07), Vector3(0.42, 0.09, 0.03),
				Color(0.16, 0.45, 0.32))
		"inn":
			_box(r, Vector3(0, 0.78, 0.07), Vector3(0.52, 0.10, 0.03),
				Color(0.35, 0.22, 0.12))
			_box(r, Vector3(0, 0.62, 0.07), Vector3(0.40, 0.08, 0.03),
				Color(0.35, 0.22, 0.12))
			_sphere(r, Vector3(0, 0.94, 0.07), 0.07, Color(1.0, 0.80, 0.35),
				Vector3.ONE, 0.5)
		"weapon":
			var blade := _box(r, Vector3(0, 0.72, 0.07), Vector3(0.62, 0.07, 0.03), metal)
			blade.rotation_degrees.z = -24.0
			_box(r, Vector3(-0.24, 0.58, 0.07), Vector3(0.16, 0.05, 0.03),
				_obj_accent)
		"armor", "shield":
			_box(r, Vector3(0, 0.76, 0.07), Vector3(0.38, 0.42, 0.04), metal)
			_cone(r, Vector3(0, 0.46, 0.07), 0.19, 0.22, metal)
			_box(r, Vector3(0, 0.76, 0.10), Vector3(0.07, 0.34, 0.02),
				Color(0.72, 0.30, 0.28))
			_box(r, Vector3(0, 0.80, 0.10), Vector3(0.26, 0.07, 0.02),
				Color(0.72, 0.30, 0.28))
		"magic":
			_sphere(r, Vector3(0, 0.74, 0.08), 0.16, Color(0.55, 0.75, 1.0),
				Vector3.ONE, 0.65)
			for a in 4:
				var t := TAU * float(a) / 4.0 + 0.4
				_sphere(r, Vector3(cos(t) * 0.30, 0.74 + sin(t) * 0.20, 0.08),
					0.045, Color(1.0, 0.88, 0.45), Vector3.ONE, 0.7)
		"potion":
			_sphere(r, Vector3(0, 0.66, 0.08), 0.17, Color(0.45, 0.80, 0.95),
				Vector3(1, 1.05, 0.55), 0.25)
			_cylinder(r, Vector3(0, 0.88, 0.08), 0.055, 0.16,
				Color(0.75, 0.85, 0.90))


func _obj_grave_cross(r: Node3D, col: Color) -> void:
	# kb-set02 F: pale cross with a sword leaning at its foot.
	var stone := col
	_box(r, Vector3(0, 0.08, 0), Vector3(0.62, 0.16, 0.42), stone.darkened(0.18))
	_box(r, Vector3(0, 0.72, 0), Vector3(0.16, 1.25, 0.14), stone)
	_box(r, Vector3(0, 0.98, 0), Vector3(0.62, 0.16, 0.14), stone)
	var sword := _box(r, Vector3(0.30, 0.42, 0.16), Vector3(0.06, 0.85, 0.03),
		Color(0.35, 0.36, 0.40))
	sword.rotation_degrees.z = 28.0


func _obj_shield_sword(r: Node3D, col: Color) -> void:
	# kb-set02 L: heater shield with a diagonal sword.
	var metal := col
	_box(r, Vector3(0, 0.62, 0), Vector3(0.62, 0.72, 0.09), metal)
	_cone(r, Vector3(0, 0.16, 0), 0.31, 0.30, metal)
	_box(r, Vector3(0, 0.62, 0.06), Vector3(0.48, 0.58, 0.02), metal.darkened(0.16))
	var sword := _box(r, Vector3(0, 0.58, 0.10), Vector3(0.07, 1.05, 0.03),
		_obj_light)
	sword.rotation_degrees.z = 42.0


func _obj_altar_cross(r: Node3D, col: Color) -> void:
	# kb-set03 B: cross on a stepped altar.
	var stone := col
	_box(r, Vector3(0, 0.14, 0), Vector3(0.92, 0.28, 0.62), stone.darkened(0.22))
	_box(r, Vector3(0, 0.38, 0), Vector3(0.76, 0.22, 0.52), stone.darkened(0.10))
	_box(r, Vector3(0, 0.92, 0), Vector3(0.17, 0.92, 0.15), stone)
	_box(r, Vector3(0, 1.12, 0), Vector3(0.64, 0.17, 0.15), stone)


func _obj_altar_front(r: Node3D, col: Color) -> void:
	# kb-set03 R: red and gold altar front.
	var red := col
	var gold := _obj_accent
	_box(r, Vector3(0, 0.55, 0), Vector3(0.92, 1.1, 0.48), red)
	_box(r, Vector3(0, 0.62, 0.26), Vector3(0.62, 0.72, 0.03), gold)
	_box(r, Vector3(0, 0.62, 0.285), Vector3(0.48, 0.58, 0.02), red.darkened(0.18))
	_box(r, Vector3(0, 1.15, 0), Vector3(1.0, 0.10, 0.56), gold.darkened(0.08))


func _obj_book(r: Node3D, col: Color) -> void:
	# kb-set04 B: thick red book standing on a lectern.
	_box(r, Vector3(0, 0.30, -0.05), Vector3(0.10, 0.60, 0.10),
		_obj_dark.lightened(0.15))
	var book := Node3D.new()
	book.position = Vector3(0, 0.78, 0)
	book.rotation_degrees.x = -18.0
	r.add_child(book)
	_box(book, Vector3.ZERO, Vector3(0.62, 0.78, 0.16), col)
	_box(book, Vector3(0, 0, 0.09), Vector3(0.50, 0.66, 0.02),
		_obj_light)
	_box(book, Vector3(0, 0.08, 0.11), Vector3(0.08, 0.34, 0.02),
		_obj_accent)
	_box(book, Vector3(0, 0.16, 0.11), Vector3(0.28, 0.08, 0.02),
		_obj_accent)


func _obj_scroll(r: Node3D, col: Color) -> void:
	# kb-set04 R: unrolled scroll with writing lines, on a stand.
	# Writing on both faces: from behind it must not read as a
	# blank striped slab.
	for dx in [-0.30, 0.30]:
		_cylinder(r, Vector3(dx, 0.45, -0.05), 0.035, 0.90,
			_obj_dark.lightened(0.15))
	_box(r, Vector3(0, 0.55, 0), Vector3(0.62, 0.85, 0.04),
		col)
	for side in [1.0, -1.0]:
		for i in 5:
			_box(r, Vector3(0, 0.82 - float(i) * 0.13, 0.035 * side),
				Vector3(0.46 - 0.05 * float(i % 2), 0.035, 0.01),
				Color(0.38, 0.36, 0.34))
		_box(r, Vector3(0.14, 0.20, 0.035 * side),
			Vector3(0.10, 0.10, 0.01), _obj_accent)
	for dy in [0.12, 0.98]:
		var roll := _cylinder(r, Vector3(0, dy, 0), 0.07, 0.72,
			col.darkened(0.12))
		roll.rotation_degrees.z = 90.0


func _obj_crown(r: Node3D, col: Color) -> void:
	# kb-set04 F: red and gold crown on a cushion.
	_box(r, Vector3(0, 0.16, 0), Vector3(0.78, 0.30, 0.62),
		_obj_dark)
	_cylinder(r, Vector3(0, 0.48, 0), 0.34, 0.30, col)
	for a in 6:
		var t := TAU * float(a) / 6.0
		_cone(r, Vector3(cos(t) * 0.30, 0.78, sin(t) * 0.30), 0.09, 0.34,
			col.lightened(0.1))
	_sphere(r, Vector3(0, 0.52, 0.34), 0.08, _obj_accent,
		Vector3.ONE, 0.4)


func _obj_flames(r: Node3D, col: Color) -> void:
	# kb-set04 L: standing flames.
	for i in 5:
		var fx := -0.32 + float(i) * 0.16
		var fh := 0.62 + 0.28 * float((i * 37) % 3) / 2.0
		var flame := _cone(r, Vector3(fx, fh / 2.0, 0.06 * float(i % 2)),
			0.15, fh, col)
		flame.material_override = _mat(col, 1.1)
		var core := _cone(r, Vector3(fx, fh * 0.32, 0.08), 0.08, fh * 0.62,
			_obj_light)
		core.material_override = _mat(_obj_light, 1.35)


# ---------------------------------------------------------------- actors

func _build_actor(actor: Dictionary, is_player: bool = false) -> void:
	var x := int(actor.get("x", 0))
	var y := int(actor.get("y", 0))
	var p := _cell_pos(x, y)
	var base := 0.12 if _part_at(x, y) == "bridge" \
		else maxf(_terrain_h_at(x, y), 0.0)
	var root := Node3D.new()
	_last_actor_root = root
	var big := bool(actor.get("big", false))
	root.position = p + Vector3(0.5 if big else 0.0, base,
		0.5 if big else 0.0)
	if big:
		root.scale = Vector3(1.85, 1.85, 1.85)
	if actor.get("magnify") != null:
		root.scale = _magnify_scale(actor.get("magnify"),
			bool(actor.get("debu", false)) or big)
		root.position.y += _magnify_lift(actor.get("magnify"))
	var dir := String(actor.get("dir", "S"))
	root.rotation_degrees.y = {"S": 0.0, "E": 90.0, "N": 180.0, "W": -90.0}.get(dir, 0.0)
	add_child(root)
	if is_player:
		_player_root = root
		_player_cell = Vector2i(x, y)
		_player_pos = root.position
		_player_dir = dir
	var col := Color.html(String(actor.get("color", "#888888")))
	var lying := bool(actor.get("lying", false)) \
		or _is_corpse_name(String(actor.get("graphic", ""))) \
		or _is_corpse_name(String(actor.get("name", "")))
	var body_root := Node3D.new()
	root.add_child(body_root)
	if lying:
		# Corpse: flat 2D plate on the floor (v0.1.104),
		# label stays upright.  A lying sheet's row is the
		# facing (root rotation already applied); a
		# standing sheet's front picture is laid down.
		var lying_sprite := _is_lying_sprite(
			String(actor.get("graphic", "")))
		if _build_corpse_plate(body_root,
				String(actor.get("graphic", "")),
				{"N": 0, "E": 1, "S": 2, "W": 3}.get(dir, 2)
				if lying_sprite else 2):
			_actor_label(root, actor)
			return
	if _build_voxel_actor(body_root, actor):
		pass
		_actor_label(root, actor)
		return
	# Last-resort fallback is the same unknown "?" solid; the old
	# capsule doll / villager default must not stand in for a
	# named graphic whose BMP is missing (2026-12-25).
	_build_unknown_question(root)
	_actor_label(root, actor)


func _actor_label(root: Node3D, actor: Dictionary) -> void:
	# NeoPHI: own name is not shown; other people get a plate.
	# Hidden tags (/*...*/) are not part of the shown name
	# (NeoPHI map_view strips them; a tag-only name shows nothing).
	var nm := PhiTags.strip_tags(String(actor.get("name", ""))).strip_edges()
	if nm == "":
		return
	if nm == PhiTags.strip_tags(_self_name).strip_edges() or root == _player_root:
		# NeoPHI: no constant plate for self.  The hover hint
		# (_update_hover_hint) shows it only under the cursor.
		return
	_add_name_plate(root, nm)


func _add_name_plate(root: Node3D, text: String, hover_only: bool = false) -> void:
	# Central guard: hidden tags never reach a name plate
	# (actors and named objects alike, as in NeoPHI).
	text = PhiTags.strip_tags(text).strip_edges()
	if text == "" or not _map_overlays_allowed():
		return
	# NeoPHI name plate: white text on a translucent grey rounded
	# plate below the feet / object base, screen space.
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.25, 0.25, 0.28, 0.62)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_font_size_override("font_size", 11)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	_ui_layer.add_child(panel)
	_name_plates.append({"root": root, "panel": panel, "label": label,
		"text": text, "hover": hover_only, "font": 11})


func _update_name_plates() -> void:
	if not _map_overlays_allowed():
		if not _name_plates.is_empty():
			_clear_transient_overlays()
		return
	var kept: Array = []
	for entry_v in _name_plates:
		var entry: Dictionary = entry_v
		var root_v: Variant = entry.get("root")
		var panel_v: Variant = entry.get("panel")
		var root := root_v as Node3D if is_instance_valid(root_v) else null
		var panel := panel_v as PanelContainer if is_instance_valid(panel_v) else null
		if root == null or not is_instance_valid(root) or panel == null \
				or not is_instance_valid(panel) or not root.is_inside_tree():
			if panel != null and is_instance_valid(panel):
				panel.queue_free()
			continue
		kept.append(entry)
		if _camera == null or _camera.is_position_behind(root.global_position):
			panel.visible = false
			continue
		var sp := _camera.unproject_position(root.global_position)
		if bool(entry.get("hover", false)):
			var mouse := get_viewport().get_mouse_position()
			panel.visible = mouse.distance_to(sp + Vector2(0, -28)) < 36.0
			if not panel.visible:
				continue
		else:
			panel.visible = true
		# Plate text follows the on-screen cell size and
		# stays small against the object (2026-12-26 live
		# report: 15px fixed read too big).
		var cell_px := sp.distance_to(_camera.unproject_position(
			root.global_position + Vector3(1, 0, 0)))
		var plate_font := clampi(int(round(cell_px * 0.20)), 9, 12)
		if plate_font != int(entry.get("font", 11)) \
				and is_instance_valid(entry.get("label")):
			entry["font"] = plate_font
			(entry["label"] as Label).add_theme_font_size_override(
				"font_size", plate_font)
		var sz := panel.get_combined_minimum_size()
		panel.size = sz
		panel.position = Vector2(sp.x - sz.x * 0.5, sp.y + 4.0)
	_name_plates = kept


const PET_TYPE_NAMES := {"fairy": "妖精", "cat": "猫", "dog": "犬", "bird": "鳥"}


func _hover_text_for(cname: String) -> String:
	# NeoPHI map_view.hover_text_for, same lines and order:
	# name / pet name (type) / job sex.  No world suffix.
	var shown := PhiTags.strip_tags(cname).strip_edges()
	var lines: Array[String] = []
	if not shown.is_empty():
		lines.append(shown)
	if _pets.has(cname):
		var pet: Dictionary = _pets[cname]
		var tname: String = PET_TYPE_NAMES.get(str(pet.get("type", "")), "")
		if not tname.is_empty():
			lines.append("%s (%s)" % [str(pet.get("name", "")), tname])
	var job := ""
	var sex := ""
	if cname == _self_name:
		job = _self_job
		sex = _self_sex
	elif _jobs_by_chr.has(cname):
		var ji: Dictionary = _jobs_by_chr[cname]
		job = str(ji.get("job", ""))
		sex = str(ji.get("sex", ""))
	var parts: Array[String] = []
	if not job.is_empty():
		parts.append(job)
	if not sex.is_empty():
		parts.append(sex)
	if not parts.is_empty():
		lines.append(" ".join(parts))
	return "\n".join(lines)


func _hide_hover_hint() -> void:
	if _hover_hint != null and is_instance_valid(_hover_hint):
		_hover_hint.visible = false


func _update_hover_hint() -> void:
	# NeoPHI show_hover_hint: any character under the cursor
	# (self included), hint beside the mouse (+14,+14), black
	# 55% rounded plate, white text at menu font size.  Gated by
	# [Map] SearchHintName (default on).  Constant plates stay
	# as before: others/objects always, self never.
	if not _online or not _search_hint_name or _camera == null \
			or not _map_overlays_allowed():
		_hide_hover_hint()
		return
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered != null and hovered != _hover_hint \
			and hovered != _hover_hint_label:
		_hide_hover_hint()
		return
	var mouse := get_viewport().get_mouse_position()
	var best_name := ""
	var best_dist := INF
	for key in _actor_nodes:
		var entry: Dictionary = _actor_nodes[key]
		var root := entry.get("root") as Node3D
		var cname := String(entry.get("name", ""))
		if root == null or not is_instance_valid(root) or cname == "" \
				or not root.is_inside_tree() \
				or _camera.is_position_behind(root.global_position):
			continue
		var sp := _camera.unproject_position(root.global_position)
		var cell_px := maxf(
			sp.distance_to(_camera.unproject_position(
				root.global_position + Vector3(1, 0, 0))),
			sp.distance_to(_camera.unproject_position(
				root.global_position + Vector3(0, 0, 1))))
		var big := bool(entry.get("big", false))
		var center := sp + Vector2(0, -cell_px * (0.65 if big else 0.45))
		var dist := mouse.distance_to(center)
		if dist < maxf(28.0, cell_px * (0.85 if big else 0.55)) \
				and dist < best_dist:
			best_dist = dist
			best_name = cname
	if best_name == "":
		_hide_hover_hint()
		return
	if _hover_hint == null or not is_instance_valid(_hover_hint):
		_hover_hint = PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0, 0, 0, 0.55)
		style.set_corner_radius_all(4)
		style.content_margin_left = 6
		style.content_margin_right = 6
		style.content_margin_top = 2
		style.content_margin_bottom = 2
		_hover_hint.add_theme_stylebox_override("panel", style)
		_hover_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hover_hint_label = Label.new()
		_hover_hint_label.add_theme_color_override("font_color", Color.WHITE)
		_hover_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hover_hint.add_child(_hover_hint_label)
		_ui_layer.add_child(_hover_hint)
	_hover_hint_label.add_theme_font_size_override("font_size", 13)
	_hover_hint_label.text = _hover_text_for(best_name)
	if _hover_hint_label.text == "":
		_hide_hover_hint()
		return
	_hover_hint.visible = true
	var sz := _hover_hint.get_combined_minimum_size()
	_hover_hint.size = sz
	var vp := get_viewport().get_visible_rect().size
	var pos := mouse + Vector2(14, 14)
	pos.x = minf(pos.x, maxf(0.0, vp.x - sz.x - 2.0))
	pos.y = minf(pos.y, maxf(0.0, vp.y - sz.y - 2.0))
	_hover_hint.position = pos


# ------------------------------------------------------- voxel characters
## Character graphics are NOT bundled: they are read at runtime from a
## graphics folder (same rule as NeoPHI). Search order:
##   --graphics=<dir> / $PHI3D_GRAPHICS_DIR,
##   <project>/../phi-option-data/chara_* (local prototype layout),
##   <executable>/graphics/chara_*, user://graphics/chara_*.
## A graphic sheet is 96x160: rows B/R/F/L, each row
## [small 16px frame x2][large 32px frame x2], teal (0,128,128) key.
## The solid is inferred from the front (F) and back (B) sprites;
## the side sprites (R/L) are never pasted on and give no colour.
## (A visual-hull version built from the side sprite was tried and
## dropped 2026-12-22: a side sprite is a symbol, not a
## cross-section, so the figure looked wrong from the side.)
## Each horizontal run of the F/B union silhouette is inflated to
## an elliptical cross-section whose depth follows the run width.
## Since v0.1.101 the side sprites' WIDTH is measured (never their
## picture or colours): a quadruped / monster whose side view is far wider
## than the depth inferred from the front (elb_cat debu: front
## 21px, side 29-30px, inferred depth capped at 19px) is widened
## front-to-back toward that side width.  Humanoids are measured
## the same way (2026-12-25 user request): their side view is a
## little narrower than the inferred depth, so they come out a
## little thinner front-to-back instead of near-cylindrical.
## Quadrupeds additionally use the side SILHOUETTE below
## the belly as a depth mask (_quadruped_leg_mask), so
## front and hind legs separate instead of joining into
## one slab; colours still come from front/back only.
## Non-humanoids (v0.1.104, user decision 2026-12-26:
## "人型以外は側面の絵を使ったほうが良いかも") go
## further: the side PICTURE becomes a primary view.
## Their solid is the visual hull of the front/back
## silhouette and the side silhouette, the +-x faces
## carry the R/L sprite colours themselves (a bird's
## profile, beak and tail; a cat's front and hind legs
## with the belly gap), and the front/back faces keep
## the F/B colours.  Humanoids keep the front+back
## inflate above, untouched.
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


func _load_bmp_image(path: String, teal_key: bool = true) -> Image:
	# Philly/NeoPHI BMPs may carry alpha=0 in 32bpp files; NeoPHI's
	# loader treats them as opaque except the teal key colour.
	var img := Image.load_from_file(path)
	if img == null:
		return null
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if teal_key and c.r < 0.05 and c.g > 0.45 and c.g < 0.56 and c.b > 0.45 and c.b < 0.56:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif c.a < 1.0:
				c.a = 1.0
				img.set_pixel(x, y, c)
	return img


func _child_dir_ci(parent: String, wanted: String) -> String:
	var da := DirAccess.open(parent)
	if da == null:
		return ""
	for sub in da.get_directories():
		if sub.to_lower() == wanted.to_lower():
			return parent.path_join(sub)
	return ""


func _child_file_ci(parent: String, wanted: String) -> String:
	var da := DirAccess.open(parent)
	if da == null:
		return ""
	for file_name in da.get_files():
		if file_name.to_lower() == wanted.to_lower():
			return parent.path_join(file_name)
	return ""


func _asset_bases() -> Array:
	if not _asset_bases_cache.is_empty():
		# Duplicate: callers append to the result (_sound_roots,
		# _graphics_roots).  Returning the cache itself let every
		# BGM lookup grow the root list, so a missing track scanned
		# more and more folders each retry and froze the UI
		# (2026-12-25 live report, 7-cell world, AM_Selini.mp3).
		return _asset_bases_cache.duplicate()
	# NeoPHI package layout is canonical: Skins/, chara_*/, chip_*/,
	# sound/, Config/, worlds.ini and *.chara sit beside the app.
	# Legacy PHIA graphics/ + characters/ and one nested folder
	# (zip extracted into a folder) are also accepted.
	var bases: Array = []
	var add := func(path: String) -> void:
		var clean := _global_path(path).simplify_path()
		if clean != "" and DirAccess.open(clean) != null and not bases.has(clean):
			bases.append(clean)
	add.call(_app_dir())
	if _graphics_dir != "":
		add.call(_graphics_dir)
		add.call(_graphics_dir.get_base_dir())
	var env := OS.get_environment("PHI3D_GRAPHICS_DIR")
	if env != "":
		add.call(env)
	add.call(OS.get_executable_path().get_base_dir())
	if OS.get_executable_path().contains(".app/"):
		add.call(OS.get_executable_path().get_base_dir().get_base_dir().get_base_dir().get_base_dir())
	add.call(".")
	add.call(_unew_root_path)
	add.call(ProjectSettings.globalize_path("user://"))
	# One nested level under the app / chosen folder / common places.
	var seed: Array = bases.duplicate()
	var home := OS.get_environment("HOME")
	if home != "":
		for name in ["Downloads", "Desktop", "Documents"]:
			seed.append(home.path_join(name))
		seed.append(home)
	seed.append("/Applications")
	for root_v in seed:
		var root := String(root_v)
		add.call(root)
		var da := DirAccess.open(root)
		if da == null:
			continue
		for sub in da.get_directories():
			if sub.begins_with(".") or sub.ends_with(".app"):
				continue
			var child := root.path_join(sub)
			if _child_dir_ci(child, "Skins") != "" or _child_dir_ci(child, "sound") != "" or sub.to_lower().begins_with("chara") or sub.to_lower().begins_with("chip") or sub.to_lower().ends_with(".chara"):
				add.call(child)
	_asset_bases_cache = bases
	return bases.duplicate()


func _graphics_roots() -> Array:
	var roots := _asset_bases()
	var extras: Array = [ProjectSettings.globalize_path("user://graphics")]
	if OS.has_feature("editor") or OS.get_executable_path().get_file().to_lower().begins_with("godot"):
		extras.append(ProjectSettings.globalize_path("res://").path_join("../phi-option-data"))
		extras.append(OS.get_environment("HOME").path_join("workspace/phi-option-data"))
	for extra in extras:
		var clean := _global_path(String(extra)).simplify_path()
		if clean != "" and DirAccess.open(clean) != null and not roots.has(clean):
			roots.append(clean)
	return roots

const _CHARA_PACKS := ["chara_tofup", "chara_typecall",
	"chara_typeoall", "chara_guran", "chara_lanu"]
const _CHIP_PACKS := ["chip_tofup", "chip_pcgl", "chip_ryur"]


func _pack_priority(folder_name: String) -> int:
	# NeoPHI pack order; unknown chara_*/chip_* folders go
	# after the known packs (chara before chip is irrelevant:
	# names do not collide across the two families).
	var lower := folder_name.to_lower()
	var idx := _CHARA_PACKS.find(lower)
	if idx >= 0:
		return idx
	idx = _CHIP_PACKS.find(lower)
	if idx >= 0:
		return 100 + idx
	return 200


func _graphics_candidates() -> Array:
	if _no_graphics:
		return []
	if not _candidates_cache.is_empty():
		return _candidates_cache.duplicate()
	var dirs: Array = []
	var add_dir := func(path: String) -> void:
		var clean := _global_path(path).simplify_path()
		if clean != "" and DirAccess.open(clean) != null and not dirs.has(clean):
			dirs.append(clean)
	for root_v in _graphics_roots():
		var root := String(root_v)
		# The root itself may be a chara_* folder, contain chara_*
		# folders, or be a Philly root (chara/ and Skins/*/chara/).
		add_dir.call(root)
		add_dir.call(root.path_join("graphics"))
		add_dir.call(root.path_join("chara"))
		for base in [root, root.path_join("graphics")]:
			var da := DirAccess.open(base)
			if da == null:
				continue
			# Pack priority must match NeoPHI (CHARA_PACKS /
			# CHIP_PACKS in its main.gd), not folder listing
			# order: the same graphic name exists in several
			# packs with DIFFERENT pictures (obje.bmp is the
			# spirit statue in chara_tofup but a red circle /
			# reaper sheet in chara_guran; 55 such differing
			# duplicates in the bundled packs).  Listing order
			# put chara_guran first, so obje showed the wrong
			# picture entirely (2026-12-26 live report).
			var subs: Array = []
			for sub in da.get_directories():
				var lower := sub.to_lower()
				if lower.begins_with("chara") or lower.begins_with("chip"):
					subs.append(sub)
			subs.sort_custom(func(a: String, b: String) -> bool:
				var pa := _pack_priority(a)
				var pb := _pack_priority(b)
				if pa != pb:
					return pa < pb
				return a.to_lower() < b.to_lower())
			for sub in subs:
				add_dir.call(base.path_join(sub))
		var skins_path := _child_dir_ci(root, "Skins")
		var skins := DirAccess.open(skins_path) if skins_path != "" else null
		if skins != null:
			# Case-insensitive child lookup: the bundled skin
			# folder is Skins/Mine/Chara (capital C), which a
			# plain path_join("chara") misses on Linux, so the
			# initial graphics Defboardobj / Defmagicobj were
			# not found and fell to "?" (2026-12-26).  Mine
			# first, as the default skin.
			var skin_names: Array = []
			for skin in skins.get_directories():
				if skin.to_lower() == "mine":
					skin_names.push_front(skin)
				else:
					skin_names.append(skin)
			for skin_v in skin_names:
				var skin_dir := skins_path.path_join(String(skin_v))
				add_dir.call(_child_dir_ci(skin_dir, "chara"))
				add_dir.call(_child_dir_ci(skin_dir, "chip"))
	_candidates_cache = dirs
	return dirs.duplicate()


func _count_files(dir_path: String, exts: Array) -> int:
	var da := DirAccess.open(dir_path)
	if da == null:
		return 0
	var n := 0
	for file_name in da.get_files():
		if exts.has(file_name.get_extension().to_lower()):
			n += 1
	return n


func _asset_status() -> String:
	var button_dirs := _skin_buttons_dirs()
	var button_count := 0
	for dir_v in button_dirs:
		button_count = maxi(button_count, _count_files(String(dir_v), ["bmp", "png"]))
	var direction := "なし"
	for root_v in _asset_bases():
		var skins := _child_dir_ci(String(root_v), "Skins")
		if skins == "":
			continue
		var mine := _child_dir_ci(skins, "Mine")
		var images := _child_dir_ci(mine, "Images") if mine != "" else ""
		var found := _child_file_ci(images, "Direction.bmp") if images != "" else ""
		if found != "":
			direction = found
			break
	var chara := _scan_chara_graphics()
	var chips := _scan_chip_sheets()
	var chip_names: Array = []
	for chip_v in chips:
		chip_names.append(String((chip_v as Array)[0]))
	var bgm := 0
	var se := 0
	var sound_dirs: Array = []
	for root_v in _asset_bases():
		var sound := _child_dir_ci(String(root_v), "sound")
		if sound == "":
			continue
		var b := _child_dir_ci(sound, "bgm")
		var e := _child_dir_ci(sound, "se")
		if b != "" and _count_files(b, ["wav", "ogg", "mp3"]) > bgm:
			bgm = _count_files(b, ["wav", "ogg", "mp3"])
			sound_dirs = [b, e]
		if e != "":
			se = maxi(se, _count_files(e, ["wav", "ogg", "mp3"]))
	var entries := _character_entries()
	var lines: Array = [
		"素材: スキンButtons %d件（%s） / Direction %s" % [button_count, String(button_dirs[0]) if not button_dirs.is_empty() else "見つかりません", direction],
		"キャラグラ: %d件 / チップシート: %d件（%s）" % [chara.size(), chips.size(), ", ".join(chip_names.slice(0, 6))],
		"サウンド: BGM %d件 / SE %d件（%s）" % [bgm, se, ", ".join(sound_dirs)],
		"キャラデータ: %d件（探索先 %s）" % [entries.size(), _global_path(_character_dir_path)],
	]
	if not _character_diagnostics.is_empty():
		lines.append("キャラデータ注意: " + " / ".join(_character_diagnostics.slice(0, 4)))
	return "\n".join(lines)


func _graphics_status() -> String:
	_graphics_status_text = _asset_status()
	if _camera_guide != null:
		_refresh_camera_guide()
	return _graphics_status_text

func _find_graphic(name: String) -> String:
	if name == "":
		return ""
	if _graphic_cache.has(name):
		return String(_graphic_cache[name])
	var found := _find_graphic_uncached(name)
	_graphic_cache[name] = found
	return found


func _graphic_index_build() -> void:
	# One filename index for every candidate folder.  The old
	# lookup listed every folder (1500+ BMPs each) for every new
	# graphic name, so arriving in a new world through a gate --
	# dozens of unseen NPC/object graphics at once -- rescanned
	# the whole graphics tree per name and froze (2026-12-25).
	if not _graphic_index.is_empty():
		return
	var dirs := _graphics_candidates()
	for di in dirs.size():
		var dir := String(dirs[di])
		var da := DirAccess.open(dir)
		if da == null:
			continue
		for file in da.get_files():
			if not file.to_lower().ends_with(".bmp"):
				continue
			var key := file.to_lower()
			var list: Array = _graphic_index.get(key, [])
			list.append([di, dir.path_join(file)])
			_graphic_index[key] = list


func _graphic_paths(name: String) -> Array:
	_graphic_index_build()
	return _graphic_index.get((name + ".bmp").to_lower(), [])


func _find_graphic_uncached(name: String) -> String:
	var paths := _graphic_paths(name)
	if paths.is_empty():
		return ""
	# Keep the old priority: earliest folder wins, and inside
	# that folder an exact-case name beats a case variant.
	var first_dir := int((paths[0] as Array)[0])
	for entry_v in paths:
		var entry: Array = entry_v
		if int(entry[0]) != first_dir:
			break
		var base := String(entry[1]).get_file()
		if base == name + ".bmp" or base == name + ".BMP":
			return String(entry[1])
	return String((paths[0] as Array)[1])


const _DEFAULT_GRA_BY_CODE := {
	0x00: "LANU_Swordman", 0x01: "LANU_Oyaji", 0x02: "LANU_WolfK",
	0x03: "w_j_rakshasa", 0x04: "LANU_GolemJ", 0x05: "t_skeltonr",
	0x06: "t_ghost2", 0x07: "LANU_Slime", 0x40: "LANU_Swordman",
	0x80: "LANU_Oyaji", 0x81: "Defboardobj", 0x82: "Defmagicobj",
	0x70: "LANU_Oyaji", 0x75: "Defboardobj",
}


func _build_unknown_question(root: Node3D) -> bool:
	# Unknown graphic solid (2026-12-25 user request): a thick
	# extruded "?" -- dark outline tube behind a bright yellow
	# tube, readable from front and back, with a round dot.
	# Static (no walk frames / bob); name plates are added by
	# the caller exactly as for a known graphic.
	root.set_meta("unknown_graphic", true)
	var q := Node3D.new()
	q.name = "UnknownQuestion"
	q.position.y = -0.10
	root.add_child(q)
	var pts := [Vector2(-0.25, 1.00), Vector2(-0.28, 1.16),
		Vector2(-0.17, 1.29), Vector2(0.02, 1.35),
		Vector2(0.20, 1.29), Vector2(0.29, 1.14),
		Vector2(0.26, 0.98), Vector2(0.12, 0.86),
		Vector2(0.01, 0.74), Vector2(0.0, 0.58)]
	var layers := [[Color(0.10, 0.10, 0.16), 0.108, -0.032, 0.0],
		[Color(1.0, 0.78, 0.12), 0.086, 0.032, 0.35]]
	for layer_v in layers:
		var layer: Array = layer_v
		var col: Color = layer[0]
		var radius := float(layer[1])
		var z := float(layer[2])
		var emission := float(layer[3])
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var steps := maxi(2, int(ceil(a.distance_to(b) / 0.035)))
			for k in steps + 1:
				var t := float(k) / float(steps)
				var pp := a.lerp(b, t)
				_sphere(q, Vector3(pp.x, pp.y, z), radius, col,
					Vector3(1, 1, 0.72), emission)
		_sphere(q, Vector3(0, 0.27, z), radius * 1.28, col,
			Vector3(1, 1, 0.72), emission)
	_contact_shadow(root, Vector3(0, 0.012, 0), 0.32)
	return true


func _side_view_weight(rel_deg: float) -> float:
	# 0 = front/back solid, 1 = side solid.  rel is the
	# angle between the actor facing and the camera
	# direction: 0 facing the camera, 90 side-on, 180
	# facing away.  The switch runs only 34..56 degrees
	# (and symmetrically 124..146): the first sample's
	# 25..60 alpha crossfade left a translucent double
	# image (ghost) across the whole diagonal, so the
	# range is narrowed and both solids stay opaque
	# through it (scale-morphed union, see
	# _apply_view_blend), never two translucent solids
	# at once and no stipple noise.
	var a := absf(sin(deg_to_rad(rel_deg)))
	var t := clampf((a - sin(deg_to_rad(34.0)))
		/ (sin(deg_to_rad(56.0)) - sin(deg_to_rad(34.0))), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _apply_view_blend(entry: Dictionary, delta: float) -> void:
	var root_v: Variant = entry.get("root")
	if not is_instance_valid(root_v):
		return
	var root := root_v as Node3D
	var cam_yaw := float(root.get_meta("view_fixed_yaw")) \
		if root.has_meta("view_fixed_yaw") else _yaw
	var rel := (root.global_rotation_degrees.y if root.is_inside_tree() else root.rotation_degrees.y) - cam_yaw
	var target := _side_view_weight(rel)
	var cur := float(entry.get("weight", -1.0))
	if cur < 0.0 or delta >= 1.0:
		cur = target
	else:
		# Facing changes snap by 90 degrees in game; ease
		# the crossfade over ~0.25s so the switch does
		# not pop, while camera rotation (continuous)
		# tracks the angle directly.
		cur = move_toward(cur, target, delta / 0.25)
	entry["weight"] = cur
	for pair_v in entry.get("pairs", []):
		var pair: Array = pair_v
		if pair.size() < 2:
			continue
		if not is_instance_valid(pair[0]) or not is_instance_valid(pair[1]):
			continue
		var front_mi := pair[0] as MeshInstance3D
		var side_mi := pair[1] as MeshInstance3D
		front_mi.visible = cur < 0.985
		side_mi.visible = cur > 0.015
		# Both solids opaque through the diagonal: the
		# alpha crossfade ghosted and the dither partition
		# read as noise/garbage at dot scale, so instead
		# each solid scale-morphs toward the other's
		# footprint and the nearer opaque surface wins.
		# At the ends the incoming solid is scaled to the
		# outgoing footprint, so it starts mostly inside
		# it and only its real protrusions (beak, tail,
		# hind legs) emerge, with no pop and no ghost.
		_set_mi_fade(front_mi, 1.0)
		_set_mi_fade(side_mi, 1.0)
		if pair.size() >= 4:
			var fs: Vector3 = pair[2]
			var ss: Vector3 = pair[3]
			var rx := clampf(ss.x / maxf(fs.x, 0.001), 0.6, 1.7)
			var rz := clampf(ss.z / maxf(fs.z, 0.001), 0.6, 1.7)
			front_mi.scale = Vector3(lerpf(1.0, rx, cur), 1.0,
				lerpf(1.0, rz, cur))
			side_mi.scale = Vector3(lerpf(1.0 / rx, 1.0, cur), 1.0,
				lerpf(1.0 / rz, 1.0, cur))
		front_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
			if cur < 0.5 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		side_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
			if cur >= 0.5 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _update_view_blends(delta: float) -> void:
	for i in range(_view_actors.size() - 1, -1, -1):
		var entry: Dictionary = _view_actors[i]
		if not is_instance_valid(entry.get("root")):
			_view_actors.remove_at(i)
			continue
		_apply_view_blend(entry, delta)


func _build_voxel_actor(root: Node3D, actor: Dictionary, enhanced: bool = true) -> bool:
	# Graphic rule (2026-12-26 user): a specified graphic with
	# no BMP is the unknown "?" solid; no graphic setting at
	# all (empty / whitespace only) is the type's initial
	# graphic (_DEFAULT_GRA_BY_CODE, skin Chara/Index.txt).
	var graphic := String(actor.get("graphic", "")).strip_edges()
	var path := _find_graphic(graphic)
	if graphic == "human" and path == "" \
			and int(actor.get("default_code", 0)) != 0x40:
		# The server sends graphic "human" with type code 0
		# for a character with NO graphic setting at all
		# (CHRGRA: cg/ocg unset -> "human", code 0x40 only
		# when setcg/ocg is set).  WM has no initial-graphic
		# list, so its guest arrives exactly like this and
		# became "?" instead of the initial character
		# (2026-12-26 live report, guest measured on a local
		# WM/NEO copy: gra=human, default=00).  NeoPHI falls
		# through to the type default the same way.  An
		# explicitly set "human" (code 0x40) with no BMP is
		# still a specified missing graphic -> "?".
		graphic = ""
		if int(actor.get("default_code", 0)) == 0:
			# Code 0 here is "no setting", not type 0x00
			# (person/statue): NeoPHI's default key for it
			# is 知的生物 = LANU_Oyaji, the initial
			# character, not LANU_Swordman.
			actor["default_code"] = 1
	if graphic != "" and path == "":
		# A named graphic with no BMP is unknown, for persons
		# and objects alike: "?" solid, never the type default
		# villager (LANU_Oyaji) and never a crate/capsule.
		push_warning("PHIA: graphic not found, unknown ? fallback: " + graphic)
		if _online and not _graphic_guidance_shown:
			_graphic_guidance_shown = true
			_log(_graphics_status())
		return _build_unknown_question(root)
	if path == "":
		# No graphic set at all: NeoPHI falls back to the type's
		# default graphic (skin Chara/Index.txt).  That is not
		# an unknown named graphic, so keep the type default.
		# Bundled skin defaults, by #m57 type code.
		var dgra := String(_DEFAULT_GRA_BY_CODE.get(
			int(actor.get("default_code", 1)), "LANU_Oyaji"))
		var dpath := _find_graphic(dgra)
		if dpath == "" and dgra != "LANU_Oyaji":
			# Initial graphic itself is missing from the
			# folders at hand (e.g. no skin Chara folder):
			# still no setting, so the plain initial
			# character, never "?".
			dgra = "LANU_Oyaji"
			dpath = _find_graphic(dgra)
		if dpath != "":
			graphic = dgra
			path = dpath
	if path == "":
		return _build_unknown_question(root)
	root.set_meta("graphic_used", graphic)
	var img := Image.load_from_file(path)
	if img == null or img.get_width() < 96 or img.get_height() < 128:
		push_warning("PHIA: graphic unreadable, unknown ? fallback: " + path)
		return _build_unknown_question(root)
	var dir := String(actor.get("dir", "S"))
	var debu := bool(actor.get("debu", false))
	var row := int(actor.get("row", -1))
	var centers := _voxel_centers(img, debu, row)
	var frames: Array = []
	var view_pairs: Array = []
	# Front->side view switching for EVERY person/monster
	# graphic (v0.1.105, user proposal 2026-12-26: build
	# the front solid and the side solid, crossfade by
	# the angle between facing and camera).  Row-variant
	# objects keep one solid: their R/L rows are other
	# variants, not a side view.  True 3D object parts
	# never reach here.
	# Large side-motion HUMANOID sheets (wing flap etc.)
	# garble when the two very different side solids
	# toggle: keep the single front solid for them.
	# Non-humanoids must stay dual however large the side
	# difference is: their walk cycle IS the side picture
	# (wolf / horse debu side diff 0.50-0.56, elb_cat
	# small 0.73), and dropping to the single side solid
	# left front/back views as a thin sliver and the back
	# as a narrow ridge (2026-12-26 live reports: elb_cat
	# small B/F slivers, right-facing broken, thin back).
	var dual := row < 0 and (_nonhumanoid_side_mode(img, 0)
		or _nonhumanoid_side_mode(img, 1)
		or _side_frame_diff(img, debu) <= 0.42)
	if dual and debu and _humanoid_face(img):
		# Winged humanoid debu (Alastor_): front and side
		# silhouettes both span nearly the whole frame, so
		# the visual-hull side solid fills the wing span
		# into a garbled slab in side view.  Keep the
		# single front solid, rotated; its depth comes
		# from the side outline profile.
		var fw := _grid_max_width(_sprite_grid(img, 2, true, 0), 32)
		var sw := maxi(_grid_max_width(_sprite_grid(img, 1, true, 0), 32),
			_grid_max_width(_sprite_grid(img, 3, true, 0), 32))
		if fw >= 25 and sw >= 25:
			dual = false
	for frame in (1 if row >= 0 else 2):
		var holder := Node3D.new()
		holder.visible = frame == 0
		root.add_child(holder)
		frames.append(holder)
		var pair: Array = []
		for view_mode in ([1, 2] if dual else [0]):
			var key := "%s|inflate2|%s|%d|%s|row%d|view%d" % [graphic, str(debu), frame,
				"enh" if enhanced else "std", row, view_mode]
			if not _voxel_cache.has(key):
				_voxel_cache[key] = _voxel_mesh(img, debu, frame, centers, enhanced, row, view_mode)
			var mi := MeshInstance3D.new()
			mi.mesh = _voxel_cache[key]
			mi.material_override = _voxel_material_enhanced() if enhanced else _voxel_material()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			holder.add_child(mi)
			pair.append(mi)
		if pair.size() == 2:
			var m0 := (pair[0] as MeshInstance3D).mesh
			var m1 := (pair[1] as MeshInstance3D).mesh
			pair.append(m0.get_aabb().size if m0 != null else Vector3.ONE)
			pair.append(m1.get_aabb().size if m1 != null else Vector3.ONE)
		view_pairs.append(pair)
	if dual:
		var vent := {"root": root, "pairs": view_pairs, "weight": -1.0}
		_view_actors.append(vent)
		_apply_view_blend(vent, 1.0)
	if enhanced:
		_contact_shadow(root, Vector3(0, 0.012, 0), 0.36 if debu else 0.30)
	if bool(actor.get("static", false)):
		# A thing, not a person: one still frame, no walk
		# toggle or bob (2026-12-25 live report: flower and
		# other thing objects were animating).
		return true
	_walk_actors.append({
		"frames": frames,
		"bob": enhanced and absf(root.rotation_degrees.x) < 1.0,
		"phase": float(abs(hash(String(actor.get("name", "")))) % 10) * 0.07,
	})
	return true


func _voxel_material() -> StandardMaterial3D:
	if _mats.has("__voxel"):
		return _mats["__voxel"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	_apply_surface_texture(m, 0.16)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(2.4, 2.4, 2.4)
	m.roughness = 0.88
	m.rim_enabled = true
	m.rim = 0.18
	m.rim_tint = 0.4
	_mats["__voxel"] = m
	return m


func _part_code(c: Color, y: int, front: bool, x: int = -1,
		w: int = 16) -> float:
	# Material class for the enhanced characters (all live since
	# v0.1.77), estimated from colour + height (proposal 2026-12-23):
	# face 0.12 / skin 0.30 / hair 0.48 / cloth 0.66 /
	# leather 0.82 / metal 0.97.  Encoded in vertex alpha; the
	# enhanced shader reads it back as roughness/specular class.
	# Colours themselves are untouched.
	var lum := c.get_luminance()
	var skin := c.r > 0.42 and c.r > c.g and c.g > c.b \
		and c.g / maxf(c.r, 0.01) > 0.52 and c.g / maxf(c.r, 0.01) < 0.88 \
		and c.b / maxf(c.r, 0.01) > 0.32 and c.b / maxf(c.r, 0.01) < 0.80
	if front and y >= 3 and y <= 12 and (skin or lum < 0.25):
		return 0.12  # face: protected from grain / smoothing
	# Central face zone, any colour (v0.1.88): coloured eyes /
	# blush / mouth are detail too -- the old rule sent blue
	# eyes to the hair class and they smeared with the hair.
	if front and x >= 0 and y >= 4 and y <= 12 \
			and absf(float(x) - float(w - 1) / 2.0) <= float(w) * 0.30:
		return 0.12
	if skin and y <= 16:
		return 0.30
	var metal := (c.s < 0.18 and lum > 0.34 and y >= 8) \
		or (c.r > 0.68 and c.g > 0.52 and c.b < 0.32 and y >= 8)
	if metal:
		return 0.97
	if y <= 10 and not skin:
		return 0.48  # hair / headgear mass
	var leather := c.r > c.g and c.g > c.b and c.r > 0.22 and c.r < 0.68 \
		and c.g / maxf(c.r, 0.01) > 0.42 and c.g / maxf(c.r, 0.01) < 0.78 and y >= 14
	if leather:
		return 0.82
	return 0.66


func _voxel_material_enhanced(fade: bool = false) -> ShaderMaterial:
	# Enhanced character material (all characters): per-part roughness /
	# specular / metallic from the vertex-alpha class, a whisper
	# of grain everywhere except the face, and a soft fresnel
	# sheen on hair and metal.  Dot-art colours stay as drawn.
	var cache_key := "__voxel_enh_fade" if fade else "__voxel_enh"
	if _mats.has(cache_key):
		return _mats[cache_key]
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_schlick_ggx;
uniform float fade_alpha = 1.0;
varying vec3 wp;
varying float code;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	code = COLOR.a;
}
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
void fragment() {
	vec3 col = COLOR.rgb;
	float rough = 0.92;
	float spec = 0.18;
	float metal = 0.0;
	// v0.1.87 smooth-model pass: lower roughness + soft
	// clearcoat sheen per part; old per-cell hash speckle
	// (dot grain) replaced by low-frequency tonal drift.
	// Face stays protected.
	float coat = 0.0;
	// v0.1.88: face/eyes washed out by coat+spec (live report
	// 2026-12-25 "顔やディテールがボケる"); face gets no coat,
	// hair/metal sheen toned down so detail stays readable.
	if (code < 0.20) { rough = 0.84; spec = 0.20; coat = 0.0; }
	else if (code < 0.39) { rough = 0.58; spec = 0.36; coat = 0.12; }
	else if (code < 0.57) { rough = 0.44; spec = 0.50; coat = 0.34; }
	else if (code < 0.74) { rough = 0.80; spec = 0.24; coat = 0.06; }
	else if (code < 0.90) { rough = 0.48; spec = 0.48; coat = 0.28; }
	else { rough = 0.30; spec = 0.78; metal = 0.62; coat = 0.22; }
	if (code >= 0.20) {
		float g = sin(wp.x * 21.0 + wp.y * 13.0) * sin(wp.z * 17.0 - wp.y * 9.0);
		col *= 1.0 + g * 0.004;
	}
	ALBEDO = col;
	ALPHA = 1.0;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = metal;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = 0.42;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	if (code > 0.39 && code < 0.57) EMISSION = col * fres * 0.08;
	if (code >= 0.90) EMISSION = col * fres * 0.10;
}
"""
	if fade:
		sh.code = sh.code.replace("render_mode specular_schlick_ggx;",
			"render_mode specular_schlick_ggx, blend_mix, depth_prepass_alpha;")
	var m := ShaderMaterial.new()
	m.shader = sh
	_mats[cache_key] = m
	return m


func _set_mi_fade(mi: MeshInstance3D, alpha: float) -> void:
	# Restore/apply one view solid's material.  The
	# front/side switch keeps both solids opaque
	# (alpha 1 here restores the shared opaque
	# material); the fade duplicate remains only as a
	# fallback path.  GeometryInstance3D.transparency
	# does not fade the enhanced shader (vertex alpha
	# is the material class).
	if not mi.has_meta("base_mat"):
		mi.set_meta("base_mat", mi.material_override)
	if alpha >= 0.985:
		mi.material_override = mi.get_meta("base_mat")
		mi.transparency = 0.0
		return
	if not mi.has_meta("fade_mat"):
		var base: Material = mi.get_meta("base_mat")
		var fm: Material
		if base is ShaderMaterial:
			fm = _voxel_material_enhanced(true).duplicate()
		else:
			fm = base.duplicate()
			(fm as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.set_meta("fade_mat", fm)
	var fade_mat: Material = mi.get_meta("fade_mat")
	mi.material_override = fade_mat
	if fade_mat is ShaderMaterial:
		(fade_mat as ShaderMaterial).set_shader_parameter("fade_alpha", alpha)
	else:
		var sm := fade_mat as StandardMaterial3D
		var c := sm.albedo_color
		c.a = alpha
		sm.albedo_color = c


func _contact_shadow(parent: Node, pos: Vector3, radius: float) -> void:
	# Soft elliptical contact shadow (proposal: grounding without
	# relying on the shadow map, so it survives shadow OFF /
	# fast display).  Radial-gradient alpha disc, no depth write.
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(radius * 2.2, radius * 1.7)
	mi.mesh = plane
	mi.position = pos
	if not _mats.has("__contact_shadow"):
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
void fragment() {
	vec2 d = UV - vec2(0.5);
	float r = length(d * vec2(2.0, 2.0));
	float a = smoothstep(1.0, 0.25, r) * 0.42;
	ALBEDO = vec3(0.02, 0.02, 0.03);
	ALPHA = a;
}
"""
		var m := ShaderMaterial.new()
		m.shader = sh
		m.render_priority = 1
		_mats["__contact_shadow"] = m
	mi.material_override = _mats["__contact_shadow"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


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


func _side_frame_diff(img: Image, debu: bool) -> float:
	# Silhouette difference between the two walk frames of the
	# side rows (R/L): |A xor B| / |A union B|, worst row.
	# Wing-flap / large-motion sheets score 0.5-0.96, ordinary
	# walk cycles lower (median 0.23 over the bundled
	# packs).  Large values garble in the front->side switch:
	# the two side solids differ so much that toggling them
	# reads as line noise / collapse (2026-12-26 live reports,
	# =M= Eiju debu wings; "2コマの差が大きいとラインノイズ
	# や化け").  Those graphics keep the single front solid.
	var w := 32 if debu else 16
	var worst := 0.0
	for row in [1, 3]:
		var a := _sprite_grid(img, row, debu, 0)
		var b := _sprite_grid(img, row, debu, 1)
		var inter := 0
		var union := 0
		for i in w * 32:
			var ao: bool = a[i] != null
			var bo: bool = b[i] != null
			if ao and bo:
				inter += 1
			if ao or bo:
				union += 1
		if union >= 50:
			worst = maxf(worst, float(union - inter) / float(union))
	return worst


func _voxel_centers(img: Image, debu: bool, row: int = -1) -> Vector2:
	# Person/monster solids (row < 0) are normalised inside
	# _voxel_mesh: the front sprite's body centre is shifted to
	# the frame centre and the back sprite is aligned to the
	# front, so the model centre is the frame centre.  Row
	# variants keep the bbox centre of their own row.
	var w := 32 if debu else 16
	if row < 0:
		return Vector2(float(w - 1) / 2.0, float(w - 1) / 2.0)
	var lo := 999.0
	var hi := -999.0
	for frame in (1 if row >= 0 else 2):
		var f := _sprite_grid(img, row if row >= 0 else 2, debu, frame)
		var b := _sprite_grid(img, row if row >= 0 else 0, debu, frame)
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
			var rad := 1 if w >= 32 else 2
			for yy in range(maxi(0, y - rad), mini(32, y + rad + 1)):
				for xx in range(maxi(0, x - rad), mini(w, x + rad + 1)):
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


func _side_depth_factors(img: Image, debu: bool, frame: int,
		cur_max_hd: float, row_max_hd: Array = []) -> Array:
	# Front-to-back thickness correction from the side sprites'
	# WIDTH only (the picture is never used).  Per row the side
	# width is the narrower of R/L (a sword or tail sticking out
	# on one side must not fatten the whole body); the graphic's
	# representative side width is the 90th percentile of those
	# row widths, so a few wide rows (stride, weapon) do not
	# decide it either.  The global scale brings the deepest
	# inferred slice to that width; each row then follows its
	# own side profile part-way (rows where the side view is
	# narrow -- head top, feet -- stay near the inferred depth
	# instead of growing a deep fin).  Each row also blends
	# most of the way (geometric blend) toward the factor that would
	# make that row's own depth match its side width: the
	# all-graphic side comparison (2026-12-25) showed the
	# global scale alone left rows where the side view is
	# wide but the front run is narrow (horse body, cape,
	# hair mass) far thinner than the side sprite, debu
	# especially.  Returns 32 row factors; all 1.0 when
	# there is nothing to measure.
	var w := 32 if debu else 16
	var factors: Array = []
	factors.resize(32)
	factors.fill(1.0)
	if cur_max_hd <= 0.0:
		return factors
	var grid_r := _sprite_grid(img, 1, debu, frame)
	var grid_l := _sprite_grid(img, 3, debu, frame)
	var side_w: Array = []
	var widths: Array = []
	for y in 32:
		var row_widths: Array = []
		for grid in [grid_r, grid_l]:
			var lo := w
			var hi := -1
			for x in w:
				if grid[y * w + x] != null:
					lo = mini(lo, x)
					hi = maxi(hi, x)
			if hi >= lo:
				row_widths.append(float(hi - lo + 1))
		var sw := 0.0
		if row_widths.size() == 2:
			sw = minf(float(row_widths[0]), float(row_widths[1]))
		elif row_widths.size() == 1:
			sw = float(row_widths[0])
		side_w.append(sw)
		if sw > 0.0:
			widths.append(sw)
	if widths.is_empty():
		return factors
	widths.sort()
	var side_ref := float(widths[mini(widths.size() - 1,
		int(0.9 * float(widths.size())))])
	if side_ref <= 0.0:
		return factors
	# World depth of the deepest slice is 2*hd*PX*DEPTH_SCALE;
	# the side sprite is side_ref*PX wide.  Match them.
	var target_hd := side_ref / (2.0 * DEPTH_SCALE)
	var scale := clampf(target_hd / cur_max_hd, 0.82, 1.75)
	var prof: Array = []
	for y in 32:
		# Floor 0.55: the front's widest rows and the side's
		# widest rows do not always line up (wolf body vs head),
		# so the profile only modulates the global scale, it
		# must not cancel it where the front is deepest.
		prof.append(0.55 + 0.45 * clampf(
			(float(side_w[y]) / side_ref - 0.3) / 0.7, 0.0, 1.0))
	var weights := [1.0, 2.0, 3.0, 2.0, 1.0]
	for y in 32:
		var sum := 0.0
		var wsum := 0.0
		for k in 5:
			var yy := y + k - 2
			if yy < 0 or yy >= 32:
				continue
			sum += float(prof[yy]) * weights[k]
			wsum += weights[k]
		var p := sum / wsum if wsum > 0.0 else 0.0
		var g := clampf(1.0 + (scale - 1.0) * p, 0.82, 1.75)
		if y < row_max_hd.size():
			var row_cur := float(row_max_hd[y])
			if row_cur > 0.0 and float(side_w[y]) > 0.0:
				var row_target := clampf(
					(float(side_w[y]) / (2.0 * DEPTH_SCALE))
					/ row_cur, 0.5, 1.75)
				g = clampf(pow(g, 0.35) * pow(row_target, 0.65), 0.7, 1.75)
		factors[y] = g
	return factors


func _align_fb_grids(grid_f: Array, grid_b: Array, w: int,
		shared_med: float = -999.0) -> Array:
	# Align the front and back sprites before inflating.
	# Some sheets (the =M= debu frames are the live example:
	# Montreux, Polyantha, Sirius) draw the body well off the
	# frame centre, and the two walk frames sway by several px.
	# Mirroring the back sprite around the frame centre then
	# puts the front layer several px one way and the back
	# layer several px the other, so the solid reads as
	# shifted stacked layers (2026-12-25 live report).  The
	# front body centre (median of the per-row silhouette
	# centres, robust against a weapon or cape on a few rows)
	# is shifted to the frame centre, and the mirrored back
	# silhouette is shifted by the integer amount that best
	# overlaps the front silhouette (IoU), applied only when
	# the overlap clearly improves.  Shifts are capped and
	# backed off when they would clip more than a few pixels.
	var row_centers: Array = []
	for y in 32:
		var lo := w
		var hi := -1
		for x in w:
			if grid_f[y * w + x] != null:
				lo = mini(lo, x)
				hi = maxi(hi, x)
		if hi >= lo:
			row_centers.append(float(lo + hi) / 2.0)
	if row_centers.is_empty():
		return [grid_f, grid_b]
	row_centers.sort()
	var med := float(row_centers[row_centers.size() / 2])
	if row_centers.size() % 2 == 0:
		med = (med + float(row_centers[row_centers.size() / 2 - 1])) / 2.0
	if shared_med > -900.0:
		# Both walk frames share one centre: a wing flap
		# otherwise moves the median and the body jumps
		# every toggle (line noise, 2026-12-26).
		med = shared_med
	var cap := 6 if w >= 32 else 3
	var f_shift := clampi(roundi(float(w - 1) / 2.0 - med), -cap, cap)
	# Back alignment by silhouette overlap (mirrored back).
	var search := 12 if w >= 32 else 6
	var best_s := 0
	var best_iou := -1.0
	var iou0 := 0.0
	for sh in range(-search, search + 1):
		var inter := 0
		var union := 0
		for y in 32:
			for x in w:
				var f_on: bool = grid_f[y * w + x] != null
				var bx := w - 1 - (x - sh)
				var b_on: bool = bx >= 0 and bx < w \
					and grid_b[y * w + bx] != null
				if f_on and b_on:
					inter += 1
				if f_on or b_on:
					union += 1
		var iou := float(inter) / float(maxi(1, union))
		if sh == 0:
			iou0 = iou
		if iou > best_iou:
			best_iou = iou
			best_s = sh
	if best_iou <= iou0 + 0.015:
		best_s = 0
	# Total mirrored-back shift, in model coordinates.
	var b_shift := best_s + f_shift
	# Back off shifts that clip real pixels off the frame edge.
	while f_shift != 0 and _shift_clip(grid_f, w, f_shift) > 0.02:
		f_shift -= signi(f_shift)
		b_shift = best_s + f_shift
	while b_shift != 0 and _shift_clip_b(grid_b, w, b_shift) > 0.05:
		b_shift -= signi(b_shift)
	if f_shift == 0 and b_shift == 0:
		return [grid_f, grid_b]
	var out_f: Array = []
	out_f.resize(w * 32)
	var out_b: Array = []
	out_b.resize(w * 32)
	for y in 32:
		for x in w:
			var fx := x - f_shift
			out_f[y * w + x] = grid_f[y * w + fx] \
				if fx >= 0 and fx < w else null
			# Sprite-space shift that mirrors to +b_shift in
			# model coordinates (see _union_at mirroring).
			var bx2 := x + b_shift
			out_b[y * w + x] = grid_b[y * w + bx2] \
				if bx2 >= 0 and bx2 < w else null
	return [out_f, out_b]


func _shift_clip(grid: Array, w: int, shift: int) -> float:
	# Fraction of opaque pixels a horizontal shift would clip.
	var total := 0
	var clipped := 0
	for y in 32:
		for x in w:
			if grid[y * w + x] != null:
				total += 1
				if x + shift < 0 or x + shift >= w:
					clipped += 1
	return float(clipped) / float(maxi(1, total))


func _shift_clip_b(grid_b: Array, w: int, b_shift: int) -> float:
	# Same, for the back sprite under its sprite-space shift:
	# out_b[x] = grid_b[x + b_shift], so a pixel at sprite x
	# lands at x - b_shift.
	return _shift_clip(grid_b, w, -b_shift)


func _grid_max_width(grid: Array, w: int) -> int:
	var best := 0
	for y in 32:
		var lo := w
		var hi := -1
		for x in w:
			if grid[y * w + x] != null:
				lo = mini(lo, x)
				hi = maxi(hi, x)
		if hi >= lo:
			best = maxi(best, hi - lo + 1)
	return best


func _quadruped_detect(grid_f: Array, grid_s: Array, w: int,
		debu: bool) -> int:
	# Quadruped / horizontal-body detection from silhouettes
	# only (2026-12-25 live report: elb_cat seen from the side
	# had front and hind legs joined into one slab, because
	# the front sprite's leg columns are extruded through the
	# whole depth).  A quadruped is far wider from the side
	# than from the front, its wide body run starts part-way
	# down the frame (head / tail above it, not a humanoid
	# cape or weapon making the whole side wide from the
	# top), and below the belly the side silhouette splits
	# into front-leg and hind-leg runs with a real gap
	# between them, persisting to near the feet.  Returns
	# the first belly-gap row, or -1.  Humanoids fail the
	# width ratio (side narrower than front) or the wide-run
	# start (cape / robe wide from the shoulders), so their
	# stride gap in the side sprite never carves them into
	# four legs.
	var fw := _grid_max_width(grid_f, w)
	var sw := _grid_max_width(grid_s, w)
	if fw <= 0 or float(sw) < float(fw) * 1.12:
		return -1
	var strong := float(sw) >= float(fw) * 1.22
	var body := 0
	var wide0 := -1
	for y in 32:
		var run_best := 0
		var x := 0
		while x < w:
			if grid_s[y * w + x] == null:
				x += 1
				continue
			var x0 := x
			while x + 1 < w and grid_s[y * w + x + 1] != null:
				x += 1
			run_best = maxi(run_best, x - x0 + 1)
			x += 1
		body = maxi(body, run_best)
		if wide0 < 0 and float(run_best) >= 0.8 * float(sw):
			wide0 = y
	if float(body) < float(fw) * 1.08 \
			or wide0 < 9:
		return -1
	# Secondary form (sheep / tiger / dog / unicorn whose
	# front is almost as wide as the side, or whose belly
	# gap is only 2px): require the wide body to start in
	# the quadruped band and a persistent gap, which keeps
	# bipeds with a staff / cape / stride out.  Both forms
	# are tried: a tiger is far wider from the side yet
	# its belly gap is only 2px.
	var min_run := 3 if debu else 2
	var gap_rows: Array = []
	for y in range(14, 32):
		var runs: Array = []
		var x := 0
		while x < w:
			if grid_s[y * w + x] == null:
				x += 1
				continue
			var x0 := x
			while x + 1 < w and grid_s[y * w + x + 1] != null:
				x += 1
			runs.append([x0, x])
			x += 1
		var best_gap := 0
		for i in range(runs.size() - 1):
			var a: Array = runs[i]
			var b: Array = runs[i + 1]
			var gap := int(b[0]) - int(a[1]) - 1
			# Both runs must be leg-sized: a tail / staff /
			# sword tip beside a full-width body run is not
			# a belly gap (LANU_HorseK tail at y17, belly
			# proper at y21).
			var max_run := 16 if debu else 8
			if gap >= 2 and float(gap) <= float(w) * 0.38 \
					and int(a[1]) - int(a[0]) + 1 >= min_run \
					and int(a[1]) - int(a[0]) + 1 <= max_run \
					and int(b[1]) - int(b[0]) + 1 >= min_run \
					and int(b[1]) - int(b[0]) + 1 <= max_run:
				best_gap = maxi(best_gap, gap)
		if best_gap >= 2:
			gap_rows.append([y, best_gap])
	var side_bottom_pre := -1
	for y in 32:
		if _row_any(grid_s, w, y):
			side_bottom_pre = y
	var y0 := -1
	for mode in 2:
		var rows: Array = []
		for gr in gap_rows:
			if mode == 0 and int(gr[1]) < (3 if debu else 2):
				continue
			rows.append(int(gr[0]))
		if mode == 0 and (not strong or rows.size() < 3):
			continue
		if mode == 1 and (wide0 < 12 or wide0 > 16
				or rows.size() < 3):
			continue
		for y in rows:
			var near := 0
			for yy in rows:
				if yy >= y and yy <= y + 5:
					near += 1
			# The belly gap must persist down to the feet:
			# a sword arc / tail tip makes a short gap band
			# high up (LANU_Shamshir, LANU_HorseK tail) that
			# must not start the leg mask there.
			var cont := 0
			for yy in rows:
				if yy >= y and yy <= side_bottom_pre - 2:
					cont += 1
			var span_rows := maxi(1, side_bottom_pre - 1 - y)
			if near >= 3 and y >= wide0 + 3 \
					and (mode == 0 or y <= 28) \
					and float(cont) >= 0.5 * float(span_rows):
				y0 = y
				break
		if y0 >= 0:
			break
	if y0 < 0:
		return -1
	var side_bottom := -1
	var front_bottom := -1
	for y in 32:
		if _row_any(grid_s, w, y):
			side_bottom = y
		if _row_any(grid_f, w, y):
			front_bottom = y
	if int(gap_rows[gap_rows.size() - 1][0]) < side_bottom - 4:
		return -1
	if front_bottom < y0 + 2:
		return -1
	return y0


func _quadruped_leg_mask(img: Image, debu: bool, frame: int) -> Dictionary:
	# Side-silhouette depth mask for the leg region of a
	# quadruped: {y0, side, side_bottom} where side is a
	# bool grid in model depth coordinates (R sprite as
	# drawn, head toward +z / front; L mirrored into the
	# same sense).  Detection runs over both walk frames
	# and both sides (a gallop frame may have no belly gap
	# of its own -- bm_uma frame 1 -- but is still the same
	# animal), while the mask itself is the current frame's
	# side silhouette, so the legs separate and move with
	# the walk cycle.  Only the silhouette is used, never
	# the side picture's colours; front/back colours wrap
	# as before.  Empty for bipeds / humanoids / things.
	var w := 32 if debu else 16
	var found := {}
	var found_any := {}
	for fr in 2:
		var grid_f := _sprite_grid(img, 2, debu, fr)
		for row in [1, 3]:
			var grid_s := _sprite_grid(img, row, debu, fr)
			if row == 3:
				var mirrored: Array = []
				mirrored.resize(w * 32)
				for y in 32:
					for x in w:
						mirrored[y * w + x] = grid_s[y * w + (w - 1 - x)]
				grid_s = mirrored
			var y0 := _quadruped_detect(grid_f, grid_s, w, debu)
			if y0 >= 0:
				if not found_any.has(row):
					found_any[row] = y0
				if fr == frame:
					found[row] = y0
	if found_any.is_empty():
		return {}
	var row := 1 if found_any.has(1) else 3
	var y0 := int(found.get(row, found_any[row]))
	var grid_s := _sprite_grid(img, row, debu, frame)
	var side: Array = []
	side.resize(w * 32)
	side.fill(false)
	var side_bottom := -1
	for y in 32:
		for x in w:
			var sx := x if row == 1 else w - 1 - x
			if grid_s[y * w + sx] != null:
				side[y * w + x] = true
				side_bottom = y
	return {"y0": y0, "side": side, "side_bottom": side_bottom}



func _grid_shape_stats(grid: Array, w: int) -> Array:
	# [max row width, median row width, x stddev, median
	# mid-band (y10..21) row width] of a silhouette grid.
	var widths: Array = []
	var mid_widths: Array = []
	var sum_x := 0.0
	var sum_x2 := 0.0
	var n := 0
	for y in 32:
		var lo := w
		var hi := -1
		for x in w:
			if grid[y * w + x] != null:
				lo = mini(lo, x)
				hi = maxi(hi, x)
				sum_x += float(x)
				sum_x2 += float(x * x)
				n += 1
		if hi >= lo:
			widths.append(float(hi - lo + 1))
			if y >= 10 and y < 22:
				mid_widths.append(float(hi - lo + 1))
	if widths.is_empty() or n == 0:
		return [0.0, 0.0, 0.0, 0.0]
	widths.sort()
	mid_widths.sort()
	var med := float(widths[widths.size() / 2])
	var mid := float(mid_widths[mid_widths.size() / 2]) \
		if not mid_widths.is_empty() else 0.0
	var mean := sum_x / float(n)
	var var_x := maxf(0.0, sum_x2 / float(n) - mean * mean)
	return [float(widths[widths.size() - 1]), med,
		sqrt(var_x), mid]


func _humanoid_face(img: Image) -> bool:
	# A skin-coloured face cluster in the upper front debu
	# frame: winged / caped humanoids (Alastor_ debu) have
	# a side silhouette as wide and mass-spread as a beast,
	# so silhouette alone classified them non-humanoid and
	# the side solid extruded the wing profile into a
	# garbled slab (2026-12-26 live report, debu side view
	# still collapsing).  Cats / birds / wolves have no
	# skin face; a quadruped belly gap is decided before
	# this is consulted, so centaur-like forms keep the
	# side path.
	for fr in 2:
		var grid := _sprite_grid(img, 2, true, fr)
		var skin := 0
		for y in range(3, 15):
			for x in range(8, 24):
				var c: Variant = grid[y * 32 + x]
				if c == null:
					continue
				var col := c as Color
				if col.r > 0.55 and col.r > col.g \
						and col.g > col.b \
						and col.g / maxf(col.r, 0.01) > 0.68 \
						and col.g / maxf(col.r, 0.01) < 0.88 \
						and col.b / maxf(col.r, 0.01) > 0.50:
					skin += 1
		if skin >= 8:
			return true
	return false


func _nonhumanoid_side_mode(img: Image, frame: int) -> bool:
	# Humanoid or not, from silhouettes only (the mesh
	# builder does not know the graphic name).  Judged on
	# the debu frames when they are drawn, because the
	# small frames are symbols whose side view is no wider
	# than the front even for a cat / bird (elb_cat small
	# 15px both ways, debu front 21 / side 30;
	# konbu_cockatiel small 11 / 11, debu 15 / 21), and
	# the decision then applies to the small solid too.
	# A quadruped belly gap is decisive.  Otherwise the
	# side view must be far wider than the front in max,
	# median and mid-band width, with its mass spread
	# across the depth (x stddev): a humanoid's wide side
	# rows are a sword / staff / cape edge or a stride,
	# so the median and the mass stay narrow (girl2 side
	# max 15 / median 9; haruichi max 24 / median 12.5;
	# LANU_Oyaji max 18 / median 12), while a cat, wolf,
	# horse, fish or bird carries its body across the
	# whole side span.  The bird form additionally caps
	# the front width.  A wide, mass-spread front (median
	# >= 15px, x stddev >= 4.2) is a robe / long hair /
	# armour skirt, not a body seen end-on, unless the
	# side is overwhelmingly wider (ratio >= 1.6); this
	# keeps t_kimonop / Kikyou / t_archmagee / t_goddess
	# humanoid.  Quadrupeds are decided before this guard,
	# so a wide-front cat / cow still takes the side path.
	var debu := _grid_max_width(_sprite_grid(img, 2, true, 0), 32) >= 4 \
		or _grid_max_width(_sprite_grid(img, 1, true, 0), 32) >= 4
	var w := 32 if debu else 16
	if not _quadruped_leg_mask(img, debu, frame).is_empty():
		return true
	if debu and _humanoid_face(img):
		return false
	var xstd_min := 5.4 if debu else 2.7
	var front_cap := 18.0 if debu else 9.0
	for fr in 2:
		var fst := _grid_shape_stats(_sprite_grid(img, 2, debu, fr), w)
		if float(fst[0]) <= 0.0:
			continue
		for row in [1, 3]:
			var sst := _grid_shape_stats(
				_sprite_grid(img, row, debu, fr), w)
			var ratio := float(sst[0]) / float(fst[0])
			var med_ratio := float(sst[1]) / maxf(1.0, float(fst[1]))
			var mid_ratio := float(sst[3]) / maxf(1.0, float(fst[3]))
			if debu and float(fst[0]) >= 18.0 \
					and float(fst[1]) >= 15.0 \
					and float(fst[2]) >= 4.2 and ratio < 1.6:
				continue
			if ratio >= 1.32 and med_ratio >= 1.12 \
					and float(sst[2]) >= xstd_min \
					and mid_ratio >= 1.18:
				return true
			if ratio >= 1.32 and med_ratio >= 1.08 \
					and float(sst[2]) >= xstd_min \
					and float(fst[0]) <= front_cap \
					and mid_ratio >= 1.15:
				return true
	return false


func _mirrored_grid(grid: Array, w: int) -> Array:
	var out: Array = []
	out.resize(w * 32)
	for y in 32:
		for x in w:
			out[y * w + x] = grid[y * w + (w - 1 - x)]
	return out


func _shifted_grid(grid: Array, w: int, shift: int) -> Array:
	if shift == 0:
		return grid
	var out: Array = []
	out.resize(w * 32)
	for y in 32:
		for x in w:
			var sx := x - shift
			out[y * w + x] = grid[y * w + sx] \
				if sx >= 0 and sx < w else null
	return out


func _side_outline_profile(img: Image, debu: bool, frame: int,
		w: int, quad_y0: int) -> Dictionary:
	# Per-row side outline: span (lo..hi) and a smoothed
	# depth-centre shift toward the span centre.  The R
	# sprite is the canonical side (head toward +z); L
	# mirrored is the fallback when R is empty.  Shifts are
	# scaled down and clamped: the side sprite is a symbol,
	# so its outline guides the stacking without dictating
	# it (a sword tip or staff must not drag the torso).
	# The shift fades to zero at quadruped leg rows, where
	# the exact side-run mask takes over in frame coords.
	var grid_s := _sprite_grid(img, 1, debu, frame)
	if _grid_max_width(grid_s, w) < 4:
		var grid_l := _sprite_grid(img, 3, debu, frame)
		var mirrored: Array = []
		mirrored.resize(w * 32)
		for y in 32:
			for x in w:
				mirrored[y * w + x] = grid_l[y * w + (w - 1 - x)]
		grid_s = mirrored
	var dc := float(w - 1) / 2.0
	var lo_arr: Array = []
	var hi_arr: Array = []
	var raw: Array = []
	lo_arr.resize(32)
	hi_arr.resize(32)
	raw.resize(32)
	var cap := 2.5 if debu else 1.25
	for y in 32:
		var lo := w
		var hi := -1
		for x in w:
			if grid_s[y * w + x] != null:
				lo = mini(lo, x)
				hi = maxi(hi, x)
		if hi < lo:
			lo_arr[y] = -1
			hi_arr[y] = -1
			raw[y] = 0.0
		else:
			lo_arr[y] = lo
			hi_arr[y] = hi
			raw[y] = clampf((float(lo + hi) / 2.0 - dc) * 0.6,
				-cap, cap)
	var shifts: Array = []
	shifts.resize(32)
	var weights := [1.0, 2.0, 3.0, 2.0, 1.0]
	for y in 32:
		var sum := 0.0
		var wsum := 0.0
		for k in 5:
			var yy := y + k - 2
			if yy < 0 or yy >= 32 or int(lo_arr[yy]) < 0:
				continue
			sum += float(raw[yy]) * weights[k]
			wsum += weights[k]
		var v := sum / wsum if wsum > 0.0 else 0.0
		if quad_y0 >= 0 and y >= quad_y0 - 2:
			v *= clampf(float(quad_y0 - y) / 2.0, 0.0, 1.0)
		shifts[y] = v
	# Layer alignment (2026-12-26 live report: horizontal
	# lines / stacked layers offset in debu side view):
	# the raw per-row side span trimmed each row's depth
	# at a different place, so adjacent rows formed
	# ledges whose top faces read as horizontal noise
	# lines, and the depth-centre shift could jump about
	# a pixel between rows.  Smooth the span over five
	# rows and limit the shift slope, so the stacking
	# flows instead of stepping.
	var lo_s: Array = lo_arr.duplicate()
	var hi_s: Array = hi_arr.duplicate()
	for y in 32:
		if int(lo_arr[y]) < 0:
			continue
		var lo_sum := 0.0
		var hi_sum := 0.0
		var wsum2 := 0.0
		for k in 5:
			var yy := y + k - 2
			if yy < 0 or yy >= 32 or int(lo_arr[yy]) < 0:
				continue
			lo_sum += float(lo_arr[yy]) * weights[k]
			hi_sum += float(hi_arr[yy]) * weights[k]
			wsum2 += weights[k]
		if wsum2 > 0.0:
			lo_s[y] = int(round(lo_sum / wsum2))
			hi_s[y] = int(round(hi_sum / wsum2))
	for pass_i in 2:
		for y in range(1, 32):
			shifts[y] = clampf(float(shifts[y]),
				float(shifts[y - 1]) - 0.35,
				float(shifts[y - 1]) + 0.35)
		for y in range(30, -1, -1):
			shifts[y] = clampf(float(shifts[y]),
				float(shifts[y + 1]) - 0.35,
				float(shifts[y + 1]) + 0.35)
	return {"shifts": shifts, "lo": lo_s, "hi": hi_s}


func _despeckle_grid(grid: Array, w: int) -> Array:
	# Drop isolated opaque pixels (no 8-neighbour): stray
	# sprite flecks inflated into floating garbage voxels
	# (2026-12-26 live report, debu noise/garbage).  A real
	# detached part (orb, sparkle cluster) has neighbours
	# and stays.
	var out := grid.duplicate()
	for y in 32:
		for x in w:
			if grid[y * w + x] == null:
				continue
			var nb := 0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var nx := x + dx
					var ny := y + dy
					if nx >= 0 and nx < w and ny >= 0 and ny < 32 \
							and grid[ny * w + nx] != null:
							nb += 1
			if nb == 0:
				out[y * w + x] = null
	# Drop small detached components touching the frame's
	# left/right edge: that is bleed from the neighbouring
	# frame (robe / wing cut by the frame boundary), which
	# inflates into a floating dash beside the body
	# (=M= Mogu debu F frame: a 5px column at x=0,
	# 2026-12-26 live report "変なドット").  The largest
	# component always stays; interior detached parts
	# (orbs, sparkles) stay.
	var seen_g: Array = []
	seen_g.resize(w * 32)
	seen_g.fill(false)
	var comps: Array = []
	for start_i in w * 32:
		if out[start_i] == null or seen_g[start_i]:
			continue
		var comp: Array = []
		var stack: Array = [start_i]
		seen_g[start_i] = true
		while not stack.is_empty():
			var ci := int(stack.pop_back())
			comp.append(ci)
			var cx := ci % w
			var cy := ci / w
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var nx := cx + dx
					var ny := cy + dy
					if nx < 0 or nx >= w or ny < 0 or ny >= 32:
						continue
					var ni := ny * w + nx
					if out[ni] != null and not seen_g[ni]:
						seen_g[ni] = true
						stack.append(ni)
		comps.append(comp)
	if comps.size() > 1:
		var largest := 0
		for comp_v in comps:
			largest = maxi(largest, (comp_v as Array).size())
		for comp_v in comps:
			var comp: Array = comp_v
			if comp.size() >= largest or comp.size() > 8:
				continue
			var edge := false
			for ci_v in comp:
				var cx2 := int(ci_v) % w
				if cx2 == 0 or cx2 == w - 1:
					edge = true
					break
			if edge:
				for ci_v in comp:
					out[int(ci_v)] = null
	return out


func _voxel_mesh(img: Image, debu: bool, frame: int, centers: Vector2, enhanced: bool = false, row: int = -1, view_mode: int = 0) -> ArrayMesh:
	# view_mode: 0 = auto (side picture for non-humanoids),
	# 1 = front solid (front/back inflate, side outline only),
	# 2 = side solid (visual hull + R/L picture colours).
	# The view blend (v0.1.105) builds 1 and 2 for every
	# person/monster graphic and crossfades by the angle
	# between the actor facing and the camera, so the front
	# picture is exact from the front and the side picture
	# exact from the side (user proposal 2026-12-26).
	var w := 32 if debu else 16
	var h := 32
	var grid_f := _despeckle_grid(
		_sprite_grid(img, row if row >= 0 else 2, debu, frame), w)
	var grid_b := _despeckle_grid(
		_sprite_grid(img, row if row >= 0 else 0, debu, frame), w)
	if row < 0 and _nonhumanoid_side_mode(img, frame):
		# Behind-the-head collar arc (elb_cat debu F: the
		# pink band between the ears is the back of the
		# collar, drawn behind the head in 2D; the front
		# of the collar is the matching band under the
		# chin).  Inflating the front sprite put that arc
		# on the forehead, and on the bob/tilt animation
		# frame it projected across the eyes (2026-12-26
		# live report).  Recolour a saturated accent run
		# above the eyes, inside the eye span, to head
		# colour when the same accent also runs below the
		# eyes (the real collar front); ear pink at the
		# sides stays.
		var eye_top := -1
		var eye_bot := -1
		var eye_lo := w
		var eye_hi := -1
		for y in h:
			var whites := 0
			for x in w:
				var c0: Variant = grid_f[y * w + x]
				if c0 != null and (c0 as Color).r > 0.85 \
						and (c0 as Color).g > 0.85 \
						and (c0 as Color).b > 0.85:
					whites += 1
					eye_lo = mini(eye_lo, x)
					eye_hi = maxi(eye_hi, x)
			if whites >= 4:
				if eye_top < 0:
					eye_top = y
				eye_bot = y
		if eye_top > 4 and eye_hi > eye_lo:
			var accent_below := 0
			for y in range(eye_bot + 1, h):
				for x in range(eye_lo, eye_hi + 1):
					var c1: Variant = grid_f[y * w + x]
					if c1 != null and (c1 as Color).r > 0.75 \
							and (c1 as Color).r > (c1 as Color).g + 0.25:
						accent_below += 1
			if accent_below >= 4:
				for y in range(0, eye_top - 1):
					for x in range(eye_lo + 2, eye_hi - 1):
						var c2: Variant = grid_f[y * w + x]
						if c2 != null and (c2 as Color).r > 0.75 \
								and (c2 as Color).r > (c2 as Color).g + 0.25:
							grid_f[y * w + x] = Color(0.08, 0.08, 0.08)
	if row < 0:
		# Centre the front body and align the back layer to it
		# (off-centre debu sheets otherwise stack shifted).
		# The centre median is shared by both walk frames.
		var centers_all: Array = []
		for fr in 2:
			var gf := grid_f if fr == frame else _sprite_grid(img, 2, debu, fr)
			for y in 32:
				var lo := w
				var hi := -1
				for x in w:
					if gf[y * w + x] != null:
						lo = mini(lo, x)
						hi = maxi(hi, x)
				if hi >= lo:
					centers_all.append(float(lo + hi) / 2.0)
		centers_all.sort()
		var shared_med := -999.0
		if not centers_all.is_empty():
			shared_med = float(centers_all[centers_all.size() / 2])
		var aligned := _align_fb_grids(grid_f, grid_b, w, shared_med)
		grid_f = aligned[0]
		grid_b = aligned[1]
	# Humanoids: the side sprites (R/L) are never used as a
	# picture or for colour (a side sprite is a symbol for
	# "seen from the side", not a cross-section); only their
	# OUTLINE guides the stacking (_side_outline_profile,
	# _quadruped_leg_mask).  Non-humanoids are the opposite
	# (v0.1.104): the side picture IS the body plan, so the
	# solid is built from it below (visual hull + R/L face
	# colours).  Row-variant objects (row >= 0) never take
	# the side path: their R/L rows are other variants.
	# Instead the solid is inferred from the front and back sprites:
	# each horizontal run of the F/B union silhouette is inflated to
	# an elliptical cross-section whose depth follows the run width
	# (head near-spherical, torso an elliptical column, arms and
	# legs thin cylinders). Depth is smoothed vertically so rows do
	# not step abruptly where the silhouette width changes.  The
	# side sprites' width alone then corrects the thickness
	# (_side_depth_factors): monsters wider from the side than the
	# front implies (elb_cat) grow deeper, humanoids a little
	# thinner.  Row-variant objects (row >= 0) skip it: their R/L
	# rows are other variants, not a side view.
	var flat_f := _simplify_grid(grid_f, w)
	var flat_b := _simplify_grid(grid_b, w)
	var nonhuman := row < 0 and _nonhumanoid_side_mode(img, frame)
	var side_mode := row < 0 and view_mode != 1 and \
		(view_mode == 2 or nonhuman)
	# Front/back max width and side max width, for the
	# non-humanoid body caps below.  A quadruped's front
	# debu frame is a head-dominated symbol (elb_cat front
	# 21px wide, side 29px long): using the head width as
	# the side solid's body width and the body length as
	# the front solid's depth multiplied into a black
	# block 21 wide x 29 deep x 30 tall (2026-12-26 live
	# report, elb_cat debu collapsed in B/R/F/L).  The
	# body is narrower than the head symbol and the head
	# is shallower than the body is long, so both solids
	# cap the cross dimension; the exact front picture
	# and the exact side picture (front legs, belly gap,
	# hind legs, profile) are untouched projections.
	var front_max_w := 0.0
	var side_max_w := 0.0
	if nonhuman:
		for y in h:
			var lo := w
			var hi := -1
			for x in w:
				if _union_at(grid_f, grid_b, w, x, y):
					lo = mini(lo, x)
					hi = maxi(hi, x)
			if hi >= lo:
				front_max_w = maxf(front_max_w, float(hi - lo + 1))
		side_max_w = float(maxi(
			_grid_max_width(_sprite_grid(img, 1, debu, frame), w),
			_grid_max_width(_sprite_grid(img, 3, debu, frame), w)))
	var quad_y0_side := -1
	if nonhuman:
		quad_y0_side = int(_quadruped_leg_mask(img, debu, frame).get("y0", -1))
	var grid_side_r: Array = []
	var grid_side_l: Array = []
	if side_mode:
		# Canonical depth form: R row as drawn (head at the
		# sprite's right = +z front), L row mirrored to the
		# same orientation.  A missing side falls back to
		# the other.  The pair is centred on the frame by
		# the R silhouette bbox, like the front alignment.
		grid_side_r = _despeckle_grid(_sprite_grid(img, 1, debu, frame), w)
		grid_side_l = _mirrored_grid(
			_despeckle_grid(_sprite_grid(img, 3, debu, frame), w), w)
		if _grid_max_width(grid_side_r, w) < 4:
			grid_side_r = grid_side_l
		if _grid_max_width(grid_side_l, w) < 4:
			grid_side_l = grid_side_r
		var s_lo_all := w
		var s_hi_all := -1
		# Centre on the UNION bbox of both walk frames: a
		# per-frame shift makes the whole body jump sideways
		# every toggle when a wing / weapon changes the bbox
		# (line noise, 2026-12-26 live report).
		var other_r := _sprite_grid(img, 1, debu, 1 - frame)
		for y in h:
			for d in w:
				if grid_side_r[y * w + d] != null \
						or other_r[y * w + d] != null:
					s_lo_all = mini(s_lo_all, d)
					s_hi_all = maxi(s_hi_all, d)
		if s_hi_all >= s_lo_all:
			var shift := clampi(int(round(
				float(w - 1) / 2.0
				- float(s_lo_all + s_hi_all) / 2.0)), -4, 4)
			grid_side_r = _shifted_grid(grid_side_r, w, shift)
			grid_side_l = _shifted_grid(grid_side_l, w, shift)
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
	if row < 0 and not side_mode:
		var cur_max_hd := 0.0
		var row_max_hd: Array = []
		row_max_hd.resize(h)
		row_max_hd.fill(0.0)
		for y in h:
			for x in w:
				var hv := float(hd_map[y * w + x])
				cur_max_hd = maxf(cur_max_hd, hv)
				row_max_hd[y] = maxf(float(row_max_hd[y]), hv)
		var factors := _side_depth_factors(img, debu, frame,
			cur_max_hd, row_max_hd)
		var hd_cap := float(w) / 2.0 - 0.6
		if nonhuman and front_max_w > 0.0:
			# Front solid of a quadruped / bird / fish: the
			# head symbol must not extrude through the whole
			# body length (elb_cat block, see above).
			hd_cap = minf(hd_cap, maxf(2.6,
				minf(front_max_w * 0.46, side_max_w * 0.32)))
		for y in h:
			var f := float(factors[y])
			if absf(f - 1.0) < 0.001:
				continue
			for x in w:
				var hd := float(hd_map[y * w + x])
				if hd > 0.0:
					hd_map[y * w + x] = clampf(hd * f,
						MIN_HALF_DEPTH, hd_cap)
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
	# Side-outline stacking (2026-12-25 user request, all
	# characters incl. bipeds): each row's depth interval
	# is centred and trimmed by the side sprite's outline
	# span for that row (silhouette only, never its
	# colours), so a head / chest / cape / tail sits at
	# the depth the side drawing puts it, instead of every
	# layer being centred on the frame.  Quadruped leg
	# rows use the exact side runs as a mask below.
	var dc := float(w - 1) / 2.0
	var quad: Dictionary = {}
	var profile: Dictionary = {}
	if row < 0 and not side_mode:
		quad = _quadruped_leg_mask(img, debu, frame)
		profile = _side_outline_profile(img, debu, frame, w,
			int(quad.get("y0", -1)))
	var shifts: Array = profile.get("shifts", [])
	var span_lo: Array = profile.get("lo", [])
	var span_hi: Array = profile.get("hi", [])
	var occ: Array = []
	occ.resize(w * h * w)
	occ.fill(false)
	var t_map: Array = []
	t_map.resize(w * h * w)
	t_map.fill(-1.0)
	if side_mode:
		# Visual hull of the front/back silhouette and the
		# side silhouette, tapered across each side run.
		# The front half of each side run takes its x runs
		# from the FRONT sprite and the back half from the
		# BACK sprite (mirrored): using the F/B union for
		# the whole depth made the front silhouette up to
		# a third wider than the BMP front picture (elb_cat
		# +137px on 398, wolf +96 on 321), which read as
		# the front picture collapsing (2026-12-26 live
		# report).  Split this way the front projection is
		# the front sprite, the back projection the back
		# sprite, front legs take the front sprite's leg
		# columns and hind legs the back sprite's.  The
		# Taper is elliptical (min half-width 1.2px, not a
		# fraction: a 0.42 floor kept wide debu wings 13px
		# wide at the ends and they collapsed into a noisy
		# slab, Alastor 2026-12-26): the side
		# surface curves like the front/back inflate
		# instead of a flat slab (2026-12-26 user
		# request).  The front projection stays exact
		# because the middle depth slices keep full
		# width; only the front/back ends narrow.
		var front_rows_f: Array = []
		var front_rows_b: Array = []
		var side_rows: Array = []
		for y in h:
			var fruns_f: Array = []
			var fruns_b: Array = []
			var x := 0
			while x < w:
				if grid_f[y * w + x] == null:
					x += 1
					continue
				var x0 := x
				while x + 1 < w and grid_f[y * w + x + 1] != null:
					x += 1
				fruns_f.append(Vector2i(x0, x))
				x += 1
			x = 0
			while x < w:
				if grid_b[y * w + (w - 1 - x)] == null:
					x += 1
					continue
				var bx0 := x
				while x + 1 < w \
						and grid_b[y * w + (w - 1 - (x + 1))] != null:
					x += 1
				fruns_b.append(Vector2i(bx0, x))
				x += 1
			front_rows_f.append(fruns_f)
			front_rows_b.append(fruns_b)
			var sruns: Array = []
			var d := 0
			while d < w:
				if grid_side_r[y * w + d] == null:
					d += 1
					continue
				var d0 := d
				while d + 1 < w \
						and grid_side_r[y * w + d + 1] != null:
					d += 1
				sruns.append(Vector2i(d0, d))
				d += 1
			side_rows.append(sruns)
		for y in h:
			var fruns_f2: Array = front_rows_f[y]
			var fruns_b2: Array = front_rows_b[y]
			var sruns2: Array = side_rows[y]
			if fruns_f2.is_empty() and fruns_b2.is_empty() \
					and not sruns2.is_empty():
				for k in range(1, h):
					if y - k >= 0 and not (front_rows_f[y - k] as Array).is_empty():
						fruns_f2 = front_rows_f[y - k]
						fruns_b2 = front_rows_b[y - k]
						break
					if y + k < h and not (front_rows_f[y + k] as Array).is_empty():
						fruns_f2 = front_rows_f[y + k]
						fruns_b2 = front_rows_b[y + k]
						break
			if sruns2.is_empty() and not (fruns_f2.is_empty() and fruns_b2.is_empty()):
				for k in range(1, h):
					if y - k >= 0 and not (side_rows[y - k] as Array).is_empty():
						sruns2 = side_rows[y - k]
						break
					if y + k < h and not (side_rows[y + k] as Array).is_empty():
						sruns2 = side_rows[y + k]
						break
			for srun_v in sruns2:
				var srun: Vector2i = srun_v
				var scx := float(srun.x + srun.y) / 2.0
				var shalf := maxf(0.5, float(srun.y - srun.x + 1) / 2.0)
				for d in range(srun.x, srun.y + 1):
					var fruns: Array = fruns_f2 if float(d) >= scx else fruns_b2
					if fruns.is_empty():
						fruns = fruns_b2 if float(d) >= scx else fruns_f2
					var ud := clampf((float(d) - scx) / shalf, -1.0, 1.0)
					var shape := pow(sqrt(maxf(0.0, 1.0 - ud * ud)), 0.75)
					var width_cap := 999.0
					if nonhuman and front_max_w > 0.0:
						# Side solid body width cap (elb_cat
						# block, see above): leg runs are
						# narrower than the cap and keep
						# their separation; only the wide
						# head/torso runs narrow.
						width_cap = maxf(2.4, minf(
							front_max_w * 0.42, side_max_w * 0.23))
					for frun_v in fruns:
						var frun: Vector2i = frun_v
						var fcx := float(frun.x + frun.y) / 2.0
						var fhalf := maxf(0.5, float(frun.y - frun.x + 1) / 2.0)
						for xx in range(frun.x, frun.y + 1):
							u_map[y * w + xx] = clampf((float(xx) - fcx) / fhalf, -1.0, 1.0)
							# Total span cap too: separate ear/tail runs
							# each under the per-run cap still spanned
							# the whole head width.  Leg rows keep the
							# front leg separation (body width axis).
							var total_ok := width_cap >= 900.0 \
								or (quad_y0_side >= 0 and y >= quad_y0_side) \
								or absf(float(xx) - dc) <= width_cap + 0.01
							if total_ok and absf(float(xx) - fcx) <= minf(width_cap, maxf(1.2, fhalf * shape)) + 0.01:
								occ[(y * w + xx) * w + d] = true
	if side_mode and nonhuman:
		# Nonhuman side solid = extruded side silhouette.
		# The visual hull with the head-symbol front sprite
		# filled the belly gap and merged fore/hind legs
		# into a black block (elb_cat / wolf, 2026-12-26).
		# Extruding the R/L profile at body width keeps
		# fore legs, hind legs, belly gap and the side
		# face exactly as drawn; the front solid still
		# carries the front picture for head-on views.
		occ.fill(false)
		var body_half := maxf(2.4, minf(front_max_w * 0.34,
			side_max_w * 0.20))
		for y in h:
			var d := 0
			while d < w:
				if grid_side_r[y * w + d] == null:
					d += 1
					continue
				var d0 := d
				while d + 1 < w \
					and grid_side_r[y * w + d + 1] != null:
					d += 1
				var scx := float(d0 + d) / 2.0
				var shalf := maxf(0.5, float(d - d0 + 1) / 2.0)
				for dd in range(d0, d + 1):
					var ud := clampf((float(dd) - scx) / shalf,
						-1.0, 1.0)
					var shape := pow(sqrt(maxf(0.0,
						1.0 - ud * ud)), 0.4)
					# Fuller ends: a 1.2px floor made the
					# rear face a thin ridge (thin back,
					# 2026-12-26); rump / chest keep about
					# half the body width.
					var half := maxf(body_half * 0.45,
						body_half * shape)
					for xx in w:
						if absf(float(xx) - dc) <= half + 0.01:
							occ[(y * w + xx) * w + dd] = true
							u_map[y * w + xx] = clampf(
								(float(xx) - dc) / body_half,
								-1.0, 1.0)
				d += 1
		for y in h:
			for x in w:
				var d_lo := w
				var d_hi := -1
				for d in w:
					if occ[(y * w + x) * w + d]:
						d_lo = mini(d_lo, d)
						d_hi = maxi(d_hi, d)
				if d_hi < d_lo:
					continue
				hd_map[y * w + x] = maxf(MIN_HALF_DEPTH, float(d_hi - d_lo + 1) / 2.0)
				for d in range(d_lo, d_hi + 1):
					t_map[(y * w + x) * w + d] = float(d - d_lo) / float(maxi(1, d_hi - d_lo))
	if not side_mode:
		for y in h:
			var centre_y := dc + (float(shifts[y]) if y < shifts.size() else 0.0)
			# Top-down drawing compensation: in the sprite,
			# back parts appear higher than front parts at
			# the same height, so stacking rows as pure
			# height offsets each layer forward/back and
			# reads as misaligned strata in side view.
			# Shear the depth centre back for upper rows
			# and forward for lower rows (about +-1px).
			centre_y += clampf(float(y - 20) * 0.07, -1.0, 0.85)
			# Row front span / deepest slice, for the side-span
			# expansion below.
			var row_lo := w
			var row_hi := -1
			var row_max_hd := 0.0
			for x in w:
				if float(hd_map[y * w + x]) > 0.0:
					row_lo = mini(row_lo, x)
					row_hi = maxi(row_hi, x)
					row_max_hd = maxf(row_max_hd,
						float(hd_map[y * w + x]))
			var front_span := float(row_hi - row_lo + 1) \
				if row_hi >= row_lo else 0.0
			var s_lo := int(span_lo[y]) if y < span_lo.size() else -1
			var s_hi := int(span_hi[y]) if y < span_hi.size() else -1
			# Expand toward the side outline span when the side
			# row is clearly wider than the front row: a bird's
			# tail / chest (konbu_cockatiel, niboshi -- front
			# sprite has no tail, so the solid read as a thin
			# vertical plate with no tail, 2026-12-26 live
			# report), a horse's barrel, a cape.  Centre columns
			# reach the full span, edge columns part-way, so the
			# cross-section stays rounded instead of a slab.
			var expand := row < 0 and not nonhuman and s_lo >= 0 \
				and front_span > 0.0 \
				and float(s_hi - s_lo + 1) > front_span * 1.10
			for x in w:
				var hd := float(hd_map[y * w + x])
				if hd <= 0.0:
					continue
				var d_lo := w
				var d_hi := -1
				var e_lo := centre_y - hd
				var e_hi := centre_y + hd
				if expand and row_max_hd > 0.0:
					var shape := 0.35 + 0.65 * clampf(
						hd / row_max_hd, 0.0, 1.0)
					e_lo = minf(e_lo,
						dc + (float(s_lo) - dc) * shape)
					e_hi = maxf(e_hi,
						dc + (float(s_hi) - dc) * shape)
				for d in w:
					if (float(d) > e_lo and float(d) < e_hi) \
							or d == int(floor(centre_y)) \
							or d == int(ceil(centre_y)):
						occ[(y * w + x) * w + d] = true
						d_lo = mini(d_lo, d)
						d_hi = maxi(d_hi, d)
				for d in range(d_lo, d_hi + 1):
					t_map[(y * w + x) * w + d] = \
						float(d - d_lo) / float(maxi(1, d_hi - d_lo))
	if row < 0 and not side_mode and not span_lo.is_empty():
		# Trim depth outside the side outline span (with a
		# small margin for the symbol-vs-section slack).
		# Quadruped leg rows are masked exactly below, so
		# they are skipped here.  A row that would lose
		# most of its material (side/front row mismatch,
		# e.g. a tail tip) is left alone.
		var margin := 4 if debu else 2
		var qy0_trim := int(quad.get("y0", -1))
		for y in h:
			if qy0_trim >= 0 and y >= qy0_trim:
				continue
			var lo := int(span_lo[y])
			var hi := int(span_hi[y])
			if lo < 0 or hi - lo + 1 < 4:
				continue
			var keep := 0
			var total := 0
			for x in w:
				for d in w:
					if occ[(y * w + x) * w + d]:
						total += 1
						if d >= lo - margin and d <= hi + margin:
							keep += 1
			if total == 0 or float(keep) < 0.4 * float(total):
				continue
			for x in w:
				for d in w:
					if d < lo - margin or d > hi + margin:
						occ[(y * w + x) * w + d] = false
	if row < 0 and not side_mode:
		# Quadruped leg separation: below the belly, keep
		# only the depths the side silhouette occupies, so
		# the extruded front leg columns split into front
		# and hind legs with the belly gap between them.
		# Rows below the side sprite's feet reuse its last
		# row (front legs drawn longer than the side view,
		# e.g. LANU_WolfK, keep going down at the same
		# depths instead of being truncated).  A row whose
		# mask would erase everything is left alone.
		if not quad.is_empty():
			var qy0 := int(quad["y0"])
			var qside: Array = quad["side"]
			var qbottom := int(quad["side_bottom"])
			for y in range(qy0, h):
				var sy := mini(y, qbottom)
				if sy < 0:
					continue
				var keep := 0
				var total := 0
				for x in w:
					for d in w:
						if occ[(y * w + x) * w + d]:
							total += 1
							if qside[sy * w + d] or (d > 0 and qside[sy * w + d - 1]) \
								or (d + 1 < w and qside[sy * w + d + 1]):
								keep += 1
				if total == 0 or keep == 0:
					continue
				for x in w:
					for d in w:
						if not (qside[sy * w + d] or (d > 0 and qside[sy * w + d - 1]) \
							or (d + 1 < w and qside[sy * w + d + 1])):
							occ[(y * w + x) * w + d] = false
	# Vertical closing: fill 1-row gaps in a column so the
	# side stacking does not step / split between rows
	# (konbu_cockatiel debu side, 2026-12-26).  Only where
	# the rows above and below both occupy the column.
	if row < 0:
		var occ_close := occ.duplicate()
		for y in range(1, h - 1):
			for x in w:
				for d in w:
					if not occ[(y * w + x) * w + d] \
							and occ[((y - 1) * w + x) * w + d] \
							and occ[((y + 1) * w + x) * w + d]:
						occ_close[(y * w + x) * w + d] = true
						if float(t_map[(y * w + x) * w + d]) < 0.0:
							t_map[(y * w + x) * w + d] = float(t_map[((y - 1) * w + x) * w + d])
		occ = occ_close
	# Garbage cleanup: drop tiny disconnected voxel
	# components (stray sprite pixels / front-side
	# mismatch flecks that read as debris floating off
	# the body).  Real detached parts (orbs, held
	# items) are larger and stay.
	if row < 0:
		var seen_c: Array = []
		seen_c.resize(w * h * w)
		seen_c.fill(false)
		var min_comp := 3 if debu else 2
		for start_i in occ.size():
			if not occ[start_i] or seen_c[start_i]:
				continue
			var comp: Array = []
			var stack: Array = [start_i]
			seen_c[start_i] = true
			while not stack.is_empty():
				var ci := int(stack.pop_back())
				comp.append(ci)
				var cd := ci % w
				var cx2 := (ci / w) % w
				var cy2 := ci / (w * w)
				# 26-connectivity: diagonal thin parts (sword,
				# tail, hair spike) are one part, not garbage.
				for ddx in range(-1, 2):
					for ddy in range(-1, 2):
						for ddz in range(-1, 2):
							if ddx == 0 and ddy == 0 and ddz == 0:
								continue
							var nb := [cx2 + ddx, cy2 + ddy, cd + ddz]
							if nb[0] < 0 or nb[0] >= w or nb[1] < 0 or nb[1] >= h \
									or nb[2] < 0 or nb[2] >= w:
								continue
							var ni: int = (int(nb[1]) * w + int(nb[0])) * w + int(nb[2])
							if occ[ni] and not seen_c[ni]:
								seen_c[ni] = true
								stack.append(ni)
			if comp.size() < min_comp:
				for ci2 in comp:
					occ[int(ci2)] = false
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
	var col_side_r: Array = []
	var col_side_l: Array = []
	if side_mode:
		# Side faces carry the R/L picture itself, raw:
		# majority simplification washed out small profile
		# detail (konbu_cockatiel crest / eye / beak read
		# as missing in the side view, 2026-12-26 live
		# report).  The side projection is exact, so its
		# colours must be exact too.
		var flat_side_r := grid_side_r
		var flat_side_l := grid_side_l
		for y in h:
			for d in w:
				col_side_r.append(
					_sample(flat_side_r, w, d, y))
				col_side_l.append(
					_sample(flat_side_l, w, d, y))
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
	# Top / bottom faces keep the front/back wrap colour
	# even in side mode: taking the side picture colour
	# painted horizontal bands across the stepped front
	# (2026-12-26 front-collapse report).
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
				if enhanced:
					c.a = _part_code(c, y, true, x, w)
				var x1 := x
				while x1 + 1 < w and _face_z(occ, w, x1 + 1, y, d, 1) \
						and (col_f[y * w + x1 + 1] as Color).is_equal_approx(c):
					x1 += 1
				var u_avg := (float(u_map[y * w + x]) \
					+ float(u_map[y * w + x1])) / 2.0
				var z := _z_edge(d + 1, centers.y)
				if enhanced:
					# Rounded contour: per-vertex normals following
					# the elliptical cross-section + vertical slope,
					# instead of one flat normal per run.
					var ua := float(u_map[y * w + x])
					var ub := float(u_map[y * w + x1])
					var vt := (0.25 if side_mode else 1.0) * clampf((float(hd_map[maxi(0, y - 1) * w + x]) \
						- float(hd_map[mini(h - 1, y + 1) * w + x])) * 0.10, -0.45, 0.45)
					_quad_normals(verts, normals, colors,
						Vector3(_x_edge(x, centers.x), _y_edge(y + 1), z),
						Vector3(_x_edge(x1 + 1, centers.x), _y_edge(y + 1), z),
						Vector3(_x_edge(x1 + 1, centers.x), _y_edge(y), z),
						Vector3(_x_edge(x, centers.x), _y_edge(y), z),
						Vector3(ua * 1.15, vt, 1).normalized(),
						Vector3(ub * 1.15, vt, 1).normalized(),
						Vector3(ub * 1.15, vt, 1).normalized(),
						Vector3(ua * 1.15, vt, 1).normalized(), c)
					x = x1 + 1
					continue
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
				if enhanced:
					c.a = _part_code(c, y, false)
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
	# Right (+x) and left (-x) faces: wrap colours for
	# humanoids, the R/L sprite picture itself for
	# non-humanoids; merged along depth.
	for side in [1, -1]:
		for y in h:
			for x in w:
				var d := 0
				while d < w:
					if not _face_x(occ, w, x, y, d, side):
						d += 1
						continue
					var c: Color = (col_side_r[y * w + d]
						if side > 0 else col_side_l[y * w + d]) \
						if side_mode else \
						col_wrap[(y * w + x) * w + d]
					if enhanced:
						c.a = _part_code(c, y, false)
					var d1 := d
					while d1 + 1 < w and _face_x(occ, w, x, y, d1 + 1, side) \
							and (((col_side_r[y * w + d1 + 1]
								if side > 0
								else col_side_l[y * w + d1 + 1])
								if side_mode else
								col_wrap[(y * w + x) * w + d1 + 1]) as Color).is_equal_approx(c):
						d1 += 1
					var t_avg := (float(t_map[(y * w + x) * w + d]) \
						+ float(t_map[(y * w + x) * w + d1])) / 2.0
					var normal := Vector3(float(side), 0,
						(t_avg - 0.5) * ((2.6 if side_mode else 1.7) if enhanced else 1.2)).normalized()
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
					var wrap_v: Variant = col_wrap[(y * w + x) * w + d]
					var c: Color = (wrap_v as Color).darkened(shade) \
						if wrap_v != null else Color(0.4, 0.4, 0.4)
					if side_mode and top_side > 0 \
							and col_side_r[y * w + d] != null:
						# Top of head / back in side view is a top
						# face, not a side face: wrap colour alone
						# painted konbu's yellow crest grey/black
						# (profile read as missing).  Blend toward
						# the side picture colour at this depth.
						c = c.lerp((col_side_r[y * w + d] as Color).darkened(shade), 0.65)
					if enhanced:
						c.a = _part_code(c, y, false)
					var x1 := x
					while x1 + 1 < w and _occ_at(occ, w, x1 + 1, y, d) \
							and not _occ_at(occ, w, x1 + 1,
								y - 1 if top_side > 0 else y + 1, d) \
							and col_wrap[(y * w + x1 + 1) * w + d] != null \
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
	# Round the dots (2026-12-24 user request): weld vertices
	# and Laplacian-smooth the solid so voxel corners are
	# actually cut, with smooth averaged normals, instead of
	# stacked square pixels.  Colours stay per-vertex, so the
	# sprite detail remains and only the silhouette softens.
	var smoothed := _smooth_voxel_arrays(verts, normals, colors,
		enhanced, side_mode)
	verts = smoothed["verts"]
	normals = smoothed["normals"]
	colors = smoothed["colors"]
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _smooth_voxel_arrays(verts_in: PackedVector3Array,
		normals_in: PackedVector3Array = PackedVector3Array(),
		colors_in: PackedColorArray = PackedColorArray(),
		subdivide: bool = true,
		sharp_side: bool = false) -> Dictionary:
	# Weld coincident vertices, move each toward its edge
	# neighbours' centroid twice (corner cutting), expand
	# slightly to offset the shrinkage, and average face
	# normals per welded vertex for smooth shading.  Feet
	# (minimum y) stay planted.
	var index_of: Dictionary = {}
	var pos: Array = []
	var remap: Array = []
	for v in verts_in:
		var key := "%d,%d,%d" % [roundi(v.x * 4096.0),
				roundi(v.y * 4096.0), roundi(v.z * 4096.0)]
		if not index_of.has(key):
			index_of[key] = pos.size()
			pos.append(v)
		remap.append(int(index_of[key]))
	# Per-welded-vertex colour: incident average (first-incident
	# shifted every boundary and smeared the face in samples).
	# Front/back weigh double so side wrap does not bleed onto
	# the face; dark face detail weighs double again; face
	# vertices take face colours only.
	var vcol: Array = []
	vcol.resize(pos.size())
	var vnorm: Array = []
	vnorm.resize(pos.size())
	var col_sum: Array = []
	col_sum.resize(pos.size())
	var col_w: Array = []
	col_w.resize(pos.size())
	col_w.fill(0.0)
	var face_sum: Array = []
	face_sum.resize(pos.size())
	var face_w: Array = []
	face_w.resize(pos.size())
	face_w.fill(0.0)
	for i in remap.size():
		var vi := int(remap[i])
		var cc: Color = colors_in[i] if i < colors_in.size() \
			else Color(1, 1, 1, 0.66)
		var nn: Vector3 = normals_in[i] if i < normals_in.size() \
			else Vector3.UP
		var wgt2 := 2.0 if absf(nn.z) > 0.5 \
			or (sharp_side and absf(nn.x) > 0.5) else 1.0
		if cc.a < 0.20 and cc.get_luminance() < 0.35:
			wgt2 *= 2.0
		if col_sum[vi] == null:
			col_sum[vi] = Color(cc.r * wgt2, cc.g * wgt2,
				cc.b * wgt2, cc.a * wgt2)
		else:
			var acc: Color = col_sum[vi]
			col_sum[vi] = Color(acc.r + cc.r * wgt2,
				acc.g + cc.g * wgt2, acc.b + cc.b * wgt2,
				acc.a + cc.a * wgt2)
		col_w[vi] = float(col_w[vi]) + wgt2
		if cc.a < 0.20:
			if face_sum[vi] == null:
				face_sum[vi] = Color(cc.r * wgt2, cc.g * wgt2,
					cc.b * wgt2, cc.a * wgt2)
			else:
				var facc: Color = face_sum[vi]
				face_sum[vi] = Color(facc.r + cc.r * wgt2,
					facc.g + cc.g * wgt2, facc.b + cc.b * wgt2,
					facc.a + cc.a * wgt2)
			face_w[vi] = float(face_w[vi]) + wgt2
		if vnorm[vi] == null:
			vnorm[vi] = nn
	for vi2 in pos.size():
		if col_sum[vi2] == null or float(col_w[vi2]) <= 0.0:
			vcol[vi2] = Color(1, 1, 1, 0.66)
		elif face_sum[vi2] != null \
				and float(face_w[vi2]) >= 0.35 * float(col_w[vi2]):
			var facc2: Color = face_sum[vi2]
			var finv := 1.0 / float(face_w[vi2])
			vcol[vi2] = Color(facc2.r * finv, facc2.g * finv,
				facc2.b * finv, 0.12)
		else:
			var acc2: Color = col_sum[vi2]
			var inv := 1.0 / float(col_w[vi2])
			vcol[vi2] = Color(acc2.r * inv, acc2.g * inv,
				acc2.b * inv, acc2.a * inv)
	# Sharp front/back colours (v0.1.88, live report 2026-12-25:
	# v0.1.87 colour gradients smeared the face and detail --
	# eyes are 1-2 px, so a 1 px gradient destroys them).
	# Geometry and normals stay smoothed (rounded silhouette),
	# but z-planar triangles (front/back sprite faces) emit
	# their original flat sprite colour at every corner, so
	# colour boundaries stay exactly on the pixel edges the
	# artist drew.  Side/top/bottom wrap faces keep the
	# averaged vertex colours, so hair/skin/clothing still
	# flow around the figure without a seam step.  For
	# non-humanoids (sharp_side) the x-planar side faces
	# carry the side sprite picture, so they are sharp the
	# same way: a bird's eye / cheek / beak boundary stays
	# on the drawn pixel edge instead of smearing.
	var tri_sharp: Array = []
	for t0 in range(0, remap.size() - 2, 3):
		var pa: Vector3 = pos[int(remap[t0])]
		var pb: Vector3 = pos[int(remap[t0 + 1])]
		var pc: Vector3 = pos[int(remap[t0 + 2])]
		var z_span := maxf(pa.z, maxf(pb.z, pc.z)) \
			- minf(pa.z, minf(pb.z, pc.z))
		var x_span := maxf(pa.x, maxf(pb.x, pc.x)) \
			- minf(pa.x, minf(pb.x, pc.x))
		if colors_in.size() > t0 and (z_span < 0.0001 \
				or (sharp_side and x_span < 0.0001)):
			tri_sharp.append(colors_in[t0])
		else:
			tri_sharp.append(null)
	# Midpoint subdivision once (shared midpoints via edge key):
	# silhouette steps become curves; front/back colour stays
	# flat per parent triangle (above), wrap colour gradients.
	var mid_of: Dictionary = {}
	var tris: Array = []
	var tris_sharp: Array = []
	for t in (range(0, remap.size() - 2, 3) if subdivide else []):
		var a := int(remap[t])
		var b := int(remap[t + 1])
		var c := int(remap[t + 2])
		var mids: Array = []
		for e in [[a, b], [b, c], [c, a]]:
			var lo: int = mini(e[0], e[1])
			var hi: int = maxi(e[0], e[1])
			var ekey := lo * 100000 + hi
			if not mid_of.has(ekey):
				mid_of[ekey] = pos.size()
				pos.append(((pos[lo] as Vector3)
					+ (pos[hi] as Vector3)) * 0.5)
				var ca: Color = vcol[lo]
				var cb: Color = vcol[hi]
				var wgt := 0.5
				if ca.a < 0.20 and cb.a < 0.20:
					var la := ca.get_luminance()
					var lb := cb.get_luminance()
					if absf(la - lb) > 0.35:
						wgt = 0.68 if la < lb else 0.32
				vcol.append(ca.lerp(cb, wgt))
				vnorm.append(((vnorm[lo] as Vector3)
					+ (vnorm[hi] as Vector3)).normalized())
			mids.append(int(mid_of[ekey]))
		tris.append([a, mids[0], mids[2]])
		tris.append([mids[0], b, mids[1]])
		tris.append([mids[2], mids[1], c])
		tris.append([mids[0], mids[1], mids[2]])
		for _s in 4:
			tris_sharp.append(tri_sharp[t / 3])
	if subdivide:
		remap = []
		for tri in tris:
			remap.append_array(tri)
		tri_sharp = tris_sharp
	var neighbours: Array = []
	for i in pos.size():
		neighbours.append({})
	for t in range(0, remap.size() - 2, 3):
		for e in 3:
			var a := int(remap[t + e])
			var b := int(remap[t + (e + 1) % 3])
			if a != b:
				(neighbours[a] as Dictionary)[b] = true
				(neighbours[b] as Dictionary)[a] = true
	var min_y := INF
	for v in pos:
		min_y = minf(min_y, (v as Vector3).y)
	# Corner weight per vertex from incident face-normal
	# spread: flat detail (face, clothing front) barely
	# moves, silhouette corners cut the most.  Smoothing
	# everything melted the face detail (sample check).
	var face_normals: Array = []
	for t in range(0, remap.size() - 2, 3):
		var fa: Vector3 = pos[int(remap[t])]
		var fb: Vector3 = pos[int(remap[t + 1])]
		var fc: Vector3 = pos[int(remap[t + 2])]
		var fn0 := (fb - fa).cross(fc - fa)
		face_normals.append(fn0.normalized()
				if fn0.length() > 0.00001 else Vector3.UP)
	var corner_w: Array = []
	corner_w.resize(pos.size())
	corner_w.fill(0.0)
	var first_fn: Array = []
	first_fn.resize(pos.size())
	for t in range(face_normals.size()):
		for e in 3:
			var idx := int(remap[t * 3 + e])
			if first_fn[idx] == null:
				first_fn[idx] = face_normals[t]
			else:
				var spread := 1.0 - (first_fn[idx] as Vector3).dot(
						face_normals[t])
				corner_w[idx] = maxf(float(corner_w[idx]),
						clampf(spread / 0.9, 0.0, 1.0))
	# Two passes (was three in v0.1.87): enough corner cutting
	# for the rounded silhouette without melting 1 px detail
	# geometry (sword tips, hair spikes, eye placement).
	for iteration in 2:
		var next: Array = pos.duplicate()
		for i in pos.size():
			var ns: Dictionary = neighbours[i]
			if ns.is_empty():
				continue
			var centroid := Vector3.ZERO
			for j in ns.keys():
				centroid += pos[int(j)] as Vector3
			centroid /= float(ns.size())
			var moved: Vector3 = (pos[i] as Vector3).lerp(centroid,
					0.20 * float(corner_w[i]))
			if absf((pos[i] as Vector3).y - min_y) < 0.0001:
				moved.y = min_y
			next[i] = moved
		pos = next
	var centre := Vector3.ZERO
	for v in pos:
		centre += v as Vector3
	if not pos.is_empty():
		centre /= float(pos.size())
	for i in pos.size():
		var v: Vector3 = pos[i]
		v.x = centre.x + (v.x - centre.x) * 1.02
		v.z = centre.z + (v.z - centre.z) * 1.02
		v.y = min_y + (v.y - min_y) * 1.008
		pos[i] = v
	var normal_sum: Array = []
	normal_sum.resize(pos.size())
	normal_sum.fill(Vector3.ZERO)
	for t in range(0, remap.size() - 2, 3):
		var a: Vector3 = pos[int(remap[t])]
		var b: Vector3 = pos[int(remap[t + 1])]
		var c: Vector3 = pos[int(remap[t + 2])]
		var fn := (b - a).cross(c - a)
		for e in 3:
			var idx := int(remap[t + e])
			normal_sum[idx] = (normal_sum[idx] as Vector3) + fn
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for i in remap.size():
		var idx := int(remap[i])
		verts.append(pos[idx])
		var sharp_c = tri_sharp[i / 3] if i / 3 < tri_sharp.size() else null
		if sharp_c == null:
			colors.append(vcol[idx])
		else:
			# Per-part sharpness: face fully sharp, skin mostly,
			# hair/cloth/leather/metal 60% sprite colour + 40%
			# averaged gradient, so large areas keep the smooth
			# model feel without dissolving detail.
			var sc: Color = sharp_c
			var k := 1.0 if sc.a < 0.20 else (0.94 if sc.a < 0.39 else 0.88)
			var mixed: Color = (vcol[idx] as Color).lerp(sc, k)
			mixed.a = sc.a
			colors.append(mixed)
		var n: Vector3 = normal_sum[idx]
		var smooth_n := n.normalized() if n.length() > 0.00001 \
				else Vector3.UP
		# Mostly averaged, a little original: rounded shading
		# without washing the sprite detail flat.
		smooth_n = ((vnorm[idx] as Vector3) * 0.35
			+ smooth_n * 0.65).normalized()
		normals.append(smooth_n)
	return {"verts": verts, "normals": normals, "colors": colors}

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
	# BMP sprites are drawn from slightly above, so their
	# vertical extent mixes height with depth and the raw
	# stacking read squashed / top-heavy in true side view
	# (2026-12-26 user: compensate so the model is true
	# side-on).  Stretch height by 1.12 (about 1/cos of
	# the drawing elevation) around the feet.
	return float(32 - i) * PX * 1.12


func _quad_normals(verts: PackedVector3Array, normals: PackedVector3Array,
		colors: PackedColorArray, a: Vector3, b: Vector3, c: Vector3,
		d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3,
		color: Color) -> void:
	# Same winding as _quad, per-vertex normals (a,b,c,d order).
	for pair in [[a, na], [c, nc], [b, nb], [a, na], [d, nd], [c, nc]]:
		verts.append(pair[0])
		normals.append(pair[1])
		colors.append(color)


func _quad(verts: PackedVector3Array, normals: PackedVector3Array,
		colors: PackedColorArray, a: Vector3, b: Vector3, c: Vector3,
		d: Vector3, normal: Vector3, color: Color) -> void:
	# Godot front faces wind clockwise seen from the normal side.
	for v in [a, c, b, a, d, c]:
		verts.append(v)
		normals.append(normal)
		colors.append(color)


# ---------------------------------------------------------------- meshes

func _grain_textures() -> Dictionary:
	# Procedural photoreal surface set (not a chip BMP): a
	# multi-octave height field with pits and flecks, turned
	# into albedo / normal / roughness maps and multiplied
	# into every procedural part via triplanar mapping.  The
	# albedo mean stays ~1.0 and the tint wobble is tiny, so
	# chip colours and brightness (matched 2026-12-23) do not
	# shift; only the surface tooth gets richer, less anime-flat.
	if _mats.has("__grain_set"):
		return _mats["__grain_set"]
	var size := 256
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261223
	var grids: Array = []
	for cells in [4, 8, 16, 32, 64, 128]:
		var g: Array = []
		g.resize(cells * cells)
		for i in cells * cells:
			g[i] = rng.randf()
		grids.append([cells, g])
	var heights := PackedFloat32Array()
	heights.resize(size * size)
	var stains := PackedFloat32Array()
	stains.resize(size * size)
	var cracks := PackedFloat32Array()
	cracks.resize(size * size)
	var pebbles := PackedFloat32Array()
	pebbles.resize(size * size)
	for yy in size:
		for xx in size:
			var h := 0.0
			var amp := 0.42
			for entry in grids:
				var cells: int = entry[0]
				var g: Array = entry[1]
				var cx := float(xx) / size * float(cells - 1)
				var cy := float(yy) / size * float(cells - 1)
				var x0 := int(cx) % cells
				var y0 := int(cy) % cells
				var fx: float = cx - floor(cx)
				var fy: float = cy - floor(cy)
				fx = fx * fx * (3.0 - 2.0 * fx)
				fy = fy * fy * (3.0 - 2.0 * fy)
				var v: float = lerpf(
					lerpf(g[y0 * cells + x0], g[y0 * cells + (x0 + 1) % cells], fx),
					lerpf(g[((y0 + 1) % cells) * cells + x0],
						g[((y0 + 1) % cells) * cells + (x0 + 1) % cells], fx), fy)
				h += (v - 0.5) * amp
				amp *= 0.62
			# Pits and mineral flecks at pixel scale.
			var hv := _hash2(xx, yy, 167) % 1000
			if hv < 14:
				h -= 0.16
			elif hv > 986:
				h += 0.13
			h += (float(_hash2(xx, yy, 271) % 100) / 100.0 - 0.5) * 0.05
			# Ridged mid-frequency field -> hairline cracks; a
			# cellular-ish high field -> pebble / aggregate bumps.
			# Both fold into height (normal map) and albedo cavity
			# darkening below (v0.1.87 realism pass).
			var mid := 0.0
			for gi2 in [2, 3]:
				var cells3: int = grids[gi2][0]
				var g3: Array = grids[gi2][1]
				var cx3 := float(xx) / size * float(cells3 - 1)
				var cy3 := float(yy) / size * float(cells3 - 1)
				var x3 := int(cx3) % cells3
				var y3 := int(cy3) % cells3
				var fx3: float = cx3 - floor(cx3)
				var fy3: float = cy3 - floor(cy3)
				fx3 = fx3 * fx3 * (3.0 - 2.0 * fx3)
				fy3 = fy3 * fy3 * (3.0 - 2.0 * fy3)
				mid += lerpf(
					lerpf(g3[y3 * cells3 + x3], g3[y3 * cells3 + (x3 + 1) % cells3], fx3),
					lerpf(g3[((y3 + 1) % cells3) * cells3 + x3],
						g3[((y3 + 1) % cells3) * cells3 + (x3 + 1) % cells3], fx3), fy3) \
					* (0.62 if gi2 == 2 else 0.38)
			var ridge := 1.0 - absf(mid * 2.0 - 1.0)
			var crack := clampf((ridge - 0.945) / 0.055, 0.0, 1.0)
			crack = crack * crack
			cracks[yy * size + xx] = crack
			var peb := clampf((float(_hash2(xx / 3, yy / 3, 431) % 100) / 100.0 - 0.55) / 0.45, 0.0, 1.0)
			pebbles[yy * size + xx] = peb
			h += peb * 0.055 - crack * 0.10
			heights[yy * size + xx] = h
			# Dirt stain field: low-frequency blotches plus
			# vertical drip streaks (sampled stretched), so
			# walls and ground carry grime, not just grain.
			var macro := 0.0
			for gi in 3:
				var cells2: int = grids[gi][0]
				var g2: Array = grids[gi][1]
				var mx := float(xx) / size * float(cells2 - 1)
				var my := float(yy) / size * float(cells2 - 1)
				var mx0 := int(mx) % cells2
				var my0 := int(my) % cells2
				var mfx: float = mx - floor(mx)
				var mfy: float = my - floor(my)
				mfx = mfx * mfx * (3.0 - 2.0 * mfx)
				mfy = mfy * mfy * (3.0 - 2.0 * mfy)
				macro += lerpf(
					lerpf(g2[my0 * cells2 + mx0], g2[my0 * cells2 + (mx0 + 1) % cells2], mfx),
					lerpf(g2[((my0 + 1) % cells2) * cells2 + mx0],
						g2[((my0 + 1) % cells2) * cells2 + (mx0 + 1) % cells2], mfx), mfy) \
					* [0.55, 0.30, 0.15][gi]
			var drip_cells: int = grids[3][0]
			var drip_g: Array = grids[3][1]
			var dx2 := float(xx) / size * float(drip_cells - 1)
			var dy2 := float(yy) / size * float(drip_cells - 1) * 0.16
			var dx0 := int(dx2) % drip_cells
			var dy0 := int(dy2) % drip_cells
			var dfx: float = dx2 - floor(dx2)
			var dfy: float = dy2 - floor(dy2)
			dfx = dfx * dfx * (3.0 - 2.0 * dfx)
			dfy = dfy * dfy * (3.0 - 2.0 * dfy)
			var drip := lerpf(
				lerpf(drip_g[dy0 * drip_cells + dx0], drip_g[dy0 * drip_cells + (dx0 + 1) % drip_cells], dfx),
				lerpf(drip_g[((dy0 + 1) % drip_cells) * drip_cells + dx0],
					drip_g[((dy0 + 1) % drip_cells) * drip_cells + (dx0 + 1) % drip_cells], dfx), dfy)
			var st := clampf((macro - 0.56) / 0.30, 0.0, 1.0) * 0.75 \
				+ clampf((drip - 0.62) / 0.28, 0.0, 1.0) * 0.45
			stains[yy * size + xx] = clampf(st, 0.0, 1.0)
	var albedo := Image.create(size, size, false, Image.FORMAT_RGB8)
	var normal := Image.create(size, size, false, Image.FORMAT_RGB8)
	var rough := Image.create(size, size, false, Image.FORMAT_RGB8)
	for yy in size:
		for xx in size:
			var h: float = heights[yy * size + xx]
			var stain2: float = stains[yy * size + xx]
			var crack2: float = cracks[yy * size + xx]
			var peb2: float = pebbles[yy * size + xx]
			# Cavity darkening in pits/cracks, pale worn crests;
			# mean stays ~1.0 so approved chip colours hold.
			var v := clampf(1.025 + h * 0.44 - stain2 * 0.11 \
				- crack2 * 0.15 + peb2 * 0.045, 0.42, 1.20)
			var tint := float(_hash2(xx / 4, yy / 4, 389) % 100) / 100.0 - 0.5
			albedo.set_pixel(xx, yy, Color(
				clampf(v * (1.0 + tint * 0.075 + stain2 * 0.055), 0.0, 1.0),
				clampf(v * (1.0 - stain2 * 0.02), 0.0, 1.0),
				clampf(v * (1.0 - tint * 0.075 - stain2 * 0.12), 0.0, 1.0)))
			var dx: float = heights[yy * size + (xx + 1) % size] \
				- heights[yy * size + (xx - 1 + size) % size]
			var dy: float = heights[((yy + 1) % size) * size + xx] \
				- heights[((yy - 1 + size) % size) * size + xx]
			var n := Vector3(-dx * 5.2, dy * 5.2, 1.0).normalized()
			normal.set_pixel(xx, yy, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
			# Polished crests (low roughness) against dirty,
			# cracked lows: specular breakup sells stone / earth /
			# wood as real instead of matte plastic.
			var r := clampf(0.93 - h * 0.42 + stain2 * 0.10 \
				+ crack2 * 0.06 - peb2 * 0.10, 0.48, 1.0)
			rough.set_pixel(xx, yy, Color(r, r, r))
	var set_out := {}
	for pair in [["albedo", albedo], ["normal", normal], ["rough", rough]]:
		var img: Image = pair[1]
		img.generate_mipmaps()
		set_out[pair[0]] = ImageTexture.create_from_image(img)
	_mats["__grain_set"] = set_out
	_mats["__grain"] = set_out["albedo"]
	return set_out


func _grain_texture() -> ImageTexture:
	return _grain_textures()["albedo"]


func _apply_surface_texture(m: StandardMaterial3D, normal_scale: float) -> void:
	var set_tex := _grain_textures()
	m.albedo_texture = set_tex["albedo"]
	m.normal_texture = set_tex["normal"]
	m.normal_scale = normal_scale
	m.roughness_texture = set_tex["rough"]
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

func _mat(color_in: Color, emission: float = 0.0,
		kind: String = "") -> StandardMaterial3D:
	# kind (v0.1.87): per-material-class grain scale / normal /
	# roughness so foliage reads leafy, wood fibrous and metal
	# smooth instead of every part sharing one tooth.  Colour
	# itself always comes from the caller (chip palette).
	var color := _adapt_color(color_in)
	# Quantise to 1/128 steps: per-cell tone drift otherwise
	# mints a new shared material for almost every cell on a
	# long walk, growing GPU programs/buffers without bound
	# (crash investigation 2026-12-25).  The step is far
	# below visible difference.
	color = Color(roundf(color.r * 128.0) / 128.0,
		roundf(color.g * 128.0) / 128.0,
		roundf(color.b * 128.0) / 128.0,
		roundf(color.a * 128.0) / 128.0)
	var key := "%d|%d|%s" % [
		(int(color.r * 255.0) << 24) | (int(color.g * 255.0) << 16)
		| (int(color.b * 255.0) << 8) | int(color.a * 255.0),
		int(emission * 100.0), kind]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	var normal_scale := 1.15
	var uv_scale := Vector3(1.28, 1.28, 1.28)
	m.roughness = 1.0
	match kind:
		"foliage":
			normal_scale = 1.65
			uv_scale = Vector3(3.1, 3.1, 3.1)
		"wood":
			normal_scale = 1.05
			uv_scale = Vector3(0.85, 2.6, 0.85)
			m.roughness = 0.92
		"metal":
			normal_scale = 0.35
			uv_scale = Vector3(0.6, 0.6, 0.6)
			m.roughness = 0.62
			m.metallic = 0.42
			m.metallic_specular = 0.72
		"stone":
			normal_scale = 1.45
			uv_scale = Vector3(1.35, 1.35, 1.35)
		"cloth":
			normal_scale = 0.55
			uv_scale = Vector3(2.2, 2.2, 2.2)
	_apply_surface_texture(m, normal_scale)
	m.uv1_triplanar = true
	m.uv1_scale = uv_scale
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	if _mats.size() > 8192:
		_mats.clear()
	_mats[key] = m
	return m


func _box(parent: Node, pos: Vector3, size_in: Vector3, color: Color,
		emission: float = 0.0, kind: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	# Quantised sizes: continuous per-cell jitter otherwise
	# mints a new cached mesh per cell forever (2026-12-25).
	var size := Vector3(roundf(size_in.x * 200.0) / 200.0,
		roundf(size_in.y * 200.0) / 200.0,
		roundf(size_in.z * 200.0) / 200.0)
	var mkey := Vector4(size.x, size.y, size.z, 1.0)
	if _mesh_cache.size() > 8000:
		_mesh_cache.clear()
	if not _mesh_cache.has(mkey):
		var mesh := BoxMesh.new()
		mesh.size = size
		_mesh_cache[mkey] = mesh
	mi.mesh = _mesh_cache[mkey]
	mi.position = pos
	mi.material_override = _mat(color, emission, kind)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _cylinder(parent: Node, pos: Vector3, radius_in: float, height_in: float,
		color: Color, emission: float = 0.0,
		kind: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var radius := roundf(radius_in * 500.0) / 500.0
	var height := roundf(height_in * 200.0) / 200.0
	var mkey := Vector4(radius, height, 0.0, 2.0)
	if _mesh_cache.size() > 8000:
		_mesh_cache.clear()
	if not _mesh_cache.has(mkey):
		var mesh := CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = height
		mesh.radial_segments = 14
		_mesh_cache[mkey] = mesh
	mi.mesh = _mesh_cache[mkey]
	mi.position = pos
	mi.material_override = _mat(color, emission, kind)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _cone(parent: Node, pos: Vector3, radius_in: float, height_in: float,
		color: Color, emission: float = 0.0,
		kind: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var radius := roundf(radius_in * 500.0) / 500.0
	var height := roundf(height_in * 200.0) / 200.0
	var mkey := Vector4(radius, height, 0.0, 3.0)
	if _mesh_cache.size() > 8000:
		_mesh_cache.clear()
	if not _mesh_cache.has(mkey):
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.0
		mesh.bottom_radius = radius
		mesh.height = height
		mesh.radial_segments = 10
		_mesh_cache[mkey] = mesh
	mi.mesh = _mesh_cache[mkey]
	mi.position = pos
	mi.material_override = _mat(color, emission, kind)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi



func _branch(parent: Node, from_p: Vector3, to_p: Vector3,
		radius: float, color: Color) -> MeshInstance3D:
	# Tapered branch / root / trunk segment between two points,
	# so trees grow real branching structure instead of a pole
	# with balls on top (2026-12-23 modelling request).
	var dir := to_p - from_p
	var length := dir.length()
	if length < 0.001:
		return null
	var mi := MeshInstance3D.new()
	# Random branch lengths/radii quantised, or the mesh
	# cache grows for every tree ever walked past.
	var qradius := roundf(radius * 500.0) / 500.0
	var qlength := roundf(length * 100.0) / 100.0
	var mkey := Vector4(qradius, qlength, 0.0, 4.0)
	if _mesh_cache.size() > 8000:
		_mesh_cache.clear()
	if not _mesh_cache.has(mkey):
		var mesh := CylinderMesh.new()
		mesh.top_radius = qradius * 0.55
		mesh.bottom_radius = qradius
		mesh.height = qlength
		mesh.radial_segments = 7
		_mesh_cache[mkey] = mesh
	mi.mesh = _mesh_cache[mkey]
	mi.position = (from_p + to_p) * 0.5
	mi.quaternion = Quaternion(Vector3.UP, dir.normalized())
	mi.material_override = _mat(color, 0.0, "wood")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

func _sphere(parent: Node, pos: Vector3, radius_in: float, color: Color,
		scale_v: Vector3 = Vector3.ONE, emission: float = 0.0,
		faceted: bool = false, kind: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var radius := roundf(radius_in * 500.0) / 500.0
	var mkey := Vector4(radius, 1.0 if faceted else 0.0, 0.0, 5.0)
	if _mesh_cache.size() > 8000:
		_mesh_cache.clear()
	if not _mesh_cache.has(mkey):
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0
		# Faceted variant for natural masses (tree canopy): coarse
		# segments so the surface breaks into leaf-cluster planes
		# instead of one smooth ball.
		mesh.radial_segments = 8 if faceted else 14
		mesh.rings = 5 if faceted else 8
		_mesh_cache[mkey] = mesh
	mi.mesh = _mesh_cache[mkey]
	mi.position = pos
	mi.scale = scale_v
	# Faceted spheres are canopy / natural masses: leafy tooth.
	mi.material_override = _mat(color, emission,
		kind if kind != "" else ("foliage" if faceted else ""))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


# ------------------------------------------------------------- online mode
## Server connection (2026-12-22): same protocol as NeoPHI/Philly.
## The map frame (chip byte + attr per cell, objects/characters as
## O rows) is converted into the same board shape the sample town
## uses, so all terrain/object/character parts are shared. The
## board is rebuilt only when its signature changes; characters
## are updated in place and glide between cells.

const _BYTE_TO_CHIP_ID := {
	0x20: 0, 0x6F: 1, 0x23: 2, 0x48: 3, 0x7C: 4, 0x3D: 5, 0x5B: 6,
	0x7B: 7, 0x49: 10, 0x54: 13, 0x40: 14, 0x5F: 15, 0x3A: 17,
	0x2B: 18, 0x78: 19, 0x25: 20, 0x73: 21, 0x2F: 22, 0x3E: 32,
	0x3C: 32, 0x3F: 25,
	# Every terrain byte has a model; nothing falls into the
	# invisible/empty hole (2026-12-23 sweep).  Secret doors read
	# as their wall, deep water as water, barriers/storehouse as
	# plain ground, exactly as indistinguishable as the original.
	0x24: 2, 0x5A: 3, 0x5E: 15, 0x2E: 0, 0x21: 0, 0x61: 0,
	0x2A: 0, 0x7E: 22, 0x2D: 0, 0x5C: 0, 0x26: 0,
}
# No stairs chip exists in the original sheet: stairs are
# objects (bm_kaidan etc.), never terrain.  Gate byte > is
# chip 17 magic circle, signboard overlay is chip 18.
# Chip sheet index per terrain byte (wphi/NeoPHI table), for palette
# sampling from a runtime chip BMP. Secret doors / barriers / deep
# water never reach the client as distinct bytes (server dd_char
# collapses them), so indistinguishability holds by construction.


func _on_connect_pressed() -> void:
	var host := _host_edit.text.strip_edges()
	var port_text := _to_half_digits(_port_edit.text.strip_edges())
	var uid := _id_edit.text.strip_edges()
	if host == "" or uid == "" or not port_text.is_valid_int():
		_log_message("error", "ホスト・ポート・ID を正しく入力してください")
		return
	var port := int(port_text)
	if port < 1 or port > 65535:
		_log_message("error", "ポートは 1〜65535 の整数で入力してください")
		return
	# NeoPHI: no target means reuse the same character's tab if
	# there is one; otherwise use a pristine tab or a new tab.
	var tab_index := -1
	if _connect_target_tab_id >= 0:
		for i in _tabs.size():
			if int((_tabs[i] as Dictionary)["id"]) == _connect_target_tab_id:
				tab_index = i
				break
	if tab_index < 0:
		for i in _tabs.size():
			var t: Dictionary = _tabs[i]
			if String(t.get("host", "")) == host and int(t.get("port", 0)) == port and String(t.get("char_id", "")) == uid:
				tab_index = i
				break
	if tab_index < 0:
		tab_index = _take_pristine_tab_index()
	if tab_index < 0:
		_save_active_tab()
		_tabs.append(_blank_tab("未接続"))
		tab_index = _tabs.size() - 1
	_switch_tab(tab_index)
	var tab := _ensure_tab()
	var existing_net: PhiNet = tab.get("net")
	if existing_net != null and existing_net.is_open():
		_connect_panel.visible = false
		return
	_config["host"] = host
	_config["port"] = str(port)
	_save_config()
	tab["host"] = host
	tab["port"] = port
	tab["char_id"] = uid
	var display_name := uid
	for entry_v in _connect_characters:
		var entry: Dictionary = entry_v
		if String(entry.get("host", "")) == host and int(entry.get("port", 0)) == port and String(entry.get("id", "")) == uid:
			display_name = String(entry.get("name", uid))
			break
	tab["title"] = display_name
	_net = PhiNet.new()
	_net.map_size = 57
	_net.desired_map_size = _view_size
	tab["net"] = _net
	var tab_id := int(tab["id"])
	_net.event_received.connect(func(event: Dictionary) -> void:
		_on_tab_net_event(event, tab_id))
	_net.session_error.connect(func(msg: String) -> void:
		_on_tab_log(msg, tab_id))
	_net.session_closed.connect(func() -> void:
		_on_tab_closed(tab_id))
	_connect_panel.visible = false
	_refresh_tab_bar()
	_status_label.text = "connecting %s:%d ..." % [host, port]
	_connect_btn.text = "接続"
	_connecting = true
	_chrome_visible = true
	_refresh_connection_chrome()
	_log_message("system", "%s:%d に接続します..." % [host, port])
	_net.connect_to(host, port, uid)


func _take_pristine_tab_index() -> int:
	for i in _tabs.size():
		var t: Dictionary = _tabs[i]
		var net: PhiNet = t.get("net")
		if (net == null or not net.is_open()) and String(t.get("host", "")) == "" and String(t.get("char_id", "")) == "" and not bool(t.get("online", false)):
			return i
	return -1

func _map_overlays_allowed() -> bool:
	# Name plates / bubbles belong to the map area only.  The
	# offline sample town is built behind the title screen, so
	# without this gate its actor names (Master, Villager, ...)
	# were added to the UI layer after the title and drew on
	# top of it (2026-12-23 live report).
	return _chrome_visible or _online or _connecting \
		or _explicit_map or _test_features


func _clear_transient_overlays() -> void:
	for speaker in _bubbles:
		for item_v in (_bubbles[speaker] as Dictionary).get("stack", []):
			var node: Variant = (item_v as Dictionary).get("node")
			if node != null and is_instance_valid(node):
				(node as Node).queue_free()
	_bubbles.clear()
	for entry_v in _name_plates:
		var panel: Variant = (entry_v as Dictionary).get("panel")
		if panel != null and is_instance_valid(panel):
			(panel as Node).queue_free()
	_name_plates.clear()
	_hide_hover_hint()
	for pair_v in _zzz_frames:
		for node_v in (pair_v as Array):
			if node_v != null and is_instance_valid(node_v):
				(node_v as Node3D).visible = false
	_zzz_frames.clear()
	if _fx_rect != null:
		_fx_rect.visible = false
	if _fx_label != null:
		_fx_label.visible = false
	if _fx_image != null:
		_fx_image.visible = false
	_fx_until = 0.0


func _on_net_closed(force: bool = false) -> void:
	_pending_map = {}
	_reapply_pending = false
	_clear_vis_fades()
	_self_job = ""
	_self_sex = ""
	_jobs_by_chr.clear()
	_stop_bgm()
	_bgm_area = ""
	_bgm_override = ""
	_clear_transient_overlays()
	var was_online := _online or _connecting
	_online = false
	_connecting = false
	# Back to the full-screen title (menu + tabs stay).  Without
	# this _chrome_visible stayed true and the map-area floats
	# and overlays survived the disconnect.
	_chrome_visible = false
	_login_announced_name = ""
	_last_map_reply = 0
	_upgrade_requested = false
	_connect_btn.text = "接続"
	_status_label.text = "offline"
	_flush_log_autosave()
	if was_online:
		_log_message("system", "接続が閉じました")
	_camera_focus_valid = false
	_reset_pet_trails()
	_refresh_connection_chrome()
	_refresh_menu_states()
	_refresh_toolbar_states()
	_update_status()
	if _test_walk != "" and not _test_done:
		_test_done = true
		print("PHIA test: closed before walk finished")
		get_tree().quit()
	if _test_register != "":
		print("PHIA test: register closed")


func _check_bigmap_watchdog() -> void:
	# NeoPHI shape: enter at 57, wait 800ms, request desired
	# 121/315, watch 1500ms, resend, then fall back a step
	# (315 -> 121 -> 57) for this connection only.  The old
	# PHIA watchdog treated a 7x7 board as "reached" after one
	# attempt and its retry branch could never fire (pending
	# was cleared on request), so a server silent to 315 --
	# World Mediation / Gateway -- stayed 7x7 forever instead
	# of falling back to 11x11 (2026-12-23 live report).
	if not _online or _net == null or not _net.is_open():
		return
	var now := Time.get_ticks_msec()
	if _bigmap_pending_since != 0:
		if now - _bigmap_pending_since >= 800:
			_bigmap_pending_since = 0
			var target := 121 if _newmap_fell_back else _view_size
			if _bigmap_fell_back:
				target = 57
			if target > _net.map_size:
				_bigmap_attempts = 1
				_bigmap_watch_since = now
				_upgrade_requested = target == 315
				_net.send_line("#ex-map style=solid")
				_net.send_line("#ex-map size=%d" % target)
		return
	if _net.map_size not in [121, 315]:
		_bigmap_watch_since = 0
		_bigmap_attempts = 0
		return
	var reached := (_map_w_now == 21 and _map_h_now == 15) if _net.map_size == 315 else (_map_w_now == 11 and _map_h_now == 11)
	if reached:
		_bigmap_attempts = 0
		_bigmap_watch_since = 0
		return
	if _bigmap_attempts == 0:
		_bigmap_attempts = 1
	if _bigmap_watch_since == 0:
		_bigmap_watch_since = now
		return
	if now - _bigmap_watch_since < 1500:
		return
	_bigmap_watch_since = now
	if _net.map_size == 315 and _bigmap_attempts >= 2:
		_newmap_fell_back = true
		_bigmap_attempts = 1
		_net.send_line("#ex-map size=121")
	elif _bigmap_attempts < 3:
		_bigmap_attempts += 1
		_net.send_line("#ex-map size=%d" % _net.map_size)
	elif _net.map_size == 315:
		_newmap_fell_back = true
		_bigmap_attempts = 1
		_net.send_line("#ex-map size=121")
	else:
		_bigmap_fell_back = true
		_bigmap_attempts = 0
		_bigmap_watch_since = 0
		_net.send_line("#ex-map size=57")

func _reapply_last_map() -> void:
	# Coalesced to once per frame in _process: a gate/login
	# flood carries the centre sheet plus up to four slot
	# defines, and each one used to repaint the whole board
	# synchronously inside the receive loop.
	_reapply_pending = true


func _do_reapply_last_map() -> void:
	# A slot define / centre sheet change must repaint the
	# board already on screen; standing still sends no new
	# map, so without this the old sheet colours stayed.
	if not _online or _prev_board_w <= 0 or _tabs.is_empty():
		return
	var last_map: Dictionary = (_tabs[_active_tab] as Dictionary).get("last_map", {})
	if not last_map.is_empty():
		_apply_map(last_map.duplicate())


func _on_net_event(event: Dictionary) -> void:
	_net_events_this_frame += 1
	match String(event.get("type", "")):
		"notice":
			if event.has("name"):
				_login_notice_count += 1
				var announced := String(event["name"]).strip_edges()
				if _online and announced == _login_announced_name:
					pass # repeated #name is not a new login; no log/re-request
				else:
					_self_name = announced
					_login_announced_name = announced
					if not _online:
						# First login: drop the offline sample town so
						# only the received board is drawn.
						_clear_world()
						_obj_holders.clear()
						_roof_nodes.clear()
						_edge_nodes.clear()
						_slab_nodes.clear()
						_origin = Vector2i.ZERO
						_prev_chip_ids.clear()
						_board_sig = ""
					_online = true
					_refresh_title_overlay()
					_connect_panel.visible = false
					_status_label.text = "%s @ %s" % [_self_name, _world_name]
					_connecting = false
					_chrome_visible = true
					_refresh_connection_chrome()
					_camera_focus_valid = false
					_reset_pet_trails()
					_sync_appraisal_context()
					_save_active_tab()
					_refresh_tab_bar()
					_bigmap_pending_since = Time.get_ticks_msec()
					_bigmap_attempts = 0
					_newmap_fell_back = false
					_bigmap_fell_back = false
					print("PHIA online: login ", _self_name)
			if event.has("mapset"):
				if _mapset != String(event["mapset"]):
					_mapset = String(event["mapset"])
					_board_sig = ""
					_reapply_last_map()
			if event.has("mapsetDefine"):
				var def: Array = event["mapsetDefine"]
				if String(_mapset_defines.get(int(def[0]), "")) != String(def[1]):
					_mapset_defines[int(def[0])] = String(def[1])
					_board_sig = ""
					_reapply_last_map()
			if event.has("world"):
				_world_name = String(event["world"])
				_status_label.text = "%s @ %s / %s" % [
					_self_name, _world_name, _area_name]
				_refresh_connection_chrome()
			if event.has("area"):
				_area_name = String(event["area"])
				_status_label.text = "%s @ %s / %s" % [
					_self_name, _world_name, _area_name]
				_sync_appraisal_context()
		"map":
			if not _online and _connecting:
				# World Mediation (7-cell) may send the board
				# without a fresh #name login notice after a
				# gate transfer.  A received board means we are
				# in the world: go online, or keys/mouse stay
				# dead and the chrome shows disconnected
				# (2026-12-23 report).
				_online = true
				_connecting = false
				_chrome_visible = true
				_connect_panel.visible = false
				_refresh_title_overlay()
				_refresh_connection_chrome()
				_bigmap_pending_since = Time.get_ticks_msec()
				_bigmap_attempts = 0
			# Latest board only, applied once per frame in
			# _process: a gate transfer sends 7x7, then the
			# 11x11/21x15 upgrade boards back to back, and
			# rebuilding every intermediate board inside the
			# receive loop froze the client (2026-12-25).
			_pending_map = event
		"jobSelf":
			_self_job = String(event.get("job", ""))
			_self_sex = String(event.get("sex", ""))
			_update_status_bars()
		"jobChr":
			_jobs_by_chr[String(event.get("chr", ""))] = {
				"job": String(event.get("job", "")),
				"sex": String(event.get("sex", ""))}
		"message":
			var _msg := String(event.get("text", ""))
			if _msg.begins_with("#ex-job"):
				# #ex-job self "<job>" "<sex>"
				var quoted: Array = []
				var qre := RegEx.new()
				qre.compile("\"([^\"]*)\"")
				for m in qre.search_all(_msg):
					quoted.append(m.get_string(1))
				if _msg.begins_with("#ex-job self") and quoted.size() >= 2:
					_self_job = String(quoted[0])
					_self_sex = String(quoted[1])
				_update_status_bars()
			else:
				_log(_msg, true)
			_combat_fx_from_log(String(event.get("text", "")))
		"user":
			var found_user := false
			for u_v in _users:
				if String((u_v as Dictionary).get("name", "")) == String(event.get("name", "")):
					(u_v as Dictionary)["no"] = int(event.get("no", 0))
					found_user = true
			if not found_user:
				_users.append({"name": String(event.get("name", "")), "no": int(event.get("no", 0))})
			# priv first-open: recipients were rebuilt before the
			# #ulist reply arrived, so the list stayed empty
			# (same bug NeoPHI had).  Refresh the open window
			# as each user entry lands.
			if _priv_window != null and _priv_window.visible:
				var pusers: Array = []
				for pu_v in _users:
					var pu: Dictionary = pu_v
					pusers.append({"name": String(pu.get("name", "")),
						"key": str(int(pu.get("no", 0)))})
				_priv_window.rebuild_recipients(pusers, _self_name)
		"mode":
			if event.has("more"):
				_in_more = bool(event.get("more", false))
		"edit":
			_on_edit_event(String(event.get("mode", "")))
		"list":
			var lines: Array = event.get("lines", [])
			for line_v in lines:
				_log(String(line_v), true)
			if not lines.is_empty():
				if _suppress_lists > 0:
					_suppress_lists -= 1
				else:
					_show_list_panel(lines)
		"transferConfirm":
			var dlg := ConfirmationDialog.new()
			dlg.dialog_text = "別のホスト %s:%d へ世界移動しますか？" % [
				String(event.get("host", "")), int(event.get("port", 0))]
			dlg.confirmed.connect(func() -> void:
				if _net != null:
					_net.answer_transfer(true))
			dlg.canceled.connect(func() -> void:
				if _net != null:
					_net.answer_transfer(false))
			_apply_tool_window_theme(dlg)
			_ui_layer.add_child(dlg)
			dlg.popup_centered()
		"transferDone":
			_bgm_busy_until = Time.get_ticks_msec() + BGM_SETTLE_MSEC
			_online = false
			_connecting = true
			_login_announced_name = ""
			_bigmap_attempts = 0
			_bigmap_pending_since = 0
			_newmap_fell_back = false
			_bigmap_fell_back = false
			_held_moves.clear()
			if _chat_edit != null and _chat_edit.has_focus():
				_chat_edit.release_focus()
			_camera_focus_valid = false
			_reset_pet_trails()
			_refresh_connection_chrome()
			_board_sig = ""
			_pending_map = {}
			_reapply_pending = false
			if not _tabs.is_empty():
				# The old world's board must not be repainted
				# by the new world's sheet defines.
				(_tabs[_active_tab] as Dictionary)["last_map"] = {}
			_clear_board_holders()
			_host_edit.text = String(event.get("host", _host_edit.text))
			_port_edit.text = str(int(event.get("port", 0)))
			_automap_cells.clear()
		"registered":
			_on_registered(String(event.get("id", "")))
		"bgm":
			_bgm_area = String(event.get("name", ""))
			_refresh_bgm()
		"bgmSpeed":
			_bgm_speed = int(event.get("speed", 100))
			if _bgm_player != null:
				_bgm_player.pitch_scale = clampf(float(_bgm_speed) / 100.0, 0.1, 4.0)
		"dispMagic":
			_apply_disp_magic(event)
		"fx":
			if String(event.get("kind", "")) != "tod":
				_apply_fx(event)
			if String(event.get("kind", "")) == "tod":
				_tod_mode = String(event.get("mode", "off"))
				_tod_sec = int(event.get("sec", _tod_sec))
				_tod_phase = String(event.get("phase", _tod_phase))
				_tod_anchor_msec = Time.get_ticks_msec()
				_tod_fade_ms = int(event.get("fade_ms", 0))
				_tod_flow = event.duplicate() if _tod_mode == "flow" else {}
		"eagleEye":
			_apply_eagle(event)
		"pet":
			_apply_pet(event)
		"status":
			_apply_status(String(event.get("text", "")))
		"cond":
			_cond_text = String(event.get("text", ""))
			_apply_cond(_cond_text)
		"mapSizeReply":
			var reply := int(event.get("size", 0))
			_map_reply_count += 1
			print("PHIA online: map size reply ", reply, " count=", _map_reply_count)
			if reply == _last_map_reply:
				return
			_last_map_reply = reply
			_debug_log("map size reply %d count=%d login_notices=%d m315_frames=%d" % [reply, _map_reply_count, _login_notice_count, _m315_frame_count])
			# No user notice for map size (NeoPHI shows none; the
			# 7x7 follow / 11x11 fallback is internal state).
			# NeoPHI reply handling: 315 answered 121 = new map
			# unsupported here, fall back at once; 315 answered
			# 57 = ask 121; 121 answered 57 = 11x11 unsupported.
			if _net != null:
				if reply == _net.map_size:
					_bigmap_watch_since = 0
				elif _net.map_size == 315 and reply == 121:
					_newmap_fell_back = true
					_net.map_size = 121
					_bigmap_attempts = 0
					_bigmap_watch_since = 0
				elif _net.map_size == 315 and reply == 57:
					_newmap_fell_back = true
					_bigmap_attempts = 1
					_bigmap_watch_since = Time.get_ticks_msec()
					_net.send_line("#ex-map size=121")
				elif _net.map_size == 121 and reply == 57:
					_bigmap_fell_back = true
					_net.map_size = 57
					_bigmap_attempts = 0
					_bigmap_watch_since = 0
				elif reply in [57, 121, 315]:
					_net.map_size = reply
					_bigmap_watch_since = 0


func _mapset_style(sheet: String) -> Dictionary:
	# Mapset sheet name -> board style + chip_parts mapset key.
	# The sheet design is followed per mapset (2026-12-22 rule):
	# palette sampling and per-sheet variants key off the sheet.
	var low := sheet.to_lower()
	# Pinned classification for sheets in real use whose names do
	# not carry the keyword (inventory 2026-12-22).
	var pinned: Dictionary = {
		"cemetery": "dungeon", "ruin": "dungeon", "kb_ruin": "dungeon",
		"volcano": "dungeon", "primordial": "dungeon",
		"nature": "field", "autumn": "field", "vivid": "field",
		"sakura_m": "field", "field": "field",
		"mansion": "town", "library_m": "town", "modern": "town",
		"residence": "town", "saloon": "town", "townmap": "town",
		"town_night": "town", "town_gray": "town", "basic": "town",
		"default": "town", "base": "town", "stairs_heaven": "town",
		"2syoku": "town",
	}
	if pinned.has(low):
		var st := String(pinned[low])
		return {"style": st, "mapset": {"town": "RealTown",
			"dungeon": "RealDungeon", "field": "RealField"}[st]}
	if "snow" in low:
		return {"style": "field", "mapset": "RealFieldSnow"}
	if "desert" in low or "sand" in low:
		return {"style": "field", "mapset": "RealFieldSand"}
	if "field" in low:
		return {"style": "field", "mapset": "RealField"}
	for key in ["dun", "cave", "galley", "prison", "graveyard",
			"gloomy", "darkness", "castle", "primordial", "abyss"]:
		if key in low:
			return {"style": "dungeon", "mapset": "RealDungeon"}
	return {"style": "town", "mapset": "RealTown"}


func _chip_wall_design(img: Image, idx: int, sheet_low: String) -> String:
	# Wall face design of one chip (7 brick wall / 8 metal wall),
	# judged from the chip's own pixels in every sheet, not from
	# the base sheet: Astral01 walls are plain peach / plain
	# grey speckle, Mansion is wood, cyber is a dark circuit
	# panel, Field is foliage, Galley is stripes.  Building
	# every wall as grey brick courses matched none of those
	# (2026-12-23 live report, BMP/model side by side).
	# Viewed special sheets first (whole-sheet contact check).
	var special := {
		"mansion": "plank", "library_m": "plank", "residence": "plank",
		"ship": "plank", "shiro": "plank", "yu_rei": "plank",
		"sandland": "stripes", "galley": "plank_h",
		"library": "shelf", "tile_roofed": "tile",
		"cyber": "panel", "universe01": "panel", "universe02": "panel",
		"invadership01": "panel", "invadership02": "panel",
		"spaceship01": "panel", "spaceship02": "panel",
		"spaceship03": "panel",
	}
	if special.has(sheet_low) and idx in [7, 8]:
		return String(special[sheet_low])
	if sheet_low == "gehenna" and idx in [0, 1, 2]:
		# Gehenna ground viewed: skulls embedded in dark earth.
		return "skull_ground"
	if sheet_low in ["shiro", "shiro2"] and idx in [0, 1, 4]:
		# Shiro (Japanese castle) viewed: the floor is tatami.
		return "tatami"
	if sheet_low in ["shiro", "shiro2"] and idx == 8:
		return "shoji"
	if sheet_low in ["library", "library_m", "mansion", "residence"] and idx in [0, 1, 2]:
		# Library/mansion viewed: wood plank floor.
		return "plank"
	if sheet_low in ["galley", "ship"] and idx in [0, 1, 2]:
		# Galley viewed: a wooden ship -- floor and walls are
		# all wood planking, not dirt / brick (2026-12-23).
		return "plank"
	if sheet_low == "desolate" and idx == 0:
		# Desolate chip 0 viewed: cracked dry wasteland earth.
		return "cracked"
	if sheet_low == "desolate" and idx in [7, 8]:
		# Desolate walls viewed: cracked ruined masonry.
		return "cracked_wall"
	if sheet_low == "castle" and idx == 0:
		# Castle chip 0 viewed: a diamond-pattern stone paving
		# (light diamond, dark diagonal outline, darker corner
		# triangles), not plain dirt (2026-12-23 live report).
		return "diamond"
	if sheet_low == "2syoku" and idx in [0, 1, 2, 5]:
		# Default in black and white: space / grass / flower /
		# plate are dotted plain ground, not brick paving
		# (2026-12-23 live report: the floor read as brick,
		# but it is ordinary dirt ground).
		return "plain"
	var cx := (idx % 16) * 32
	var cy := (idx / 16) * 48
	var lum_grid: Array = []
	var px: Array = []
	for yy in 48:
		var row: Array = []
		for xx in 32:
			if img.get_pixel(cx + xx + 512, cy + yy).r > 0.5:
				var c := img.get_pixel(cx + xx, cy + yy)
				row.append(c.get_luminance())
				px.append(c)
			else:
				row.append(-1.0)
		lum_grid.append(row)
	if px.is_empty():
		return "plain"
	var mean := 0.0
	var mean_col := Color(0, 0, 0)
	for c_v in px:
		mean += (c_v as Color).get_luminance()
		mean_col += c_v
	mean /= float(px.size())
	mean_col /= float(px.size())
	var var_sum := 0.0
	for c_v in px:
		var d := (c_v as Color).get_luminance() - mean
		var_sum += d * d
	var sd := sqrt(var_sum / float(px.size()))
	# Body rows: rows mostly covered, first 32 of them (the
	# visible chip; below that is the hidden strip).
	var rows: Array = []
	for yy in 48:
		var covered := 0
		for xx in 32:
			if float(lum_grid[yy][xx]) >= 0.0:
				covered += 1
		if covered > 24:
			rows.append(yy)
	if rows.size() > 32:
		rows = rows.slice(0, 32)
	if rows.is_empty():
		return "plain"
	var row_mean: Array = []
	for yy_v in rows:
		var yy := int(yy_v)
		var sum := 0.0
		var n := 0
		for xx in 32:
			if float(lum_grid[yy][xx]) >= 0.0:
				sum += float(lum_grid[yy][xx])
				n += 1
		row_mean.append(sum / float(maxi(n, 1)))
	var col_mean: Array = []
	for xx in 32:
		var sum := 0.0
		var n := 0
		for yy_v in rows:
			var yy := int(yy_v)
			if float(lum_grid[yy][xx]) >= 0.0:
				sum += float(lum_grid[yy][xx])
				n += 1
		col_mean.append(sum / float(maxi(n, 1)))
	var sorted_rows := row_mean.duplicate()
	sorted_rows.sort()
	var med_row := float(sorted_rows[sorted_rows.size() / 2])
	var sorted_cols := col_mean.duplicate()
	sorted_cols.sort()
	var med_col := float(sorted_cols[sorted_cols.size() / 2])
	var dark_rows := 0
	for v in row_mean:
		if float(v) < med_row - 0.07:
			dark_rows += 1
	var dark_cols := 0
	for v in col_mean:
		if float(v) < med_col - 0.07:
			dark_cols += 1
	var he := 0
	var ve := 0
	var n_px := 0
	for ri in rows.size():
		var yy := int(rows[ri])
		for xx in 32:
			var lv := float(lum_grid[yy][xx])
			if lv < 0.0:
				continue
			n_px += 1
			if xx < 31 and float(lum_grid[yy][xx + 1]) >= 0.0 \
					and absf(lv - float(lum_grid[yy][xx + 1])) > 0.16:
				ve += 1
			if ri + 1 < rows.size():
				var ny := int(rows[ri + 1])
				if float(lum_grid[ny][xx]) >= 0.0 \
						and absf(lv - float(lum_grid[ny][xx])) > 0.16:
					he += 1
	var he_r := float(he) / float(maxi(n_px, 1))
	var ve_r := float(ve) / float(maxi(n_px, 1))
	# Sparse dark speckle on a bright ground (dirt / snow
	# dots) is plain ground: the dot rows are not mortar
	# lines, however many rows contain a dot.
	var dark_px := 0
	for c_v in px:
		if (c_v as Color).get_luminance() < 0.35:
			dark_px += 1
	if mean > 0.75 and float(dark_px) / float(maxi(px.size(), 1)) < 0.15:
		return "plain"
	if mean_col.g > mean_col.r + 0.08 and mean_col.g > mean_col.b + 0.08 \
			and he_r > 0.10:
		return "foliage"
	if sd < 0.09 and he_r < 0.08 and ve_r < 0.08:
		return "plain"
	if dark_cols >= 4 and ve_r > he_r * 1.4:
		return "plank"
	if dark_rows >= 3 and dark_cols >= 3 and dark_rows <= 6:
		return "tile"
	if dark_rows >= 6:
		return "brick"
	if dark_rows >= 3:
		return "block"
	if sd < 0.14:
		return "plain"
	return "block"


func _all_chip_designs(img: Image, sheet_low: String) -> Array:
	var out: Array = []
	for idx in 32:
		out.append(_chip_wall_design(img, idx, sheet_low))
	return out


func _sample_palette(sheet: String) -> Dictionary:
	# Representative colours from the runtime chip BMP, when the
	# user's graphics folder has it. The BMP is read, never bundled
	# or pasted; only colours are extracted (same as convert_crop).
	# Every one of the 32 sheet chips is sampled (sheet0..sheet31)
	# plus a sheet design profile, so a sheet that is not the base
	# design (2syoku black-and-white, cyber dark panels with
	# blue/red orbs, grey, night, vivid...) is replaced following
	# its own chips instead of the base sheet's colours.
	if sheet == "":
		return {}
	if _palette_cache.has(sheet):
		return _palette_cache[sheet]
	if sheet.to_lower() == "2syoku":
		# 2syoku = default monochromed (2026-12-23 user
		# instruction): same chips, same designs, colours
		# reduced to luminance.  Sampling the 2syoku BMP
		# itself made its white dirt read as snow and its
		# dotted ground as brick paving.
		var def_pal := _sample_palette("default")
		if not def_pal.is_empty():
			var mono_pal: Dictionary = def_pal.duplicate(true)
			for key in mono_pal:
				var entry_v: Variant = mono_pal[key]
				if entry_v is Dictionary:
					var entry: Dictionary = entry_v
					for ckey in ["base", "dark", "light", "accent"]:
						var arr: Array = entry.get(ckey, [])
						if arr.size() >= 3:
							var lum := Color(float(arr[0]), float(arr[1]),
								float(arr[2])).get_luminance()
							entry[ckey] = [lum, lum, lum]
					mono_pal[key] = entry
			var prof: Dictionary = mono_pal.get("_sheet", {})
			prof["mono"] = true
			prof["panel"] = false
			mono_pal["_sheet"] = prof
			_palette_cache[sheet] = mono_pal
			return mono_pal
	var pal := {}
	# Chip sheet lookup must not stop at a same-named character
	# graphic (shiro.bmp exists as both a chip sheet and a
	# character): scan candidates, prefer chip folders, and
	# require the 1024-wide chip-sheet shape.
	var path := ""
	# Same chip-folder-first order as before, but through the
	# shared filename index instead of listing every folder
	# for every new sheet a gate transfer brings in.
	var cand_paths: Array = []
	for entry_v in _graphic_paths(sheet):
		var cand := String((entry_v as Array)[1])
		if "chip" in cand.get_base_dir().get_file().to_lower():
			cand_paths.push_front(cand)
		else:
			cand_paths.append(cand)
	for cand_v in cand_paths:
		var cand := String(cand_v)
		var probe := Image.new()
		if probe.load(cand) == OK and probe.get_width() >= 1024:
			path = cand
			break
	if path == "":
		path = _find_graphic(sheet)
	if path != "":
		var img := Image.new()
		if img.load(path) == OK and img.get_width() >= 1024:
			var sheet_px: Array = []
			for idx in 32:
				var cx := (idx % 16) * 32
				var cy := (idx / 16) * 48
				var px: Array = []
				var counts := {}
				var min_x := 32
				var max_x := -1
				for yy in range(cy, cy + 48):
					for xx in range(cx, cx + 32):
						if img.get_pixel(xx + 512, yy).r > 0.5:
							min_x = mini(min_x, xx - cx)
							max_x = maxi(max_x, xx - cx)
							var c := img.get_pixel(xx, yy)
							px.append(c)
							sheet_px.append(c)
							var k := c.to_html()
							counts[k] = int(counts.get(k, 0)) + 1
				if px.is_empty():
					continue
				var sorted_px := px.duplicate()
				sorted_px.sort_custom(func(a: Color, b: Color) -> bool:
					return a.get_luminance() < b.get_luminance())
				# Base is the chip's mean colour (its overall tone
				# side by side with the BMP); the luminance-median
				# pixel landed on mortar, outline or highlight and
				# shifted the hue.  Dark/light keep the base hue,
				# scaled by the chip's own luminance spread, instead
				# of picking extreme pixels of another colour.
				var mean_col := Color(0, 0, 0)
				for c_v in px:
					mean_col += c_v
				mean_col /= float(px.size())
				var lum_at := func(frac: float) -> float:
					var c: Color = sorted_px[clampi(
						int(sorted_px.size() * frac), 0, sorted_px.size() - 1)]
					return c.get_luminance()
				var mean_lum := maxf(mean_col.get_luminance(), 0.02)
				var dark_f := clampf(float(lum_at.call(0.18)) / mean_lum, 0.45, 0.85)
				var light_f := clampf(float(lum_at.call(0.82)) / mean_lum, 1.08, 1.45)
				var scaled := func(f: float) -> Array:
					return [minf(mean_col.r * f, 1.0),
						minf(mean_col.g * f, 1.0), minf(mean_col.b * f, 1.0)]
				# Accent: the most saturated colour that actually
				# covers part of the chip (door orbs, circle glow).
				var accent := [0.5, 0.5, 0.5]
				var accent_score := -1.0
				for k in counts:
					var c := Color.html(String(k))
					var score := c.s * minf(float(counts[k]), 220.0)
					if c.v > 0.18 and score > accent_score:
						accent_score = score
						accent = [c.r, c.g, c.b]
				pal["sheet%d" % idx] = {"base": [mean_col.r, mean_col.g, mean_col.b],
					"dark": scaled.call(dark_f), "light": scaled.call(light_f),
					"accent": accent,
					"cover": float(px.size()) / 1536.0,
					"bw": max_x - min_x + 1}
			# Category id -> sheet index (terrain byte chain).
			var chip_index := {0: 0, 17: 1, 18: 2, 13: 3, 15: 4, 16: 4,
				1: 5, 14: 6, 2: 7, 3: 8, 10: 9, 5: 10, 6: 11, 7: 12,
				4: 13, 19: 14, 20: 15, 22: 16, 28: 16, 27: 0, 31: 0,
				32: 17, 25: 31, 21: 0, 8: 8, 9: 7, 11: 0, 12: 0,
				23: 0, 24: 0, 26: 4, 29: 0, 30: 11}
			for cid in chip_index:
				var key := "sheet%d" % int(chip_index[cid])
				if pal.has(key):
					pal[str(cid)] = pal[key]
			if pal.has("17"):
				pal["ground"] = pal["17"]
			# Rail-fence colour from chip 9 itself.  That chip is
			# a framed fence (white/light rails and posts on
			# default) with plain ground showing through the
			# openings, so the chip mean mixes fence + ground
			# speckle and read as a green/white shelf
			# (2026-12-23 live report).  Exclude colours close
			# to chip 0's ground (base and speckle accent),
			# cluster the rest, and take the cluster that covers
			# the frame: count weighted toward lighter colours,
			# so the pale frame wins over its dark outline while
			# a black frame (2syoku, ground white) still wins
			# over the excluded ground.  Accent keeps the most
			# common dark cluster as the outline/shadow colour.
			var gbase_arr: Array = (pal.get("sheet0", {}) as Dictionary).get("base", [0.8, 0.8, 0.6])
			var gacc_arr: Array = (pal.get("sheet0", {}) as Dictionary).get("accent", [0.5, 0.8, 0.3])
			var gbase := Color(float(gbase_arr[0]), float(gbase_arr[1]), float(gbase_arr[2]))
			var gacc := Color(float(gacc_arr[0]), float(gacc_arr[1]), float(gacc_arr[2]))
			var fclusters := {}
			for yy in 48:
				for xx in range(288, 320):
					if img.get_pixel(xx + 512, yy).r <= 0.5:
						continue
					var c := img.get_pixel(xx, yy)
					var dg := Vector3(c.r - gbase.r, c.g - gbase.g, c.b - gbase.b).length()
					var da := Vector3(c.r - gacc.r, c.g - gacc.g, c.b - gacc.b).length()
					if dg < 0.18 or da < 0.18:
						continue
					var q := Color(floorf(c.r * 8.0) / 8.0 + 0.0625,
						floorf(c.g * 8.0) / 8.0 + 0.0625,
						floorf(c.b * 8.0) / 8.0 + 0.0625)
					var qk := q.to_html()
					var ent: Dictionary = fclusters.get(qk, {"n": 0, "c": q})
					ent["n"] = int(ent["n"]) + 1
					fclusters[qk] = ent
			var fence_col := Color(0.92, 0.92, 0.90)
			var fence_score := -1.0
			var outline_col := Color(0.30, 0.30, 0.30)
			var outline_n := -1
			for qk in fclusters:
				var ent2: Dictionary = fclusters[qk]
				var qc: Color = ent2["c"]
				var score := float(ent2["n"]) * (0.35 + qc.get_luminance())
				if score > fence_score:
					fence_score = score
					fence_col = qc
				if qc.get_luminance() < 0.45 and int(ent2["n"]) > outline_n:
					outline_n = int(ent2["n"])
					outline_col = qc
			pal["fence"] = {"base": [fence_col.r, fence_col.g, fence_col.b],
				"dark": [outline_col.r, outline_col.g, outline_col.b],
				"light": [minf(fence_col.r * 1.06, 1.0),
					minf(fence_col.g * 1.06, 1.0), minf(fence_col.b * 1.06, 1.0)],
				"accent": [outline_col.r, outline_col.g, outline_col.b]}
			# Sheet design profile from the actual pixels.
			if not sheet_px.is_empty():
				var achromatic := 0
				var sats: Array = []
				var hue_bins := {}
				var hue_total := 0
				for c_v in sheet_px:
					var c: Color = c_v
					if maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b)) < 0.08:
						achromatic += 1
					if c.v > 0.16:
						sats.append(c.s)
						if c.s > 0.35:
							var bin := int(c.h * 12.0) % 12
							hue_bins[bin] = int(hue_bins.get(bin, 0)) + 1
							hue_total += 1
				sats.sort()
				var med_sat := float(sats[sats.size() / 2]) if not sats.is_empty() else 0.0
				var dom_bin := -1
				var dom_n := 0
				for bin in hue_bins:
					if int(hue_bins[bin]) > dom_n:
						dom_n = int(hue_bins[bin])
						dom_bin = int(bin)
				var wall_base: Array = (pal.get("sheet7", {}) as Dictionary).get("base", [0.5, 0.5, 0.5])
				var wall_col := Color(float(wall_base[0]), float(wall_base[1]), float(wall_base[2]))
				pal["_sheet"] = {
					"mono": float(achromatic) / float(sheet_px.size()) > 0.97,
					"sat_scale": clampf(med_sat / 0.32, 0.45, 1.15),
					"dom_hue": (float(dom_bin) + 0.5) / 12.0 if dom_bin >= 0 else -1.0,
					"dom_share": float(dom_n) / float(maxi(hue_total, 1)),
					# Dark saturated wall chip = panel/circuit wall
					# (cyber), not brick courses.
					"panel": wall_col.get_luminance() < 0.24 and wall_col.s > 0.30,
					# Wall face design per wall chip, from its pixels.
					"wall_design": _chip_wall_design(img, 7, sheet.to_lower()),
					"metal_design": _chip_wall_design(img, 8, sheet.to_lower()),
					"designs": _all_chip_designs(img, sheet.to_lower()),
				}
	if sheet.to_lower() == "darkness" and pal.has("_sheet"):
		# Shapes/designs are Base's; only the colours are
		# Darkness's own sampled dark blue.
		var base_prof: Dictionary = _sample_palette("Base").get("_sheet", {})
		if not base_prof.is_empty():
			var prof2: Dictionary = pal["_sheet"]
			prof2["designs"] = base_prof.get("designs", [])
			prof2["wall_design"] = base_prof.get("wall_design", "")
			prof2["metal_design"] = base_prof.get("metal_design", "")
			prof2["mono"] = false
			prof2["panel"] = false
			pal["_sheet"] = prof2
	_palette_cache[sheet] = pal
	return pal


func _clear_world() -> void:
	# Keep the non-world service nodes: audio players and HTTP
	# requests are direct children too, and freeing them here
	# left freed references that crashed on reconnect
	# (2026-12-23 live report: disconnect -> reconnect fell).
	var keep: Array = [_camera, _env_node, _sun, _fill, _ui_layer,
		_bgm_player, _image_http, _http, _update_http,
		# Tool windows are direct children too.  Freeing them
		# on login / tab switch left dangling references in
		# every _show_* helper (only == null was checked, and
		# a visible check on a freed window is a script
		# error); they are not world state, so keep them.
		_eagle_window, _sound_window, _priv_window,
		_medit_window, _detect_list_window,
		_analyze_list_window, _unew_window, _chip_window,
		_chara_window, _about_dialog, _file_dialog]
	keep.append_array(_se_players)
	for child in get_children().duplicate():
		if child in keep:
			continue
		(child as Node).free()
	_water_nodes.clear()
	_walk_actors.clear()
	_zzz_frames.clear()
	_actor_nodes.clear()
	_player_root = null
	_alpha_mats.clear()
	_cell_holders.clear()
	_vis_fades.clear()
	_obj_holders.clear()
	_roof_nodes.clear()
	_edge_nodes.clear()
	_slab_nodes.clear()
	_fx_nodes.clear()
	_pets.clear()
	_door_metal_cache.clear()
	_clear_transient_overlays()
	_buildings.clear()
	_roof_panels_cache.clear()
	_lava_nodes.clear()
	_preview_root = null
	_last_actor_root = null
	_buff_auras.clear()
	_occl_alpha.clear()
	_board_sig = ""


func _apply_map(event: Dictionary) -> void:
	_repeat_on_map()
	if not _tabs.is_empty():
		(_tabs[_active_tab] as Dictionary)["last_map"] = event.duplicate()
	var w := int(event.get("w", 0))
	var h := int(event.get("h", 0))
	var cells: Array = event.get("cells", [])
	if w <= 0 or h <= 0 or cells.size() < w * h:
		return
	_map_w_now = w
	_map_h_now = h
	if w == 21 and h == 15:
		_m315_frame_count += 1
	# Signature over terrain + objects (not characters): rebuild
	# the board only when it actually changes.
	var sig := "%s|%dx%d|" % [_mapset, w, h]
	# Position is part of the signature: stepping through
	# uniform terrain (sky, water, plain floor) leaves every
	# cell identical, and skipping the rebuild then also
	# skipped the origin/scroll update, so the board froze
	# and then lurched by the accumulated steps.
	if event.has("pos"):
		var pp: Dictionary = event["pos"]
		sig += "pos%d,%d|" % [int(pp.get("x", 0)), int(pp.get("y", 0))]
	if event.has("selfCell"):
		var sc2: Dictionary = event["selfCell"]
		sig += "self%d,%d|" % [int(sc2.get("x", 0)), int(sc2.get("y", 0))]
	var objects: Array = []
	var actors: Array = []
	for ch_v in event.get("chars", []):
		var ch: Dictionary = ch_v
		# Nothing standing on a sight-blocked ('?') cell is
		# drawn, even if a server still lists it: the cell
		# is out of sight, so its object/actor must be too.
		var cx := int(ch.get("x", -1))
		var cy := int(ch.get("y", -1))
		if cx >= 0 and cy >= 0 and cx < w and cy < h \
				and int((cells[cy * w + cx] as Dictionary).get(
					"chip", 0)) == 0x3F:
			continue
		if int(ch.get("layer", 12)) == 12:
			actors.append(ch)
		else:
			objects.append(ch)
	for i in w * h:
		var cell: Dictionary = cells[i]
		sig += "%d.%d.%d," % [int(cell.get("chip", 0)),
			int(cell.get("attr", 0)) & 0x7B, int(cell.get("height", 0))]
	for obj_v in objects:
		var o: Dictionary = obj_v
		sig += "|%d,%d,%s,%s,%s" % [int(o.get("x", 0)), int(o.get("y", 0)),
			String(o.get("gra", "")), String(o.get("dir", "")),
			_magnify_sig(o.get("magnify"))]
	if sig != _board_sig:
		_board_sig = sig
		var t0 := Time.get_ticks_usec()
		_rebuild_board(event, w, h, cells, objects)
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		_perf_rebuilds += 1
		_perf_rebuild_ms_sum += ms
		_perf_rebuild_ms_max = maxf(_perf_rebuild_ms_max, ms)
		_perf_rebuild_list.append(ms)
		if _perf_rebuild_list.size() > 600:
			_perf_rebuild_list = _perf_rebuild_list.slice(-600)
		if _pending_step_msec > 0:
			_latency_list.append(float(Time.get_ticks_msec() - _pending_step_msec))
			if _latency_list.size() > 600:
				_latency_list = _latency_list.slice(-600)
			_pending_step_msec = 0
	_record_automap(w, h, cells)
	_update_actors(event, actors)
	_update_camera_focus(w, h)
	var automap_key := "%s|%d" % [_last_self_abs, _automap_cells.size()]
	if _automap_enabled and automap_key != String(get_meta("automap_key", "")):
		set_meta("automap_key", automap_key)
		_automap_image_pending = true
	if Vector2i(w, h) != get_meta("layout_dims", Vector2i.ZERO):
		set_meta("layout_dims", Vector2i(w, h))
		_layout_neophi_chrome()
		# Board size changed (21x15 <-> 11x11 <-> 7x7): NeoPHI
		# treats this as an external size change and allows the
		# integer zoom to grow one step if the smaller board now
		# fits at a larger zoom; a larger board shrinks the zoom
		# immediately to the fitting step.
		_request_map_zoom_growth()
		_update_map_zoom(Vector2i(w, h))


func _update_camera_focus(w: int, h: int) -> void:
	if _player_cell.x < 0:
		return
	var self_abs := _origin + _player_cell
	var dims := Vector2i(w, h)
	var jumped := not _camera_focus_valid or dims != _last_board_dims or \
			_last_self_abs.distance_to(self_abs) > 2
	if jumped:
		# Login / transfer / stairs / jump / size change: centre.
		_camera_focus_abs = self_abs
		_camera_focus_valid = true
		_reset_pet_trails()
	elif w >= 21 and h >= 15:
		# New map: central 7x7 free range, axis-only follow.
		var d := self_abs - _camera_focus_abs
		if d.x > 3:
			_camera_focus_abs.x += d.x - 3
		elif d.x < -3:
			_camera_focus_abs.x += d.x + 3
		if d.y > 3:
			_camera_focus_abs.y += d.y - 3
		elif d.y < -3:
			_camera_focus_abs.y += d.y + 3
	else:
		_camera_focus_abs = self_abs
	_last_board_dims = dims
	_last_self_abs = self_abs
	var focus_cell := _camera_focus_abs - _origin
	_focus_target = _cell_pos(focus_cell.x, focus_cell.y) + Vector3(0, 0.55, 0)
	if jumped:
		# Never glide across a jump: the focus current position
		# may belong to the previous world/board.
		_focus = _focus_target


func _capture_into(holder: Node3D, before_count: int) -> void:
	# Move nodes added to self since child count `before_count`
	# under holder (new children append at the end), keeping their
	# local transforms (holder starts at the origin).
	var fresh: Array = []
	for i in range(before_count, get_child_count()):
		var child := get_child(i)
		if child != holder:
			fresh.append(child)
	for child in fresh:
		remove_child(child)
		holder.add_child(child)


func _prof_add(key: String, t0: int) -> int:
	var now := Time.get_ticks_usec()
	_prof[key] = float(_prof.get(key, 0.0)) + float(now - t0) / 1000.0
	return now


func _in_trailing_ring(abs_pos: Vector2i, w: int, h: int,
		ring: int) -> bool:
	# One ring of cells just outside the board: the trailing
	# side of a one-cell move.  Kept drawn until the move
	# finishes (user instruction 2026-12-24: the opposite
	# side must stay drawn until the one-cell move ends);
	# the navy mask clips it at rest, and the glide lag
	# reveals exactly this strip inside the mask.
	var rel := abs_pos - _origin
	# Outside the board only.  The old test also matched
	# every interior cell, so an object that vanished from
	# the board during a move (its cell turned '?' sight-
	# blocked) was kept as "trailing" and stayed visible
	# inside the sight-blocked area until a later rebuild
	# with no origin move (2026-12-26 live report:
	# objects sometimes visible out of sight).
	if rel.x >= 0 and rel.y >= 0 and rel.x < w and rel.y < h:
		return false
	return rel.x >= -ring and rel.y >= -ring \
		and rel.x < w + ring and rel.y < h + ring


func _rebuild_board(event: Dictionary, w: int, h: int, cells: Array,
		objects: Array) -> void:
	# Diff build: cells/objects are keyed by absolute coordinates
	# and reused while their signature (own chip + neighbours, for
	# walls/fences/grooves) is unchanged. One step east therefore
	# builds only the new column instead of the whole 11x11 board,
	# which is what makes the 60ms held-key repeat pace reachable.
	var _pt := Time.get_ticks_usec()
	if _prev_board_w > 0 and (w != _prev_board_w or h != _prev_board_h):
		# Board-size change (7x7/11x11/21x15): no fade across.
		_clear_vis_fades()
	var sheet := _mapset
	var cls := _mapset_style(sheet)
	var self_cell := Vector2i(w / 2, h / 2)
	if event.has("selfCell"):
		var sc: Dictionary = event["selfCell"]
		var scv := Vector2i(int(sc.get("x", self_cell.x)),
			int(sc.get("y", self_cell.y)))
		if scv.x >= 0 and scv.y >= 0 and scv.x < w and scv.y < h:
			self_cell = scv
	var pending_origin := _origin
	var has_pending_origin := false
	var origin_delta := Vector2i.ZERO
	_last_origin_delta = Vector2i.ZERO
	if event.has("pos"):
		var pos: Dictionary = event["pos"]
		pending_origin = Vector2i(int(pos.get("x", 0)),
			int(pos.get("y", 0))) - self_cell
		has_pending_origin = true
	var now_msec := Time.get_ticks_msec()
	if _last_board_msec > 0:
		var interval := float(now_msec - _last_board_msec) / 1000.0
		if interval > 0.0 and interval < 1.0:
			# EMA of the board arrival interval: one late or
			# early frame must not change the glide speed, and
			# the duration must not exceed the step interval
			# (20ms repeat with a 30ms floor glide fell behind
			# a third of a cell per step, so a long hold
			# skipped more and more, 2026-12-24 live report).
			_scroll_interval_ema = interval \
				if _scroll_interval_ema <= 0.0 else \
				_scroll_interval_ema * 0.65 + interval * 0.35
			_scroll_duration = clampf(_scroll_interval_ema,
				0.016, 0.17)
	_last_board_msec = now_msec
	var chip_ids: Array = []
	var chip_bytes: Array = []
	var cell_mapsets: Array = []
	var cell_palettes: Array = []
	var cell_sheets: Array = []
	var stairs_dirs: Array = []
	var heights: Array = []
	var circle_items: Array = []
	var edges: Array = []
	var overlays: Array = []  # {x,y,kind...} floor items + signboards
	for i in w * h:
		var cell: Dictionary = cells[i]
		var byte := int(cell.get("chip", 0x20))
		var attr := int(cell.get("attr", 0))
		# Transfer gate (T_TGATE): dd_m57 sends the single byte
		# '>' (chip 17, the magic circle); the classic pair "><"
		# never reaches this (chip, attr) frame, and attr is
		# area/roof/item/message bits, not '<'.  Gating on
		# attr & 0x3C made real gates stairs (2026-12-23 report).
		chip_ids.append(int(_BYTE_TO_CHIP_ID.get(byte, 0)))
		chip_bytes.append(byte)
		stairs_dirs.append("down" if byte == 0x3C else "")
		heights.append(int(cell.get("height", 0)))
		# attr lower 2 bits select the mapset slot (#mapset-define),
		# exactly as NeoPHI picks the chip sheet per cell.
		var slot := int(cell.get("slot", attr & 0x03))
		var cell_sheet := String(_mapset_defines.get(slot, sheet)).to_lower()
		if cell_sheet == "":
			cell_sheet = sheet
		cell_sheets.append(cell_sheet)
		cell_mapsets.append(String(_mapset_style(cell_sheet)["mapset"]))
		cell_palettes.append(_sample_palette(cell_sheet))
		# Item sprite number (attr & 0x70)>>4, Items.bmp order
		# viewed 2026-12-22: 1 coins, 2 sword, 3 armor,
		# 4 accessory, 5 blue gem, 6 pink gem, 7 tied sack.
		var item_no := (attr & 0x70) >> 4
		if byte == 0x3F:
			item_no = 0
		var item_kind: String = {1: "coin", 2: "sword", 3: "armor",
			4: "ring", 5: "gem", 6: "gem", 7: "sack"}.get(item_no, "")
		if byte in [0x78, 0x25] and item_no != 0:
			var it := {"name": "", "kind": item_kind}
			if item_no == 5:
				it["color"] = "#3a7bd5"
			elif item_no == 6:
				it["color"] = "#d55a7b"
			circle_items.append({"x": i % w, "y": i / w, "items": [it]})
		elif item_no != 0:
			overlays.append({"x": i % w, "y": i / w, "type": "item",
				"kind": item_kind, "no": item_no})
		if (attr & 0x08) != 0 and byte != 0x3F:
			# Board overlay (NeoPHI attr 0x08): soft chip 18 =
			# signpost with plaque, hard chip 20 = wall plaque
			# for @#H=[{|% cells. Both viewed in Default.bmp.
			overlays.append({"x": i % w, "y": i / w, "type": "board",
				"hard": byte in [0x40, 0x23, 0x48, 0x3D, 0x5B, 0x7B,
					0x7C, 0x25]})
		if int(cell.get("edge_r", 0)) != 0 or int(cell.get("edge_d", 0)) != 0:
			edges.append({"x": i % w, "y": i / w,
				"r": int(cell.get("edge_r", 0)),
				"d": int(cell.get("edge_d", 0))})
	if not has_pending_origin and _prev_chip_ids.size() == w * h \
			and _prev_board_w == w and _prev_board_h == h:
		# No absolute position from this server (7-cell worlds
		# and other old DMs do not answer ex-abspos): infer the
		# one-step scroll from board overlap.  Candidates are
		# the four cardinal steps plus no move; the old -2..2
		# search picked (-2,-2) on uniform terrain (first
		# 100% match) and jumped the origin diagonally.
		# The last move command breaks ties, as in NeoPHI.
		var hint := Vector2i.ZERO
		match _held_last_dir if _held_last_dir != "" else _last_step_dir:
			"E": hint = Vector2i(1, 0)
			"W": hint = Vector2i(-1, 0)
			"S": hint = Vector2i(0, 1)
			"N": hint = Vector2i(0, -1)
		var best := Vector2i.ZERO
		var best_score := -1
		for cand in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0),
				Vector2i(0, 1), Vector2i(0, -1)]:
			var score := 0
			var total := 0
			for y in h:
				for x in w:
					var px: int = x + cand.x
					var py: int = y + cand.y
					if px < 0 or py < 0 or px >= w or py >= h:
						continue
					total += 1
					if int(chip_ids[y * w + x]) == int(_prev_chip_ids[py * w + px]):
						score += 1
			if total <= 0:
				continue
			var pct := score * 100 / total
			# Tie-break: the hinted step wins; otherwise prefer
			# no move over an unhinted step (facing changes and
			# other people's moves must not slide the board).
			var bonus := 2 if cand == hint and cand != Vector2i.ZERO \
				else 1 if cand == Vector2i.ZERO else 0
			if pct + bonus > best_score:
				best_score = pct + bonus
				best = cand
		if best_score >= 70:
			pending_origin = _origin + best
			has_pending_origin = true
	if has_pending_origin and pending_origin != _origin:
		# Board holders jump instantly when the origin shifts;
		# shift the interpolated positions (camera focus,
		# actors, self visual) by the same amount, after first
		# completing the previous glide.  Completing first is
		# the NeoPHI form (scroll offset resets each board):
		# lag is bounded by one cell and can never accumulate
		# over a long hold.  This path now also runs for
		# inferred origins, which previously shifted only the
		# terrain and left the camera/self behind, so smooth
		# scroll was simply absent on 7-cell worlds.
		var delta_origin := pending_origin - _origin
		origin_delta = delta_origin
		_last_origin_delta = delta_origin
		var shift := Vector3(float(-delta_origin.x), 0,
			float(-delta_origin.y))
		if shift.length() > 4.0:
			# Transfer / jump to a far origin: drop the diff
			# holders and snap instead of gliding across.
			_clear_board_holders()
			_camera_focus_valid = false
			_focus = _focus_target
			_player_visual_valid = false
		elif _online:
			if _smooth_scroll:
				_focus = _focus_target
				if _player_visual_valid:
					_player_visual_pos = _player_pos
				for key in _actor_nodes:
					var entry0: Dictionary = _actor_nodes[key]
					var aroot0 := entry0.get("root") as Node3D
					if aroot0 != null and is_instance_valid(aroot0):
						aroot0.position = entry0["pos"]
			_focus += shift
			if _player_visual_valid:
				_player_visual_pos += shift
			if _player_root != null and is_instance_valid(_player_root):
				_player_root.position = _player_visual_pos \
					if _player_visual_valid else _player_root.position + shift
			for key in _actor_nodes:
				var aroot := (_actor_nodes[key] as Dictionary).get("root") as Node3D
				if aroot != null and is_instance_valid(aroot):
					aroot.position += shift
		_origin = pending_origin
	var board := {
		"mapset": cls["mapset"], "width": w, "height": h,
		"cells": chip_ids, "objects": [], "actors": [],
		"player": _self_name, "style": cls["style"],
		"chip_sheet": sheet + ".bmp" if sheet != "" else "",
		"palette": _sample_palette(sheet) if sheet != "" else {},
		"cell_mapsets": cell_mapsets, "cell_palettes": cell_palettes,
		"cell_sheets": cell_sheets, "stairs_dirs": stairs_dirs,
		"circle_items": circle_items, "heights": heights,
	}
	if _env_node == null or not is_instance_valid(_env_node):
		_build_environment(String(cls["style"]))
	if _chip_mapping_cache.is_empty():
		_chip_mapping_cache = _load_json("res://data/chip_parts.json")
	_setup_board(board, _chip_mapping_cache)
	# A gate (magic-circle object) standing on stairs terrain
	# read as plain stairs, hiding the gate (2026-12-23 report,
	# still unfixed after the object mapping was corrected).
	# The gate cell itself is flat plaza under the circle.
	if _object_table.is_empty():
		_object_table = _load_json("res://data/object_parts.json")
	_gate_cells.clear()
	for obj_v in objects:
		var go: Dictionary = obj_v
		var gdir := String(go.get("dir", "F")).substr(0, 1)
		var gvariant: String = {"N": "B", "E": "R", "S": "F", "W": "L"}.get(gdir, gdir)
		if String(_object_entry(String(go.get("gra", "")), gvariant).get("part", "")) == "magic_circle":
			var gx := int(go.get("x", -1))
			var gy := int(go.get("y", -1))
			if gx >= 0 and gy >= 0 and gx < w and gy < h:
				_gate_cells[gy * w + gx] = true
				if String(_part_grid[gy * w + gx]) in ["stairs", "stairs_down", "stairs_up"]:
					_part_grid[gy * w + gx] = "cobble"
	_pt = _prof_add("setup", _pt)
	# Slab: persistent, rebuilt when the board size changes.
	# It was created once and never resized, so after a 25x25
	# Eagle board (or 21x15) the 11x11 board sat on a huge
	# green-rimmed slab (2026-12-23 live report).  The base is
	# dark surroundings in every style: no green frame outside
	# the board, under transparent walls, or at the slab edge.
	if _slab_nodes.is_empty() or not is_instance_valid(_slab_nodes[0]) \
			or _slab_dims != Vector2i(w, h):
		for n in _slab_nodes:
			if is_instance_valid(n):
				(n as Node).free()
		_slab_nodes.clear()
		_slab_dims = Vector2i(w, h)
		_slab_nodes.append(_no_fade(_box(self, Vector3(0, -0.62, 0),
			Vector3(w - 0.04, 0.55, h - 0.04), Color.BLACK)))
	# Cells diff.
	var seen_cells := {}
	_water_nodes.clear()
	for y in h:
		for x in w:
			var abs_key := "%d,%d" % [_origin.x + x, _origin.y + y]
			seen_cells[abs_key] = true
			var sig := _cell_sig(chip_ids, w, h, x, y, heights, sheet)
			if _gate_cells.has(y * w + x):
				sig += "|gate"
			var entry: Dictionary = _cell_holders.get(abs_key, {})
			if not entry.is_empty() and String(entry.get("sig", "")) == sig \
					and is_instance_valid(entry.get("holder")):
				var holder := entry["holder"] as Node3D
				holder.position = _holder_offset(
					entry["built_origin"],
					entry.get("built_dims", Vector2i.ZERO))
				if entry.get("wall") != null and is_instance_valid(entry["wall"]):
					var bid: int = _cell_building[y * w + x]
					if bid >= 0:
						(_buildings[bid]["wall_nodes"] as Dictionary)[y * w + x] = entry["wall"]
				for wn in entry.get("water", []):
					if is_instance_valid(wn):
						_water_nodes.append(wn)
				entry["chip_byte"] = int(chip_bytes[y * w + x])
				if _vis_fades.has(abs_key):
					_vis_fade_apply(abs_key)
				_prof["reused_cells"] = float(_prof.get("reused_cells", 0.0)) + 1.0
				continue
			var old_holder: Node3D = null
			var old_built := _origin
			var old_built_dims := Vector2i(w, h)
			var prev_byte := -1
			if not entry.is_empty() and is_instance_valid(entry.get("holder")):
				old_holder = entry["holder"] as Node3D
				old_built = entry["built_origin"]
				old_built_dims = entry.get("built_dims",
					Vector2i(w, h))
				prev_byte = int(entry.get("chip_byte", -1))
			var holder := Node3D.new()
			add_child(holder)
			var before := get_child_count()
			var water_before := _water_nodes.size()
			_prof["built_cells"] = float(_prof.get("built_cells", 0.0)) + 1.0
			_build_cell(x, y, _chip_opts_grid[y * w + x])
			_capture_into(holder, before)
			var wall_node: Variant = null
			var bid2: int = _cell_building[y * w + x]
			if bid2 >= 0:
				wall_node = (_buildings[bid2]["wall_nodes"] as Dictionary).get(y * w + x)
			var new_byte := int(chip_bytes[y * w + x])
			_cell_holders[abs_key] = {"holder": holder, "sig": sig,
				"wall": wall_node, "built_origin": _origin,
				"built_dims": Vector2i(w, h),
				"chip_byte": new_byte,
				"water": _water_nodes.slice(water_before)}
			if old_holder != null:
				# Only the '?' (0x3F, out of view) boundary
				# fades.  Secret doors / deep water / barriers
				# never arrive as distinct bytes, so nothing
				# else is treated as black here.
				if prev_byte >= 0 and _online \
						and (prev_byte == 0x3F) != (new_byte == 0x3F):
					var existing: Dictionary = _vis_fades.get(abs_key, {})
					var black0 := float(existing.get("black",
						1.0 if prev_byte == 0x3F else 0.0))
					if not existing.is_empty() \
							and is_instance_valid(existing.get("other")) \
							and existing["other"] != old_holder:
						# Reversal mid-fade: collapse the older
						# layer, keep the current blackness and
						# fade back from there.
						(existing["other"] as Node).free()
					_vis_fades[abs_key] = {"black": black0,
						"target": 1.0 if new_byte == 0x3F else 0.0,
						"other": old_holder,
						"other_built_origin": old_built,
						"other_built_dims": old_built_dims}
					_vis_fade_apply(abs_key)
				else:
					old_holder.free()
					if _vis_fades.has(abs_key):
						# Chip changed without crossing '?'
						# mid-fade: the crossfade continues
						# onto the rebuilt holder.
						_vis_fade_apply(abs_key)
	var trail_ring := clampi(maxi(absi(origin_delta.x),
		absi(origin_delta.y)), 1, 2)
	for key in _cell_holders.keys():
		if not seen_cells.has(key):
			var entry: Dictionary = _cell_holders[key]
			var parts := String(key).split(",")
			# Trailing side of the move: do not erase yet.
			# The board rebuilds instantly to the new origin
			# while the camera still lags one cell behind, so
			# freeing the exiting column/row at rebuild time
			# left a black notch inside the mask on the side
			# opposite the movement for the whole glide
			# (2026-12-24 live video report).  Keep the ring
			# just outside the board; it is masked at rest,
			# reused if the player steps back, and freed
			# once it falls two cells out.
			if _smooth_scroll and origin_delta != Vector2i.ZERO \
					and parts.size() == 2 \
					and is_instance_valid(entry.get("holder")) \
					and _in_trailing_ring(Vector2i(int(parts[0]),
						int(parts[1])), w, h, trail_ring):
				(entry["holder"] as Node3D).position = \
					_holder_offset(entry["built_origin"],
						entry.get("built_dims", Vector2i.ZERO))
				continue
			if _vis_fades.has(key):
				var vf: Dictionary = _vis_fades[key]
				if is_instance_valid(vf.get("other")):
					(vf["other"] as Node).free()
				_vis_fades.erase(key)
			if is_instance_valid(entry.get("holder")):
				(entry["holder"] as Node3D).free()
			_cell_holders.erase(key)
	_pt = _prof_add("cells", _pt)
	# Roofs/eaves: reused while the building layout (absolute wall
	# cells + roof mode + sheet) is unchanged; only offset shifts.
	var roof_sig := "%s|%s|" % [sheet, _roof_mode]
	for b_v in _buildings:
		var walls: Dictionary = (b_v as Dictionary).get("walls", {})
		var keys: Array = walls.keys()
		keys.sort()
		for idx in keys:
			roof_sig += "%d,%d;" % [_origin.x + int(idx) % w,
				_origin.y + int(idx) / w]
		roof_sig += "|"
	if roof_sig == _roof_sig and not _roof_nodes.is_empty() \
			and is_instance_valid(_roof_nodes[0]):
		var off := _holder_offset(_roof_built_origin,
			_roof_built_dims)
		for n in _roof_nodes:
			if is_instance_valid(n) and (n as Node3D).position != off:
				(n as Node3D).position = off
		# _detect_buildings rebuilt _buildings with empty panels;
		# restore the panel node refs (same layout, same order).
		for i in mini(_buildings.size(), _roof_panels_cache.size()):
			(_buildings[i] as Dictionary)["panels"] = _roof_panels_cache[i]
	else:
		for n in _roof_nodes:
			if is_instance_valid(n):
				(n as Node).free()
		_roof_nodes.clear()
		var holder_r := Node3D.new()
		add_child(holder_r)
		var before_roof := get_child_count()
		_build_roofs()
		_capture_into(holder_r, before_roof)
		_roof_nodes.append(holder_r)
		_roof_sig = roof_sig
		set_meta("roof_dirty", "1")
		_roof_built_origin = _origin
		_roof_built_dims = Vector2i(w, h)
		_roof_panels_cache.clear()
		for b_v in _buildings:
			_roof_panels_cache.append((b_v as Dictionary).get("panels", []))
	_pt = _prof_add("roofs", _pt)
	# Objects diff (absolute key + graphic + direction).
	var seen_objs := {}
	if _object_table.is_empty():
		_object_table = _load_json("res://data/object_parts.json")
	for obj_v in objects:
		var o: Dictionary = obj_v
		var ox := int(o.get("x", 0))
		var oy := int(o.get("y", 0))
		var dir_letter := String(o.get("dir", "F"))
		if String(o.get("gigant", "")) in ["*", "B"]:
			dir_letter += "D"
		var ovar: String = {"N": "B", "E": "R", "S": "F", "W": "L"}.get(
			dir_letter.substr(0, 1), dir_letter.substr(0, 1))
		var key := "%d,%d,%s,%s,%d,%d,%s" % [_origin.x + ox, _origin.y + oy,
			String(o.get("gra", "")), dir_letter, int(o.get("default", 0)),
			1 if _kb_safe_context(String(o.get("gra", "")), ovar,
				String(o.get("name", ""))) else 0,
			_magnify_sig(o.get("magnify"))]
		seen_objs[key] = true
		var entry: Dictionary = _obj_holders.get(key, {})
		if not entry.is_empty() and is_instance_valid(entry.get("holder")):
			(entry["holder"] as Node3D).position = _holder_offset(
				entry["built_origin"],
				entry.get("built_dims", Vector2i.ZERO))
			continue
		var holder := Node3D.new()
		add_child(holder)
		var before := get_child_count()
		_build_object({"x": ox, "y": oy,
			"graphic": String(o.get("gra", "")), "dir": dir_letter,
			"gigant": String(o.get("gigant", "")),
			"default": int(o.get("default", 0)),
			"magnify": o.get("magnify"),
			"name": String(o.get("name", ""))})
		_capture_into(holder, before)
		var anchor := Node3D.new()
		anchor.position = _cell_pos(ox, oy)
		holder.add_child(anchor)
		_obj_holders[key] = {"holder": holder, "built_origin": _origin,
			"built_dims": Vector2i(w, h),
			"name": String(o.get("name", "")).strip_edges(),
			"gra": String(o.get("gra", "")),
			"default": int(o.get("default", 0)),
			"part": String(_object_entry(String(o.get("gra", "")),
				ovar).get("part", "")),
			"anchor": anchor}
	for key in _obj_holders.keys():
		if not seen_objs.has(key):
			var entry: Dictionary = _obj_holders[key]
			var parts := String(key).split(",")
			# Same trailing ring as cells: objects on the
			# exiting side stay until the move finishes.
			if _smooth_scroll and origin_delta != Vector2i.ZERO \
					and parts.size() >= 2 \
					and is_instance_valid(entry.get("holder")) \
					and _in_trailing_ring(Vector2i(int(parts[0]),
						int(parts[1])), w, h, trail_ring):
				(entry["holder"] as Node3D).position = \
					_holder_offset(entry["built_origin"],
						entry.get("built_dims", Vector2i.ZERO))
				continue
			if is_instance_valid(entry.get("holder")):
				(entry["holder"] as Node3D).free()
			_obj_holders.erase(key)
	_pt = _prof_add("objects", _pt)
	# Boundary strips: reused while the absolute edge set is same.
	var edge_sig := ""
	for e_v in edges:
		var e: Dictionary = e_v
		edge_sig += "%d,%d,%d,%d;" % [_origin.x + int(e["x"]),
			_origin.y + int(e["y"]), int(e["r"]), int(e["d"])]
	if edge_sig == _edge_sig and not _edge_nodes.is_empty() \
			and is_instance_valid(_edge_nodes[0]):
		var eoff := _holder_offset(_edge_built_origin,
			_edge_built_dims)
		for n in _edge_nodes:
			if is_instance_valid(n):
				(n as Node3D).position = eoff
	else:
		for n in _edge_nodes:
			if is_instance_valid(n):
				(n as Node).free()
		_edge_nodes.clear()
		var holder_e := Node3D.new()
		add_child(holder_e)
		var before_edge := get_child_count()
		_build_edges(edges)
		_capture_into(holder_e, before_edge)
		_edge_nodes.append(holder_e)
		_edge_sig = edge_sig
		_edge_built_origin = _origin
		_edge_built_dims = Vector2i(w, h)
	_build_overlays(overlays)
	if String(get_meta("roof_dirty", "")) == "1":
		set_meta("roof_dirty", "")
		if not _fast_mode:
			_update_roofs(10.0)
	_pt = _prof_add("edges", _pt)
	_prev_chip_ids = chip_ids.duplicate()
	_prev_board_w = w
	_prev_board_h = h


func _cell_sig(chip_ids: Array, w: int, h: int, x: int, y: int,
		heights: Array, sheet: String) -> String:
	var cidx := y * w + x
	var cell_sheet := sheet
	if cidx < _cell_sheet_grid.size() and String(_cell_sheet_grid[cidx]) != "":
		cell_sheet = String(_cell_sheet_grid[cidx])
	var sdir := String(_stairs_dir_grid[cidx]) if cidx < _stairs_dir_grid.size() else ""
	var sig := "%s|%d|%d|%s" % [cell_sheet, int(chip_ids[cidx]),
		int(heights[cidx]), sdir]
	# Neighbour chips only matter to cells whose model connects
	# to or blends with neighbours.  Including them for every
	# cell rebuilt three columns per step instead of one.
	var part := String(_part_grid[cidx]) if cidx < _part_grid.size() else ""
	var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1),
		Vector2i(0, -1)] if part in ["wall", "metal_wall", "door",
		"locked_door", "secret_door_metal", "secret_door_brick",
		"door_open", "window_wall", "rock", "rock_wall", "cliff",
		"fence", "rail_fence", "chain_fence", "bars", "glass_wall",
		"plate", "water", "deep_water", "bridge", "hedge",
		"invisible"] else []
	if part == "invisible":
		sig += "|void:" + _void_style
	if part == "invisible" or part in NATURAL_PARTS:
		# The black sheet and the natural terrain both follow the
		# height field, which changes when neighbours appear /
		# vanish; a reused holder would keep the old surface and
		# step against its neighbours (the black-band report).
		sig += "|h%d" % int(round(_terrain_h_at(x, y) * 50.0))
	for d in dirs:
		var nx: int = x + d.x
		var ny: int = y + d.y
		sig += ",%d" % (int(chip_ids[ny * w + nx])
			if nx >= 0 and ny >= 0 and nx < w and ny < h else -1)
	if int(chip_ids[cidx]) in [4, 5, 6, 7]:
		# Door/window material scans up to 4 cells along the axes;
		# the holder signature must too, or a door first built at
		# the board edge (wall material off-board) stays brick in
		# an iron wall forever (2026-12-23 Colosseum report).
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			for step in range(2, 5):
				var nx2: int = x + d.x * step
				var ny2: int = y + d.y * step
				sig += ";%d" % (int(chip_ids[ny2 * w + nx2])
					if nx2 >= 0 and ny2 >= 0 and nx2 < w and ny2 < h else -1)
	return sig


func _build_overlays(overlays: Array) -> void:
	# Floor items at NeoPHI Items.bmp proportions (sprite bbox
	# 12-29px of a 32px cell; 0.80 scale, not enlarged).
	# Floor items and signboards, reused while the absolute set
	# is unchanged (same holder-offset trick as edges/roofs).
	var sig := ""
	_board_cells.clear()
	for o_v in overlays:
		var o: Dictionary = o_v
		if String(o["type"]) == "board":
			_board_cells["%d,%d" % [_origin.x + int(o["x"]),
				_origin.y + int(o["y"])]] = true
		sig += "%d,%d,%s,%s,%s;" % [_origin.x + int(o["x"]),
			_origin.y + int(o["y"]), String(o["type"]),
			String(o.get("kind", "")), str(o.get("hard", ""))]
	if sig == _overlay_sig and not _overlay_nodes.is_empty() \
			and is_instance_valid(_overlay_nodes[0]):
		(_overlay_nodes[0] as Node3D).position = _holder_offset(
			_overlay_built_origin, _overlay_built_dims)
		return
	for n in _overlay_nodes:
		if is_instance_valid(n):
			(n as Node).free()
	_overlay_nodes.clear()
	var holder := Node3D.new()
	add_child(holder)
	for o_v in overlays:
		var o: Dictionary = o_v
		var p := _cell_pos(int(o["x"]), int(o["y"]))
		p.y += _terrain_h_at(int(o["x"]), int(o["y"]))  # ground items sit on the actual relief, never float
		if String(o["type"]) == "item":
			var ih := Node3D.new()
			ih.position = p + Vector3(0, -0.30, 0)
			ih.scale = Vector3.ONE * 0.80
			holder.add_child(ih)
			var it := {"name": "", "kind": String(o["kind"])}
			if int(o.get("no", 0)) == 5:
				it["color"] = "#3a7bd5"
			elif int(o.get("no", 0)) == 6:
				it["color"] = "#d55a7b"
			_circle_item(ih, it)
		else:
			_signboard(holder, p, bool(o.get("hard", false)))
	_overlay_nodes.append(holder)
	_overlay_sig = sig
	_overlay_built_origin = _origin
	_overlay_built_dims = Vector2i(_map_w, _map_h)


func _signboard(parent: Node3D, p: Vector3, hard: bool) -> void:
	# Board overlay as viewed in the chip sheet: soft = wooden
	# post with a white plaque and text lines; hard = plaque
	# mounted flat (on a wall face). Plaque faces south, the
	# readable side in the original.
	var wood := Color(0.55, 0.40, 0.24)
	var wood_dark := Color(0.42, 0.30, 0.17)
	var paper := Color(0.94, 0.92, 0.86)
	var ink := Color(0.35, 0.33, 0.30)
	var h := Node3D.new()
	h.position = p
	h.scale = Vector3.ONE * 0.82
	parent.add_child(h)
	if hard:
		_box(h, Vector3(0, 0.78, 0.52), Vector3(0.72, 0.44, 0.06), wood)
		_box(h, Vector3(0, 0.78, 0.56), Vector3(0.60, 0.33, 0.02), paper)
		for i in 3:
			_box(h, Vector3(0, 0.87 - float(i) * 0.09, 0.575),
				Vector3(0.46 - float(i % 2) * 0.12, 0.035, 0.01), ink)
	else:
		_box(h, Vector3(0, 0.30, 0), Vector3(0.09, 0.62, 0.09), wood_dark)
		_box(h, Vector3(0, 0.78, 0), Vector3(0.78, 0.50, 0.07), wood)
		_box(h, Vector3(0, 0.78, 0.045), Vector3(0.64, 0.37, 0.02), paper)
		for i in 3:
			_box(h, Vector3(0, 0.88 - float(i) * 0.10, 0.06),
				Vector3(0.50 - float(i % 2) * 0.14, 0.04, 0.01), ink)
		_box(h, Vector3(0, 1.06, 0), Vector3(0.84, 0.07, 0.12), wood_dark)


func _build_edges(edges: Array) -> void:
	# Boundary passage: a low cliff strip on the cell edge, as the
	# server's B cliff-strip presentation. Only declared edges
	# arrive (edge=1); undeclared presentation is the server's
	# composite objects, which come through as normal objects.
	for e_v in edges:
		var e: Dictionary = e_v
		var p := _cell_pos(int(e["x"]), int(e["y"]))
		var stone := Color(0.52, 0.50, 0.48)
		if int(e["r"]) != 0:
			_box(self, p + Vector3(0.47, 0.16, 0),
				Vector3(0.10, 0.34, 1.0), stone)
		if int(e["d"]) != 0:
			_box(self, p + Vector3(0, 0.16, 0.47),
				Vector3(1.0, 0.34, 0.10), stone)


func _update_actors(event: Dictionary, actors: Array) -> void:
	var seen := {}
	var self_cell := Vector2i(_map_w / 2, _map_h / 2)
	if event.has("selfCell"):
		var sc: Dictionary = event["selfCell"]
		self_cell = Vector2i(int(sc.get("x", self_cell.x)),
			int(sc.get("y", self_cell.y)))
	for ch_v in actors:
		var ch: Dictionary = ch_v
		var name := String(ch.get("name", "")).strip_edges()
		var key := "%s|%s|%s" % [name, String(ch.get("gra", "")),
			_magnify_sig(ch.get("magnify"))]
		seen[key] = true
		var cx := int(ch.get("x", 0))
		var cy := int(ch.get("y", 0))
		var dir_letter := String(ch.get("dir", "F"))
		var dir: String = {"B": "N", "R": "E", "F": "S", "L": "W"}.get(dir_letter, "S")
		var base := 0.12 if _part_at(cx, cy) == "bridge" \
			else maxf(_terrain_h_at(cx, cy), 0.0)
		var big := String(ch.get("gigant", "")) == "B"
		var pos := _cell_pos(cx, cy) + Vector3(0.5 if big else 0.0, base,
			0.5 if big else 0.0)
		var is_self := name == _self_name or Vector2i(cx, cy) == self_cell
		if _actor_nodes.has(key) and is_instance_valid(
				(_actor_nodes[key] as Dictionary)["root"]):
			var entry: Dictionary = _actor_nodes[key]
			entry["pos"] = pos
			var aroot := entry["root"] as Node3D
			if aroot.position.distance_to(pos) > 4.0:
				aroot.position = pos
			entry["name"] = name
			entry["big"] = big
			entry["trailing"] = false
			(entry["root"] as Node3D).rotation_degrees.y = \
				{"S": 0.0, "E": 90.0, "N": 180.0, "W": -90.0}.get(dir, 0.0)
		else:
			var actor := {"x": cx, "y": cy, "name": name, "dir": dir,
				"graphic": String(ch.get("gra", "")),
				"default_code": int(ch.get("default", 0)),
				"debu": String(ch.get("gigant", "")) in ["*", "B"],
				"big": big, "magnify": ch.get("magnify"),
				"lying": _is_corpse_name(String(ch.get("gra", ""))) \
					or _is_corpse_name(name),
				"color": "#d64541" if is_self else "#4a7ab5"}
			_build_actor(actor, is_self)
			_actor_nodes[key] = {"root": _last_actor_root, "pos": pos, "name": name, "big": big}
		_actor_markers(_actor_nodes[key], int(ch.get("cn", 0)),
			int(ch.get("status", 0)))
		if is_self:
			# One-step authoritative move without a board
			# shift (new-map dead zone): finish the previous
			# self glide first so lag stays within one cell,
			# then _process glides the visual to the new cell.
			# A jump snaps instead of gliding across the map.
			if _player_visual_valid and _smooth_scroll:
				if _player_pos.distance_to(pos) > 2.5:
					_player_visual_valid = false
				elif _player_pos != pos:
					_player_visual_pos = _player_pos \
						+ (_focus - _focus_target)
			_player_cell = Vector2i(cx, cy)
			_player_dir = dir
			_player_root = (_actor_nodes[key] as Dictionary)["root"]
			_player_pos = pos
	for key in _actor_nodes.keys():
		if not seen.has(key):
			var entry: Dictionary = _actor_nodes[key]
			var root := entry["root"] as Node3D
			# Trailing side of a one-cell move: an actor on
			# the exiting row/column stays drawn until the
			# move finishes, same as cells and objects.
			# Kept for one board only; if it is still absent
			# on the next board it is really gone.
			if _smooth_scroll and _last_origin_delta != Vector2i.ZERO \
					and not bool(entry.get("trailing", false)) \
					and is_instance_valid(root):
				var cell_rel := Vector2(
					root.position.x + float(_map_w - 1) / 2.0,
					root.position.z + float(_map_h - 1) / 2.0)
				if cell_rel.x >= -1.01 and cell_rel.y >= -1.01 \
						and cell_rel.x < float(_map_w) + 0.01 \
						and cell_rel.y < float(_map_h) + 0.01 \
						and (cell_rel.x < -0.01 or cell_rel.y < -0.01 \
							or cell_rel.x >= float(_map_w) - 0.99 \
							or cell_rel.y >= float(_map_h) - 0.99):
					entry["trailing"] = true
					# Glide target follows the origin shift,
					# like the root already did in the rebuild.
					entry["pos"] = (entry["pos"] as Vector3) + Vector3(
						float(-_last_origin_delta.x), 0,
						float(-_last_origin_delta.y))
					continue
			if is_instance_valid(root):
				root.queue_free()
			_actor_nodes.erase(key)


func _apply_tod(delta: float) -> void:
	# Time of day: tint sun/ambient by phase. auto/clock/flow carry
	# seconds of day; fixed carries a phase; off restores daylight.
	if _sun == null or _env_node == null \
			or not is_instance_valid(_sun) \
			or not is_instance_valid(_env_node) \
			or _env_node.environment == null:
		return
	var phase := "day"
	if not _tod_enabled:
		pass
	elif _tod_mode == "fixed":
		phase = _tod_phase
	elif _tod_mode == "flow" and not _tod_flow.is_empty():
		# flow <sec> <elapsed> <dur> <then> <phase>...: phases are
		# spread evenly over dur, then auto schedule or hold.
		var phases: Array = _tod_flow.get("phases", [])
		var elapsed := float(_tod_flow.get("elapsed_ms", 0)) \
			+ float(Time.get_ticks_msec() - _tod_anchor_msec)
		var dur := maxf(float(_tod_flow.get("dur_ms", 1)), 1.0)
		if phases.size() >= 2 and elapsed < dur:
			var t := elapsed / dur * float(phases.size() - 1)
			phase = String(phases[clampi(int(round(t)), 0,
				phases.size() - 1)])
		elif not phases.is_empty():
			phase = String(phases[phases.size() - 1])
			if String(_tod_flow.get("then", "")) == "auto":
				_tod_mode = "auto"
				_tod_flow = {}
	elif _tod_mode in ["auto", "clock"]:
		# Anchor + monotonic clock extrapolation (not int(delta),
		# which stalls at high frame rates).
		var sec := _tod_sec + int((Time.get_ticks_msec() \
			- _tod_anchor_msec) / 1000)
		var hour := (sec % 86400) / 3600
		if hour >= 6 and hour < 9:
			phase = "morning"
		elif hour >= 9 and hour < 16:
			phase = "day"
		elif hour >= 16 and hour < 19:
			phase = "evening"
		else:
			phase = "night"
	elif _map_style == "dungeon":
		phase = "dungeon"
	# Same rebalance as _build_environment: less sun, more
	# ambient, so vertical faces do not collapse dark while
	# pale top faces clip (2026-12-23 default report).  Phase
	# moods keep their relative levels and tints.
	var target: Array = {
		"day": [0.80, 0.96, Color(1.0, 0.98, 0.94)],
		"morning": [0.68, 0.86, Color(1.0, 0.90, 0.76)],
		"evening": [0.55, 0.72, Color(1.0, 0.74, 0.54)],
		"night": [0.30, 0.50, Color(0.68, 0.78, 1.0)],
		"dungeon": [0.80, 0.90, Color(1.0, 0.98, 0.94)],
	}.get(phase, [0.80, 0.96, Color(1.0, 0.98, 0.94)])
	var rate := 1.5
	if _tod_fade_ms > 0:
		rate = clampf(3000.0 / float(_tod_fade_ms), 0.05, 3.0)
	var k := minf(1.0, delta * rate)
	_sun.light_energy = lerpf(_sun.light_energy, float(target[0]), k)
	_sun.light_color = _sun.light_color.lerp(target[2], k)
	_env_node.environment.ambient_light_energy = lerpf(
		_env_node.environment.ambient_light_energy, float(target[1]), k)


func _run_test_walk() -> void:
	if _test_fast > 0 and not _test_done:
		if _frames_online < 30:
			return
		# Wall-clock 60ms pacing (NeoPHI held-key repeat pace),
		# independent of frame rate: if a frame takes longer than
		# 60ms the next step goes out immediately after it, which
		# is exactly the backlog a held key would create.
		var now := Time.get_ticks_msec()
		if _test_fast_sent < _test_fast:
			if _test_fast_next_msec == 0:
				_test_fast_next_msec = now
			if now >= _test_fast_next_msec:
				var fd := _test_walk[0] if _test_walk != "" else "E"
				var fv: Array = {"N": [0, -1], "S": [0, 1], "W": [-1, 0], "E": [1, 0]}.get(fd, [1, 0])
				_move_player(int(fv[0]), int(fv[1]), fd)
				_test_fast_sent += 1
				_test_fast_next_msec = maxi(_test_fast_next_msec + _test_pace_ms, now)
			return
		_test_done = true
		print(_perf_report(), " map_replies=", _map_reply_count, " m315_frames=", _m315_frame_count, " login_notices=", _login_notice_count)
		if _shot_path != "":
			await get_tree().create_timer(1.0).timeout
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png(_shot_path)
			print("PHIA screenshot saved: ", _shot_path, " ", img.get_size())
		print(_perf_report(), " map_replies=", _map_reply_count, " m315_frames=", _m315_frame_count, " login_notices=", _login_notice_count)
		if _net != null:
			_net.disconnect_graceful()
		await get_tree().create_timer(3.0).timeout
		get_tree().quit()
		return
	# --test-walk=NNES... : one step every ~0.7s after login, then
	# optional --test-chat, screenshot, disconnect, quit. Used for
	# the local copy-environment verification only.
	if _test_walk == "" or _test_done:
		return
	if _frames_online < 30:
		return
	var step := (_frames_online - 30) / 42
	if step < _test_walk.length():
		if (_frames_online - 90) % 42 == 0:
			var c := _test_walk[step]
			var d: Array = {"N": [0, -1], "S": [0, 1], "W": [-1, 0], "E": [1, 0]}.get(c, [0, 0])
			_move_player(int(d[0]), int(d[1]), c)
			print("PHIA test: step ", c, " cell=", _player_cell)
		return
	_test_done = true
	if _test_chat != "":
		_net.send_line(_test_chat)
	print("PHIA test: walk done cell=", _player_cell, " name=", _self_name)
	print(_perf_report(), " map_replies=", _map_reply_count, " m315_frames=", _m315_frame_count, " login_notices=", _login_notice_count)
	if _shot_path != "":
		await get_tree().create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		print("PHIA screenshot saved: ", _shot_path, " ", img.get_size())
	if _net != null:
		_net.disconnect_graceful()
	await get_tree().create_timer(3.0).timeout
	get_tree().quit()


func _key_dir(keycode: int) -> String:
	match keycode:
		KEY_I, KEY_UP:
			return "N"
		KEY_K, KEY_DOWN:
			return "S"
		KEY_J, KEY_LEFT:
			return "W"
		KEY_L, KEY_RIGHT:
			return "E"
	return ""


func _poll_held_repeat() -> void:
	# Held-key repeat matching NeoPHI/Philly: the press itself sends
	# one step immediately (in _unhandled_input); repeat starts
	# after an effective ~300ms (MoveRepeatStartMs 200 quantized to
	# 100ms checks) and then every 60ms (MoveRepeatMs default).
	# Diagonal holds alternate the vertical/horizontal components,
	# one step per send, never two lines at once.
	if _held_dirs.is_empty() or not _online:
		return
	var now := Time.get_ticks_msec()
	if now - _held_since_msec < 300:
		return
	if _last_repeat_msec != 0 and now - _last_repeat_msec < 60:
		return
	_last_repeat_msec = now
	var dir := String(_held_dirs[_held_dirs.size() - 1])
	if _held_dirs.size() >= 2:
		var a := String(_held_dirs[_held_dirs.size() - 2])
		var a_vert := a in ["N", "S"]
		var d_vert := dir in ["N", "S"]
		if a_vert != d_vert and _last_step_dir == dir:
			dir = a
	var d: Array = {"N": [0, -1], "S": [0, 1], "W": [-1, 0],
		"E": [1, 0]}.get(dir, [0, 0])
	_move_player(int(d[0]), int(d[1]), dir)


func _perf_report() -> String:
	var fps := 0.0
	if _perf_dt_sum > 0.0:
		fps = float(_perf_frames) / _perf_dt_sum
	var rebuild_avg := 0.0
	if _perf_rebuilds > 0:
		rebuild_avg = _perf_rebuild_ms_sum / float(_perf_rebuilds)
	var steady: Array = _perf_rebuild_list.slice(3)
	var steady_avg := 0.0
	for v in steady:
		steady_avg += float(v)
	if not steady.is_empty():
		steady_avg /= float(steady.size())
	var lat_avg := 0.0
	var lat_max := 0.0
	for v in _latency_list:
		lat_avg += float(v)
		lat_max = maxf(lat_max, float(v))
	if not _latency_list.is_empty():
		lat_avg /= float(_latency_list.size())
	var prof_str := ""
	for key in ["setup", "cells", "roofs", "objects", "edges", "built_cells"]:
		if _perf_rebuilds > 0:
			prof_str += " %s=%.2f" % [key,
				float(_prof.get(key, 0.0)) / float(_perf_rebuilds)]
	return "PHIA perf: frames=%d fps=%.1f frame_max=%.1fms steps=%d rebuilds=%d rebuild_avg=%.2fms rebuild_max=%.2fms steady_rebuild_avg=%.2fms fast=%s nodes=%d latency_avg=%.1fms latency_max=%.1fms sections_ms_per_rebuild:%s" % [
		_perf_frames, fps, _perf_dt_max * 1000.0, _perf_steps,
		_perf_rebuilds, rebuild_avg, _perf_rebuild_ms_max, steady_avg,
		str(_fast_mode), _count_nodes(self), lat_avg, lat_max, prof_str]


func _count_nodes(n: Node) -> int:
	var c := 1
	for ch in n.get_children():
		c += _count_nodes(ch)
	return c


func _update_fast_mode() -> void:
	# Simplified display while moving fast (user fallback plan
	# 2026-12-22): enter after 6 steps within 1s (the 60ms repeat
	# pace), leave after 1.5s without a step (hysteresis, so the
	# switch does not flicker). Terrain reading and character
	# position are never dropped; only shadows and fog go.
	var now := Time.get_ticks_msec()
	if _fast_forced == 1:
		if not _fast_mode:
			_set_fast(true)
		return
	if _fast_forced == 0:
		if _fast_mode:
			_set_fast(false)
		return
	if not _fast_mode and (_step_times.size() >= 2 or (_online and _perf_dt_max > 0.045 and _step_times.size() >= 1)):
		_set_fast(true)
	elif _fast_mode and now - _last_step_msec > 800:
		_step_times.clear()
		_set_fast(false)


func _set_fast(on: bool) -> void:
	# Quality/speed coexistence (2026-12-23 user question): keep
	# every model, texture and normal map, and cut only the
	# per-pixel cost while moving fast -- 3D render scale 0.5,
	# glow/fog/shadows off.  Standing still restores full
	# resolution and effects, so the texture quality the user
	# asked for is what is seen whenever it can be inspected.
	_fast_mode = on
	_apply_shadow()
	get_viewport().scaling_3d_scale = 0.5 if on else 1.0
	if _env_node != null and is_instance_valid(_env_node):
		_env_node.environment.fog_enabled = not on
		_env_node.environment.glow_enabled = not on
	print("PHIA fast mode: ", "on" if on else "off")


func _clear_board_holders() -> void:
	_clear_vis_fades()
	for key in _cell_holders:
		var e: Dictionary = _cell_holders[key]
		if is_instance_valid(e.get("holder")):
			(e["holder"] as Node).free()
	_cell_holders.clear()
	for key in _obj_holders:
		var e2: Dictionary = _obj_holders[key]
		if is_instance_valid(e2.get("holder")):
			(e2["holder"] as Node).free()
	_obj_holders.clear()
	for n in _roof_nodes + _edge_nodes + _overlay_nodes + _slab_nodes:
		if is_instance_valid(n):
			(n as Node).free()
	_roof_nodes.clear()
	_edge_nodes.clear()
	_overlay_nodes.clear()
	_slab_nodes.clear()
	_slab_dims = Vector2i.ZERO
	_roof_sig = ""
	_edge_sig = ""
	_overlay_sig = ""
	_origin = Vector2i.ZERO
	_prev_chip_ids.clear()


func _apply_eagle(event: Dictionary) -> void:
	# Eagle Eye: NeoPHI opens a separate wide-map window and the
	# main map is untouched (2026-12-23 live question: PHIA used
	# to replace the main board, green frame and all, until the
	# next step).  User direction: a top-down shot of the
	# specified cells in a separate window.  Window form, title,
	# save button and log line follow NeoPHI; the board inside
	# is the 3D form seen from directly above.
	var w := int(event.get("w", 0))
	var h := int(event.get("h", 0))
	var cells: Array = event.get("cells", [])
	if w <= 0 or h <= 0 or cells.size() < w * h:
		return
	_log_message("system", "EagleEye %dx%d" % [w, h])
	if _eagle_window == null:
		_eagle_window = PhiEagleWindow.new()
		_eagle_window.transparent = true
		_eagle_window.title_font = ThemeDB.fallback_font
		_apply_tool_window_theme(_eagle_window)
		_eagle_window.builder = _build_eagle_preview
		_eagle_window.image_saved.connect(func(path: String) -> void:
			_log_message("system",
				"イーグルアイの画像を保存しました: " + path))
		add_child(_eagle_window)
	_eagle_window.title_size = _menu_font_size
	_eagle_window.save_dir = _screenshot_dir_path
	_eagle_window.show_event(event, _self_name)
	print("PHIA eagle: ", w, "x", h)


func _build_eagle_preview(event: Dictionary) -> Dictionary:
	# Build the eagle board (specified w x h cells, squared with
	# unknown '?' cells outside, NeoPHI form) as a detached 3D
	# holder for the eagle window, restoring every live-board
	# global afterwards (same save/restore as the chip preview).
	var w := int(event.get("w", 0))
	var h := int(event.get("h", 0))
	var dim := maxi(maxi(w, h), 1)
	var src: Array = event.get("cells", [])
	var sheet := _mapset
	var cls := _mapset_style(sheet)
	var chip_ids: Array = []
	var cell_mapsets: Array = []
	var cell_palettes: Array = []
	var cell_sheets: Array = []
	var stairs_dirs: Array = []
	var heights: Array = []
	var circle_items: Array = []
	var overlays: Array = []
	var persons: Array = []
	for y in dim:
		for x in dim:
			var cell := {"chip": 0x3F, "attr": 0}
			if x < w and y < h and y * w + x < src.size():
				cell = src[y * w + x]
			var byte := int(cell.get("chip", 0x3F))
			var attr := int(cell.get("attr", 0))
			if attr == 0x58:
				# Person presence: terrain stays, default person
				# on top (NeoPHI PhiEagleView form).
				persons.append(Vector2i(x, y))
				attr = 0
			chip_ids.append(int(_BYTE_TO_CHIP_ID.get(byte, 0)))
			stairs_dirs.append("down" if byte == 0x3C else "")
			heights.append(0)
			var cell_sheet := String(_mapset_defines.get(attr & 0x03, sheet)).to_lower()
			if cell_sheet == "":
				cell_sheet = sheet
			cell_sheets.append(cell_sheet)
			cell_mapsets.append(String(_mapset_style(cell_sheet)["mapset"]))
			cell_palettes.append(_sample_palette(cell_sheet) if cell_sheet != "" else {})
			var item_no := (attr & 0x70) >> 4
			var item_kind: String = {1: "coin", 2: "sword", 3: "armor",
				4: "ring", 5: "gem", 6: "gem", 7: "sack"}.get(item_no, "")
			if byte in [0x78, 0x25] and item_no != 0:
				var it := {"name": "", "kind": item_kind}
				if item_no == 5:
					it["color"] = "#3a7bd5"
				elif item_no == 6:
					it["color"] = "#d55a7b"
				circle_items.append({"x": x, "y": y, "items": [it]})
			elif item_no != 0:
				overlays.append({"x": x, "y": y, "type": "item",
					"kind": item_kind, "no": item_no})
			if (attr & 0x08) != 0:
				overlays.append({"x": x, "y": y, "type": "board",
					"hard": byte in [0x40, 0x23, 0x48, 0x3D, 0x5B, 0x7B,
						0x7C, 0x25]})
	var board := {
		"mapset": cls["mapset"], "width": dim, "height": dim,
		"cells": chip_ids, "objects": [], "actors": [],
		"player": _self_name, "style": cls["style"],
		"chip_sheet": sheet + ".bmp" if sheet != "" else "",
		"palette": _sample_palette(sheet),
		"cell_mapsets": cell_mapsets, "cell_palettes": cell_palettes,
		"cell_sheets": cell_sheets, "stairs_dirs": stairs_dirs,
		"circle_items": circle_items, "heights": heights,
	}
	var saved := {
		"map_w": _map_w, "map_h": _map_h,
		"part_grid": _part_grid.duplicate(),
		"ground_h": _ground_h.duplicate(),
		"chip_opts": _chip_opts_grid.duplicate(),
		"chip_id": _chip_id_grid.duplicate(),
		"cell_palette": _cell_palette_grid.duplicate(),
		"cell_space": _cell_space_part_grid.duplicate(),
		"cell_sheet": _cell_sheet_grid.duplicate(),
		"stairs": _stairs_dir_grid.duplicate(),
		"palette": _palette.duplicate(),
		"wall_pal": _wall_pal_entry.duplicate(),
		"metal_pal": _metal_pal_entry.duplicate(),
		"space_pal": _space_pal_entry.duplicate(),
		"water_pal": _water_pal_entry.duplicate(),
		"space_part": _space_part, "style": _map_style,
		"chip_sheet": _chip_sheet,
		"overlays": _sample_overlays.duplicate(),
		"circle": _circle_items.duplicate(),
		"terrain_h": _terrain_h.duplicate(),
		"buildings": _buildings.duplicate(),
		"cell_building": _cell_building.duplicate(),
		"cell_pocket": _cell_pocket.duplicate(),
		"pocket_serial": _pocket_serial,
		"focus": _focus, "focus_target": _focus_target,
		"lava": _lava_nodes.duplicate(),
		"overlay_nodes": _overlay_nodes.duplicate(),
		"overlay_sig": _overlay_sig,
		"overlay_origin": _overlay_built_origin,
		"overlay_dims": _overlay_built_dims,
		"door_cache": _door_metal_cache.duplicate(),
	}
	if _chip_mapping_cache.is_empty():
		_chip_mapping_cache = _load_json("res://data/chip_parts.json")
	_overlay_nodes = []
	_overlay_sig = ""
	_setup_board(board, _chip_mapping_cache)
	var holder := Node3D.new()
	# Dark base under the board (NeoPHI board outside is black;
	# no green frame).
	_box(holder, Vector3(0, -0.48, 0),
		Vector3(dim + 0.6, 0.55, dim + 0.6), Color(0.05, 0.05, 0.06))
	var before_children := get_child_count()
	for y in dim:
		for x in dim:
			_build_cell(x, y, _chip_opts_grid[y * dim + x])
	_build_overlays(overlays)
	var built: Array = []
	for i in range(before_children, get_child_count()):
		built.append(get_child(i))
	set_meta("chip_preview", false)
	for node_v in built:
		var node: Node = node_v
		remove_child(node)
		holder.add_child(node)
	# Persons: default graphic, front, walking 2-frame.
	var pairs: Array = []
	for p_v in persons:
		var p: Vector2i = p_v
		var root := Node3D.new()
		root.position = _cell_pos(p.x, p.y) \
			+ Vector3(0, _terrain_h_at(p.x, p.y), 0)
		holder.add_child(root)
		var before_walk := _walk_actors.size()
		var ok := _build_voxel_actor(root, {"graphic": "t_man",
			"name": "", "dir": "S", "debu": false,
			"default_code": 0x40})
		if ok and _walk_actors.size() > before_walk:
			var entry: Dictionary = _walk_actors[_walk_actors.size() - 1]
			_walk_actors.remove_at(_walk_actors.size() - 1)
			pairs.append(entry.get("frames", []))
		elif not ok:
			# t_man specified but missing already built the
			# unknown "?" solid; only a hard failure gets
			# the plain marker.
			var mk := _cylinder(root, Vector3(0, 0.35, 0), 0.16,
				0.7, Color(0.92, 0.80, 0.45))
			mk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_map_w = int(saved["map_w"])
	_map_h = int(saved["map_h"])
	_part_grid = saved["part_grid"]
	_ground_h = saved["ground_h"]
	_chip_opts_grid = saved["chip_opts"]
	_chip_id_grid = saved["chip_id"]
	_cell_palette_grid = saved["cell_palette"]
	_cell_space_part_grid = saved["cell_space"]
	_cell_sheet_grid = saved["cell_sheet"]
	_stairs_dir_grid = saved["stairs"]
	_palette = saved["palette"]
	_wall_pal_entry = saved["wall_pal"]
	_metal_pal_entry = saved["metal_pal"]
	_space_pal_entry = saved["space_pal"]
	_water_pal_entry = saved["water_pal"]
	_space_part = String(saved["space_part"])
	_map_style = String(saved["style"])
	_chip_sheet = String(saved["chip_sheet"])
	_sample_overlays = saved["overlays"]
	_circle_items = saved["circle"]
	_terrain_h = saved["terrain_h"]
	_buildings = saved["buildings"]
	_cell_building = saved["cell_building"]
	_cell_pocket = saved["cell_pocket"]
	_pocket_serial = int(saved["pocket_serial"])
	_focus = saved["focus"]
	_focus_target = saved["focus_target"]
	_lava_nodes = saved["lava"]
	_overlay_nodes = saved["overlay_nodes"]
	_overlay_sig = String(saved["overlay_sig"])
	_overlay_built_origin = saved["overlay_origin"]
	_overlay_built_dims = saved.get("overlay_dims", Vector2i.ZERO)
	_door_metal_cache = saved["door_cache"]
	return {"root": holder, "dim": dim, "frames": pairs}

func _apply_pet(event: Dictionary) -> void:
	var owner := _self_name if bool(event.get("self", false)) \
		else String(event.get("owner", ""))
	var ptype := String(event.get("pet_type", "none"))
	if bool(event.get("self", false)):
		_self_pet = {} if ptype in ["none", ""] else {
			"type": ptype, "name": String(event.get("name", "")),
			"mp": int(event.get("mp", 0)), "st": int(event.get("st", 0)),
			"mpMax": int(event.get("mpMax", 100)),
			"stMax": int(event.get("stMax", 100)),
			"active": 1 if bool(event.get("active", false)) else 0}
		_update_status_bars()
	if owner == "" or ptype == "none" or ptype == "":
		if _pets.has(owner):
			var old: Dictionary = _pets[owner]
			if is_instance_valid(old.get("node")):
				(old["node"] as Node).free()
			_pets.erase(owner)
		return
	if _pets.has(owner):
		var e: Dictionary = _pets[owner]
		if String(e.get("type", "")) != ptype and is_instance_valid(e.get("node")):
			(e["node"] as Node).free()
			e["node"] = null
		e["type"] = ptype
		e["name"] = String(event.get("name", ""))
		e["active"] = bool(event.get("active", false))
	else:
		_pets[owner] = {"type": ptype,
			"name": String(event.get("name", "")),
			"active": bool(event.get("active", false)),
			"node": null, "trail": [], "pos": Vector3.ZERO,
			"has_pos": false, "hop": 0.0, "cell": Vector3.INF}
	print("PHIA pet: ", owner, " ", ptype, " ", event.get("name", ""))


func _reset_pet_trails() -> void:
	for owner in _pets.keys():
		var pet: Dictionary = _pets[owner]
		pet["trail"] = []
		pet["has_pos"] = false
		pet["cell"] = Vector3.INF


func _pet_sheet() -> Image:
	if _pet_sheet_img != null:
		return _pet_sheet_img
	var path := _find_graphic("Pets")
	if path == "":
		for root_v in _asset_bases():
			var skins := _child_dir_ci(String(root_v), "Skins")
			if skins == "":
				continue
			var da := DirAccess.open(skins)
			var names: Array = ["Mine"]
			if da != null:
				for skin in da.get_directories():
					if not names.has(skin):
						names.append(skin)
			for skin_v in names:
				var sd := _child_dir_ci(skins, String(skin_v))
				var images := _child_dir_ci(sd, "Images") if sd != "" else ""
				var cand := _child_file_ci(images, "Pets.bmp") if images != "" else ""
				if cand != "":
					path = cand
					break
			if path != "":
				break
	if path != "":
		_pet_sheet_img = _load_bmp_image(path, true)
	if _pet_sheet_img == null and ResourceLoader.exists("res://assets/Pets.bmp"):
		var tex := load("res://assets/Pets.bmp") as Texture2D
		if tex != null:
			_pet_sheet_img = tex.get_image()
	return _pet_sheet_img


func _pet_node(ptype: String) -> Node3D:
	# Real Pets.bmp (viewed: rows fairy/cat/dog/bird, cols B/R/F/L,
	# 32x32 frames, teal key).  All four views go into the
	# synthetic sheet, so cat/dog/bird take the non-humanoid
	# side-picture path and the fairy stays humanoid.
	var root := Node3D.new()
	var sheet := _pet_sheet()
	var row: int = {"fairy": 0, "cat": 1, "dog": 2, "bird": 3}.get(ptype, 3)
	if sheet != null and sheet.get_width() >= 128 and sheet.get_height() >= 128:
		if not _pet_mesh_cache.has(ptype):
			var synth := Image.create(96, 128, false, Image.FORMAT_RGBA8)
			synth.fill(Color(0, 0.5, 0.5, 1))
			# B/R/F/L frames -> rows 0/1/2/3 debu slots x=32,64
			for view in 4:
				synth.blit_rect(sheet,
					Rect2i(view * 32, row * 32, 32, 32),
					Vector2i(32, view * 32))
				synth.blit_rect(sheet,
					Rect2i(view * 32, row * 32, 32, 32),
					Vector2i(64, view * 32))
			# Dual front/side solids like every actor:
			# the single auto (side) solid read as a
			# thin black stem from behind (blue bird
			# pet, 2026-12-26 live report).
			_pet_mesh_cache[ptype] = [
				_voxel_mesh(synth, true, 0, Vector2(16, 16), true, -1, 1),
				_voxel_mesh(synth, true, 0, Vector2(16, 16), true, -1, 2)]
		var pair: Array = []
		for mesh_v in _pet_mesh_cache[ptype]:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh_v
			mi.material_override = _voxel_material_enhanced()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			root.add_child(mi)
			pair.append(mi)
		_contact_shadow(root, Vector3(0, 0.012, 0), 0.22)
		# Debu sprite is ~1.15 cells; NeoPHI pet reads
		# ~0.6-0.8 cell.  Scale on the root: the view
		# blend owns the mesh instances' scale (morph).
		root.scale = Vector3.ONE * 0.68
		if pair.size() == 2:
			var m0 := (pair[0] as MeshInstance3D).mesh
			var m1 := (pair[1] as MeshInstance3D).mesh
			pair.append(m0.get_aabb().size if m0 != null else Vector3.ONE)
			pair.append(m1.get_aabb().size if m1 != null else Vector3.ONE)
			var vent := {"root": root, "pairs": [pair], "weight": -1.0}
			_view_actors.append(vent)
			_apply_view_blend(vent, 1.0)
		return root
	# Pet type is specified but Pets.bmp is nowhere: the
	# unknown "?" solid, scaled like the pet (2026-12-26
	# graphic rule), never a cone / ball marker.
	root.scale = Vector3.ONE * 0.68
	_build_unknown_question(root)
	return root


func _update_pets(delta: float) -> void:
	# NeoPHI trail replay: pet stands one step behind the owner.
	for owner in _pets.keys():
		var pet: Dictionary = _pets[owner]
		var owner_pos := Vector3.ZERO
		var owner_dir := "S"
		var found := false
		if owner == _self_name and _player_root != null and is_instance_valid(_player_root):
			owner_pos = _player_pos
			owner_dir = _player_dir
			found = true
		else:
			for key in _actor_nodes:
				if String(key).begins_with(owner + "|"):
					owner_pos = (_actor_nodes[key] as Dictionary)["pos"]
					found = true
					break
		if not found:
			if is_instance_valid(pet.get("node")):
				(pet["node"] as Node3D).visible = false
			pet["trail"] = []
			pet["has_pos"] = false
			continue
		var trail: Array = pet.get("trail", [])
		if trail.is_empty():
			trail = [owner_pos]
		else:
			var last: Vector3 = trail[trail.size() - 1]
			var d := Vector2(owner_pos.x - last.x, owner_pos.z - last.z).length()
			if d > 1.6:
				trail = [owner_pos]
				pet["has_pos"] = false
			elif d > 0.5:
				trail.append(owner_pos)
				while trail.size() > 8:
					trail.pop_front()
		pet["trail"] = trail
		var target: Vector3
		var face := owner_dir
		if trail.size() >= 2:
			target = trail[trail.size() - 2]
			var step: Vector3 = (trail[trail.size() - 1] as Vector3) - target
			if absf(step.x) > absf(step.z):
				face = "E" if step.x > 0 else "W"
			elif absf(step.z) > 0.01:
				face = "S" if step.z > 0 else "N"
		else:
			# At the owner's feet, peeking from behind-left.
			var back: Vector3 = {"S": Vector3(-0.22, 0, -0.22), "N": Vector3(0.22, 0, 0.22),
				"E": Vector3(-0.22, 0, 0.22), "W": Vector3(0.22, 0, -0.22)}.get(owner_dir, Vector3(-0.22, 0, -0.22))
			target = owner_pos + back
		if not is_instance_valid(pet.get("node")):
			var node := _pet_node(String(pet["type"]))
			add_child(node)
			pet["node"] = node
			pet["pos"] = target
			pet["has_pos"] = true
		var node2 := pet["node"] as Node3D
		node2.visible = true
		if not bool(pet.get("has_pos", false)):
			pet["pos"] = target
			pet["has_pos"] = true
		var prev_cell: Vector3 = pet.get("cell", Vector3.INF)
		if prev_cell != Vector3.INF and Vector2(target.x - prev_cell.x, target.z - prev_cell.z).length() > 0.5:
			pet["hop"] = 0.30
		pet["cell"] = target
		var hop := float(pet.get("hop", 0.0))
		var hop_y := 0.0
		if hop > 0.0:
			hop = maxf(0.0, hop - delta)
			pet["hop"] = hop
			var t := 1.0 - hop / 0.30
			hop_y = 0.10 * 4.0 * t * (1.0 - t)
		var bob := 0.03 if bool(pet.get("active", false)) and int(_time / 0.30) % 2 == 0 else 0.0
		pet["pos"] = (pet["pos"] as Vector3).lerp(target, minf(1.0, delta * 10.0))
		node2.position = (pet["pos"] as Vector3) + Vector3(0, hop_y + bob, 0)
		node2.rotation_degrees.y = {"S": 0.0, "E": 90.0, "N": 180.0, "W": -90.0}.get(face, 0.0)
		if "modulate" in node2:
			node2.modulate = Color(1, 1, 1, 1.0) if bool(pet.get("active", false)) else Color(0.75, 0.75, 0.8, 0.55)


func _apply_cond(text: String) -> void:
	# #cond carries condition words; StatusPanel wants flags.
	var t := text.to_lower()
	_cond_flags = {
		"poison": "poison" in t or "毒" in text,
		"palsy": "palsy" in t or "麻痺" in text,
		"panic": "panic" in t or "恐慌" in text,
		"confusion": "confus" in t or "混乱" in text,
		"berserk": "berserk" in t or "狂戦士" in text,
		"silence": "silence" in t or "沈黙" in text,
		"blind": "blind" in t or "盲目" in text}
	_mode_attack = "attack" in t or "戦闘" in text
	_mode_magic = "magic" in t or "魔法" in text
	_update_status_bars()


func _apply_status(text: String) -> void:
	# #status name:hp:maxHp:mp:maxMp:exp:gp:f:w:m:c
	var body := text.substr(8).strip_edges()
	var parts := body.split(":")
	if parts.size() >= 5:
		_hp_text = "HP %s/%s MP %s/%s" % [parts[1], parts[2],
			parts[3], parts[4]]
		_status_values = {"hp": int(parts[1]), "max_hp": int(parts[2]),
			"mp": int(parts[3]), "max_mp": int(parts[4]),
			"exp": String(parts[5]) if parts.size() > 5 else "--",
			"gp": String(parts[6]) if parts.size() > 6 else "--",
			"f": String(parts[7]) if parts.size() > 7 else "--",
			"w": String(parts[8]) if parts.size() > 8 else "--",
			"m": String(parts[9]) if parts.size() > 9 else "--",
			"c": String(parts[10]) if parts.size() > 10 else "--"}
		_update_status_bars()
		if parts.size() >= 6 and String(parts[5]).is_valid_int():
			_current_exp = int(parts[5])
			_update_master_magic_visibility()
		_status_label.text = "%s @ %s / %s  %s" % [_self_name,
			_world_name, _area_name, _hp_text]


const _CN_COLORS := {
	0: "#7fb2e5", 1: "#5a8fd6", 2: "#8a7fd6", 3: "#7fd6a8",
	4: "#c9a8e8", 5: "#e8a8d0", 6: "#8fe8a8", 7: "#e8c98a",
	8: "#a8d8e8", 9: "#e8e8f0", 10: "#b8b8c8", 11: "#7ac74f",
	12: "#e8e85a", 13: "#e85a8a", 14: "#b85ae8", 15: "#e85a5a",
	16: "#8a8a9a", 17: "#3a3a4a", 18: "#a8e8e0", 22: "#f0d98a",
	23: "#d98a5a",
}


func _actor_markers(entry: Dictionary, cn: int, status: int) -> void:
	# Buff/ailment icons (cn mask) + action status, as small
	# coloured orbs above the head. cn 19/20/21 (RaiseDead/Idle/
	# Lag) are hidden, matching NeoPHI. Ailments first, max 6.
	var sig := "%d|%d" % [cn, status]
	if String(entry.get("marker_sig", "")) == sig:
		return
	entry["marker_sig"] = sig
	if is_instance_valid(entry.get("markers")):
		(entry["markers"] as Node).free()
	var root := entry["root"] as Node3D
	var holder := Node3D.new()
	holder.position = Vector3(0, 1.55, 0)
	root.add_child(holder)
	entry["markers"] = holder
	# NeoPHI buff/ailment icons (fx_icons.bmp by cn index,
	# ailments first, max 6, 16px cells above the head) and
	# the common buff aura under the character, pulsing.
	var shown: Array = PhiCharaState.fx_icons_for(cn).slice(0, 6)
	for j in shown.size():
		var tex := _fx_cell_texture(int(shown[j]))
		if tex != null:
			var quad := _icon_quad(tex, 0.42)
			quad.position = Vector3(
				(float(j) - float(shown.size() - 1) / 2.0) * 0.34, 0.12, 0)
			holder.add_child(quad)
		else:
			var orb := _sphere(holder,
				Vector3((float(j) - float(shown.size() - 1) / 2.0) * 0.17,
					0, 0), 0.065,
				Color.html(String(_CN_COLORS.get(shown[j], "#ffffff"))),
				Vector3.ONE, 0.35)
			orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if PhiCharaState.fx_has_buff(cn):
		var atex := _fx_cell_texture(PhiCharaState.FX_AURA_CELL)
		if atex != null:
			var amat := StandardMaterial3D.new()
			amat.albedo_texture = atex
			amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			amat.no_depth_test = true
			amat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			var aquad := QuadMesh.new()
			aquad.size = Vector2(1.25, 1.25)
			aquad.orientation = PlaneMesh.FACE_Y
			var ami := MeshInstance3D.new()
			ami.mesh = aquad
			ami.material_override = amat
			ami.position = Vector3(0, -1.50, 0)
			ami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(ami)
			_buff_auras.append(amat)
			while _buff_auras.size() > 64:
				_buff_auras.pop_front()
	if status in [0x20, 0x21, 0x22]:
		var ring := _cylinder(holder, Vector3(0, -1.45, 0), 0.42, 0.04,
			Color(0.45, 0.70, 1.0, 0.55))
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif status == 0x70:
		# Sleeping: NeoPHI draws Items.bmp cells 14/15 above the
		# head (dx 0, dy -9), alternating every 500ms.  Use the
		# real skin picture as two billboard quads; without the
		# skin, alternate two Z labels at the same cadence.
		var pair: Array = []
		for cell in [14, 15]:
			var node: Node3D
			var tex := _items_cell_texture(cell)
			if tex != null:
				var mat := StandardMaterial3D.new()
				mat.albedo_texture = tex
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
				mat.no_depth_test = true
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				var quad := QuadMesh.new()
				quad.size = Vector2(0.85, 0.85)
				var mi := MeshInstance3D.new()
				mi.mesh = quad
				mi.material_override = mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node = mi
			else:
				var lab := Label3D.new()
				lab.text = "Z"
				lab.font_size = 64
				lab.pixel_size = 0.005
				lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				lab.no_depth_test = true
				lab.outline_size = 8
				node = lab
			node.position = Vector3(0.18, 0.30, 0)
			holder.add_child(node)
			pair.append(node)
		_zzz_frames.append(pair)
		_update_zzz()


func _root_for_name(nm: String) -> Node3D:
	if nm == _self_name and _player_root != null \
			and is_instance_valid(_player_root):
		return _player_root
	for key in _actor_nodes:
		if String(key).split("|")[0] == nm:
			var root := (_actor_nodes[key] as Dictionary)["root"] as Node3D
			if root != null and is_instance_valid(root):
				return root
	return null


func _combat_fx_from_log(text: String) -> void:
	# NeoPHI combat presentation: chant lines are remembered, an
	# attack line then reads as magic (cast aura + bolt) or
	# physical (swing streak attacker->target + slash on target),
	# with the damage number floating over the target.
	var plain := PhiTags.plain_text(text)
	var chant: Variant = PhiCombatFx.parse_chant(plain)
	if chant != null:
		_caster_tracker.note(String(chant), _time)
		var croot := _root_for_name(String(chant))
		if croot != null:
			var ring := _cylinder(self, croot.position + Vector3(0, 0.06, 0),
				0.48, 0.05, Color(0.45, 0.70, 1.0, 0.6))
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_fx_nodes.append({"node": ring, "ttl": 1.6, "rise": 0.0,
				"grow": 0.35, "spin": 90.0})
		return
	if PhiCombatFx.parse_chant_stop(plain):
		_caster_tracker.clear(_self_name)
		return
	var attack: Variant = PhiCombatFx.parse_attack(plain)
	var dmg := RegEx.new()
	dmg.compile("\\[(\\d+) (hp|mp)\\]")
	var m := dmg.search(plain)
	var target_name := ""
	var attacker_name := ""
	if attack != null:
		target_name = String(attack["target"])
		attacker_name = String(attack["attacker"])
	elif m != null:
		for key in _actor_nodes:
			var nm := String(key).split("|")[0]
			if nm != "" and plain.contains(nm):
				target_name = nm
	var target_root := _root_for_name(target_name)
	if target_root == null:
		return
	var attacker_root := _root_for_name(attacker_name)
	var is_magic: bool = attacker_name != "" \
		and _caster_tracker.consume(attacker_name, _time)
	if is_magic:
		# NeoPHI 2D magic effects as-is: cast rings at the caster,
		# comet bolt to the target, impact sparks (screen space).
		if _fx_overlay != null and _camera != null:
			var to_s2 := _camera.unproject_position(
				target_root.position + Vector3(0, 0.85, 0))
			var cell_s2 := _camera.unproject_position(
				target_root.position + Vector3(1.0, 0.85, 0))
			var z2 := clampf(to_s2.distance_to(cell_s2) / 32.0, 0.4, 4.0)
			_fx_overlay.now = _time
			if attacker_root != null:
				var from_s2 := _camera.unproject_position(
					attacker_root.position + Vector3(0, 0.85, 0))
				_fx_overlay.add_cast(from_s2, z2)
				_fx_overlay.add_bolt(from_s2, to_s2, z2)
			_fx_overlay.add_impact(to_s2, z2)
	else:
		# NeoPHI wind-cut effect, same as NeoPHI: screen-space
		# swing streaks (white main, blue trailing, 6 frames)
		# from the attacker toward the target; slash on the
		# target alone when the attacker is not visible.
		if _fx_overlay != null and _camera != null:
			var to_s := _camera.unproject_position(
				target_root.position + Vector3(0, 0.85, 0))
			var cell_s := _camera.unproject_position(
				target_root.position + Vector3(1.0, 0.85, 0))
			var z := clampf(to_s.distance_to(cell_s) / 32.0, 0.4, 4.0)
			if attacker_root != null:
				var from_s := _camera.unproject_position(
					attacker_root.position + Vector3(0, 0.85, 0))
				_fx_overlay.now = _time
				_fx_overlay.add_swing(from_s, to_s, z)
			else:
				_fx_overlay.now = _time
				_fx_overlay.add_slash(to_s, z)
	if m != null:
		var lab := Label3D.new()
		lab.text = m.get_string(1)
		lab.font_size = 80
		lab.pixel_size = 0.0075
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.no_depth_test = true
		lab.modulate = Color(1.0, 0.45, 0.35) if m.get_string(2) == "hp" \
			else Color(0.45, 0.65, 1.0)
		lab.outline_size = 12
		lab.outline_modulate = Color(0.05, 0.05, 0.08)
		lab.position = target_root.position + Vector3(0, 1.9, 0)
		add_child(lab)
		_fx_nodes.append({"node": lab, "ttl": 1.2, "rise": 0.7})


func _update_fx(delta: float) -> void:
	if _fx_overlay != null:
		_fx_overlay.tick(_time)
	for i in range(_fx_nodes.size() - 1, -1, -1):
		var e: Dictionary = _fx_nodes[i]
		e["ttl"] = float(e["ttl"]) - delta
		var node := e["node"] as Node3D
		if float(e["ttl"]) <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.free()
			_fx_nodes.remove_at(i)
		else:
			node.position.y += float(e.get("rise", 0.0)) * delta
			if e.has("vel"):
				node.position += (e["vel"] as Vector3) * delta
			if e.has("grow"):
				var gs := 1.0 + float(e["grow"]) * delta
				node.scale *= Vector3(gs, 1.0, gs)
			if e.has("spin"):
				node.rotation_degrees.y += float(e["spin"]) * delta
				node.rotation_degrees.z += float(e["spin"]) * 0.4 * delta


func _app_dir() -> String:
	# The folder the user sees next to the app: project folder in
	# development, executable folder when exported, and the folder
	# containing PHIA.app on macOS.
	if OS.has_feature("editor") or OS.get_executable_path().get_file().to_lower().begins_with("godot"):
		return ProjectSettings.globalize_path("res://").simplify_path()
	var exe := OS.get_executable_path()
	var dir := exe.get_base_dir()
	if exe.contains(".app/"):
		dir = dir.get_base_dir().get_base_dir().get_base_dir()
	return dir.simplify_path()


func _dir_writable(dir: String) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var probe := dir.path_join(".phia_write_test")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	DirAccess.remove_absolute(probe)
	return true


func _default_config_path() -> String:
	var beside := _app_dir().path_join("phia.ini")
	if FileAccess.file_exists(beside) or _dir_writable(_app_dir()):
		return beside
	return "user://phia.ini"


func _initial_config_path() -> String:
	return _default_config_path()


func _apply_default_paths() -> void:
	_character_dir_path = _app_dir()
	_log_dir_path = _app_dir().path_join("Logs")
	_screenshot_dir_path = _app_dir().path_join("ScreenShot")
	_unew_root_path = _app_dir()
	if _graphics_dir == "" and not _graphics_cli:
		_graphics_dir = _app_dir()


func _paths_text() -> String:
	return "\n".join([
		"設定ファイル: " + _global_path(_config_file_path),
		"キャラデータ: " + _global_path(_character_dir_path),
		"ログ保存先: " + _global_path(_log_dir_path),
		"スクリーンショット: " + _global_path(_screenshot_dir_path),
		"グラフィックス: " + _global_path(_graphics_dir),
		"unew展開先: " + _global_path(_unew_root_path),
		"鑑定リスト: " + _app_dir().path_join("Appraisal"),
		"オートマッピング記録: " + _app_dir().path_join("automap/phia.json"),
		_graphics_status()])


func _show_paths_panel() -> void:
	_show_generic("保存先・設定パス")
	var vb := _generic_scroll()
	var lab := Label.new()
	lab.text = _paths_text()
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.custom_minimum_size.x = 590
	vb.add_child(lab)
	_scroll_button(vb, "設定ファイル読み込み...", func() -> void: _choose_config_load())
	_scroll_button(vb, "設定ファイル保存...", func() -> void: _choose_config_save())
	_scroll_button(vb, "NeoPHI設定を読み込む...", func() -> void: _choose_neophi_settings())
	_scroll_button(vb, "キャラデータ保存先...", func() -> void: _choose_character_dir())
	_scroll_button(vb, "ログ保存先...", func() -> void: _choose_log_dir())
	_scroll_button(vb, "スクリーンショット保存先...", func() -> void: _choose_screenshot_dir())
	_scroll_button(vb, "グラフィックスフォルダ...", func() -> void: _choose_graphics_dir())
	_scroll_button(vb, "unew展開先...", func() -> void: _choose_unew_root())
	_scroll_button(vb, "設定フォルダを開く", func() -> void:
		OS.shell_open(_global_path(_config_file_path).get_base_dir()))
	_generic_close_button()

func _choose_character_dir() -> void:
	_show_file_dialog("キャラデータの保存先フォルダを選択", FileDialog.FILE_MODE_OPEN_DIR,
		_character_dir_path, "", [],
		func(path: String) -> void:
			_character_dir_path = path
			_save_config()
			_refresh_characters()
			_log("キャラデータ保存先: " + path))


func _choose_screenshot_dir() -> void:
	_show_file_dialog("スクリーンショットの保存先フォルダを選択", FileDialog.FILE_MODE_OPEN_DIR,
		_screenshot_dir_path, "", [],
		func(path: String) -> void:
			_screenshot_dir_path = path
			_save_config()
			_log("スクリーンショット保存先: " + path))


func _choose_unew_root() -> void:
	_show_file_dialog("unew展開先フォルダを選択", FileDialog.FILE_MODE_OPEN_DIR,
		_unew_root_path, "", [],
		func(path: String) -> void:
			_unew_root_path = path
			_save_config()
			_reload_graphics()
			_log("unew展開先: " + path))


func _apply_saved_window_size() -> void:
	# NeoPHI restores the saved window size at startup
	# ([Disp] WindowWidth/WindowHeight, default 1280x1024) and
	# caps it at the largest screen.  PHIA never read it, so it
	# stayed at the small initial window (2026-12-23 report).
	if DisplayServer.get_name() == "headless":
		return
	var max_w := 0
	var max_h := 0
	for i in DisplayServer.get_screen_count():
		var sc := DisplayServer.screen_get_size(i)
		max_w = maxi(max_w, sc.x)
		max_h = maxi(max_h, sc.y)
	if max_w > 0 and max_h > 0:
		get_window().max_size = Vector2i(max_w, max_h)
		get_window().size = Vector2i(mini(_window_width, max_w),
			mini(_window_height, max_h))
	else:
		get_window().size = Vector2i(_window_width, _window_height)


func _load_neophi_ini_common() -> void:
	# NeoPHI.ini common keys are read first; phia.ini [phia]
	# values then override them. PHIA-only settings never rewrite
	# NeoPHI.ini, so the same folder can be shared.
	var candidates: Array = [_app_dir().path_join("NeoPHI.ini"), "user://NeoPHI.ini"]
	for root_v in _asset_bases():
		candidates.append(String(root_v).path_join("NeoPHI.ini"))
	for path_v in candidates:
		var path := String(path_v)
		if not FileAccess.file_exists(path):
			continue
		var cfg := ConfigFile.new()
		if cfg.load(path) != OK:
			continue
		_config["host"] = String(cfg.get_value("Connection", "Host", ""))
		_config["port"] = str(int(cfg.get_value("Connection", "Port", 20017)))
		_view_size = 121 if int(cfg.get_value("Map", "MapSize", 315)) == 121 else 315
		_map_zoom_mode = 1 if int(cfg.get_value("Map", "ZoomMode", 0)) == 1 else 0
		_map_zoom_fixed = clampi(int(cfg.get_value("Map", "ZoomFixed", 3)), 1, 8)
		_automap_enabled = bool(cfg.get_value("Map", "AutoMap", true))
		_smooth_scroll = bool(cfg.get_value("Disp", "SmoothMapScroll",
			cfg.get_value("Map", "SmoothMapScroll", true)))
		_map_align = clampi(int(cfg.get_value("Map", "MapAlign", 0)), 0, 2)
		_search_hint_name = bool(cfg.get_value("Map", "SearchHintName", true))
		_disp_magic_enabled = bool(cfg.get_value("Map", "DispMagicClientSide", true))
		_log_scroll = not bool(cfg.get_value("Log", "ScrollStop", false))
		_log_autosave = bool(cfg.get_value("Log", "LogAutoSave", false))
		_log_time = bool(cfg.get_value("Log", "LogDispTime", true))
		_log_image_enabled = bool(cfg.get_value("Log", "LogImageDisp", true))
		var lsd := String(cfg.get_value("Log", "LogSaveDir", "")).strip_edges()
		if lsd != "" and lsd != "user://Logs":
			_log_dir_path = lsd
		_log_html = bool(cfg.get_value("Log", "LogSaveHtml", true))
		_log_filter_on = bool(cfg.get_value("Log", "LogDeleteFilter", true))
		_move_repeat_ms = clampi(int(cfg.get_value("Disp", "MoveRepeatMs", 60)), 0, 500)
		_move_repeat_start_ms = clampi(int(cfg.get_value("Disp", "MoveRepeatStartMs", 200)), 0, 1000)
		_menu_font_size = clampi(int(cfg.get_value("Disp", "MenuFontSize", _menu_font_size)), 10, 48)
		var ww := int(cfg.get_value("Disp", "WindowWidth", 1280))
		_window_width = ww if ww >= 320 else 1280
		var wh := int(cfg.get_value("Disp", "WindowHeight", 1024))
		_window_height = wh if wh >= 240 else 1024
		var icon_size := int(cfg.get_value("Disp", "ToolbarIconSize", 0))
		if icon_size > 0:
			_palette_icon_size = clampi(icon_size, 0, 64)
		_toolbar_cols = int(cfg.get_value("Disp", "ToolbarCols", _toolbar_cols))
		_log_font_manual = clampi(int(cfg.get_value("Disp", "LogFontSize", 0)), 0, 48)
		_chat_font_manual = clampi(int(cfg.get_value("Disp", "InputFontSize", 0)), 0, 48)
		_func_magic_fix = bool(cfg.get_value("Shortcut", "FuncKeyMagicFix", false))
		for i in 7:
			_magic_f[i] = String(cfg.get_value("Shortcut", "MagicF%02d" % (i + 1), ""))
		for i in 5:
			_shortcut_f[i] = String(cfg.get_value("Shortcut", "ShortcutF%02d" % (i + 8), ""))
			_shortcut_cancel[i] = int(cfg.get_value("Shortcut", "ShortcutF%02dListCancel" % (i + 8), 0))
			_list_shortcut_f[i] = String(cfg.get_value("Shortcut", "ListModeShortcutF%02d" % (i + 8), "."))
		_alt_g_word = String(cfg.get_value("Shortcut", "AltGWord", _alt_g_word))
		_loud_asterisk = clampi(int(cfg.get_value("Edit", "LoudlyByAsterisk", 0)), 0, 2)
		_party_ctrl = bool(cfg.get_value("Edit", "PartyTalkByCtrl", true))
		_log_delete_tag = bool(cfg.get_value("Log", "LogSaveDeleteTag", false))
		_log_save_time = bool(cfg.get_value("Log", "LogSaveTextWithTime", true))
		_bgm_enabled = bool(cfg.get_value("Sound", "PlayBgm", true))
		_bgm_deactivate = bool(cfg.get_value("Sound", "PlayBgmDeactivate", false))
		_se_enabled = bool(cfg.get_value("Sound", "PlaySe", true))
		_master_always = bool(cfg.get_value("MasterMagic", "MasterMagicMenu", false))
		# Layout keys shared with NeoPHI.ini (2026-12-23 audit).
		_automap_size_px = clampi(int(cfg.get_value("Map", "AutoMapSize", _automap_size_px)), 128, 512)
		if cfg.has_section_key("Disp", "LogFloatW") and cfg.has_section_key("Disp", "LogFloatH"):
			var lw := float(cfg.get_value("Disp", "LogFloatW", 0))
			var lh := float(cfg.get_value("Disp", "LogFloatH", 0))
			if lw > 0.0 and lh > 0.0:
				_log_rect_cfg = Rect2(float(cfg.get_value("Disp", "LogFloatX", 0)), float(cfg.get_value("Disp", "LogFloatY", 0)), lw, lh)
		if cfg.has_section_key("Disp", "InputFloatW") and cfg.has_section_key("Disp", "InputFloatH"):
			var iw := float(cfg.get_value("Disp", "InputFloatW", 0))
			var ih := float(cfg.get_value("Disp", "InputFloatH", 0))
			if iw > 0.0 and ih > 0.0:
				_chat_rect_cfg = Rect2(float(cfg.get_value("Disp", "InputFloatX", 0)), float(cfg.get_value("Disp", "InputFloatY", 0)), iw, ih)
		if cfg.has_section_key("Disp", "TalkButtonX") and cfg.has_section_key("Disp", "TalkButtonY"):
			var bx := float(cfg.get_value("Disp", "TalkButtonX", -1))
			var by := float(cfg.get_value("Disp", "TalkButtonY", -1))
			if bx >= 0.0 and by >= 0.0:
				_talk_pos_cfg = Vector2(bx, by)
		if cfg.has_section_key("Disp", "ToolbarX") and cfg.has_section_key("Disp", "ToolbarY"):
			var tx := float(cfg.get_value("Disp", "ToolbarX", -1))
			var ty := float(cfg.get_value("Disp", "ToolbarY", -1))
			if tx >= 0.0 and ty >= 0.0:
				_toolbar_pos_cfg = Vector2(tx, ty)
		return


func _load_config(path: String = "") -> bool:
	if path == "":
		path = _config_file_path
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		# Migrate the old user://phia.ini once; new saves go to
		# the visible default beside the app.
		if path == _default_config_path() and path != "user://phia.ini" and cfg.load("user://phia.ini") == OK:
			pass
		else:
			return false
	_config_file_path = path
	_load_neophi_ini_common()
	_view_size = 121 if int(cfg.get_value("phia", "view_size", 315)) == 121 else 315
	_tod_enabled = bool(cfg.get_value("phia", "tod", true))
	_bgm_enabled = bool(cfg.get_value("phia", "bgm", true))
	_se_enabled = bool(cfg.get_value("phia", "se", true))
	_automap_enabled = bool(cfg.get_value("phia", "automap", true))
	if cfg.has_section_key("Map", "SmoothMapScroll"):
		_smooth_scroll = bool(cfg.get_value("Map", "SmoothMapScroll", true))
	if cfg.has_section_key("phia", "search_hint_name"):
		_search_hint_name = bool(cfg.get_value("phia", "search_hint_name", true))
	_log_image_enabled = bool(cfg.get_value("phia", "log_image", true))
	_disp_magic_enabled = bool(cfg.get_value("phia", "disp_magic", true))
	_log_time = bool(cfg.get_value("phia", "log_time", true))
	_log_scroll = bool(cfg.get_value("phia", "log_scroll", true))
	_log_html = bool(cfg.get_value("phia", "log_html", true))
	_log_filter_on = bool(cfg.get_value("phia", "log_filter", true))
	_log_autosave = bool(cfg.get_value("phia", "log_autosave", false))
	_master_always = bool(cfg.get_value("phia", "master_always", false))
	_move_repeat_ms = clampi(int(cfg.get_value("phia", "move_repeat_ms", 60)), 0, 500)
	_move_repeat_start_ms = clampi(int(cfg.get_value("phia", "move_repeat_start_ms", 200)), 0, 1000)
	_log_font_manual = clampi(int(cfg.get_value("phia", "log_font", 0)), 0, 48)
	_chat_font_manual = clampi(int(cfg.get_value("phia", "chat_font", 0)), 0, 48)
	if float(cfg.get_value("phia", "log_w", 0)) > 0.0:
		_log_rect_cfg = Rect2(float(cfg.get_value("phia", "log_x", 0)), float(cfg.get_value("phia", "log_y", 0)), float(cfg.get_value("phia", "log_w", 0)), float(cfg.get_value("phia", "log_h", 0)))
	if float(cfg.get_value("phia", "chat_w", 0)) > 0.0:
		_chat_rect_cfg = Rect2(float(cfg.get_value("phia", "chat_x", 0)), float(cfg.get_value("phia", "chat_y", 0)), float(cfg.get_value("phia", "chat_w", 0)), float(cfg.get_value("phia", "chat_h", 0)))
	_toolbar_cols = int(cfg.get_value("phia", "toolbar_cols", 0))
	_layout_v = int(cfg.get_value("phia", "layout_v", 0))
	if _layout_v < 3:
		# v0.1.7 NeoPHI size parity: old PHIA auto-placement and
		# oversized defaults must not fossilise.  Intentional
		# NeoPHI.ini values were already read above.
		_toolbar_cols = 0
		_log_time = true
		if int(cfg.get_value("phia", "menu_font", 20)) == 18:
			_menu_font_size = 20
		if int(cfg.get_value("phia", "palette_icon", 0)) == 34:
			_palette_icon_size = 0
	else:
		_menu_font_size = clampi(int(cfg.get_value("phia", "menu_font", _menu_font_size)), 10, 48)
		_palette_icon_size = clampi(int(cfg.get_value("phia", "palette_icon", _palette_icon_size)), 0, 64)
	_tab_font_size = _menu_font_size
	_automap_size_px = clampi(int(cfg.get_value("phia", "automap_size", _automap_size_px)), 128, 512)
	if cfg.has_section_key("phia", "window_w"):
		var pww := int(cfg.get_value("phia", "window_w", 1280))
		_window_width = pww if pww >= 320 else 1280
	if cfg.has_section_key("phia", "window_h"):
		var pwh := int(cfg.get_value("phia", "window_h", 1024))
		_window_height = pwh if pwh >= 240 else 1024
	_shadow_enabled = bool(cfg.get_value("phia", "shadow", true))
	_log_delete_tag = bool(cfg.get_value("phia", "log_delete_tag", false))
	_log_save_time = bool(cfg.get_value("phia", "log_save_time", true))
	if cfg.has_section_key("phia", "talk_x"):
		_talk_pos_cfg = Vector2(float(cfg.get_value("phia", "talk_x", -1)), float(cfg.get_value("phia", "talk_y", -1)))
	if cfg.has_section_key("phia", "map_zoom_mode"):
		_map_zoom_mode = 1 if int(cfg.get_value("phia", "map_zoom_mode", 0)) == 1 else 0
		_map_zoom_fixed = clampi(int(cfg.get_value("phia", "map_zoom_fixed", 3)), 1, 8)
	elif cfg.has_section_key("phia", "map_fit_window"):
		# Migrate the old PHIA percent form: fit stays fit, a fixed
		# percent becomes the nearest NeoPHI integer zoom.
		_map_zoom_mode = 0 if bool(cfg.get_value("phia", "map_fit_window", true)) else 1
		_map_zoom_fixed = clampi(int(round(3.0 * float(clampi(int(cfg.get_value("phia", "map_fixed_scale", 100)), 40, 250)) / 100.0)), 1, 8)
	_alt_g_word = String(cfg.get_value("phia", "alt_g_word", "hi"))
	_party_ctrl = bool(cfg.get_value("phia", "party_ctrl", true))
	_loud_asterisk = clampi(int(cfg.get_value("phia", "loud_asterisk", 0)), 0, 2)
	_func_magic_fix = bool(cfg.get_value("phia", "func_magic_fix", false))
	for i in 5:
		_shortcut_f[i] = String(cfg.get_value("phia", "shortcut_f%d" % (i + 8), ""))
		_shortcut_cancel[i] = int(cfg.get_value("phia", "shortcut_cancel%d" % (i + 8), 0))
		_list_shortcut_f[i] = String(cfg.get_value("phia", "list_shortcut_f%d" % (i + 8), "."))
	for i in 7:
		_magic_f[i] = String(cfg.get_value("phia", "magic_f%d" % (i + 1), ""))
	if not _roof_cli:
		_roof_mode = String(cfg.get_value("phia", "roof_mode", _roof_mode))
	if not _void_cli:
		# v0.1.104: hatch+translucent became the default.
		# A void_style saved by the trial build (no marker)
		# does not override the new default; a choice made
		# from this version on carries the marker and sticks.
		if bool(cfg.get_value("phia", "void_style_chosen", false)):
			_void_style = String(cfg.get_value("phia", "void_style",
				_void_style))
		if not (_void_style in ["trans", "hatchtrans"]):
			# Menu is a single toggle now (checked hatchtrans,
		# unchecked translucent black); old saved black /
		# opaque hatch choices land on the unchecked side.
			_void_style = "trans" if _void_style in ["black", "hatch"] \
				else "hatchtrans"
	_camera_fixed = bool(cfg.get_value("phia", "camera_fixed", false))
	if _camera_fixed:
		_yaw = 0.0
		_yaw_target = 0.0
		_pitch = BASE_PITCH
	_fast_forced = int(cfg.get_value("phia", "fast", -1))
	_log_dir_path = String(cfg.get_value("phia", "log_dir", _log_dir_path))
	_screenshot_dir_path = String(cfg.get_value("phia", "screenshot_dir", _screenshot_dir_path))
	_character_dir_path = String(cfg.get_value("phia", "character_dir", _character_dir_path))
	_unew_root_path = String(cfg.get_value("phia", "unew_root", _unew_root_path))
	var saved_graphics := String(cfg.get_value("phia", "graphics_dir", ""))
	if saved_graphics != "" and not _graphics_cli:
		_graphics_dir = saved_graphics
	# Old invisible defaults move to the visible app folder.
	if _log_dir_path in ["user://logs", "user://Logs", _app_dir().path_join("logs")]:
		_log_dir_path = _app_dir().path_join("Logs")
	if _screenshot_dir_path == "user://screenshots":
		_screenshot_dir_path = _app_dir().path_join("ScreenShot")
	if _character_dir_path == "user://characters" or _character_dir_path == _app_dir().path_join("characters"):
		_character_dir_path = _app_dir()
	if _graphics_dir == _app_dir().path_join("graphics") or DirAccess.open(_global_path(_graphics_dir)) == null:
		_graphics_dir = _app_dir()
	if DirAccess.open(_global_path(_character_dir_path)) == null:
		_character_dir_path = _app_dir()
	if _unew_root_path == "user://":
		_unew_root_path = _app_dir()
	_config = {
		"host": String(cfg.get_value("phia", "host", String(_config.get("host", "")))),
		"port": String(cfg.get_value("phia", "port", String(_config.get("port", "")))),
		"last_config_path": String(cfg.get_value("phia", "last_config_path", "")),
	}
	return true


func _save_config() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("phia", "view_size", _view_size)
	cfg.set_value("phia", "tod", _tod_enabled)
	cfg.set_value("phia", "bgm", _bgm_enabled)
	cfg.set_value("phia", "se", _se_enabled)
	cfg.set_value("phia", "automap", _automap_enabled)
	cfg.set_value("phia", "search_hint_name", _search_hint_name)
	cfg.set_value("phia", "log_image", _log_image_enabled)
	cfg.set_value("phia", "disp_magic", _disp_magic_enabled)
	cfg.set_value("phia", "log_time", _log_time)
	cfg.set_value("phia", "log_scroll", _log_scroll)
	cfg.set_value("phia", "log_html", _log_html)
	cfg.set_value("phia", "log_filter", _log_filter_on)
	cfg.set_value("phia", "log_autosave", _log_autosave)
	cfg.set_value("phia", "master_always", _master_always)
	cfg.set_value("phia", "move_repeat_ms", _move_repeat_ms)
	cfg.set_value("phia", "move_repeat_start_ms", _move_repeat_start_ms)
	cfg.set_value("phia", "log_font", _log_font_manual)
	cfg.set_value("phia", "chat_font", _chat_font_manual)
	if _log_panel != null and _log_rect_cfg.size.x > 0:
		cfg.set_value("phia", "log_x", _log_panel.position.x)
		cfg.set_value("phia", "log_y", _log_panel.position.y)
		cfg.set_value("phia", "log_w", _log_panel.size.x)
		cfg.set_value("phia", "log_h", _log_panel.size.y)
	if _chat_panel != null and _chat_rect_cfg.size.x > 0:
		cfg.set_value("phia", "chat_x", _chat_panel.position.x)
		cfg.set_value("phia", "chat_y", _chat_panel.position.y)
		cfg.set_value("phia", "chat_w", _chat_panel.size.x)
		cfg.set_value("phia", "chat_h", _chat_panel.size.y)
	cfg.set_value("phia", "toolbar_cols", _toolbar_cols)
	cfg.set_value("phia", "layout_v", 3)
	cfg.set_value("phia", "menu_font", _menu_font_size)
	cfg.set_value("phia", "tab_font", _menu_font_size)
	cfg.set_value("phia", "automap_size", _automap_size_px)
	if DisplayServer.get_name() != "headless" and get_window().size.x >= 320 and get_window().size.y >= 240:
		_window_width = get_window().size.x
		_window_height = get_window().size.y
	cfg.set_value("phia", "window_w", _window_width)
	cfg.set_value("phia", "window_h", _window_height)
	cfg.set_value("phia", "shadow", _shadow_enabled)
	cfg.set_value("phia", "log_delete_tag", _log_delete_tag)
	cfg.set_value("phia", "log_save_time", _log_save_time)
	if _talk_button != null:
		cfg.set_value("phia", "talk_x", _talk_pos_cfg.x)
		cfg.set_value("phia", "talk_y", _talk_pos_cfg.y)
	cfg.set_value("phia", "palette_icon", _palette_icon_size)
	cfg.set_value("phia", "map_zoom_mode", _map_zoom_mode)
	cfg.set_value("phia", "map_zoom_fixed", _map_zoom_fixed)
	cfg.set_value("phia", "alt_g_word", _alt_g_word)
	cfg.set_value("phia", "party_ctrl", _party_ctrl)
	cfg.set_value("phia", "loud_asterisk", _loud_asterisk)
	cfg.set_value("phia", "func_magic_fix", _func_magic_fix)
	for i in 5:
		cfg.set_value("phia", "shortcut_f%d" % (i + 8), String(_shortcut_f[i]))
		cfg.set_value("phia", "shortcut_cancel%d" % (i + 8), int(_shortcut_cancel[i]))
		cfg.set_value("phia", "list_shortcut_f%d" % (i + 8), String(_list_shortcut_f[i]))
	for i in 7:
		cfg.set_value("phia", "magic_f%d" % (i + 1), String(_magic_f[i]))
	cfg.set_value("phia", "roof_mode", _roof_mode)
	cfg.set_value("phia", "void_style", _void_style)
	cfg.set_value("phia", "void_style_chosen", true)
	cfg.set_value("phia", "camera_fixed", _camera_fixed)
	cfg.set_value("phia", "log_dir", _log_dir_path)
	cfg.set_value("phia", "screenshot_dir", _screenshot_dir_path)
	cfg.set_value("phia", "character_dir", _character_dir_path)
	cfg.set_value("phia", "unew_root", _unew_root_path)
	cfg.set_value("phia", "graphics_dir", _graphics_dir)
	cfg.set_value("phia", "last_config_path", _config_file_path)
	cfg.set_value("phia", "fast", _fast_forced)
	if _host_edit != null:
		cfg.set_value("phia", "host", _host_edit.text)
		cfg.set_value("phia", "port", _port_edit.text)
	# NeoPHI-format mirror of common settings (same section/key
	# names as NeoPHI.ini); PHIA-only values stay in [phia].
	cfg.set_value("Connection", "Host", _host_edit.text if _host_edit != null else String(_config.get("host", "")))
	cfg.set_value("Connection", "Port", int(_port_edit.text) if _port_edit != null and _port_edit.text.is_valid_int() else 20017)
	cfg.set_value("Skin", "SkinName", "Mine")
	cfg.set_value("Map", "MapSize", _view_size)
	cfg.set_value("Map", "ZoomMode", _map_zoom_mode)
	cfg.set_value("Map", "ZoomFixed", _map_zoom_fixed)
	cfg.set_value("Map", "AutoMap", _automap_enabled)
	cfg.set_value("Map", "SmoothMapScroll", _smooth_scroll)
	cfg.set_value("Map", "MapAlign", _map_align)
	cfg.set_value("Map", "SearchHintName", _search_hint_name)
	cfg.set_value("Map", "DispMagicClientSide", _disp_magic_enabled)
	cfg.set_value("Disp", "MoveRepeatMs", _move_repeat_ms)
	cfg.set_value("Disp", "MoveRepeatStartMs", _move_repeat_start_ms)
	cfg.set_value("Disp", "MenuFontSize", _menu_font_size)
	cfg.set_value("Disp", "WindowWidth", _window_width)
	cfg.set_value("Disp", "WindowHeight", _window_height)
	cfg.set_value("Disp", "ToolbarIconSize", _palette_icon_size)
	cfg.set_value("Disp", "ToolbarCols", _toolbar_cols)
	cfg.set_value("Disp", "LogFontSize", _log_font_manual)
	cfg.set_value("Disp", "InputFontSize", _chat_font_manual)
	cfg.set_value("Log", "LogSaveDir", _log_dir_path)
	cfg.set_value("Log", "LogAutoSave", _log_autosave)
	cfg.set_value("Log", "LogSaveHtml", _log_html)
	cfg.set_value("Log", "LogDeleteFilter", _log_filter_on)
	cfg.set_value("Sound", "PlayBgm", _bgm_enabled)
	cfg.set_value("Sound", "PlayBgmDeactivate", _bgm_deactivate)
	cfg.set_value("MasterMagic", "MasterMagicMenu", _master_always)
	var save_dir := _config_file_path.get_base_dir()
	if save_dir != "":
		DirAccess.make_dir_recursive_absolute(
			ProjectSettings.globalize_path(save_dir) if save_dir.begins_with("user://") else save_dir)
	cfg.save(_config_file_path)
	var default_path := _default_config_path()
	if _config_file_path != default_path:
		# Pointer in the visible default file, so the chosen
		# config file is found next launch.
		var pointer := ConfigFile.new()
		pointer.load(default_path)
		pointer.set_value("phia", "last_config_path", _config_file_path)
		pointer.save(default_path)


func _apply_config_to_ui() -> void:
	if _host_edit == null:
		return
	if String(_config.get("host", "")) != "":
		_host_edit.text = String(_config["host"])
	if String(_config.get("port", "")) != "":
		_port_edit.text = String(_config["port"])
	if _automap_panel != null:
		_automap_panel.visible = _automap_enabled


func _panel(pos: Vector2, width: float) -> Array:
	var panel := PanelContainer.new()
	panel.position = pos
	panel.size = Vector2(width, 0)
	panel.visible = false
	var bg := UiStyle.window_plate_stylebox()
	bg.content_margin_left = 14
	bg.content_margin_right = 14
	bg.content_margin_top = 10
	bg.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", bg)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui_layer.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)
	_make_panel_draggable(panel)
	return [panel, vb]


func _make_panel_draggable(panel: PanelContainer) -> void:
	if panel.has_meta("phia_drag"):
		return
	panel.set_meta("phia_drag", true)
	panel.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index != MOUSE_BUTTON_LEFT:
				return
			if mb.pressed:
				panel.move_to_front()
				# Drag from the top band only, so buttons/fields work.
				if mb.position.y <= 44.0:
					_panel_drag = panel
					_panel_offset = mb.global_position - panel.global_position
					get_viewport().set_input_as_handled()
			elif _panel_drag == panel:
				_panel_drag = null)


func _panel_title(vb: Container, text: String) -> void:
	var lab := Label.new()
	lab.text = text
	lab.add_theme_font_size_override("font_size", 19)
	lab.add_theme_color_override("font_color", Color.WHITE)
	vb.add_child(UiStyle.title_band(lab))


func _build_feature_panels() -> void:
	# NeoPHI list overlay: dark rounded panel, header, ItemList
	# with check icons and selection highlight, cancel only.
	var lp := _panel(Vector2(8, 84), 460)
	_list_panel = lp[0]
	var lvb: VBoxContainer = lp[1]
	_list_header = Label.new()
	_list_header.text = "リスト"
	_list_header.add_theme_font_size_override("font_size", 19)
	_list_header.add_theme_color_override("font_color", Color.WHITE)
	lvb.add_child(UiStyle.title_band(_list_header))
	_list_box = ItemList.new()
	_list_box.select_mode = ItemList.SELECT_SINGLE
	_list_box.allow_reselect = true
	_list_box.add_theme_font_size_override("font_size", 19)
	_list_box.gui_input.connect(_on_list_box_gui_input)
	_list_box.item_selected.connect(func(i: int) -> void: _list_selected = i)
	lvb.add_child(_list_box)
	var close_btn := Button.new()
	UiStyle.apply_metal_button(close_btn)
	close_btn.text = "キャンセル"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(func() -> void: _send_list_answer("."))
	lvb.add_child(close_btn)
	_automap_panel = PanelContainer.new()
	var abg := StyleBoxFlat.new()
	abg.bg_color = Color(0.03, 0.03, 0.05, 0.72)
	abg.border_color = Color(1, 1, 1, 0.45)
	abg.set_border_width_all(1)
	abg.content_margin_left = 0
	abg.content_margin_right = 0
	abg.content_margin_top = 0
	abg.content_margin_bottom = 0
	_automap_panel.add_theme_stylebox_override("panel", abg)
	_automap_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_automap_panel)
	_automap_rect = TextureRect.new()
	_automap_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_automap_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_automap_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_automap_panel.add_child(_automap_rect)
	_automap_north = Label.new()
	_automap_north.text = "N"
	_automap_north.add_theme_color_override("font_color", Color.WHITE)
	_automap_north.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_automap_panel.add_child(_automap_north)
	var ip := _panel(Vector2(340, 90), 600)
	_image_panel = ip[0]
	var ivb: VBoxContainer = ip[1]
	_panel_title(ivb, "画像")
	_image_rect = TextureRect.new()
	_image_rect.custom_minimum_size = Vector2(572, 400)
	_image_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ivb.add_child(_image_rect)
	var iclose := Button.new()
	UiStyle.apply_metal_button(iclose)
	iclose.text = "閉じる"
	iclose.pressed.connect(func() -> void: _image_panel.visible = false)
	ivb.add_child(iclose)


func _send_command(cmd: String) -> void:
	if _online and _net != null:
		for line in cmd.split("\n"):
			_net.send_line(line)


func _show_list_panel(lines: Array) -> void:
	_show_list_overlay(lines)


func _on_chat_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			_show_tag_popup()
			get_viewport().set_input_as_handled()


func _cycle_view_size() -> void:
	_set_view_size(121 if _view_size == 315 else 315)


func _record_automap(w: int, h: int, cells: Array) -> void:
	var world := _world_name if _world_name != "" else "(unknown)"
	if world != _automap_world:
		_automap_world = world
		_automap_cells = (_automap_store.get(world, {}) as Dictionary).duplicate()
	var changed := false
	for y in h:
		for x in w:
			var cell: Dictionary = cells[y * w + x]
			var key := "%d,%d" % [_origin.x + x, _origin.y + y]
			var chip := int(cell.get("chip", 0x20))
			if chip == 0x3F:
				# Invisible/outside-view cells are not terrain:
				# recording them painted the whole automap grey
				# fog instead of black unknown (2026-12-23).
				continue
			if int(_automap_cells.get(key, -1)) != chip:
				_automap_cells[key] = chip
				changed = true
	if changed:
		# No duplicate(): copying the whole explored dict on
		# every step grew with the map and dropped frames.
		_automap_store[world] = _automap_cells
		_automap_dirty = true
		_automap_image_pending = true


func _update_automap_image() -> void:
	if _automap_rect == null:
		return
	var img := Image.create(63, 63, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.03, 0.04, 0.07, 0.72))
	# Every terrain byte has an automap colour (NeoPHI form);
	# unlisted bytes fell back to flat grey and covered the
	# whole recorded area (2026-12-23 live report).
	var colors := {
		0x23: Color(0.55, 0.35, 0.25), 0x48: Color(0.6, 0.62, 0.65),
		0x40: Color(0.45, 0.42, 0.4), 0x5F: Color(0.2, 0.45, 0.8),
		0x5E: Color(0.2, 0.45, 0.8), 0x54: Color(0.2, 0.55, 0.25),
		0x3A: Color(0.35, 0.65, 0.3), 0x2B: Color(0.45, 0.7, 0.35),
		0x20: Color(0.75, 0.7, 0.55), 0x78: Color(0.85, 0.65, 0.2),
		0x25: Color(0.7, 0.55, 0.2), 0x6F: Color(0.8, 0.78, 0.72),
		0x7C: Color(0.65, 0.6, 0.55), 0x3D: Color(0.55, 0.75, 0.8),
		0x5B: Color(0.6, 0.45, 0.3), 0x7B: Color(0.5, 0.35, 0.25),
		0x49: Color(0.55, 0.55, 0.6), 0x2F: Color(0.7, 0.6, 0.45),
		0x3E: Color(0.95, 0.45, 0.75), 0x3C: Color(0.9, 0.8, 0.5),
		0x73: Color(0.75, 0.7, 0.55), 0x2E: Color(0.75, 0.7, 0.55),
		0x21: Color(0.75, 0.7, 0.55), 0x61: Color(0.75, 0.7, 0.55),
		0x24: Color(0.55, 0.35, 0.25), 0x5A: Color(0.6, 0.62, 0.65),
	}
	var self_abs := _origin + _player_cell
	for dy in range(-31, 32):
		for dx in range(-31, 32):
			var key := "%d,%d" % [self_abs.x + dx, self_abs.y + dy]
			if _automap_cells.has(key) and int(_automap_cells[key]) != 0x3F:
				img.set_pixel(dx + 31, dy + 31, colors.get(int(_automap_cells[key]), Color(0.75, 0.7, 0.55)))
	# Self marker like NeoPHI: white ring, red centre.
	for ring in [Vector2i(31, 30), Vector2i(31, 32), Vector2i(30, 31), Vector2i(32, 31)]:
		img.set_pixel(ring.x, ring.y, Color.WHITE)
	img.set_pixel(31, 31, Color(1.0, 0.25, 0.25))
	_automap_rect.texture = ImageTexture.create_from_image(img)
	if _automap_north != null:
		var scale_f := clampf(float(_automap_size_px) / 256.0, 0.75, 1.75)
		_automap_north.add_theme_font_size_override("font_size", int(round(14.0 * scale_f)))
		_automap_north.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
		_automap_north.position = Vector2(4.0, 2.0)


func _update_compass() -> void:
	if _compass_view != null:
		_compass_view.set_north_angle(_yaw,
			"北固定" if _camera_fixed or absf(fposmod(_yaw + 180.0, 360.0) - 180.0) < 0.5 else "回転")
		_compass_view.visible = (_online or _connecting or _explicit_map) and _map_w_now > 0
	if _compass_label != null:
		_compass_label.visible = false


func _cursor_texture(cursor_name: String) -> Variant:
	# Skin Cursor/<name>.cur (white direction pointer, NeoPHI
	# form).  Bundled Skins/Mine/Cursor/*.cur; user skin first
	# via the asset bases.  Falls back to a drawn white arrow.
	if _cursor_cache.has(cursor_name):
		return _cursor_cache[cursor_name]
	var result: Variant = null
	for base_v in _asset_bases():
		var base := String(base_v).trim_suffix("/")
		for rel in ["Skins/Mine/Cursor/" + cursor_name + ".cur",
				"Cursor/" + cursor_name + ".cur"]:
			var path: String = base + "/" + String(rel)
			if FileAccess.file_exists(path):
				var decoded := SkinFiles.decode_cur(
					FileAccess.get_file_as_bytes(path))
				if not decoded.is_empty():
					result = {"texture": ImageTexture.create_from_image(decoded["image"]),
						"hotspot": decoded["hotspot"]}
					break
		if result != null:
			break
	if result == null:
		result = _fallback_cursor(cursor_name)
	_cursor_cache[cursor_name] = result
	return result


func _fallback_cursor(cursor_name: String) -> Dictionary:
	# White arrow with black outline, pointing the named way.
	var dirs := {"MouseUp": Vector2(0, -1), "MouseDown": Vector2(0, 1),
		"MouseLeft": Vector2(-1, 0), "MouseRight": Vector2(1, 0),
		"MouseUpLeft": Vector2(-1, -1), "MouseUpRight": Vector2(1, -1),
		"MouseDownLeft": Vector2(-1, 1), "MouseDownRight": Vector2(1, 1)}
	var d: Vector2 = (dirs.get(cursor_name, Vector2(0, -1)) as Vector2).normalized()
	var side := Vector2(-d.y, d.x)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var rel := Vector2(x - 16, y - 16)
			var along := rel.dot(d)
			var across := absf(rel.dot(side))
			var half_w := clampf((14.0 - along) * 0.55, 0.0, 11.0)
			if along > -13.0 and along < 14.0 and across <= half_w:
				img.set_pixel(x, y, Color.WHITE if across <= half_w - 2.0 else Color.BLACK)
	return {"texture": ImageTexture.create_from_image(img),
		"hotspot": Vector2i(16, 16)}


func _refresh_mouse_cursor() -> void:
	# White direction pointer over the map within mouse-move
	# range (self +-3 cells, NeoPHI), pointing the screen way
	# the click would move; default arrow elsewhere / over UI.
	var want := ""
	if _online and _camera != null and _player_cell.x >= 0 \
			and get_viewport().gui_get_hovered_control() == null:
		var pos := get_viewport().get_mouse_position()
		var from := _camera.project_ray_origin(pos)
		var dir := _camera.project_ray_normal(pos)
		if absf(dir.y) > 0.001:
			var t := -from.y / dir.y
			if t >= 0.0:
				var hit := from + dir * t
				var cell := Vector2i(
					int(round(hit.x + float(_map_w - 1) / 2.0)),
					int(round(hit.z + float(_map_h - 1) / 2.0)))
				var dx := cell.x - _player_cell.x
				var dy := cell.y - _player_cell.y
				if maxi(absi(dx), absi(dy)) <= 3 and (dx != 0 or dy != 0):
					var player_screen := _camera.unproject_position(
						_cell_pos(_player_cell.x, _player_cell.y))
					var v := pos - player_screen
					var names := ["MouseRight", "MouseDownRight", "MouseDown",
						"MouseDownLeft", "MouseLeft", "MouseUpLeft",
						"MouseUp", "MouseUpRight"]
					var idx := int(round(fposmod(atan2(v.y, v.x), TAU) / (PI / 4.0))) % 8
					want = names[idx]
	if want == _cursor_now:
		return
	_cursor_now = want
	if want.is_empty():
		Input.set_custom_mouse_cursor(null)
	else:
		var cursor: Variant = _cursor_texture(want)
		Input.set_custom_mouse_cursor(cursor["texture"],
			Input.CURSOR_ARROW, cursor["hotspot"])


func _mouse_move_to(screen_pos: Vector2) -> void:
	if not _online or _camera == null or _player_cell.x < 0:
		return
	var from := _camera.project_ray_origin(screen_pos)
	var dir := _camera.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.001:
		return
	var t := -from.y / dir.y
	if t < 0.0:
		return
	var hit := from + dir * t
	var cell := Vector2i(
		int(round(hit.x + float(_map_w - 1) / 2.0)),
		int(round(hit.z + float(_map_h - 1) / 2.0)))
	var dx := clampi(cell.x - _player_cell.x, -3, 3)
	var dy := clampi(cell.y - _player_cell.y, -3, 3)
	_mouse_move_queue.clear()
	while dx != 0 or dy != 0:
		if absi(dx) >= absi(dy) and dx != 0:
			_mouse_move_queue.append(Vector2i(signi(dx), 0))
			dx -= signi(dx)
		else:
			_mouse_move_queue.append(Vector2i(0, signi(dy)))
			dy -= signi(dy)
	_mouse_move_next_msec = 0


func _sound_roots() -> Array:
	var roots: Array = []
	var add_root := func(path: String) -> void:
		if path != "" and not roots.has(path):
			roots.append(path)
	for root_v in _asset_bases():
		add_root.call(String(root_v))
	add_root.call("user://")
	if _graphics_dir != "":
		add_root.call(_graphics_dir)
		add_root.call(_graphics_dir.get_base_dir())
	for cand in _graphics_candidates():
		add_root.call(String(cand).get_base_dir())
	return roots


func _find_sound(rel: String) -> String:
	var normalized := rel.replace("\\", "/")
	# BGM is pre-recorded audio only (2026-12-23 user decision:
	# stop realtime MIDI).  A server request for foo.mid resolves
	# to foo.ogg/.mp3/.wav in sound/bgm; the .mid itself is never
	# played.  Case-insensitive stem match covers server casing.
	var file_name := normalized.get_file()
	var stem := file_name.get_basename()
	var ext := file_name.get_extension().to_lower()
	var wanted: Array = []
	if ext in ["mid", "midi", ""]:
		for audio_ext in ["ogg", "mp3", "wav"]:
			wanted.append(stem + "." + audio_ext)
	else:
		wanted.append(file_name)
	for root_v in _sound_roots():
		var root := String(root_v).trim_suffix("/")
		for want_v in wanted:
			var want := String(want_v)
			for path in [root + "/sound/bgm/" + want,
					root + "/" + normalized.get_base_dir().path_join(want) \
						if normalized.contains("/") else root + "/" + want,
					root + "/sound/se/" + want]:
				if FileAccess.file_exists(path):
					return path
		# Case-insensitive fallback inside sound/bgm.
		var dir := DirAccess.open(root + "/sound/bgm")
		if dir != null:
			for entry in dir.get_files():
				if entry.get_basename().to_lower() == stem.to_lower() \
						and entry.get_extension().to_lower() in ["ogg", "mp3", "wav"]:
					return root + "/sound/bgm/" + entry
	return ""


func _load_audio(path: String) -> AudioStream:
	var ext := path.get_extension().to_lower()
	if ext == "wav":
		return AudioStreamWAV.load_from_file(path)
	if ext == "ogg":
		return AudioStreamOggVorbis.load_from_file(path)
	if ext == "mp3":
		var stream := AudioStreamMP3.new()
		stream.data = FileAccess.get_file_as_bytes(path)
		return stream
	return null


func _bgm_suspended() -> bool:
	# NeoPHI bgm_suspended(): not open / transferring / settle wait.
	if not _online and not _connecting:
		return true
	if _connecting:
		return true
	return Time.get_ticks_msec() < _bgm_busy_until


func _bgm_gate_tick() -> void:
	if not _online and not _connecting:
		_net_events_this_frame = 0
		return
	# NeoPHI: a flowing receive burst extends the settle wait;
	# a few lines (speech echo) do not.
	# NeoPHIの判定は「受信が溜まっている量」で、処理した件数
	# ではない。PHIAは処理件数で判定していたため、通常プレイ
	# 中の受信バーストでもゲートが閉じて曲がブツっと止まり、
	# 1.2秒後にシーク再開していた。接続・世界移動の間だけ
	# 伸ばし、終わってから BGM_SETTLE_MSEC 後に鳴らす。
	if _connecting:
		_bgm_busy_until = Time.get_ticks_msec() + BGM_SETTLE_MSEC
	_net_events_this_frame = 0
	if _bgm_suspended():
		if not _bgm_gate_paused and _bgm_current != "":
			# Pause, keeping the position (NeoPHI bgm_pause).
			if _bgm_player != null and _bgm_player.playing:
				_bgm_player.stream_paused = true
			_bgm_gate_paused = true
	elif _bgm_gate_paused:
		_bgm_gate_paused = false
		var want := _bgm_override if _bgm_override != "" else _bgm_area
		if want != "" and want == _bgm_current and _bgm_player != null \
				and _bgm_player.stream != null:
			_bgm_player.stream_paused = false
		elif want != "":
			_bgm_current = ""
			_refresh_bgm()


func _refresh_bgm() -> void:
	if _bgm_suspended():
		# Remember the wanted track; the gate tick starts it once
		# processing settles (NeoPHI _apply_tab_bgm).
		_bgm_gate_paused = true
		return
	_play_bgm_named(_bgm_override if _bgm_override != "" else _bgm_area)


func _play_se_file(file_name: String) -> void:
	_ensure_assets_sound()
	if not _se_enabled:
		return
	_sound_engine.play_se_entry(file_name, false)


func _play_se_for_line(line: String) -> void:
	_ensure_assets_sound()
	_sound_engine.se_enabled = _se_enabled
	_sound_engine.play_for_line(line)


func _apply_fx(event: Dictionary) -> void:
	var kind := String(event.get("kind", ""))
	var args := String(event.get("args", ""))
	var parts := args.split(" ", false)
	match kind:
		"text":
			if parts.size() >= 4:
				_fx_label.text = " ".join(parts.slice(3))
				_fx_label.add_theme_font_size_override(
					"font_size", clampi(int(parts[1]), 14, 72))
				_fx_label.visible = true
				_fx_until = _time + maxf(float(parts[2]) / 1000.0, 0.5)
		"textoff":
			_fx_label.visible = false
		"dark":
			if parts.size() >= 3:
				var level := clampf(float(parts[0]) / 100.0, 0.0, 1.0)
				_fx_rect.color = Color(0, 0, 0, level)
				_fx_rect.visible = true
				_fx_until = _time + maxf(float(parts[1]) / 1000.0, 0.5)
		"wipe":
			_fx_rect.color = Color(0, 0, 0, 1)
			_fx_rect.visible = true
			_fx_until = _time + 0.45
		"shake":
			if parts.size() >= 2:
				_shake_amp = clampf(float(parts[0]) / 100.0, 0.02, 0.5)
				_shake_until = _time + maxf(float(parts[1]) / 1000.0, 0.2)
		"glow":
			_fx_rect.color = Color(1, 0.95, 0.75, 0.35)
			_fx_rect.visible = true
			_fx_until = _time + maxf(float(args) / 1000.0, 0.3)
		"clear":
			_fx_rect.visible = false
			_fx_label.visible = false
			_fx_image.visible = false
			_fx_until = 0.0
		"se":
			if parts.size() >= 1:
				var count := clampi(int(parts[1]), 1, 10) \
					if parts.size() >= 2 else 1
				for i in count:
					_play_se_file("sound/se/" + parts[0] + ".wav")
		"bgm":
			if args.strip_edges() == "off":
				_bgm_override = ""
			else:
				_bgm_override = args.strip_edges()
				if not _bgm_override.contains("."):
					_bgm_override += ".mid"
			_refresh_bgm()
		"scene":
			pass  # phantom view: board only, no log notice
		"img":
			if parts.size() >= 4:
				_fx_request_image(parts[0], parts[1], parts[2],
					int(parts[3]))
		"imgdata":
			if parts.size() >= 3:
				_fx_img_asm = {"name": parts[0], "total": int(parts[1]),
					"hash": parts[2], "chunks": {}}
		"imgchunk":
			if parts.size() >= 3 and not _fx_img_asm.is_empty() \
					and String(_fx_img_asm.get("name", "")) == parts[0]:
				(_fx_img_asm["chunks"] as Dictionary)[int(parts[1])] = \
					Marshalls.base64_to_raw(parts[2])
		"imgend":
			_fx_finish_image(args.strip_edges())


func _fnv1a_hex(data: PackedByteArray) -> String:
	var h := 2166136261
	for b in data:
		h = ((h ^ b) * 16777619) & 0xFFFFFFFF
	return "%08x" % h


func _fx_request_image(where: String, img_name: String,
		hash_str: String, dur: int) -> void:
	var path := "user://fx_cache/%s.%s.bmp" % [img_name, hash_str]
	if FileAccess.file_exists(path):
		var bytes := FileAccess.get_file_as_bytes(path)
		if _fnv1a_hex(bytes) == hash_str:
			_fx_show_image(where, bytes, dur)
			return
	if not _fx_img_wait.has(img_name):
		_fx_img_wait[img_name] = {"where": where, "dur": dur}
		if _net != null:
			_net.send_line("#ex-fx get " + img_name)


func _fx_finish_image(img_name: String) -> void:
	if _fx_img_asm.is_empty() \
			or String(_fx_img_asm.get("name", "")) != img_name:
		return
	var chunks: Dictionary = _fx_img_asm["chunks"]
	var seqs := chunks.keys()
	seqs.sort()
	var bytes := PackedByteArray()
	for seq in seqs:
		bytes.append_array(chunks[seq])
	var total := int(_fx_img_asm.get("total", 0))
	var hash_str := String(_fx_img_asm.get("hash", ""))
	_fx_img_asm = {}
	if bytes.size() != total or _fnv1a_hex(bytes) != hash_str:
		_fx_img_wait.erase(img_name)
		return
	DirAccess.make_dir_recursive_absolute("user://fx_cache")
	var f := FileAccess.open(
		"user://fx_cache/%s.%s.bmp" % [img_name, hash_str],
		FileAccess.WRITE)
	if f != null:
		f.store_buffer(bytes)
		f.close()
	if _fx_img_wait.has(img_name):
		var wait: Dictionary = _fx_img_wait[img_name]
		_fx_img_wait.erase(img_name)
		_fx_show_image(String(wait["where"]), bytes, int(wait["dur"]))


func _fx_show_image(where: String, bytes: PackedByteArray, dur: int) -> void:
	var img := Image.new()
	if img.load_bmp_from_buffer(bytes) != OK:
		return
	var tex := ImageTexture.create_from_image(img)
	if where == "L":
		_image_rect.texture = tex
		_image_panel.visible = true
	else:
		_fx_image.texture = tex
		_fx_image.visible = true
		_fx_until = _time + maxf(float(dur) / 1000.0, 1.0)


func _apply_disp_magic(event: Dictionary) -> void:
	if not _disp_magic_enabled:
		return
	var sx := int(event.get("sx", 0))
	var sy := int(event.get("sy", 0))
	var ex := int(event.get("ex", 0))
	var ey := int(event.get("ey", 0))
	if sx < 0 or sy < 0 or ex < 0 or ey < 0 \
			or sx >= _map_w or ex >= _map_w \
			or sy >= _map_h or ey >= _map_h:
		return
	var steps := maxi(absi(ex - sx), absi(ey - sy))
	for i in range(steps + 1):
		var t := 0.0 if steps == 0 else float(i) / float(steps)
		var pos := _cell_pos(sx, sy).lerp(_cell_pos(ex, ey), t) \
			+ Vector3(0, 0.8, 0)
		var orb := _sphere(self, pos, 0.12, Color(0.55, 0.8, 1.0, 0.85))
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fx_nodes.append({"node": orb, "ttl": 0.8, "rise": 0.0})


func _maybe_log_image(text: String) -> void:
	if not _log_image_enabled:
		return
	var re := RegEx.new()
	re.compile("/\\*img(?:age)?=(https?://[^\\s*]+)")
	var m := re.search(text)
	if m == null:
		return
	var url := m.get_string(1).trim_suffix(".,;:!?)]}")
	var host := _host_edit.text.strip_edges().to_lower()
	var parsed := url.split("://", false, 1)
	if parsed.size() != 2:
		return
	var authority := parsed[1].split("/", false, 1)[0].split(":", false, 1)[0]
	if authority.to_lower() != host:
		_log("（画像は接続先と同じホストのみ取得します）")
		return
	_pending_image_url = url
	_log("画像を取得中: " + url)
	_image_http.request(url)


func _on_image_http_completed(result: int, code: int,
		_headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300 \
			or body.size() > 2 * 1024 * 1024:
		_log("画像を取得できませんでした")
		return
	var img := Image.new()
	var ok := img.load_png_from_buffer(body) == OK
	if not ok:
		img = Image.new()
		ok = img.load_jpg_from_buffer(body) == OK
	if not ok:
		img = Image.new()
		ok = img.load_webp_from_buffer(body) == OK
	if not ok:
		img = Image.new()
		ok = img.load_bmp_from_buffer(body) == OK
	if not ok:
		_log("画像を復号できませんでした")
		return
	_image_rect.texture = ImageTexture.create_from_image(img)
	_image_panel.visible = true


func _make_register_password() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var chars := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
	var out := ""
	for i in 6:
		out += chars.substr(rng.randi_range(0, chars.length() - 1), 1)
	return out


func _on_register_pressed() -> void:
	var char_name := _reg_name_edit.text
	var byte_len := Cp932.encode(char_name).size()
	var name_error := ""
	if byte_len < 2:
		name_error = "名前が短すぎます。名前は半角英数で2文字以上にして下さい。"
	elif byte_len > 31:
		name_error = "名前が長すぎます。名前は半角英数で31文字以内にして下さい。"
	elif char_name != char_name.strip_edges() or char_name.begins_with("#") or char_name.contains("/*") or char_name.contains("*/"):
		name_error = "その名前は登録できません。入力しなおして下さい。"
	else:
		for i in char_name.length():
			if char_name.unicode_at(i) > 127:
				name_error = "名前に全角文字が含まれています。名前には半角の英数のみを使うことができます"
				break
	if name_error != "":
		_log(name_error)
		_register_panel.visible = true
		return
	var mail := _reg_mail_edit.text.strip_edges()
	for i in mail.length():
		if mail.unicode_at(i) > 127:
			_log("メールアドレスに全角文字が含まれています。メールアドレスは半角の英数のみを使うことができます")
			_register_panel.visible = true
			return
	if not mail.contains("@"):
		mail += "@"
	_reg_mail_edit.text = mail
	var host := ""
	var port := 20017
	var world: Dictionary = {}
	if _register_world_select != null and _register_world_select.selected >= 0 and _register_world_select.selected < _register_worlds.size():
		world = _register_worlds[_register_world_select.selected]
	if world.is_empty() or bool(world.get("address_input", true)):
		var address := _register_address_edit.text.strip_edges() if _register_address_edit != null else ""
		if address == "":
			address = "%s:%s" % [_host_edit.text.strip_edges(), _port_edit.text.strip_edges()]
		var split := address.rsplit(":", false, 1)
		host = String(split[0]) if split.size() > 0 else ""
		port = int(split[1]) if split.size() == 2 and String(split[1]).is_valid_int() else 20017
	else:
		host = String(world.get("address", ""))
		port = int(world.get("port", 20017))
	if host == "" or port < 1 or port > 65535:
		_log("IP アドレスが不正です。")
		_register_panel.visible = true
		return
	var tab_index := _take_pristine_tab_index()
	if tab_index < 0:
		_save_active_tab()
		_tabs.append(_blank_tab(char_name))
		tab_index = _tabs.size() - 1
	_switch_tab(tab_index)
	_register_state = {"name": char_name, "password": _make_register_password(),
		"mail": mail, "host": host, "port": port, "answers": {}}
	_net = PhiNet.new()
	_net.map_size = 57
	_net.desired_map_size = _view_size
	_net.login_override = ["#open newuser", "#version-cli 05107100",
		"#map-iv 15", "#status-iv 30",
		"#ex-switch eagleeye=form", "#map"]
	var tab := _ensure_tab()
	tab["host"] = host
	tab["port"] = port
	tab["char_id"] = ""
	tab["title"] = char_name
	tab["net"] = _net
	var tab_id := int(tab["id"])
	_net.event_received.connect(func(event: Dictionary) -> void:
		_on_tab_net_event(event, tab_id))
	_net.session_error.connect(func(msg: String) -> void:
		_on_tab_log(msg, tab_id))
	_net.session_closed.connect(func() -> void:
		_on_tab_closed(tab_id))
	_register_panel.visible = false
	_refresh_tab_bar()
	_log("新規登録中: " + char_name)
	_net.connect_to(host, port, "newuser")

func _feed_register(line: String) -> void:
	if _register_state.is_empty() or _net == null:
		return
	if not line.begins_with("DM > "):
		return
	var kind := ""
	var answer := ""
	if line.contains("enter your name"):
		kind = "name"
		answer = String(_register_state["name"])
	elif line.contains("enter your password"):
		kind = "password"
		answer = String(_register_state["password"])
	elif line.contains("E-Mail"):
		kind = "mail"
		answer = String(_register_state["mail"])
	elif line.contains("select initial charactor graphic"):
		kind = "graphic"
		answer = "0"
	elif line.begins_with("DM > OK ? [y/n]"):
		kind = "confirm"
		answer = "y"
	if kind == "":
		return
	var answers: Dictionary = _register_state["answers"]
	answers[kind] = int(answers.get(kind, 0)) + 1
	if int(answers[kind]) > 3:
		_log("登録に失敗しました（応答上限）")
		_register_state = {}
		return
	_net.send_line(answer)


func _on_registered(issued_id: String) -> void:
	if issued_id == "":
		return
	var char_name := String(_register_state.get("name", "キャラ"))
	var host := String(_register_state.get("host", _host_edit.text))
	var port := int(_register_state.get("port", int(_port_edit.text)))
	if _test_register == "":
		_show_file_dialog("キャラデータの保存先フォルダを選択",
			FileDialog.FILE_MODE_OPEN_DIR, _character_dir_path, "", [],
			func(path: String) -> void:
				_character_dir_path = path
				var saved2 := _save_character_data(char_name, issued_id, host, port, path)
				_save_config()
				_refresh_characters()
				_log("キャラデータを保存しました: " + path.path_join(saved2 + ".chara")))
	else:
		var saved := _save_character_data(char_name, issued_id, host, port)
		_log("登録完了。キャラデータを保存しました: " + saved)
	_host_edit.text = host
	_port_edit.text = str(port)
	_id_edit.text = issued_id
	_register_state = {}
	_refresh_characters()
	_refresh_presets(false)
	_save_config()
	if _net != null:
		_net.login_override = []
		_net.disconnect_graceful()
	# Reconnect normally in the same tab once the register
	# connection has closed.
	await get_tree().create_timer(0.8).timeout
	_online = false
	_on_connect_pressed()


func _save_log() -> void:
	_choose_log_save()


func _save_screenshot() -> void:
	_choose_screenshot_save()

func _ensure_assets_sound() -> void:
	if _assets == null:
		_assets = GameAssets.new()
		_assets.philly_roots = _asset_bases()
		_assets.graphic_finder = func(nm: String) -> String: return _find_graphic(nm)
		_assets.image_loader = func(path: String) -> Image: return _load_bmp_image(path, true)
	if _sound_engine == null:
		_sound_engine = PhiSoundEngine.new()
		add_child(_sound_engine)
		_sound_engine.setup(_sound_roots())
		_sound_engine.se_enabled = _se_enabled
		_sound_engine.bgm_enabled = _bgm_enabled
		_sound_engine.config_text_loader = func(fn: String, _fb: String = "") -> String: return _load_config_text(fn, "")
		_sound_engine.reload_rules()
		_sound_engine.bgm_play_callback = func(path: String) -> void:
			_bgm_override = path.get_file()
			_play_bgm_path(path)
		_sound_engine.bgm_stop_callback = func() -> void:
			_bgm_override = ""
			_stop_bgm()
		_sound_engine.bgm_current_callback = func() -> String: return _bgm_path


func _tool_window_theme() -> Theme:
	# NeoPHI dialog theme: the embedded Window frame is the same
	# plate as the contents, the embedded title band is removed
	# (title_height 0, empty close icon), and closing/moving are
	# handled by the inner title row.  Without this every tool
	# window showed a grey outer frame and a second close box.
	var theme := Theme.new()
	theme.default_font = ThemeDB.fallback_font
	theme.default_font_size = _menu_font_size
	for type_name in ["Label", "LineEdit", "Button", "CheckBox"]:
		theme.set_font("font", type_name, ThemeDB.fallback_font)
		theme.set_font_size("font_size", type_name, _menu_font_size)
	theme.set_font("font", "RichTextLabel", ThemeDB.fallback_font)
	theme.set_font_size("normal_font_size", "RichTextLabel", _menu_font_size)
	var frame := UiStyle.window_plate_stylebox()
	frame.content_margin_left = 10
	frame.content_margin_top = 6
	frame.content_margin_right = 10
	frame.content_margin_bottom = 8
	theme.set_stylebox("embedded_border", "Window", frame)
	var frame_dim := UiStyle.window_plate_stylebox()
	frame_dim.bg_color.a = 0.78
	frame_dim.content_margin_left = 10
	frame_dim.content_margin_top = 6
	frame_dim.content_margin_right = 10
	frame_dim.content_margin_bottom = 8
	theme.set_stylebox("embedded_unfocused_border", "Window", frame_dim)
	var icon_img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	icon_img.fill(Color(0, 0, 0, 0))
	var empty_icon := ImageTexture.create_from_image(icon_img)
	theme.set_icon("close", "Window", empty_icon)
	theme.set_icon("close_pressed", "Window", empty_icon)
	theme.set_constant("title_height", "Window", 0)
	var panel := UiStyle.window_plate_stylebox()
	panel.content_margin_left = 8
	panel.content_margin_top = 8
	panel.content_margin_right = 8
	panel.content_margin_bottom = 8
	theme.set_stylebox("panel", "AcceptDialog", panel)
	for state_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		theme.set_stylebox(state_name, "Button", UiStyle.metal_button_stylebox(state_name))
	theme.set_color("font_color", "Button", UiStyle.metal_button_font_color("normal"))
	theme.set_color("font_hover_color", "Button", UiStyle.metal_button_font_color("hover"))
	theme.set_color("font_pressed_color", "Button", UiStyle.metal_button_font_color("pressed"))
	theme.set_color("font_disabled_color", "Button", UiStyle.metal_button_font_color("disabled"))
	theme.set_color("font_focus_color", "Button", UiStyle.metal_button_font_color("normal"))
	return theme


func _apply_tool_window_theme(window: Window) -> void:
	if window != null:
		window.theme = _tool_window_theme()


func _show_sound_test() -> void:
	_ensure_assets_sound()
	if _sound_window == null:
		_sound_window = PhiSoundTestWindow.new()
		_sound_window.transparent = true
		_sound_window.title_font = ThemeDB.fallback_font
		_apply_tool_window_theme(_sound_window)
		add_child(_sound_window)
	_sound_window.title_size = _menu_font_size
	var found := _scan_sound_files()
	var se_names: Array = []
	for path_v in found["se"]:
		se_names.append(String(path_v).get_file())
	var bgm_names: Array = []
	for path_v in found["bgm"]:
		bgm_names.append(String(path_v).get_file())
	_sound_window.setup(_sound_engine, _sound_roots(), se_names, bgm_names, _se_enabled, _bgm_enabled)
	_sound_window.show_viewer()


func _cycle_preview() -> void:
	_show_chara_viewer()


# ------------------------------------------------ menu bar / tabs / presets

func _build_menu_bar() -> void:
	_build_neophi_menu_bar()


func _ensure_tab() -> Dictionary:
	if _tabs.is_empty():
		_tabs.append(_blank_tab("未接続"))
		_active_tab = 0
	return _tabs[_active_tab]


func _blank_tab(title: String) -> Dictionary:
	var tab := {"id": _next_tab_id, "title": title, "net": null,
		"online": false, "self": "", "world": "", "area": "",
		"mapset": "", "mapset_defines": {}, "log": [], "entries": [], "last_map": {}, "automap": {},
		"unread": false, "host": "", "port": 0, "char_id": ""}
	_next_tab_id += 1
	return tab


func _tab_by_id(tab_id: int) -> Dictionary:
	for tab in _tabs:
		if int(tab["id"]) == tab_id:
			return tab
	return {}


func _refresh_tab_bar() -> void:
	if _tab_bar == null:
		return
	for child in _tab_bar.get_children():
		_tab_bar.remove_child(child)
		child.queue_free()
	for i in _tabs.size():
		var tab: Dictionary = _tabs[i]
		var holder := HBoxContainer.new()
		holder.add_theme_constant_override("separation", 0)
		_tab_bar.add_child(holder)
		var btn := Button.new()
		btn.toggle_mode = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.button_pressed = i == _active_tab
		var title := String(tab["title"])
		if bool(tab.get("unread", false)):
			title = "! " + title
		btn.text = title
		btn.custom_minimum_size = Vector2(0, 28)
		btn.add_theme_font_size_override("font_size", _tab_font_size)
		if i == _active_tab:
			var active_box := StyleBoxFlat.new()
			active_box.bg_color = Color(0.16, 0.36, 0.88)
			active_box.set_corner_radius_all(4)
			active_box.content_margin_left = 8
			active_box.content_margin_right = 8
			active_box.content_margin_top = 3
			active_box.content_margin_bottom = 3
			for slot in ["normal", "hover", "pressed"]:
				btn.add_theme_stylebox_override(slot, active_box)
			for slot in ["font_color", "font_hover_color", "font_pressed_color"]:
				btn.add_theme_color_override(slot, Color.WHITE)
		var net: PhiNet = tab.get("net")
		var open := net != null and net.is_open()
		btn.modulate = Color(1, 1, 1) if open else Color(0.55, 0.55, 0.55)
		var tab_id := int(tab["id"])
		btn.pressed.connect(func() -> void:
			for j in _tabs.size():
				if int((_tabs[j] as Dictionary)["id"]) == tab_id:
					_switch_tab(j)
					break)
		btn.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseMotion:
				var mm := event as InputEventMouseMotion
				if _tab_drag_id == tab_id and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
					if absf(mm.global_position.x - _tab_drag_start_x) > 8.0:
						_tab_dragging = true
					if _tab_dragging:
						_drag_tab_to(tab_id, mm.global_position.x)
				return
			var mb := event as InputEventMouseButton
			if mb == null:
				return
			if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
				if _tab_drag_id == tab_id:
					_tab_drag_id = -1
					_tab_dragging = false
				return
			if not mb.pressed:
				return
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_tab_drag_id = tab_id
				_tab_drag_start_x = mb.global_position.x
				_tab_dragging = false
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click:
				var t := _tab_by_id(tab_id)
				var n: PhiNet = t.get("net")
				if n == null or not n.is_open():
					_show_connect_dialog(tab_id)
			elif mb.button_index == MOUSE_BUTTON_MIDDLE:
				for j in _tabs.size():
					if int((_tabs[j] as Dictionary)["id"]) == tab_id:
						_close_tab(j)
						break)
		holder.add_child(btn)
		var xbtn := Button.new()
		xbtn.text = "×"
		xbtn.focus_mode = Control.FOCUS_NONE
		xbtn.custom_minimum_size = Vector2(28, 28)
		xbtn.add_theme_font_size_override("font_size", 17)
		xbtn.pressed.connect(func() -> void:
			for j in _tabs.size():
				if int((_tabs[j] as Dictionary)["id"]) == tab_id:
					_close_tab(j)
					break)
		holder.add_child(xbtn)
	var plus := Button.new()
	plus.text = "+"
	plus.tooltip_text = "新しいタブ"
	plus.focus_mode = Control.FOCUS_NONE
	plus.custom_minimum_size = Vector2(32, 28)
	plus.add_theme_font_size_override("font_size", 17)
	plus.pressed.connect(func() -> void: _new_tab())
	_tab_bar.add_child(plus)

func _move_tab(from_index: int, to_index: int) -> void:
	if from_index < 0 or from_index >= _tabs.size() \
			or to_index < 0 or to_index >= _tabs.size() \
			or from_index == to_index:
		return
	var active_id := int((_tabs[_active_tab] as Dictionary)["id"]) \
		if not _tabs.is_empty() else -1
	var tab: Dictionary = _tabs[from_index]
	_tabs.remove_at(from_index)
	_tabs.insert(to_index, tab)
	for i in _tabs.size():
		if int((_tabs[i] as Dictionary)["id"]) == active_id:
			_active_tab = i
			break
	_refresh_tab_bar()


func _drag_tab_to(tab_id: int, global_x: float) -> void:
	# Drag reorder like NeoPHI: the tab swaps with a neighbour
	# once the pointer crosses that neighbour's centre.
	var from_index := -1
	for i in _tabs.size():
		if int((_tabs[i] as Dictionary)["id"]) == tab_id:
			from_index = i
			break
	if from_index < 0 or _tab_bar == null:
		return
	var holders := _tab_bar.get_children()
	for i in mini(_tabs.size(), holders.size()):
		if i == from_index:
			continue
		var holder := holders[i] as Control
		var centre := holder.global_position.x + holder.size.x / 2.0
		if (i < from_index and global_x < centre) \
				or (i > from_index and global_x > centre):
			_move_tab(from_index, i)
			_tab_drag_start_x = global_x
			return


func _save_active_tab() -> void:
	if _tabs.is_empty():
		return
	var tab: Dictionary = _tabs[_active_tab]
	tab["net"] = _net
	tab["online"] = _online
	tab["self"] = _self_name
	tab["world"] = _world_name
	tab["area"] = _area_name
	tab["mapset"] = _mapset
	tab["mapset_defines"] = _mapset_defines.duplicate()
	tab["log"] = _log_lines.duplicate()
	# Shallow: entry dictionaries are never mutated after
	# creation.  The deep copy of up to 2000 entries plus the
	# automap dictionary ran after every single network event
	# (see _on_tab_net_event) and was a main gate-freeze cost.
	tab["entries"] = _log_entries.duplicate()
	tab["automap"] = _automap_cells.duplicate()
	_tab_save_dirty = false
	_tab_save_msec = Time.get_ticks_msec()
	if _self_name != "":
		tab["title"] = _self_name


func _switch_tab(index: int) -> void:
	if index < 0 or index >= _tabs.size():
		return
	_flush_log_buffer()
	if not _pending_map.is_empty() and not _tabs.is_empty():
		(_tabs[_active_tab] as Dictionary)["last_map"] = _pending_map.duplicate()
	_pending_map = {}
	_reapply_pending = false
	_save_active_tab()
	_active_tab = index
	var tab: Dictionary = _tabs[index]
	tab["unread"] = false
	_net = tab["net"]
	_online = bool(tab["online"])
	_self_name = String(tab["self"])
	_world_name = String(tab["world"])
	_area_name = String(tab["area"])
	_mapset = String(tab["mapset"])
	_mapset_defines = (tab.get("mapset_defines", {}) as Dictionary).duplicate()
	_log_lines = (tab["log"] as Array).duplicate()
	_log_entries = (tab.get("entries", []) as Array).duplicate()
	_automap_cells = (tab["automap"] as Dictionary).duplicate()
	_rebuild_log_view()
	_chrome_visible = _online
	_clear_world()
	_board_sig = ""
	_camera_focus_valid = false
	_reset_pet_trails()
	var last_map: Dictionary = tab["last_map"]
	if not last_map.is_empty():
		_apply_map(last_map)
	_connect_panel.visible = false
	_connect_btn.text = "接続"
	_update_master_magic_visibility()
	if String(tab["host"]) != "":
		_host_edit.text = String(tab["host"])
		_port_edit.text = str(int(tab["port"]))
		_id_edit.text = String(tab["char_id"])
	_update_status()
	_refresh_tab_bar()
	_update_automap_image()
	_refresh_connection_chrome()


func _new_tab() -> void:
	# NeoPHI "+" opens the connect dialog; the tab is created
	# only when a character is actually connected.
	_show_connect_dialog(-1)


func _close_tab(index: int) -> void:
	if index < 0 or index >= _tabs.size():
		return
	var tab: Dictionary = _tabs[index]
	var net: PhiNet = tab["net"]
	if net != null and net.is_open():
		net.disconnect_graceful()
	_tabs.remove_at(index)
	if _tabs.is_empty():
		_tabs.append(_blank_tab("未接続"))
	_active_tab = clampi(index, 0, _tabs.size() - 1)
	_switch_tab(_active_tab)


func _refresh_presets(announce: bool) -> void:
	_refresh_characters()
	if announce:
		_log("登録済みキャラクターを%d件読み込みました" % _connect_characters.size()
			if not _connect_characters.is_empty() else "登録済みキャラクターが見つかりませんでした")

func _neophi_presets() -> Array:
	var out: Array = []
	var preset_roots: Array = [_app_dir(), _character_dir_path]
	if _graphics_dir != "":
		preset_roots.append(_graphics_dir)
	for root_v in preset_roots:
		var root := String(root_v)
		var ini := _child_file_ci(root, "NeoPHI.ini")
		if ini != "":
			var cfg := ConfigFile.new()
			if cfg.load(ini) == OK:
				var host := String(cfg.get_value("Connection", "Host", ""))
				var port := int(cfg.get_value("Connection", "Port", 0))
				if host != "" and port > 0:
					out.append({"name": "NeoPHI.ini", "host": host, "port": port, "id": "guest"})
					break
	return out

func _scan_phirc(dir_path: String, out: Array, depth: int) -> void:
	if depth > 3 or out.size() >= 32:
		return
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		var path := dir_path.path_join(sub)
		if sub.to_lower().ends_with(".chara"):
			var entry := _parse_phirc(path.path_join(".phirc"), sub.substr(0, sub.length() - 6))
			if not entry.is_empty():
				out.append(entry)
		elif not sub.begins_with("."):
			_scan_phirc(path, out, depth + 1)

func _on_tab_net_event(event: Dictionary, tab_id: int) -> void:
	var tab := _tab_by_id(tab_id)
	if tab.is_empty():
		return
	if int(_tabs[_active_tab]["id"]) == tab_id:
		_on_net_event(event)
		# Coalesced in _process (250ms) and forced on tab
		# switch: saving here deep-copied the whole log and
		# automap after every event of a gate/login flood.
		_tab_save_dirty = true
		return
	tab["unread"] = true
	match String(event.get("type", "")):
		"notice":
			if event.has("name"):
				tab["self"] = String(event["name"]).strip_edges()
				tab["title"] = tab["self"]
				tab["online"] = true
			if event.has("world"):
				tab["world"] = String(event["world"])
			if event.has("area"):
				tab["area"] = String(event["area"])
			if event.has("mapset"):
				tab["mapset"] = String(event["mapset"])
			if event.has("mapsetDefine"):
				# A background tab's slot defines must be kept with
				# the tab: dropping them left slot cells (the sea
				# outside a Mansion room, Town_Night) rendering in
				# the centre sheet, so the window view turned red
				# carpet (2026-12-24 live report).
				var defs: Dictionary = tab.get("mapset_defines", {})
				var def: Array = event["mapsetDefine"]
				defs[int(def[0])] = String(def[1])
				tab["mapset_defines"] = defs
		"map":
			tab["last_map"] = event.duplicate()
		"message":
			_store_tab_entry(tab, String(event.get("text", "")))
		"list":
			for line in event.get("lines", []):
				_store_tab_entry(tab, String(line))
	_refresh_tab_bar()


func _store_tab_entry(tab: Dictionary, raw: String) -> void:
	var plain := PhiTags.plain_text(raw)
	var channel := "log"
	var body := plain
	if body.begins_with("/**/"):
		body = body.substr(4)
	if body.begins_with("[") and body.contains("] >"):
		channel = "priv"
	(tab["log"] as Array).append(plain)
	var entries: Array = tab.get("entries", [])
	var dt := Time.get_time_dict_from_system()
	entries.append({"channel": channel, "prefix": _log_prefix(channel),
		"plain": plain, "raw": raw, "display": plain,
		"time": "%02d:%02d" % [int(dt.hour), int(dt.minute)],
		"save_time": "%02d:%02d:%02d" % [int(dt.hour), int(dt.minute), int(dt.second)]})
	while entries.size() > 2000:
		entries.pop_front()
	tab["entries"] = entries


func _on_tab_log(msg: String, tab_id: int) -> void:
	var tab := _tab_by_id(tab_id)
	if tab.is_empty():
		return
	if int(_tabs[_active_tab]["id"]) == tab_id:
		_log(msg)
	else:
		tab["unread"] = true
		_store_tab_entry(tab, msg)
		_refresh_tab_bar()


func _on_tab_closed(tab_id: int) -> void:
	var tab := _tab_by_id(tab_id)
	if tab.is_empty():
		return
	tab["online"] = false
	if int(_tabs[_active_tab]["id"]) == tab_id:
		_on_net_closed()
	else:
		tab["unread"] = true
		_refresh_tab_bar()


func _update_status() -> void:
	if _status_label == null:
		return
	if _online:
		_status_label.text = "%s @ %s / %s%s" % [_self_name, _world_name,
			_area_name, "  " + _hp_text if _hp_text != "" else ""]
	else:
		_status_label.text = "PHIA v" + VERSION + " offline"
	_update_status_bars()


func _reset_camera() -> void:
	# North + 40 degrees; distance (user zoom) is preserved.
	# The character comes to screen centre: dead-zone focus offset
	# is cleared and focus snaps to the player.
	_auto_camera_returning = false
	_yaw_target = 0.0
	_pitch = BASE_PITCH
	if _player_cell.x >= 0:
		_camera_focus_abs = _origin + _player_cell
		_focus_target = _cell_pos(_player_cell.x, _player_cell.y) \
			+ Vector3(0, 0.55, 0)
		_focus = _focus_target


func _rotate_camera(dyaw: float, dpitch: float) -> bool:
	if _camera_fixed:
		return false
	_auto_camera_returning = false
	_yaw_target += dyaw
	_pitch = clampf(_pitch + dpitch, 15.0, 90.0)
	return true



func _note_movement_started() -> void:
	# Movement keeps the camera as-is (user 2026-12-23).  Only
	# camera FIX (north-fixed) eases back to the original north
	# viewpoint when movement starts.
	if not _camera_fixed:
		return
	var now := Time.get_ticks_msec()
	if _last_step_msec == 0 or now - _last_step_msec > 700:
		_auto_camera_returning = true



func _update_auto_camera(delta: float) -> void:
	if not _camera_fixed or not _auto_camera_returning:
		return
	var north := roundf(_yaw_target / 360.0) * 360.0
	var factor := minf(1.0, delta * 2.2)
	_yaw_target = lerpf(_yaw_target, north, factor)
	_pitch = lerpf(_pitch, BASE_PITCH, factor)
	if absf(_yaw_target - north) < 0.05 and absf(_pitch - BASE_PITCH) < 0.05:
		_yaw_target = north
		_pitch = BASE_PITCH
		_auto_camera_returning = false


func _set_camera_fixed(value: bool) -> void:
	_camera_fixed = value
	_auto_camera_returning = false
	if _camera_fixed:
		_yaw_target = 0.0
		_pitch = BASE_PITCH
	for entry_v in _camera_fix_menu_items:
		var entry: Array = entry_v
		(entry[0] as PopupMenu).set_item_checked(int(entry[1]), _camera_fixed)
	_refresh_camera_guide()
	_log("カメラFIX（北向き固定）: " + ("ON" if _camera_fixed else "OFF"))
	_save_config()


func _refresh_camera_guide() -> void:
	if _camera_guide == null:
		return
	var fix := "ON（回転しません）" if _camera_fixed else "OFF"
	_camera_guide.text = "カメラ: 北向き基本 / Shift+WASD 回転・俯角 / Shift+Q・E ズーム\nShift+R 北へ戻す / Shift+C 屋根ON/OFF / Ctrl+Shift+方向キー / ドラッグ・ホイール\n移動してもカメラはそのまま（FIX時のみ北へ戻る） / カメラFIX " + fix + "（表示メニュー） / Tab チャット" + ("\n" + _graphics_status_text if _graphics_status_text != "" else "")


func _toggle_shadow() -> void:
	_shadow_enabled = not _shadow_enabled
	_apply_shadow()
	_save_config()
	_refresh_menu_checks()


func _apply_shadow() -> void:
	# Shadow ON/OFF must not change brightness.  In Godot's
	# Compatibility renderer, lights with shadows enabled are
	# brighter than the same light with shadows disabled (the
	# shadow path uses sRGB lighting; known engine issue), so
	# shadow_enabled=false darkened the whole screen (~0.70x on
	# the ground in local measurement).  Keep the light
	# shadow-enabled at all times and switch only the shadow
	# opacity; when OFF also shrink the shadow camera to a
	# pinhole (orthogonal, max distance ~0, caster mask 0) so the
	# shadow pass has essentially no casters to draw and the
	# OFF / fast-display performance benefit is kept.
	if _sun != null and is_instance_valid(_sun):
		var on := _shadow_enabled and not _fast_mode
		_sun.shadow_enabled = true
		_sun.shadow_opacity = 1.0 if on else 0.0
		_sun.shadow_blur = 1.6 if on else 0.0
		_sun.directional_shadow_mode = \
			DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if on \
			else DirectionalLight3D.SHADOW_ORTHOGONAL
		_sun.directional_shadow_max_distance = 60.0 if on else 0.01
		_sun.shadow_caster_mask = 0xFFFFFFFF if on else 0


func _cycle_fast() -> void:
	_fast_forced = {-1: 1, 1: 0, 0: -1}.get(_fast_forced, -1)
	_log("高速表示: " + ["自動", "常時", "切"][
		{-1: 0, 1: 1, 0: 2}[_fast_forced]])
	_save_config()


func _toggle_roof() -> void:
	# Option menu ON/OFF.  OFF (default) is eaves only; ON shows
	# roofs (correspondence-marked and inferred buildings; glass
	# buildings never get a roof).  Saved in phia.ini.
	_roof_mode = "auto" if _roof_mode == "eaves" else "eaves"
	_roof_sig = ""
	_board_sig = ""
	_log("屋根表示: " + ("ON" if _roof_mode != "eaves" else "OFF（軒のみ）"))
	_save_config()
	_refresh_menu_checks()


func _cycle_roof() -> void:
	_toggle_roof()


func _toggle_eagle() -> void:
	if _online and _net != null:
		_net.send_line("cast")
		_net.send_line("eagle eye")


func _reload_graphics() -> void:
	_bgm_missing = ""
	_asset_bases_cache.clear()
	_button_icon_cache.clear()
	_refresh_toolbar_icons()
	_graphic_cache.clear()
	_graphic_index.clear()
	_candidates_cache.clear()
	_palette_cache.clear()
	_part_cache.clear()
	_voxel_cache.clear()
	_pet_sheet_img = null
	_pet_mesh_cache.clear()
	if _assets != null:
		_assets.philly_roots = _asset_bases()
		_assets.clear_cache()
	_board_sig = ""
	_graphic_guidance_shown = false
	_refresh_characters()
	_rebuild_character_menu()
	_log("グラフィックを再読込しました。\n" + _graphics_status())


# ------------------------------------------------ saved character data
## Philly/NeoPHI compatible: <root>/<NN_name>.chara/.phirc
## (line1 ID, line2 host:port, optional line3 return address).
## PHIA reads existing NeoPHI/Philly data and writes new data
## under user://characters.

func _parse_phirc(path: String, display_name: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		_character_diagnostics.append(display_name + ": .phirc がありません")
		return {}
	var lines := Cp932.decode(FileAccess.get_file_as_bytes(path)).replace("\r", "").split("\n")
	if lines.size() < 2 or lines[0].strip_edges() == "":
		_character_diagnostics.append(display_name + ": .phirc のID行が読めません")
		return {}
	var addr_line := lines[1].strip_edges()
	var host := addr_line
	var port := 20017
	var cut := -1
	for i in addr_line.length():
		var c := addr_line.unicode_at(i)
		if c == 0x3A or c == 0x20 or c == 0x09:
			cut = i
			break
	if cut >= 0:
		host = addr_line.substr(0, cut)
		var rest := addr_line.substr(cut).strip_edges().trim_prefix(":").strip_edges()
		if rest.is_valid_int():
			port = int(rest)
	if host == "":
		_character_diagnostics.append(display_name + ": .phirc の接続先が読めません")
		return {}
	# NeoPHI domain record: use it only when its pair matches line 2.
	var domain_path := path.get_base_dir().path_join(".phidomain")
	if FileAccess.file_exists(domain_path):
		var domain := ""
		var pair := ""
		for line in Cp932.decode(FileAccess.get_file_as_bytes(domain_path)).replace("\r", "").split("\n"):
			if line.begins_with("Domain="):
				domain = line.trim_prefix("Domain=").strip_edges()
			elif line.begins_with("Pair="):
				pair = line.trim_prefix("Pair=").strip_edges()
		if domain != "" and pair == "%s:%d" % [host, port]:
			host = domain
	return {"name": display_name, "host": host, "port": port,
		"id": lines[0].strip_edges(), "path": path}


func _scan_character_root(root: String, out: Array, seen: Dictionary) -> void:
	var dir := DirAccess.open(root)
	if dir == null:
		return
	for sub in dir.get_directories():
		if not sub.to_lower().ends_with(".chara"):
			continue
		var display := sub.substr(0, sub.length() - 6)
		var key := display.to_lower()
		if seen.has(key):
			continue
		var entry := _parse_phirc(root.path_join(sub).path_join(".phirc"), display)
		if not entry.is_empty():
			seen[key] = true
			out.append(entry)


func _character_entries() -> Array:
	# Cached: the Character menu rebuilds on every popup, and a
	# full scan walks every asset root (app folder, Downloads,
	# Desktop, Documents, home...) listing directories and
	# parsing .phirc files, which made only this menu heavy
	# (2026-12-23 live report).  Rescan at most every 60s, or
	# when character data was saved/imported (dirty flag).
	var now := Time.get_ticks_msec()
	if not _character_entries_dirty \
			and now - _character_entries_cache_msec < 60000:
		return _character_entries_cache
	_character_diagnostics.clear()
	var out: Array = []
	var seen: Dictionary = {}
	# NeoPHI layout: *.chara beside the app. Legacy characters/
	# and user data are read too, so old PHIA data still opens.
	# Only the places character data actually lives.  Scanning
	# every asset base (home, Downloads, Desktop, Documents and
	# their subfolders) on menu open took ~2s with ~20 characters
	# registered (2026-12-23 live report).
	var roots: Array = [_character_dir_path, _app_dir(),
		_app_dir().path_join("characters"), "user://", "user://characters"]
	if _graphics_dir != "":
		roots.append(_graphics_dir)
	var scanned := {}
	for root_v in roots:
		var root := _global_path(String(root_v)).simplify_path()
		if scanned.has(root):
			continue
		scanned[root] = true
		_scan_character_root(root, out, seen)
	for entry in _neophi_presets():
		var name := String(entry.get("name", ""))
		if name != "NeoPHI.ini" and not seen.has(name.to_lower()):
			seen[name.to_lower()] = true
			out.append(entry)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.get("name", "")) < String(b.get("name", "")))
	_character_entries_cache = out
	_character_entries_cache_msec = now
	_character_entries_dirty = false
	return out

func _save_character_data(display_name: String, issued_id: String,
		host: String, port: int, root: String = "") -> String:
	# NeoPHI component (phi_characters.gd): .phirc line2 is always
	# the resolved IP, a domain goes to .phidomain paired with it,
	# and an existing 3rd line (return address) is preserved.
	if root == "":
		root = _character_dir_path
	DirAccess.make_dir_recursive_absolute(_global_path(root))
	var used := {}
	for entry in _character_entries():
		used[String(entry["name"]).substr(0, 2)] = true
	var no := 1
	while no <= 99 and used.has("%02d" % no):
		no += 1
	var safe := display_name.replace("/", "-").replace("\\", "-") \
		.replace(":", "-").replace(" ", "-")
	var folder_display := "%02d_%s" % [no, safe]
	if not PhiCharacters.write_phirc(_global_path(root), folder_display,
			issued_id, host, port):
		return ""
	_character_entries_dirty = true
	return folder_display


func _open_character(entry: Dictionary, connect_now: bool) -> void:
	var host := String(entry.get("host", ""))
	var port := int(entry.get("port", 20017))
	var uid := String(entry.get("id", ""))
	var tab_index := -1
	for i in _tabs.size():
		var t: Dictionary = _tabs[i]
		if String(t.get("host", "")) == host and int(t.get("port", 0)) == port and String(t.get("char_id", "")) == uid:
			tab_index = i
			break
	if tab_index < 0:
		tab_index = _take_pristine_tab_index()
	if tab_index < 0:
		_save_active_tab()
		_tabs.append(_blank_tab(String(entry.get("name", "キャラ"))))
		tab_index = _tabs.size() - 1
	_switch_tab(tab_index)
	_host_edit.text = host
	_port_edit.text = str(port)
	_id_edit.text = uid
	var tab := _ensure_tab()
	tab["title"] = String(entry.get("name", "キャラ"))
	tab["host"] = host
	tab["port"] = port
	tab["char_id"] = uid
	_connect_target_tab_id = int(tab["id"])
	_refresh_tab_bar()
	_log("キャラデータを読み込みました: " + String(entry.get("name", "")))
	if connect_now:
		_on_connect_pressed()


func _refresh_characters() -> void:
	_character_entries_dirty = true
	_connect_characters = _character_entries()
	if _char_option == null:
		return
	_char_option.clear()
	_char_option.add_item("（手入力）")
	_char_option.set_item_metadata(0, {})
	for entry_v in _connect_characters:
		var entry: Dictionary = entry_v
		_char_option.add_item(String(entry.get("name", "キャラ")))
		_char_option.set_item_metadata(_char_option.item_count - 1, entry)


func _load_selected_character(connect_now: bool) -> void:
	if _char_option == null or _char_option.selected <= 0:
		_log("登録済みキャラクターを選んでください")
		return
	_open_character(_char_option.get_item_metadata(_char_option.selected),
		connect_now)

func _run_test_tabs() -> void:
	await get_tree().create_timer(5.0).timeout
	var entries := _character_entries()
	if entries.is_empty():
		print("PHIA test: tabs no saved character")
		get_tree().quit()
		return
	_open_character(entries[0], true)
	await get_tree().create_timer(5.0).timeout
	print("PHIA test: tabs count=", _tabs.size(),
		" active=", _active_tab, " self=", _self_name)
	_switch_tab(0)
	await get_tree().create_timer(1.0).timeout
	print("PHIA test: tab0 self=", _self_name, " online=", _online)
	_switch_tab(1)
	await get_tree().create_timer(1.0).timeout
	print("PHIA test: tab1 self=", _self_name, " online=", _online)
	if _shot_path != "":
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		print("PHIA screenshot saved: ", _shot_path, " ", img.get_size())
	get_tree().quit()


func _disconnect_active() -> void:
	if _net != null and _net.is_open():
		_net.disconnect_graceful()


func _v012_init() -> void:
	_appr_item = PhiAppraisal.new(PhiAppraisal.KIND_ITEM,
		_app_dir().path_join("Appraisal"))
	_appr_magic = PhiAppraisal.new(PhiAppraisal.KIND_MAGIC,
		_app_dir().path_join("Appraisal"))
	_load_log_filter()
	_load_automap_store()
	_ensure_assets_sound()
	_http = HTTPRequest.new()
	_http.timeout = 30.0
	_http.request_completed.connect(_on_http_completed)
	add_child(_http)
	_build_generic_panel()
	_build_toolbar()
	_build_talk_button()
	_build_status_compass()
	_place_log_chat()
	_apply_float_fonts()
	if _stress_7 > 0:
		_run_stress_7()
	elif _bench_board != "":
		_run_bench_board()
	elif _test_v012:
		_run_test_v012()
	elif bool(_config.get("update_check", true)):
		_check_update(false)


func _v012_process(_delta: float) -> void:
	_repeat_ticks()
	_update_bubbles()
	_update_name_plates()
	_update_hover_hint()
	if _automap_dirty and Time.get_ticks_msec() - _automap_save_msec > 10000:
		_automap_save_msec = Time.get_ticks_msec()
		_save_automap_store()
		_automap_dirty = false


func _float_box(border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0.62)
	box.border_color = border
	box.set_border_width_all(3)
	box.set_corner_radius_all(10)
	box.content_margin_left = 0
	box.content_margin_right = 0
	box.content_margin_top = 0
	box.content_margin_bottom = 0
	return box


func _float_band(tint: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = tint
	box.corner_radius_top_left = 7
	box.corner_radius_top_right = 7
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	return box


func _make_float(border: Color, tint: Color, title: String) -> Array:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _float_box(border))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui_layer.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vb)
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", _float_band(tint))
	band.mouse_filter = Control.MOUSE_FILTER_STOP
	band.mouse_default_cursor_shape = Control.CURSOR_MOVE
	vb.add_child(band)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(row)
	var lab := Label.new()
	lab.text = title
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lab.add_theme_color_override("font_color", Color.WHITE)
	row.add_child(lab)
	var font_btn := Button.new()
	font_btn.text = "フォントサイズ変更"
	font_btn.focus_mode = Control.FOCUS_NONE
	font_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.add_child(font_btn)
	var content := MarginContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("margin_left", 8)
	content.add_theme_constant_override("margin_right", 8)
	content.add_theme_constant_override("margin_top", 4)
	content.add_theme_constant_override("margin_bottom", 8)
	vb.add_child(content)
	band.gui_input.connect(_on_float_band_input.bind(panel))
	panel.gui_input.connect(_on_float_panel_input.bind(panel))
	panel.resized.connect(_apply_float_fonts)
	return [panel, band, lab, content, font_btn]


func _build_title_overlay() -> void:
	_title_overlay = Control.new()
	_title_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.07, 0.16, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(bg)
	var logo := TextureRect.new()
	_title_logo = logo
	logo.texture = load("res://assets/title_logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# NeoPHI title fills the whole map area (no margins); the
	# old 80/118/-120 insets left a framed picture, not a
	# full-screen title (2026-12-23 live report).  Covered
	# keeps the aspect and fills edge to edge below the menu.
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	logo.set_anchors_preset(Control.PRESET_FULL_RECT)
	logo.offset_left = 0
	logo.offset_right = 0
	logo.offset_top = 0
	logo.offset_bottom = 0
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(logo)
	var hint := Label.new()
	hint.text = "PHIA v" + VERSION
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 19)
	hint.add_theme_color_override("font_color", Color(0.75, 0.80, 0.92))
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -64
	hint.offset_bottom = -32
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(hint)
	# NeoPHI: clicking the title does nothing.  The second click
	# of the launch double-click used to land here and pop the
	# connect dialog open at startup (2026-12-23 live report).
	_title_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_title_overlay)


func _layout_title_overlay() -> void:
	# Title fills everything below the menu/tab bar, edge to
	# edge; menu + tabs stay visible in front of it.
	if _title_logo == null:
		return
	var top := 0.0
	if _menu_bar_panel != null and _menu_bar_panel.size.y > 0.0:
		top = _menu_bar_panel.position.y + _menu_bar_panel.size.y
	_title_logo.offset_top = top
	var status_h := 0.0
	if _status_view != null:
		status_h = _status_view.get_combined_minimum_size().y
	_title_logo.offset_bottom = -(status_h + 6.0) if status_h > 0.0 else 0.0


func _refresh_connection_chrome() -> void:
	# Keep the last board visible after disconnect: the
	# full-screen title covered it and the map vanished
	# (2026-12-23 live report).
	var show := _chrome_visible or _online or _connecting or _explicit_map or _test_features or _map_w > 0
	if not show:
		_clear_transient_overlays()
	if _title_overlay != null:
		_title_overlay.visible = not show
		if not show:
			_title_overlay.move_to_front()
			_layout_title_overlay()
	# NeoPHI shows the menu (with tabs/area bar) and the Log /
	# Chat windows even on the unconnected title screen, at
	# startup and after disconnect (2026-12-23 live report);
	# only the map-area floats hide.  Menu stays in front of
	# the title so connection operations are reachable from it,
	# and Log/Chat float over the title like NeoPHI.
	# Startup/disconnect identity with NeoPHI: menu, tabs, area
	# bar, full-screen title, Log/Chat floats, Command Pallet,
	# Talk and the status panel are shown; compass and automap
	# (map-only) stay hidden until a map arrives.
	for node_v in [_toolbar_panel, _talk_button, _status_view,
			_log_panel, _chat_panel]:
		if node_v != null and is_instance_valid(node_v):
			(node_v as CanvasItem).visible = true
			(node_v as Control).move_to_front()
	if _menu_bar_panel != null:
		_menu_bar_panel.visible = true
		_menu_bar_panel.move_to_front()
	if _compass_view != null and is_instance_valid(_compass_view):
		_compass_view.visible = show
	if _automap_panel != null:
		_automap_panel.visible = show and _automap_enabled
	if _hp_bar != null:
		_hp_bar.visible = false
		_hp_bar_label.visible = false
		_mp_bar.visible = false
		_mp_bar_label.visible = false
	if _status_panel != null:
		_status_panel.visible = false
	_layout_neophi_chrome()
	if show:
		_refresh_menu_states()
		_refresh_toolbar_states()


func _refresh_title_overlay() -> void:
	pass


func _build_log_chat_windows() -> void:
	# NeoPHI new style: Log Window (gold) over the map at top-right,
	# Chat Window (red) at bottom-right. PHIA keeps its menu/tab bar
	# at the very top, so defaults start below that 68px bar; sizes
	# use NeoPHI's formulas against the remaining map area.
	var lp := _make_float(Color(0.83, 0.65, 0.25),
		Color(0.83, 0.65, 0.25, 0.45), "Log Window")
	_log_panel = lp[0]
	_log_title = lp[2]
	_log_font_btn = lp[4]
	_log_font_btn.pressed.connect(func() -> void: _show_font_dialog(true))
	var log_row := (_log_panel.get_child(0).get_child(0) as PanelContainer).get_child(0) as HBoxContainer
	_log_bottom_btn = Button.new()
	_log_bottom_btn.text = "最下部へ"
	_log_bottom_btn.tooltip_text = "ログを一番下までスクロール"
	_log_bottom_btn.focus_mode = Control.FOCUS_NONE
	_log_bottom_btn.pressed.connect(_pin_log_bottom)
	log_row.add_child(_log_bottom_btn)
	_log_label = RichTextLabel.new()
	_log_label.bbcode_enabled = true
	_log_label.selection_enabled = true
	_log_label.scroll_following = _log_scroll
	_log_label.focus_mode = Control.FOCUS_NONE
	_log_label.custom_minimum_size = Vector2.ZERO
	_log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_label.scroll_active = true
	_log_label.add_theme_color_override("default_color", Color.WHITE)
	var transparent := StyleBoxFlat.new()
	transparent.bg_color = Color(0, 0, 0, 0)
	transparent.content_margin_bottom = 12
	_log_label.add_theme_stylebox_override("normal", transparent)
	_log_label.gui_input.connect(_on_log_gui_input)
	_log_label.meta_clicked.connect(func(meta: Variant) -> void:
		var url := String(meta)
		if url.begins_with("http://") or url.begins_with("https://"):
			OS.shell_open(url))
	(lp[3] as MarginContainer).add_child(_log_label)
	var cp := _make_float(Color(0.78, 0.22, 0.22),
		Color(0.78, 0.22, 0.22, 0.5), "Chat Window")
	_chat_panel = cp[0]
	_chat_title = cp[2]
	_chat_font_btn = cp[4]
	_chat_font_btn.pressed.connect(func() -> void: _show_font_dialog(false))
	_chat_edit = TextEdit.new()
	_chat_edit.placeholder_text = "入力欄 (Enter で送信、Shift+Enter で改行、Esc で移動キーへ、Tab で入力欄へ)"
	_chat_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_chat_edit.custom_minimum_size = Vector2.ZERO
	_chat_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_edit.gui_input.connect(_on_chat_gui_input)
	_chat_edit.focus_entered.connect(func() -> void: _held_moves.clear())
	for slot in ["normal", "focus", "read_only"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(1, 1, 0) if _loud else Color(0, 0, 0, 0)
		_chat_edit.add_theme_stylebox_override(slot, box)
	_chat_edit.add_theme_color_override("font_color", Color.WHITE)
	_chat_edit.add_theme_color_override("caret_color", Color.WHITE)
	_chat_edit.add_theme_color_override("font_placeholder_color", Color(0.75, 0.75, 0.75))
	(cp[3] as MarginContainer).add_child(_chat_edit)
	_place_log_chat()


func _map_area_rect() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 100.0:
		vp = Vector2(1280, 1024)
	var top := 6.0
	if _menu_bar_panel != null and _menu_bar_panel.visible:
		top = _menu_bar_panel.position.y + _menu_bar_panel.size.y + 4.0
	var status_h := 0.0
	if _status_view != null:
		status_h = _status_view.get_combined_minimum_size().y
	return Rect2(6, top, vp.x - 12.0, maxf(120.0, vp.y - top - status_h - 6.0))


func _place_log_chat() -> void:
	if _log_panel == null or _chat_panel == null:
		return
	var area := _map_area_rect()
	if _log_rect_cfg.size.x > 0.0 and _log_rect_cfg.size.y > 0.0:
		_log_panel.position = _log_rect_cfg.position
		_log_panel.size = _log_rect_cfg.size
	else:
		var w := clampf(area.size.x * 0.44, 320.0, 760.0)
		var h := clampf(area.size.y * 0.58, 200.0, 600.0)
		_log_panel.position = Vector2(area.position.x + area.size.x - w - 10.0, area.position.y + 10.0)
		_log_panel.size = Vector2(w, h)
	if _chat_rect_cfg.size.x > 0.0 and _chat_rect_cfg.size.y > 0.0:
		_chat_panel.position = _chat_rect_cfg.position
		_chat_panel.size = _chat_rect_cfg.size
	else:
		var w2 := clampf(area.size.x * 0.44, 320.0, 760.0)
		_chat_panel.position = Vector2(area.position.x + area.size.x - w2 - 10.0, area.position.y + area.size.y - 128.0)
		_chat_panel.size = Vector2(w2, 118.0)
	_clamp_float(_log_panel)
	_clamp_float(_chat_panel)


func _clamp_float(panel: PanelContainer) -> void:
	# NeoPHI clamps floats inside the map area, never over the
	# status band (2026-12-23 screenshot: Chat covered HP/MP).
	var area := _map_area_rect()
	panel.size = Vector2(minf(panel.size.x, area.size.x), minf(panel.size.y, area.size.y))
	panel.position = Vector2(
		clampf(panel.position.x, area.position.x, area.position.x + maxf(0.0, area.size.x - panel.size.x)),
		clampf(panel.position.y, area.position.y, area.position.y + maxf(0.0, area.size.y - panel.size.y)))


func _float_font(manual: int, panel: PanelContainer) -> int:
	if manual > 0:
		return clampi(manual, 8, 48)
	return clampi(int(roundf(panel.size.x / 34.0)), 11, 30)


func _apply_float_fonts() -> void:
	if _log_panel == null or _chat_panel == null:
		return
	var ls := _float_font(_log_font_manual, _log_panel)
	var changed := _log_label.get_theme_font_size("normal_font_size") != ls
	for slot in ["font_size", "normal_font_size", "bold_font_size",
			"italics_font_size", "bold_italics_font_size", "mono_font_size"]:
		_log_label.add_theme_font_size_override(slot, ls)
	_log_title.add_theme_font_size_override("font_size", ls)
	_log_font_btn.add_theme_font_size_override("font_size", ls)
	_log_bottom_btn.add_theme_font_size_override("font_size", ls)
	var cs := _float_font(_chat_font_manual, _chat_panel)
	_chat_edit.add_theme_font_size_override("font_size", cs)
	_chat_title.add_theme_font_size_override("font_size", cs)
	_chat_font_btn.add_theme_font_size_override("font_size", cs)
	if changed and not _log_entries.is_empty():
		_rebuild_log_view()


func _pin_log_bottom() -> void:
	if _log_label == null or not is_instance_valid(_log_label):
		return
	var bar := _log_label.get_v_scroll_bar()
	if bar != null:
		bar.value = bar.max_value


func _restore_log_ratio(ratio: float) -> void:
	if _log_label == null or not is_instance_valid(_log_label):
		return
	var bar := _log_label.get_v_scroll_bar()
	if bar != null:
		bar.value = bar.min_value + ratio * maxf(0.0, bar.max_value - bar.page - bar.min_value)


func _on_float_band_input(event: InputEvent, panel: PanelContainer) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_float_drag = panel
			_float_offset = mb.global_position - panel.global_position
			panel.move_to_front()
			get_viewport().set_input_as_handled()
		else:
			_end_float_drag()


func _on_float_panel_input(event: InputEvent, panel: PanelContainer) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		panel.mouse_default_cursor_shape = Control.CURSOR_BDIAGSIZE \
			if mm.position.x >= panel.size.x - 18.0 \
			and mm.position.y >= panel.size.y - 18.0 else Control.CURSOR_ARROW
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			panel.move_to_front()
		if mb.pressed and mb.position.x >= panel.size.x - 18.0 \
				and mb.position.y >= panel.size.y - 18.0:
			_float_resize = panel
			_float_start_mouse = mb.global_position
			_float_start_size = panel.size
			get_viewport().set_input_as_handled()
		elif not mb.pressed:
			_end_float_drag()


func _end_float_drag() -> void:
	if _float_drag != null or _float_resize != null:
		_log_rect_cfg = Rect2(_log_panel.position, _log_panel.size)
		_chat_rect_cfg = Rect2(_chat_panel.position, _chat_panel.size)
		_save_config()
	_float_drag = null
	_float_resize = null


func _show_font_dialog(for_log: bool) -> void:
	_font_target_log = for_log
	_show_generic(("Log Window" if for_log else "Chat Window") + " のフォントサイズ")
	var lab := Label.new()
	lab.text = "フォントサイズ (0 = 自動: 窓幅/34、11〜30)"
	_generic_box.add_child(lab)
	_font_spin = SpinBox.new()
	_font_spin.min_value = 0
	_font_spin.max_value = 48
	_font_spin.value = _float_font(_log_font_manual, _log_panel) if for_log else _float_font(_chat_font_manual, _chat_panel)
	_generic_box.add_child(_font_spin)
	_generic_button("自動に戻す", func() -> void:
		_apply_font_value(0)
		_generic_panel.visible = false)
	_generic_button("OK", func() -> void:
		_apply_font_value(int(_font_spin.value))
		_generic_panel.visible = false)
	_generic_close_button()


func _apply_font_value(value: int) -> void:
	if _font_target_log:
		_log_font_manual = value
	else:
		_chat_font_manual = value
	_apply_float_fonts()
	_save_config()


func _make_status_bar(color: Color, caption: String) -> Array:
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 1
	bar.value = 0
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = color.darkened(0.55)
	bar.add_theme_stylebox_override("background", bg)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)
	_ui_layer.add_child(bar)
	var lab := Label.new()
	lab.text = caption
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.add_theme_font_size_override("font_size", 14)
	lab.add_theme_color_override("font_color", Color.WHITE)
	lab.add_theme_color_override("font_shadow_color", Color.BLACK)
	lab.add_theme_constant_override("shadow_offset_x", 1)
	lab.add_theme_constant_override("shadow_offset_y", 1)
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(lab)
	return [bar, lab]


func _skin_image_texture(file_name: String, teal_key: bool = false) -> Texture2D:
	for root_v in _asset_bases():
		var skins := _child_dir_ci(String(root_v), "Skins")
		if skins == "":
			continue
		var names: Array = ["Mine"]
		var da := DirAccess.open(skins)
		if da != null:
			for skin in da.get_directories():
				if not names.has(skin):
					names.append(skin)
		for skin_v in names:
			var skin_dir := _child_dir_ci(skins, String(skin_v))
			var images := _child_dir_ci(skin_dir, "Images") if skin_dir != "" else ""
			var path := _child_file_ci(images, file_name) if images != "" else ""
			if path != "":
				var img := _load_bmp_image(path, teal_key)
				if img != null:
					return ImageTexture.create_from_image(img)
	return null


func _fx_cell_texture(cell: int) -> Texture2D:
	# Skin Images/fx_icons.bmp (1024x32, teal key): buff/ailment
	# icons by cn index, aura at cell 24 (NeoPHI PhiCharaState).
	if _fx_cell_cache.has(cell):
		return _fx_cell_cache[cell]
	var result: Texture2D = null
	for root_v in _asset_bases():
		var skins := _child_dir_ci(String(root_v), "Skins")
		if skins == "":
			continue
		var names: Array = ["Mine"]
		var da := DirAccess.open(skins)
		if da != null:
			for skin in da.get_directories():
				if not names.has(skin):
					names.append(skin)
		for skin_v in names:
			var skin_dir := _child_dir_ci(skins, String(skin_v))
			var images := _child_dir_ci(skin_dir, "Images") if skin_dir != "" else ""
			var path := _child_file_ci(images, "fx_icons.bmp") if images != "" else ""
			if path == "":
				continue
			var img := _load_bmp_image(path, false)
			if img == null or img.get_width() < (cell + 1) * 32:
				continue
			var out := Image.create(32, 32, false, Image.FORMAT_RGBA8)
			for y in 32:
				for x in 32:
					var c := img.get_pixel(cell * 32 + x, y)
					if c.r < 0.05 and c.g > 0.45 and c.b > 0.45:
						out.set_pixel(x, y, Color(0, 0, 0, 0))
					else:
						c.a = 1.0
						out.set_pixel(x, y, c)
			result = ImageTexture.create_from_image(out)
			break
		if result != null:
			break
	_fx_cell_cache[cell] = result
	return result


func _icon_quad(tex: Texture2D, size: float) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.no_depth_test = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _items_cell_texture(cell: int) -> Texture2D:
	# Items.bmp is 960x64: top half picture, bottom half mask
	# (NeoPHI bmp_loader.mask_v; white mask = opaque).  Crop the
	# 32x32 cell into its own ImageTexture: an AtlasTexture
	# region is not honoured by a 3D material, so the whole
	# sheet was squeezed into the quad as coloured stripes
	# (2026-12-23 live report, sleeping Zzz garbled), and the
	# white background stayed opaque without the mask.
	if _items_cell_cache.has(cell):
		return _items_cell_cache[cell]
	var result: Texture2D = null
	for root_v in _asset_bases():
		var skins := _child_dir_ci(String(root_v), "Skins")
		if skins == "":
			continue
		var names: Array = ["Mine"]
		var da := DirAccess.open(skins)
		if da != null:
			for skin in da.get_directories():
				if not names.has(skin):
					names.append(skin)
		for skin_v in names:
			var skin_dir := _child_dir_ci(skins, String(skin_v))
			var images := _child_dir_ci(skin_dir, "Images") if skin_dir != "" else ""
			var path := _child_file_ci(images, "Items.bmp") if images != "" else ""
			if path == "":
				continue
			var img := _load_bmp_image(path, false)
			if img == null or img.get_width() < (cell + 1) * 32 \
					or img.get_height() < 64:
				continue
			var out := Image.create(32, 32, false, Image.FORMAT_RGBA8)
			for y in 32:
				for x in 32:
					var mask := img.get_pixel(cell * 32 + x, 32 + y)
					if mask.r > 0.94 and mask.g > 0.94 and mask.b > 0.94:
						var c := img.get_pixel(cell * 32 + x, y)
						c.a = 1.0
						out.set_pixel(x, y, c)
					else:
						out.set_pixel(x, y, Color(0, 0, 0, 0))
			result = ImageTexture.create_from_image(out)
			break
		if result != null:
			break
	_items_cell_cache[cell] = result
	return result


func _build_status_compass() -> void:
	_status_view = StatusPanel.new()
	_status_view.label_font = ThemeDB.fallback_font
	var bold := FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.6
	_status_view.bold_font = bold
	_status_view.hpmp_tex = _skin_image_texture("HpMpBar.bmp")
	_status_view.set_ui_sizes(_menu_font_size, _menu_font_size)
	_status_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_status_view)
	_compass_view = preload("res://scripts/compass_view.gd").new()
	_compass_view.modulate = Color(1, 1, 1, 0.6)
	_compass_view.label_font = ThemeDB.fallback_font
	_compass_view.direction_tex = _skin_direction_texture()
	_ui_layer.add_child(_compass_view)
	# Compass/status stay behind Log/Chat/toolbar/Talk.  No side
	# wallpaper bands: NeoPHI has none over the map area.
	for node_v in [_compass_view, _status_view]:
		if node_v != null:
			_ui_layer.move_child(node_v, 0)
	if _compass_label != null:
		_compass_label.visible = false
	get_viewport().size_changed.connect(_on_viewport_resized)
	_layout_neophi_chrome()
	_update_status_bars()


func _on_viewport_resized() -> void:
	# NeoPHI: a window resize is an external size change, so the
	# integer map zoom may grow (one step, then driven for 1s);
	# shrinking to fit is immediate.
	_request_map_zoom_growth()
	if _map_w_now > 0 and _map_h_now > 0:
		_update_map_zoom(Vector2i(_map_w_now, _map_h_now))
	else:
		_apply_map_zoom_distance()
	_layout_neophi_chrome()


func _layout_neophi_chrome() -> void:
	_layout_title_overlay()
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 100.0:
		vp = Vector2(1280, 1024)
	var area := _map_area_rect()
	if _status_view != null:
		_status_view.set_ui_sizes(_menu_font_size, _menu_font_size)
		var sh := _status_view.get_combined_minimum_size().y
		_status_view.position = Vector2(6, vp.y - sh - 6.0)
		_status_view.size = Vector2(vp.x - 12.0, sh)
		area = _map_area_rect()
	if _compass_view != null:
		# NeoPHI form: square, one chip at current zoom, bottom-
		# right of the map area with margin 8, mode plate overlaid
		# on its bottom edge.  custom_minimum_size must equal the
		# size, or the minimum (76) stretches it past the right
		# edge and the compass is cut off (2026-12-23 live report).
		var px := float(32 * _map_zoom) / maxf(_content_scale(), 0.01)
		_compass_view.custom_minimum_size = Vector2(px, px)
		_compass_view.size = Vector2(px, px)
		_compass_view.position = Vector2(area.position.x + area.size.x - px - 8.0, area.position.y + area.size.y - px - 8.0)
		_compass_view.visible = (_online or _connecting or _explicit_map) and _map_w_now > 0
	if _automap_panel != null:
		var side := float(clampi(_automap_size_px, 128, 512))
		side = minf(side, minf(area.size.x, area.size.y) - 16.0)
		_automap_panel.size = Vector2(side, side)
		# NeoPHI: automap at the map area's top-right, margin 8;
		# if the log float overlaps, escape to its left, else below.
		var pos := Vector2(area.position.x + area.size.x - side - 8.0, area.position.y + 8.0)
		if _log_panel != null and _log_panel.visible:
			var log_rect := Rect2(_log_panel.position, _log_panel.size)
			if Rect2(pos, Vector2(side, side)).intersects(log_rect):
				var left_pos := Vector2(log_rect.position.x - side - 8.0, pos.y)
				if left_pos.x >= area.position.x + 8.0:
					pos = left_pos
				else:
					pos = Vector2(pos.x, log_rect.position.y + log_rect.size.y + 8.0)
		pos.x = clampf(pos.x, area.position.x + 8.0, area.position.x + area.size.x - side - 8.0)
		pos.y = clampf(pos.y, area.position.y + 8.0, area.position.y + area.size.y - side - 8.0)
		_automap_panel.position = pos
		if _automap_rect != null:
			_automap_rect.position = Vector2.ZERO
			_automap_rect.size = Vector2(side, side)
			_automap_rect.custom_minimum_size = Vector2(side, side)
		_automap_panel.visible = (_online or _connecting or _explicit_map or _test_features) and _automap_enabled
	if _toolbar_panel != null and not _toolbar_moved:
		_toolbar_panel.reset_size()
		if _toolbar_pos_cfg.x >= 0.0:
			_toolbar_panel.position = Vector2(clampf(_toolbar_pos_cfg.x, area.position.x, area.position.x + area.size.x - _toolbar_panel.size.x), clampf(_toolbar_pos_cfg.y, area.position.y, area.position.y + area.size.y - _toolbar_panel.size.y))
		else:
			_toolbar_panel.position = Vector2(area.position.x + area.size.x - _toolbar_panel.size.x - 8.0, area.position.y + 8.0)
		# If automap occupies right-top, toolbar sits below it only
		# when it would overlap; user drag always wins afterwards.
		if _automap_panel != null and _automap_panel.visible and Rect2(_toolbar_panel.position, _toolbar_panel.size).intersects(Rect2(_automap_panel.position, _automap_panel.size)):
			_toolbar_panel.position.y = _automap_panel.position.y + _automap_panel.size.y + 8.0
		# Log float (NeoPHI default top-right) must not bury the
		# Command Pallet on the title screen / at startup.
		if _log_panel != null and _log_panel.visible and Rect2(_toolbar_panel.position, _toolbar_panel.size).intersects(Rect2(_log_panel.position, _log_panel.size)):
			var left_x := _log_panel.position.x - _toolbar_panel.size.x - 8.0
			if left_x >= area.position.x + 8.0:
				_toolbar_panel.position.x = left_x
			else:
				_toolbar_panel.position.y = _log_panel.position.y + _log_panel.size.y + 8.0
	if _talk_button != null:
		var d := clampf(float(_ui_size() * 2 + 40), 68.0, 100.0) * 1.5
		if _palette_icon_size > 0:
			d *= float(_palette_icon_size + 4) / float(maxi(_ui_size() + 20, 1))
		_talk_button.custom_minimum_size = Vector2(d, d)
		_talk_button.size = Vector2(d, d)
		if _talk_pos_cfg.x >= 0.0 and not _talk_moved:
			_talk_button.position = _talk_pos_cfg
		elif not _talk_moved:
			_talk_button.position = Vector2(area.position.x + 10.0, area.position.y + area.size.y - d - 10.0)
		_talk_button.position = Vector2(clampf(_talk_button.position.x, area.position.x, area.position.x + area.size.x - d), clampf(_talk_button.position.y, area.position.y, area.position.y + area.size.y - d))
		_talk_button.modulate = Color(1, 1, 1, 1.0 if _online else 0.55)
	if _compass_view != null:
		_compass_view.move_to_front()
	if _log_panel != null and _log_rect_cfg.size.x <= 0.0:
		_place_log_chat()


func _update_status_bars() -> void:
	if _status_view != null:
		_status_view.set_ui_sizes(_menu_font_size, _menu_font_size)
		_status_view.set_status({
			"hp": int(_status_values.get("hp", -1)), "maxHp": int(_status_values.get("max_hp", 0)),
			"mp": int(_status_values.get("mp", -1)), "maxMp": int(_status_values.get("max_mp", 0)),
			"f": int(String(_status_values.get("f", "0"))), "w": int(String(_status_values.get("w", "0"))),
			"m": int(String(_status_values.get("m", "0"))), "c": int(String(_status_values.get("c", "0"))),
			"exp": int(String(_status_values.get("exp", "0"))), "gp": int(String(_status_values.get("gp", "0")))})
		_status_view.set_conditions_all(_cond_flags)
		_status_view.set_mode(_mode_attack, _mode_magic)
		_status_view.set_pet(_self_pet)
		_status_view.set_job(_self_job, _self_sex)
	if _area_bar_label != null:
		_area_bar_label.text = ("%s / %s" % [_world_name, _area_name]) if _online else ""


func _build_talk_button() -> void:
	_talk_button = Button.new()
	_talk_button.tooltip_text = _action_hint("Talk")
	_talk_button.focus_mode = Control.FOCUS_NONE
	var tex: Texture2D = load("res://assets/talk.png") if ResourceLoader.exists("res://assets/talk.png") else null
	if tex != null:
		_talk_button.icon = tex
		_talk_button.expand_icon = true
		_talk_button.text = ""
	else:
		_talk_button.text = "Talk"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.22, 0.52, 0.92)
	style.border_color = Color(0.05, 0.08, 0.20)
	style.set_border_width_all(1)
	style.set_corner_radius_all(999)
	_talk_button.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.20, 0.34, 0.72, 0.95)
	_talk_button.add_theme_stylebox_override("hover", hover)
	var pressed := style.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.08, 0.14, 0.38, 0.98)
	_talk_button.add_theme_stylebox_override("pressed", pressed)
	_talk_button.gui_input.connect(_on_talk_input)
	_ui_layer.add_child(_talk_button)


func _on_talk_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_talk_dragging = true
			_talk_moved = false
			_talk_offset = mb.global_position - _talk_button.global_position
		else:
			if _talk_dragging and not _talk_moved:
				_do_action("Talk")
			_talk_dragging = false
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _talk_dragging:
		var mm := event as InputEventMouseMotion
		var target := mm.global_position - _talk_offset
		if target.distance_to(_talk_button.position) > 4.0:
			_talk_moved = true
		_talk_button.position = target
		_talk_pos_cfg = target
		get_viewport().set_input_as_handled()


func _action_defs() -> Dictionary:
	return PhiActions.ACTIONS


func _action_caption(action_name: String) -> String:
	return String(PhiActions.ACTIONS.get(action_name, {}).get("caption", action_name))


func _action_hint(action_name: String) -> String:
	return String(PhiActions.ACTIONS.get(action_name, {}).get("hint", _action_caption(action_name)))


func _menu_defs() -> Array:
	var out: Array = []
	for menu_v in PhiActions.MENUS:
		var menu: Dictionary = menu_v
		out.append([String(menu["name"]), menu["items"]])
	return out


func _menu_button_style(button: MenuButton) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", _menu_font_size)
	button.add_theme_color_override("font_color", Color(0.92, 0.94, 0.97))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 8
	empty.content_margin_right = 8
	empty.content_margin_top = 3
	empty.content_margin_bottom = 3
	button.add_theme_stylebox_override("normal", empty)
	button.add_theme_stylebox_override("focus", empty)
	var hover_box := StyleBoxFlat.new()
	hover_box.bg_color = Color(1, 1, 1, 0.14)
	UiStyle.round_box(hover_box)
	button.add_theme_stylebox_override("hover", hover_box)
	var pressed_box := StyleBoxFlat.new()
	pressed_box.bg_color = Color(0, 0, 0, 0.30)
	UiStyle.round_box(pressed_box)
	button.add_theme_stylebox_override("pressed", pressed_box)


func _menu_check_state(action: String) -> int:
	# -1 plain, 0/1 check. Map modes are radio items.
	match action:
		"Loud": return 1 if _loud else 0
		"LogScrollStop": return 1 if not _log_scroll else 0
		"AutoMap": return 1 if _automap_enabled else 0
		"DispMagic": return 1 if _disp_magic_enabled else 0
		"LogImage": return 1 if _log_image_enabled else 0
		"PlayBGM": return 1 if _bgm_enabled else 0
		"PlaySE": return 1 if _se_enabled else 0
		"MasterMagicAlways": return 1 if _master_always else 0
		"LogAutoSave": return 1 if _log_autosave else 0
		"LogSaveHtml": return 1 if _log_html else 0
		"LogDeleteFilter": return 1 if _log_filter_on else 0
		"CameraFix": return 1 if _camera_fixed else 0
		"Roof": return 1 if _roof_mode != "eaves" else 0
		"VoidHatchTrans": return 1 if _void_style == "hatchtrans" else 0
		"Shadow": return 1 if _shadow_enabled else 0
		"Fast": return 1 if _fast_forced != 0 else 0
		"SmoothScroll": return 1 if _smooth_scroll else 0
		"MapAlignCenter": return 1 if _map_align == 0 else 0
		"MapAlignLeft": return 1 if _map_align == 1 else 0
		"MapAlignRight": return 1 if _map_align == 2 else 0
		"UiStyleFloat": return 1
	return -1


func _refresh_menu_checks() -> void:
	for action_v in _menu_check_items.keys():
		var action := String(action_v)
		var entry: Array = _menu_check_items[action]
		var popup: PopupMenu = entry[0]
		var index := int(entry[1])
		if action == "M21x15":
			popup.set_item_checked(index, _view_size == 315)
		elif action == "M11x11":
			popup.set_item_checked(index, _view_size == 121)
		else:
			popup.set_item_checked(index, _menu_check_state(action) == 1)
	_update_master_magic_visibility()


func _update_master_magic_visibility() -> void:
	if _master_menu_button != null:
		_master_menu_button.visible = _master_always or _current_exp == 99999999


func _set_popup_icon(popup: PopupMenu, idx: int, action: String) -> void:
	# Every menu item gets an icon: skin Buttons first, else the
	# PHIA generated fallback (assets/icons), else NoImage.
	var icon: Variant = _button_icon_sized(action, maxi(24, _menu_font_size))
	if icon != null:
		popup.set_item_icon(idx, icon)
		popup.set_item_icon_max_width(idx, maxi(24, _menu_font_size))


func _build_character_menu(bar: HBoxContainer) -> void:
	var button := MenuButton.new()
	button.text = "キャラクター"
	_menu_button_style(button)
	bar.add_child(button)
	_character_menu_popup = button.get_popup()
	_character_menu_popup.add_theme_font_size_override("font_size", _menu_font_size)
	_menu_buttons.append(button)
	_menu_popups.append(_character_menu_popup)
	_character_menu_popup.about_to_popup.connect(_rebuild_character_menu)
	_character_menu_popup.id_pressed.connect(_on_character_menu_pressed)
	_rebuild_character_menu()


func _rebuild_character_menu() -> void:
	if _character_menu_popup == null:
		return
	_character_menu_popup.add_theme_font_size_override("font_size", _menu_font_size)
	_character_menu_entries = _character_entries()
	_character_menu_popup.clear()
	var rows := [["新規キャラクター作成...", 1, "CreateCharacter"],
		["キャラデータを読み込む...", 5, "ImportCharacter"]]
	for row_v in rows:
		var row: Array = row_v
		_character_menu_popup.add_item(String(row[0]), int(row[1]))
		var idx := _character_menu_popup.get_item_index(int(row[1]))
		var icon: Variant = _button_icon_sized(String(row[2]), maxi(24, _menu_font_size))
		if icon != null:
			_character_menu_popup.set_item_icon(idx, icon)
			_character_menu_popup.set_item_icon_max_width(idx, maxi(24, _menu_font_size))
	_character_menu_popup.add_separator()
	if _character_menu_entries.is_empty():
		_character_menu_popup.add_item("（登録済みキャラクターはありません）", 4)
		_character_menu_popup.set_item_disabled(_character_menu_popup.get_item_index(4), true)
		_set_popup_icon(_character_menu_popup, _character_menu_popup.get_item_index(4), "CharaEntry")
	else:
		for i in _character_menu_entries.size():
			_character_menu_popup.add_item(String((_character_menu_entries[i] as Dictionary).get("name", "キャラ")), 100 + i)
			var idx2 := _character_menu_popup.get_item_index(100 + i)
			var icon2: Variant = _button_icon_sized("CharaEntry", maxi(24, _menu_font_size))
			if icon2 != null:
				_character_menu_popup.set_item_icon(idx2, icon2)
				_character_menu_popup.set_item_icon_max_width(idx2, maxi(24, _menu_font_size))
	_character_menu_popup.add_separator()
	_character_menu_popup.add_item("次のタブ", 2)
	_character_menu_popup.set_item_accelerator(_character_menu_popup.get_item_index(2), KEY_TAB | KEY_MASK_CTRL)
	var nicon: Variant = _button_icon_sized("NextTab", maxi(24, _menu_font_size))
	if nicon != null:
		_character_menu_popup.set_item_icon(_character_menu_popup.get_item_index(2), nicon)
	_character_menu_popup.add_item("前のタブ", 3)
	_character_menu_popup.set_item_accelerator(_character_menu_popup.get_item_index(3), KEY_TAB | KEY_MASK_CTRL | KEY_MASK_SHIFT)
	var picon: Variant = _button_icon_sized("PrevTab", maxi(24, _menu_font_size))
	if picon != null:
		_character_menu_popup.set_item_icon(_character_menu_popup.get_item_index(3), picon)


func _on_character_menu_pressed(item_id: int) -> void:
	match item_id:
		1:
			_show_register_dialog()
		5:
			_choose_character_import()
		2:
			if _tabs.size() > 1:
				_switch_tab((_active_tab + 1) % _tabs.size())
		3:
			if _tabs.size() > 1:
				_switch_tab((_active_tab - 1 + _tabs.size()) % _tabs.size())
		_:
			if item_id >= 100 and item_id - 100 < _character_menu_entries.size():
				_open_character(_character_menu_entries[item_id - 100], true)


func _build_master_magic_menu(bar: HBoxContainer) -> void:
	_master_menu_button = MenuButton.new()
	_master_menu_button.text = "超魔法"
	_menu_button_style(_master_menu_button)
	bar.add_child(_master_menu_button)
	_menu_buttons.append(_master_menu_button)
	var popup := _master_menu_button.get_popup()
	popup.add_theme_font_size_override("font_size", _menu_font_size)
	_menu_popups.append(popup)
	_master_items.clear()
	_master_next_id = 1000
	var xml := _load_config_text("MasterMagicMenu.xml", "")
	var parsed := PhiMasterMagic.parse(xml if xml != "" else PhiMasterMagic.DEFAULT_XML)
	var cat_icons := {"移動魔法": "MMMove", "世界停止魔法": "MMWorldStop",
		"創造魔法": "MMCreate", "操作魔法": "MMOperate", "通常魔法": "MMNormal", "遠隔魔法": "MMNormal"}
	for menu_v in (parsed.get("menus", []) as Array):
		var menu: Dictionary = menu_v
		var sub := PopupMenu.new()
		sub.name = "MasterCat" + str(_master_next_id)
		sub.add_theme_font_size_override("font_size", _menu_font_size)
		_menu_popups.append(sub)
		# Add to tree before setting item icons: icons set on a
		# detached PopupMenu did not show in the submenu.
		popup.add_child(sub)
		for item_v in (menu.get("items", []) as Array):
			var item: Dictionary = item_v
			if bool(item.get("separator", false)):
				sub.add_separator()
				continue
			_master_items[_master_next_id] = item
			sub.add_item(String(item.get("caption", "")), _master_next_id)
			sub.set_item_tooltip(sub.get_item_index(_master_next_id), String(item.get("hint", "")))
			_set_popup_icon(sub, sub.get_item_index(_master_next_id),
				String(cat_icons.get(String(menu.get("caption", "")), "MasterMagic")))
			_master_next_id += 1
		sub.id_pressed.connect(_on_master_magic_id)
		popup.add_submenu_item(String(menu.get("caption", "")), sub.name)
		var sidx := popup.item_count - 1
		popup.set_item_tooltip(sidx, String(menu.get("hint", "")))
		var icon: Variant = _button_icon_sized(String(cat_icons.get(String(menu.get("caption", "")), "MasterMagic")), maxi(24, _menu_font_size))
		if icon != null:
			popup.set_item_icon(sidx, icon)
			popup.set_item_icon_max_width(sidx, maxi(24, _menu_font_size))
	_update_master_magic_visibility()


func _on_master_magic_id(id: int) -> void:
	var item: Dictionary = _master_items.get(id, {})
	if item.is_empty():
		return
	var converted: Array = []
	for step_v in (item.get("steps", []) as Array):
		var step: Dictionary = step_v
		var kind := String(step.get("kind", ""))
		var mapped: String = {"send": "send", "int_dialog": "int", "string_dialog": "string", "ok_dialog": "ok"}.get(kind, kind)
		converted.append([mapped, String(step.get("text", ""))])
	_run_master_steps(converted, 0, "", "")


func _ui_size() -> int:
	# NeoPHI: ui_size = 6 * zoom - 2, zoom = integer chip zoom.
	# The 3D board scales continuously, so use the equivalent
	# continuous zoom of the map area instead of flooring to 1
	# (which shrank the pallet/area bar at 1280 wide).
	var area := _map_area_rect()
	var dims := Vector2(maxi(_map_w, 11), maxi(_map_h, 11))
	var zoom_f := minf(area.size.x / (dims.x * 32.0),
		area.size.y / (dims.y * 32.0 + 16.0))
	return clampi(int(round(6.0 * zoom_f - 2.0)), 6, 46)


func _build_neophi_menu_bar() -> void:
	_menu_bar_panel = PanelContainer.new()
	var bar := _menu_bar_panel
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 6
	bar.offset_right = -6
	bar.offset_top = 6
	bar.offset_bottom = 6
	bar.add_theme_stylebox_override("panel", UiStyle.metal_panel())
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui_layer.add_child(bar)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 2)
	bar.add_child(rows)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", _menu_font_size)
	rows.add_child(row)
	_menu_buttons.clear()
	_menu_popups.clear()
	_menu_actions.clear()
	_menu_check_items.clear()
	for menu_v in _menu_defs():
		var menu: Array = menu_v
		var mb := MenuButton.new()
		mb.text = String(menu[0])
		_menu_button_style(mb)
		row.add_child(mb)
		_menu_buttons.append(mb)
		var popup := mb.get_popup()
		popup.add_theme_font_size_override("font_size", _menu_font_size)
		_menu_popups.append(popup)
		popup.about_to_popup.connect(_refresh_menu_checks)
		popup.about_to_popup.connect(func() -> void: _menu_popup_open = true)
		popup.popup_hide.connect(func() -> void: _menu_popup_open = false)
		for item_v in menu[1]:
			var item := String(item_v)
			if item == "-":
				popup.add_separator()
				continue
			var id := _menu_actions.size()
			_menu_actions.append(item)
			var caption := _action_caption(item)
			if OS.has_feature("macos"):
				caption = caption.replace("Alt", "Option")
			if item == "M21x15" or item == "M11x11":
				popup.add_radio_check_item(caption, id)
				_menu_check_items[item] = [popup, popup.get_item_index(id)]
			elif _menu_check_state(item) >= 0:
				popup.add_check_item(caption, id)
				_menu_check_items[item] = [popup, popup.get_item_index(id)]
				if item == "CameraFix":
					_camera_fix_menu_items.append([popup, popup.get_item_index(id)])
			else:
				popup.add_item(caption, id)
			var idx := popup.get_item_index(id)
			popup.set_item_metadata(idx, item)
			popup.set_item_tooltip(idx, _action_hint(item))
			popup.set_item_disabled(idx, not PhiActions.enabled_when(item, _online))
			var menu_icon: Variant = _button_icon_sized(item, maxi(24, _menu_font_size))
			if menu_icon != null:
				popup.set_item_icon(idx, menu_icon)
				popup.set_item_icon_max_width(idx, maxi(24, _menu_font_size))
			var accel := _accelerator_for(item)
			if accel != 0:
				popup.set_item_accelerator(idx, accel)
		popup.id_pressed.connect(func(id: int) -> void:
			_do_action(String(_menu_actions[id]))
			_refresh_menu_checks())
		if String(menu[0]) == "ファイル":
			_build_character_menu(row)
	_build_master_magic_menu(row)
	_tab_bar = HBoxContainer.new()
	_tab_bar.add_theme_constant_override("separation", 2)
	rows.add_child(_tab_bar)
	var area_band := PanelContainer.new()
	var area_bg := StyleBoxFlat.new()
	area_bg.bg_color = Color(0.82, 0.84, 0.88)
	area_bg.content_margin_left = 6
	area_bg.content_margin_right = 6
	area_bg.content_margin_top = 0
	area_bg.content_margin_bottom = 0
	area_band.add_theme_stylebox_override("panel", area_bg)
	rows.add_child(area_band)
	_area_bar_label = Label.new()
	_area_bar_label.text = ""
	_area_bar_label.add_theme_font_size_override("font_size", _ui_size())
	_area_bar_label.add_theme_color_override("font_color", Color(0.08, 0.1, 0.16))
	area_band.add_child(_area_bar_label)
	bar.resized.connect(_layout_neophi_chrome)
	_refresh_menu_checks()
	_refresh_menu_states()


func _refresh_menu_states() -> void:
	for popup_v in _menu_popups:
		var popup := popup_v as PopupMenu
		if popup == null:
			continue
		for i in popup.item_count:
			var meta: Variant = popup.get_item_metadata(i)
			if meta is String and String(meta) != "":
				popup.set_item_disabled(i, not PhiActions.enabled_when(String(meta), _online))


func _apply_chrome_size() -> void:
	_tab_font_size = _menu_font_size
	for btn_v in _menu_buttons:
		var btn := btn_v as Button
		if btn != null:
			btn.add_theme_font_size_override("font_size", _menu_font_size)
	for popup_v in _menu_popups:
		var popup := popup_v as PopupMenu
		if popup == null:
			continue
		popup.add_theme_font_size_override("font_size", _menu_font_size)
		for i in popup.item_count:
			var meta: Variant = popup.get_item_metadata(i)
			if meta is String and String(meta) != "":
				var icon: Variant = _button_icon_sized(String(meta), maxi(24, _menu_font_size))
				if icon != null:
					popup.set_item_icon(i, icon)
					popup.set_item_icon_max_width(i, maxi(24, _menu_font_size))
	if _area_bar_label != null:
		_area_bar_label.add_theme_font_size_override("font_size", _ui_size())
	_refresh_tab_bar()
	_refresh_toolbar()
	_layout_neophi_chrome()


func _accelerator_for(action: String) -> int:
	return int(PhiActions.ACCELERATORS.get(action, 0))


func _skin_direction_texture() -> Variant:
	for root_v in _asset_bases():
		var skins := _child_dir_ci(String(root_v), "Skins")
		if skins == "":
			continue
		var names: Array = ["Mine"]
		var da := DirAccess.open(skins)
		if da != null:
			for skin in da.get_directories():
				if not names.has(skin):
					names.append(skin)
		for skin_v in names:
			var skin_dir := _child_dir_ci(skins, String(skin_v))
			var images := _child_dir_ci(skin_dir, "Images") if skin_dir != "" else ""
			var path := _child_file_ci(images, "Direction.bmp") if images != "" else ""
			if path != "":
				var img := _load_bmp_image(path)
				if img != null:
					return ImageTexture.create_from_image(img)
	return null


func _skin_buttons_dirs() -> Array:
	var dirs: Array = []
	var add := func(path: String) -> void:
		var clean := _global_path(path).simplify_path()
		if clean != "" and DirAccess.open(clean) != null and not dirs.has(clean):
			dirs.append(clean)
	for root_v in _asset_bases():
		var root := String(root_v)
		var skins := _child_dir_ci(root, "Skins")
		if skins != "":
			var mine := _child_dir_ci(skins, "Mine")
			if mine != "":
				add.call(_child_dir_ci(mine, "Buttons"))
			var da := DirAccess.open(skins)
			if da != null:
				for skin in da.get_directories():
					add.call(_child_dir_ci(skins.path_join(skin), "Buttons"))
		add.call(_child_dir_ci(root, "Buttons"))
	return dirs


func _skin_button_icon(action: String, allow_noimage: bool = true) -> Variant:
	for dir_v in _skin_buttons_dirs():
		var dir := String(dir_v)
		var file_name := ""
		var index_path := _child_file_ci(dir, "Index.txt")
		if index_path != "":
			var raw := FileAccess.get_file_as_bytes(index_path)
			var text := raw.get_string_from_utf8()
			if text.contains("\ufffd"):
				text = Cp932.decode(raw)
			for line in text.split("\n"):
				var parts := line.strip_edges().split("=", true, 1)
				if parts.size() == 2 and parts[0].strip_edges() == action:
					file_name = parts[1].strip_edges()
		var candidates: Array = []
		if file_name != "":
			candidates.append(file_name)
		candidates.append(action + ".bmp")
		candidates.append(action + ".png")
		if allow_noimage:
			candidates.append("NoImage.bmp")
		for cand_v in candidates:
			var path := _child_file_ci(dir, String(cand_v))
			if path == "":
				continue
			var img := _load_bmp_image(path)
			if img == null:
				continue
			if img.get_width() < 32:
				img.resize(32, 32, Image.INTERPOLATE_NEAREST)
			return ImageTexture.create_from_image(img)
	return null


func _fallback_action_icon(action: String) -> Variant:
	var res := "res://assets/icons/" + action + ".png"
	if ResourceLoader.exists(res):
		return load(res)
	return null


func _button_icon(action: String) -> Variant:
	if _button_icon_cache.has(action):
		return _button_icon_cache[action]
	var tex: Variant = null
	if not _no_graphics:
		tex = _skin_button_icon(action, false)
	if tex == null:
		tex = _fallback_action_icon(action)
	if tex == null and not _no_graphics:
		tex = _skin_button_icon(action, true)
	_button_icon_cache[action] = tex
	return tex


func _button_icon_sized(action: String, px: int) -> Variant:
	var base: Variant = _button_icon(action)
	if base == null:
		return null
	var tex := base as Texture2D
	if tex == null or tex.get_width() == px:
		return base
	var key := action + "@" + str(px)
	if _button_icon_cache.has(key):
		return _button_icon_cache[key]
	var img := tex.get_image()
	if img == null:
		return base
	img = img.duplicate()
	img.resize(px, px, Image.INTERPOLATE_NEAREST)
	var out := ImageTexture.create_from_image(img)
	_button_icon_cache[key] = out
	return out


func _refresh_toolbar_icons() -> void:
	for btn_v in _toolbar_buttons:
		var btn := btn_v as Button
		var icon: Variant = _button_icon(String(btn.get_meta("action")))
		if icon != null:
			btn.icon = icon
			btn.text = ""


func _toolbar_groups_def() -> Array:
	var groups: Array = []
	var cur: Array = []
	for item_v in PhiActions.TOOLBAR:
		var item := String(item_v)
		if item == "-":
			if not cur.is_empty():
				groups.append(cur)
				cur = []
		else:
			cur.append(item)
	if not cur.is_empty():
		groups.append(cur)
	return groups


func _short_caption(caption: String) -> String:
	var out := caption
	var bracket := out.find(" [")
	if bracket > 0:
		out = out.substr(0, bracket)
	return out


func _toolbar_caption(action: String, caption: String) -> String:
	# Fallback caption only: buttons are iconised like NeoPHI
	# (skin Buttons first, else PHIA's own icons).  Full caption
	# stays in the tooltip.
	var table := {"Open": "接続", "Close": "切断", "Equip": "装備",
		"Unequip": "外す", "Read": "読む", "Write": "書く",
		"Erase": "消す", "Get": "拾う", "Put": "置く", "Use": "使う",
		"Spells": "魔法", "Hit": "攻撃", "Check": "見る",
		"NewPrivWindow": "priv", "Loud": "大声", "Cast": "cast",
		"M21x15": "21x15", "M11x11": "11x11", "SSMap": "撮影",
		"PlayBGM": "BGM", "LogAutoSave": "ログ保存",
		"LayoutToAllTabs": "窓配置", "Level": "レベル",
		"SetCG": "CG設定", "SendMail": "メール送",
		"ReadMail": "メール読", "DelMail": "メール消",
		"ActionSay": "action", "FakeAction": "fake",
		"DetectList": "鑑定・物", "AnalyzeList": "鑑定・魔"}
	return String(table.get(action, _short_caption(caption)))


func _toolbar_button_px() -> int:
	# NeoPHI: no icon-size setting -> ui_size + 20 square;
	# with a setting, the icon is that many px and the button
	# adds the stylebox margins (2px each side here).
	if _palette_icon_size > 0:
		return _palette_icon_size + 4
	return maxi(_ui_size() + 20, 28)


func _pallet_button_style(state: String) -> StyleBoxFlat:
	# NeoPHI pallet buttons are plain dark translucent plates
	# (default theme), not the silver metal plate used in
	# dialogs.  White/silver buttons were a PHIA divergence.
	var sb := StyleBoxFlat.new()
	match state:
		"hover":
			sb.bg_color = Color(0.22, 0.22, 0.24, 0.72)
		"pressed":
			sb.bg_color = Color(0.10, 0.16, 0.34, 0.85)
		"disabled":
			sb.bg_color = Color(0.10, 0.10, 0.11, 0.40)
		_:
			sb.bg_color = Color(0.13, 0.13, 0.14, 0.58)
	sb.set_corner_radius_all(6)
	sb.set_border_width_all(1)
	sb.border_color = Color(1, 1, 1, 0.14)
	sb.content_margin_left = 2
	sb.content_margin_right = 2
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


func _apply_pallet_button(btn: Button) -> void:
	for state_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(state_name, _pallet_button_style(state_name))
	btn.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.55, 0.55, 0.7))
	btn.add_theme_color_override("font_focus_color", Color.WHITE)


func _build_toolbar() -> void:
	_toolbar_panel = PanelContainer.new()
	var bg := UiStyle.window_plate_stylebox()
	bg.bg_color.a = 0.62
	bg.content_margin_left = 8
	bg.content_margin_right = 8
	bg.content_margin_top = 6
	bg.content_margin_bottom = 8
	_toolbar_panel.add_theme_stylebox_override("panel", bg)
	_toolbar_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_toolbar_panel.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_ui_layer.add_child(_toolbar_panel)
	_toolbar_rows = VBoxContainer.new()
	_toolbar_rows.add_theme_constant_override("separation", 2)
	_toolbar_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toolbar_panel.add_child(_toolbar_rows)
	_toolbar_title = Label.new()
	_toolbar_title.text = "Command Pallet"
	_toolbar_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toolbar_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toolbar_title.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	_toolbar_title.add_theme_font_size_override("font_size", _ui_size())
	_toolbar_rows.add_child(_toolbar_title)
	_refresh_toolbar()
	_toolbar_panel.gui_input.connect(_on_toolbar_input)
	_toolbar_panel.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			_toolbar_panel.move_to_front()
			_toolbar_moved = true)


func _refresh_toolbar() -> void:
	if _toolbar_rows == null:
		return
	for child in _toolbar_rows.get_children():
		if child != _toolbar_title:
			_toolbar_rows.remove_child(child)
			child.queue_free()
	_toolbar_buttons.clear()
	var px := _toolbar_button_px()
	if _toolbar_title != null:
		_toolbar_title.add_theme_font_size_override("font_size", _ui_size())
	var groups := _toolbar_groups_def()
	if _toolbar_cols > 0:
		var flat: Array = []
		for group_v in groups:
			flat.append_array(group_v)
		groups = []
		var i := 0
		while i < flat.size():
			groups.append(flat.slice(i, mini(i + _toolbar_cols, flat.size())))
			i += _toolbar_cols
	for group_v in groups:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toolbar_rows.add_child(row)
		for action_v in group_v:
			var action := String(action_v)
			var btn := Button.new()
			_apply_pallet_button(btn)
			var icon: Variant = _button_icon_sized(action, maxi(px - 4, 16))
			if icon != null:
				btn.icon = icon
				btn.expand_icon = true
				btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			else:
				btn.text = _toolbar_caption(action, _action_caption(action))
			btn.tooltip_text = _action_hint(action)
			btn.focus_mode = Control.FOCUS_NONE
			btn.custom_minimum_size = Vector2(px, px if icon != null else _ui_size() + 12)
			btn.clip_text = true
			btn.add_theme_font_size_override("font_size", _ui_size())
			btn.toggle_mode = action in ["Loud", "PlayBGM", "LogAutoSave"]
			btn.disabled = not PhiActions.enabled_when(action, _online)
			btn.set_meta("action", action)
			btn.pressed.connect(_do_action.bind(action))
			row.add_child(btn)
			_toolbar_buttons.append(btn)
	_refresh_toolbar_states()
	if _toolbar_panel != null:
		_toolbar_panel.reset_size()


func _refresh_toolbar_states() -> void:
	for btn_v in _toolbar_buttons:
		var btn := btn_v as Button
		var action := String(btn.get_meta("action"))
		btn.disabled = not PhiActions.enabled_when(action, _online)
		match action:
			"Loud": btn.button_pressed = _loud
			"PlayBGM": btn.button_pressed = _bgm_enabled
			"LogAutoSave": btn.button_pressed = _log_autosave


func _on_toolbar_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if mb.position.x >= _toolbar_panel.size.x - 16.0 \
					and mb.position.y >= _toolbar_panel.size.y - 16.0:
				_toolbar_resizing = true
				_toolbar_start_mouse = mb.global_position
				_toolbar_start_w = _toolbar_panel.size.x
			else:
				_toolbar_dragging = true
				_toolbar_offset = mb.global_position - _toolbar_panel.global_position
			get_viewport().set_input_as_handled()
		else:
			_toolbar_dragging = false
			_toolbar_resizing = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_toolbar_panel.mouse_default_cursor_shape = Control.CURSOR_BDIAGSIZE \
			if mm.position.x >= _toolbar_panel.size.x - 16.0 \
			and mm.position.y >= _toolbar_panel.size.y - 16.0 else Control.CURSOR_MOVE


func _build_generic_panel() -> void:
	var parts := _panel(Vector2(300, 84), 640)
	_generic_panel = parts[0]
	_generic_box = parts[1]
	_generic_title = Label.new()
	_generic_title.add_theme_font_size_override("font_size", 20)
	_generic_title.add_theme_color_override("font_color", Color.WHITE)
	_generic_band = UiStyle.title_band(_generic_title)
	_generic_box.add_child(_generic_band)
	_make_title_draggable(_generic_band, _generic_panel)


func _show_generic(title: String) -> void:
	for child in _generic_box.get_children():
		if child != _generic_band:
			_generic_box.remove_child(child)
			child.free()
	_generic_title.text = title
	_generic_panel.visible = true
	_generic_panel.move_to_front()


func _generic_button(text: String, fn: Callable) -> Button:
	var btn := Button.new()
	UiStyle.apply_metal_button(btn)
	btn.text = text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.pressed.connect(fn)
	_generic_box.add_child(btn)
	return btn


func _generic_close_button(label: String = "閉じる") -> void:
	_generic_button(label, func() -> void: _generic_panel.visible = false)


func _generic_scroll() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(600, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_generic_box.add_child(scroll)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	scroll.add_child(vb)
	return vb


func _scroll_button(vb: VBoxContainer, text: String, fn: Callable) -> Button:
	var btn := Button.new()
	UiStyle.apply_metal_button(btn)
	btn.text = text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size.x = 590
	btn.clip_text = true
	btn.pressed.connect(fn)
	vb.add_child(btn)
	return btn


func _ask(title: String, label: String, fn: Callable,
		label2: String = "") -> void:
	_show_generic(title)
	var lab := Label.new()
	lab.text = label
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_generic_box.add_child(lab)
	_ask_edit = LineEdit.new()
	_ask_edit.custom_minimum_size.y = 40
	_generic_box.add_child(_ask_edit)
	_ask_edit2 = null
	if label2 != "":
		var lab2 := Label.new()
		lab2.text = label2
		_generic_box.add_child(lab2)
		_ask_edit2 = LineEdit.new()
		_ask_edit2.custom_minimum_size.y = 40
		_generic_box.add_child(_ask_edit2)
	_ask_callback = fn
	_generic_button("OK", func() -> void:
		var a := _ask_edit.text
		var b := _ask_edit2.text if _ask_edit2 != null else ""
		_generic_panel.visible = false
		_ask_callback.call(a, b))
	_generic_close_button()
	_ask_edit.grab_focus()


func _confirm(text: String, fn: Callable) -> void:
	_show_generic("確認")
	var lab := Label.new()
	lab.text = text
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_generic_box.add_child(lab)
	_generic_button("はい", func() -> void:
		_generic_panel.visible = false
		fn.call())
	_generic_close_button()


func _do_action(action: String) -> void:
	if not PhiActions.ACTIONS.has(action):
		return
	var def: Dictionary = PhiActions.ACTIONS[action]
	var kind := String(def.get("kind", ""))
	match kind:
		"send":
			if action == "M21x15" or action == "M11x11":
				_set_view_size(315 if action == "M21x15" else 121)
				return
			if action.begins_with("Cast") and action != "Cast":
				_suppress_lists = 1
			if action in ["WizardEye", "PartyEye", "EagleEye", "Identify",
					"WizardLock", "Unlock", "Detect", "Create", "Analyze",
					"Forget", "Call", "Return", "WizardLight", "EagleEyeText",
					"List", "Destroy", "ChargeSpell"]:
				_suppress_lists = 1
			if action == "Call":
				_confirm("現在の位置を call します。\nReturn や死んでしまって再接続するときはこの位置になります。\nよろしいですか？",
					func() -> void: _send_command(String(def["send"])))
			elif action == "Return":
				_confirm("call 位置に帰還します。\n持っているアイテムを失う可能性があります。\nよろしいですか？",
					func() -> void: _send_command(String(def["send"])))
			else:
				_send_command(String(def["send"]))
		"ask":
			var template := String(def["template"])
			_ask(String(def.get("title", _action_caption(action))), String(def.get("label", "")), func(a: String, _b: String) -> void:
				_suppress_lists = 1
				_send_command(template % a))
		"ask2":
			var template2 := String(def["template"])
			_ask(String(def.get("title", _action_caption(action))), String(def.get("label", "")), func(a: String, b: String) -> void:
				_send_command(template2 % [a, b]), String(def.get("label2", "")))
		"connect":
			_open_action()
		"disconnect":
			_disconnect_active()
		"force-disconnect":
			_force_disconnect_active()
		"connect-all":
			_connect_all_tabs()
		"disconnect-all":
			_disconnect_all_tabs(false)
		"force-disconnect-all":
			_disconnect_all_tabs(true)
		"reload-config":
			_choose_config_load()
		"reset-config":
			_confirm("初期設定に戻しますか？", func() -> void:
				DirAccess.remove_absolute(_global_path(_config_file_path))
				_log_message("system", "初期設定に戻しました（再起動で反映）"))
		"clear-cache":
			_reload_graphics()
		"exit":
			_flush_log_autosave()
			get_tree().quit()
		"priv-window":
			_show_priv_window()
		"loud-toggle":
			_set_loud(not _loud)
		"talk-add":
			_ask("追加発言", "発言の前に追加する言葉（空で解除）",
				func(a: String, _b: String) -> void:
					_talk_add = a)
		"shortcut-config":
			_show_shortcut_config()
		"unew-panel":
			_show_unew()
		"sound-test":
			_show_sound_test_window()
		"chara-viewer":
			_show_chara_viewer()
		"chip-viewer":
			_show_chip_viewer()
		"map-size-dialog":
			_show_map_size_setting()
		"display-size-dialog":
			_show_display_size_setting()
		"detect-list":
			_show_appraisal("item")
		"analyze-list":
			_show_appraisal("magic")
		"say-all-tabs":
			_ask("全タブ発言", "すべてのタブに送る発言",
				func(a: String, _b: String) -> void:
					for tab_v in _tabs:
						var net: PhiNet = (tab_v as Dictionary)["net"]
						if net != null and net.is_open():
							net.send_line(a))
		"autosave-toggle":
			_log_autosave = not _log_autosave
			if not _log_autosave:
				_flush_log_autosave()
			_refresh_toolbar_states()
			_save_config()
		"log-save":
			_save_log_format(_log_html)
		"log-save-dir":
			_choose_log_dir()
		"log-html-toggle":
			_log_html = not _log_html
			_save_config()
		"delete-filter-toggle":
			_log_filter_on = not _log_filter_on
			_save_config()
		"image-window":
			_show_image_list()
		"screenshot":
			_save_screenshot()
		"scroll-toggle":
			_log_scroll = not _log_scroll
			if _log_label != null:
				_log_label.scroll_following = _log_scroll
				if _log_scroll:
					_pin_bottom_pending = true
			_save_config()
		"automap-toggle":
			_automap_enabled = not _automap_enabled
			_layout_neophi_chrome()
			_save_config()
		"automap-size-dialog":
			_show_automap_size_dialog()
		"automap-list":
			_show_automap_list()
		"disp-magic-toggle":
			_disp_magic_enabled = not _disp_magic_enabled
			if _online and _net != null:
				_net.send_line("#ex-switch ex-disp-magic=" + ("true" if _disp_magic_enabled else "false"))
			_save_config()
		"layout-to-all-tabs":
			_log_rect_cfg = Rect2(_log_panel.position, _log_panel.size)
			_chat_rect_cfg = Rect2(_chat_panel.position, _chat_panel.size)
			_save_config()
		"image-toggle":
			_log_image_enabled = not _log_image_enabled
			_save_config()
		"bgm-toggle":
			_bgm_enabled = not _bgm_enabled
			_bgm_missing = ""
			_refresh_bgm()
			_refresh_toolbar_states()
			_save_config()
		"se-toggle":
			_se_enabled = not _se_enabled
			if _sound_engine != null:
				_sound_engine.se_enabled = _se_enabled
			_save_config()
		"master-magic-toggle":
			_master_always = not _master_always
			_update_master_magic_visibility()
			_save_config()
		"open-config-folder":
			OS.shell_open(_global_path(_config_file_path).get_base_dir())
		"update-check":
			_check_update(true)
		"about":
			_show_about()
		"camera-reset":
			_reset_camera()
		"camera-fix":
			_set_camera_fixed(not _camera_fixed)
		"roof-toggle":
			_cycle_roof()
		"void-toggle":
			# Checked: hatch+translucent.  Unchecked:
			# translucent black (2026-12-26 user decision;
			# the other styles left the menu).
			_set_void_style("trans" if _void_style == "hatchtrans"
				else "hatchtrans")
		"shadow-toggle":
			_toggle_shadow()
		"fast-cycle":
			_cycle_fast()
		"smooth-scroll-toggle":
			_smooth_scroll = not _smooth_scroll
			_save_config()
		"map-align":
			_map_align = int(def.get("align", 0))
			_save_config()
		"ui-style-toggle":
			# PHIA is new-style only (user decision); nothing to toggle.
			pass
	_refresh_menu_checks()
	_refresh_menu_states()


func _set_view_size(wanted: int) -> void:
	if wanted == _view_size and _online:
		# Still re-request once, as NeoPHI sends the size line.
		if _net != null:
			_net.send_line("#ex-map style=solid")
			_net.send_line("#ex-map size=%d" % wanted)
		return
	_view_size = wanted
	_camera_focus_valid = false
	if _online and _net != null:
		_net.desired_map_size = _view_size
		_upgrade_requested = _view_size == 315
		_newmap_fell_back = false
		_bigmap_fell_back = false
		_bigmap_attempts = 1
		_bigmap_watch_since = Time.get_ticks_msec()
		_net.send_line("#ex-map style=solid")
		_net.send_line("#ex-map size=%d" % _view_size)
	_save_config()


func _tab_can_reconnect(tab: Dictionary) -> bool:
	var net: PhiNet = tab.get("net")
	if net != null and net.is_open():
		return false
	return String(tab.get("host", "")) != "" and int(tab.get("port", 0)) > 0 and String(tab.get("char_id", "")) != ""


func _open_action() -> void:
	# NeoPHI File/Open: reconnect directly when the active tab
	# can; only otherwise show the connect dialog.
	var tab := _ensure_tab()
	if _tab_can_reconnect(tab):
		_host_edit.text = String(tab["host"])
		_port_edit.text = str(int(tab["port"]))
		_id_edit.text = String(tab["char_id"])
		_connect_target_tab_id = int(tab["id"])
		_on_connect_pressed()
	else:
		_show_connect_dialog(int(tab["id"]))


func _force_disconnect_active() -> void:
	if _net != null and _net.is_open():
		_net.disconnect_force()
		_on_net_closed(true)


func _connect_all_tabs() -> void:
	for i in _tabs.size():
		var tab: Dictionary = _tabs[i]
		var net: PhiNet = tab["net"]
		if (net == null or not net.is_open()) and String(tab.get("host", "")) != "":
			_switch_tab(i)
			_on_connect_pressed()
	

func _disconnect_all_tabs(force: bool) -> void:
	for tab_v in _tabs:
		var net: PhiNet = (tab_v as Dictionary)["net"]
		if net != null and net.is_open():
			if force:
				net.disconnect_force()
			else:
				net.disconnect_graceful()
	_online = false
	_connecting = false
	_chrome_visible = false
	_clear_vis_fades()
	_clear_transient_overlays()
	_refresh_connection_chrome()
	_update_status()


func _set_loud(on: bool) -> void:
	_loud = on
	for slot in ["normal", "focus", "read_only"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(1, 1, 0) if on else Color(0, 0, 0, 0)
		_chat_edit.add_theme_stylebox_override(slot, box)
	_chat_edit.add_theme_color_override("font_color", Color.BLACK if on else Color.WHITE)
	_chat_edit.add_theme_color_override("caret_color", Color.BLACK if on else Color.WHITE)
	_chat_edit.add_theme_color_override("font_placeholder_color",
		Color(0.25, 0.25, 0.25) if on else Color(0.75, 0.75, 0.75))
	_refresh_toolbar_states()


var _about_dialog: Window = null


func _show_about() -> void:
	# NeoPHI version-info window, same form: title band
	# "バージョン情報" with a single x, app icon at left, and
	# name / subtitle / version / author / Godot version text.
	# No bottom close button (NeoPHI decision).
	if _about_dialog != null and not _about_dialog.is_inside_tree():
		_about_dialog.queue_free()
		_about_dialog = null
	if _about_dialog == null:
		_about_dialog = Window.new()
		_about_dialog.visible = false
		_about_dialog.transparent = true
		_about_dialog.title = ""
		_about_dialog.transient = true
		_about_dialog.min_size = Vector2i(400, 220)
		_apply_tool_window_theme(_about_dialog)
		_about_dialog.close_requested.connect(
			func() -> void: _about_dialog.hide())
		var about_frame := UiStyle.window_frame()
		about_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		_about_dialog.add_child(about_frame)
		var about_box := VBoxContainer.new()
		about_box.add_theme_constant_override("separation", 8)
		about_frame.add_child(about_box)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 6)
		about_box.add_child(UiStyle.title_band(head))
		var title_label := Label.new()
		title_label.text = "バージョン情報"
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		head.add_child(title_label)
		var head_close := Button.new()
		head_close.text = "×"
		head_close.focus_mode = Control.FOCUS_NONE
		UiStyle.apply_metal_button(head_close)
		head_close.pressed.connect(func() -> void: _about_dialog.hide())
		head.add_child(head_close)
		PhiWindowDrag.attach(head, _about_dialog)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		about_box.add_child(row)
		var icon := _about_icon_texture()
		if icon != null:
			var icon_view := TextureRect.new()
			icon_view.texture = icon
			icon_view.custom_minimum_size = Vector2(96, 96)
			icon_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(icon_view)
		var label := Label.new()
		label.text = PhiVersion.about_text()
		row.add_child(label)
		add_child(_about_dialog)
	var frame_min := (_about_dialog.get_child(0) as Control).get_combined_minimum_size()
	var need := Vector2i(frame_min) + Vector2i(30, 24)
	if need.x < 200 or need.y < 120:
		need = Vector2i(440, 260)
	# Centre in viewport coordinates, not physical window pixels:
	# PHIA stretches (canvas_items/expand), so get_window().size
	# is larger than the embedded-window coordinate space on
	# Retina and the dialog landed bottom-right, cut off
	# (2026-12-23 live report).  NeoPHI position = centre.
	var root_size := Vector2i(get_viewport().get_visible_rect().size)
	need.x = mini(need.x, maxi(root_size.x - 16, 320))
	need.y = mini(need.y, maxi(root_size.y - 16, 240))
	_about_dialog.min_size = need
	_about_dialog.show()
	# Embedded windows reset size/position on show; apply after,
	# clamped fully inside the viewport.
	_about_dialog.size = need
	_about_dialog.position = Vector2i(
		clampi((root_size.x - need.x) / 2, 0, maxi(root_size.x - need.x, 0)),
		clampi((root_size.y - need.y) / 2, 0, maxi(root_size.y - need.y, 0)))


func _about_icon_texture() -> Texture2D:
	for path in ["res://assets/icon.png", "res://assets/logo.png"]:
		if ResourceLoader.exists(path):
			var tex := load(path) as Texture2D
			if tex != null:
				return tex
	return null


func _show_shortcut_config() -> void:
	# NeoPHI shortcut dialog, same contents and order: F1-F7 magic
	# names + "send by name" check + note, F8-F12 free strings with
	# list-mode strings, Alt+G word.  Move-repeat timing is NOT
	# here; NeoPHI keeps it in the font/icon size dialog, and so
	# does PHIA (_show_display_size_setting).
	_show_generic("ショートカット設定")
	var vb := _generic_scroll()
	var magic_title := Label.new()
	magic_title.text = "F1〜F7 の呪文(魔法名、31文字まで)"
	vb.add_child(magic_title)
	var medits: Array = []
	for i in 7:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		vb.add_child(row)
		var key_label := Label.new()
		key_label.text = "F%d" % (i + 1)
		key_label.custom_minimum_size = Vector2(32, 0)
		row.add_child(key_label)
		var e := LineEdit.new()
		e.max_length = 31
		e.text = String(_magic_f[i])
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(e)
		medits.append(e)
	var fix_check := CheckBox.new()
	fix_check.text = "魔法名で送る(上の名前を使う)"
	fix_check.button_pressed = _func_magic_fix
	vb.add_child(fix_check)
	var magic_note := Label.new()
	magic_note.text = "F1〜F7を押すと、その番号の魔法を唱えます(入力欄にフォーカスがある間は効きません)。通常は番号で送ります。「魔法名で送る」を有効にすると、上の魔法名で送ります。魔法メニューの各魔法にも Alt+W などのキーが割り当てられています(メニューに表示されます。こちらはフォーカスに関わらず効きます)。"
	magic_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	magic_note.modulate = Color(0.75, 0.75, 0.75)
	vb.add_child(magic_note)
	var free_title := Label.new()
	free_title.text = "F8〜F12 の自由ショートカット(\\n で改行)"
	vb.add_child(free_title)
	var free_note := Label.new()
	free_note.text = "押すと、入力した文字列をそのまま送ります。リスト表示中に押した場合は「リスト」の文字列を送ります。"
	free_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	free_note.modulate = Color(0.75, 0.75, 0.75)
	vb.add_child(free_note)
	var edits: Array = []
	var list_edits: Array = []
	for i in 5:
		var row2 := HBoxContainer.new()
		row2.add_theme_constant_override("separation", 6)
		vb.add_child(row2)
		var key_label2 := Label.new()
		key_label2.text = "F%d" % (i + 8)
		key_label2.custom_minimum_size = Vector2(32, 0)
		row2.add_child(key_label2)
		var e2 := LineEdit.new()
		e2.text = String(_shortcut_f[i])
		e2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(e2)
		edits.append(e2)
		var list_label := Label.new()
		list_label.text = "リスト"
		row2.add_child(list_label)
		var list_edit := LineEdit.new()
		list_edit.text = String(_list_shortcut_f[i])
		list_edit.custom_minimum_size = Vector2(64, 0)
		row2.add_child(list_edit)
		list_edits.append(list_edit)
	var alt_row := HBoxContainer.new()
	alt_row.add_theme_constant_override("separation", 6)
	vb.add_child(alt_row)
	var alt_label := Label.new()
	alt_label.text = "Alt+G"
	alt_label.custom_minimum_size = Vector2(48, 0)
	alt_row.add_child(alt_label)
	var alt_edit := LineEdit.new()
	alt_edit.text = _alt_g_word
	alt_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	alt_row.add_child(alt_edit)
	_generic_button("保存", func() -> void:
		for i in 7:
			_magic_f[i] = (medits[i] as LineEdit).text
		_func_magic_fix = fix_check.button_pressed
		for i in 5:
			_shortcut_f[i] = (edits[i] as LineEdit).text
			_list_shortcut_f[i] = (list_edits[i] as LineEdit).text
		_alt_g_word = alt_edit.text
		_save_config()
		_generic_panel.visible = false
		_log("ショートカット設定を保存しました"))
	_generic_close_button("やめる")


# ------------------------------------------------------------ chat / log
func _strip_phi_tags(text: String) -> String:
	return PhiTags.plain_text(text)


func _log_bbcode(text: String) -> String:
	var fs := _log_label.get_theme_font_size("normal_font_size") if _log_label != null else 16
	if fs <= 0:
		fs = 16
	var out := PhiTags.to_bbcode(PhiTags.tagged_text(text), fs, _log_tag_colors)
	var url_re := RegEx.new()
	url_re.compile("(https?://[^\\s<>\"']+)")
	return url_re.sub(out, "[url=$1][color=#5599ff][u]$1[/u][/color][/url]", true)


func _bb_escape(text: String) -> String:
	return text.replace("[", "\u0001").replace("]", "[rb]").replace("\u0001", "[lb]")

func _load_config_text(file_name: String, fallback: String = "") -> String:
	var candidates: Array = []
	for root_v in _asset_bases():
		var root := String(root_v)
		candidates.append(root.path_join("Config").path_join(file_name))
		candidates.append(root.path_join(file_name))
	candidates.append(_app_dir().path_join("Config").path_join(file_name))
	candidates.append("user://Config/" + file_name)
	candidates.append("user://" + file_name)
	for path_v in candidates:
		var path := String(path_v)
		var global := _global_path(path)
		if FileAccess.file_exists(global):
			return SkinFiles.decode_text_file(FileAccess.get_file_as_bytes(global))
	return fallback


func _load_log_filter() -> void:
	_load_log_css()
	var text := _load_config_text("LogDeleteRegexp.ini", "")
	if text.is_empty():
		_log_filter_obj = PhiLogFilter.default_filter()
	else:
		_log_filter_obj = PhiLogFilter.new()
		_log_filter_obj.load_text(text)
	_log_filter_res.clear()


func _log_filtered(plain: String) -> bool:
	return _log_filter_obj != null and _log_filter_obj.matches(plain)


func _log_save_body(entry: Dictionary) -> String:
	var body := String(entry.get("plain", "")) if _log_delete_tag else String(entry.get("raw", ""))
	return String(entry.get("prefix", "")) + body


func _log_char_name() -> String:
	if _self_name != "":
		return _self_name
	var tab := _ensure_tab() if not _tabs.is_empty() else {}
	var host := String(tab.get("host", ""))
	if host != "":
		return host + "_" + str(int(tab.get("port", 0)))
	return "character"


func _autosave_log_entry(entry: Dictionary) -> void:
	var line := _log_save_body(entry)
	if not _log_html:
		line = PhiLogFile.format_text_line(line, _log_save_time, String(entry.get("save_time", "")))
	_log_autosave_buffer.append(line)
	if _log_autosave_buffer.size() < 20:
		return
	_flush_log_autosave()


func _flush_log_autosave() -> void:
	if _log_autosave_buffer.is_empty():
		return
	var lines := _log_autosave_buffer.duplicate()
	_log_autosave_buffer.clear()
	if not PhiLogFile.append_lines(_log_dir_path, _log_char_name(), _log_html, lines) and not _log_save_failed_once:
		_log_save_failed_once = true
		if _log_label != null:
			_log_label.append_text("[color=#ff0000][lb]お知らせ[rb] ログを保存できませんでした[/color]
")


func _autosave_log_line(plain: String) -> void:
	_autosave_log_entry({"channel": "log", "prefix": "", "plain": plain, "raw": plain, "save_time": Time.get_time_string_from_system()})


func _save_log_format(html: bool) -> void:
	_flush_log_autosave()
	var lines: Array = []
	for entry_v in _log_entries:
		var entry: Dictionary = entry_v
		var line := _log_save_body(entry)
		if not html:
			line = PhiLogFile.format_text_line(line, _log_save_time, String(entry.get("save_time", "")))
		lines.append(line)
	var path := PhiLogFile.save_buffer(_log_dir_path, _log_char_name(), html, lines)
	if path == "":
		_log_message("error", "ログを保存できませんでした")
	else:
		_log_message("system", "ログを保存しました: " + path)


func _on_log_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			_show_log_copy_popup()
			get_viewport().set_input_as_handled()


func _log_copy_text(mode: int) -> String:
	var selected := _log_label.get_selected_text() if _log_label != null else ""
	# NeoPHI copy variants operate on stored entries so raw PHI
	# tags survive; a partial selection cannot recover tags that
	# were not selected, so entry modes use the whole buffer when
	# the selection is not an exact stored display line.
	var lines: Array = []
	for entry_v in _log_entries:
		var entry: Dictionary = entry_v
		var prefix := String(entry.get("prefix", ""))
		var plain := String(entry.get("plain", ""))
		var raw := String(entry.get("raw", ""))
		var time := String(entry.get("time", ""))
		match mode:
			0: lines.append(prefix + raw)
			1: lines.append(prefix + plain)
			2: lines.append(prefix + plain)
			3:
				var body := plain
				var re := RegEx.new()
				re.compile("^[^>\n]+ > ")
				body = re.sub(body, "")
				lines.append(prefix + body)
			4: lines.append((prefix + raw).replace("/*", "/ *"))
			6, 7: lines.append(plain)
	if mode == 2 and _log_time:
		# 時刻削除: stored display has no time in body; nothing to add.
		pass
	if selected != "" and mode in [6, 7]:
		return selected
	return "
".join(lines)


func _show_log_copy_popup() -> void:
	var popup := PopupMenu.new()
	popup.add_theme_font_size_override("font_size", _menu_font_size)
	var items := ["タグ付きでコピー", "タグ無しでコピー", "時刻を削除してコピー",
		"名前を削除してコピー", "タグを無効化してコピー", "-", "発言欄にコピー", "発言する"]
	for i in items.size():
		if items[i] == "-":
			popup.add_separator()
		else:
			popup.add_item(items[i], i)
			_set_popup_icon(popup, popup.get_item_index(i),
				"Talk" if i == 7 else "LogCopy")
	popup.id_pressed.connect(func(id: int) -> void:
		var text := _log_copy_text(id)
		if id in [0, 1, 2, 3, 4]:
			DisplayServer.clipboard_set(text)
		elif id == 6:
			_chat_edit.text = text
			_history_boundary = 0
			_chat_edit.grab_focus()
		elif id == 7:
			for line in text.split("
"):
				if line.strip_edges() != "":
					_send_command(line)
	)
	_ui_layer.add_child(popup)
	popup.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i(1, 1)))


func _submit_chat_text(text: String, party: bool) -> void:
	if text.strip_edges().is_empty():
		return
	_last_sent_text = text
	var out := text
	if _talk_add != "" and not out.begins_with(_talk_add):
		out = _talk_add + out
	if _loud:
		out = "*" + out
	elif party and _party_ctrl:
		out = "+" + out
	elif _loud_asterisk == 2 and out.begins_with("*"):
		pass
	if _online and _net != null:
		_net.send_line(out)
	_advance_chat_history()


func _advance_chat_history() -> void:
	if _chat_edit == null:
		return
	var text := _chat_edit.text
	if text != "" and not text.ends_with("\n"):
		text += "\n"
	while text.split("\n").size() > 200:
		var nl := text.find("\n")
		if nl < 0:
			break
		text = text.substr(nl + 1)
	_chat_edit.text = text
	_history_boundary = text.length()
	var last := maxi(_chat_edit.get_line_count() - 1, 0)
	_chat_edit.set_caret_line(last, true, true, 0, false)
	_chat_edit.set_caret_column(_chat_edit.get_line(last).length())


func _submit_input(party: bool = false) -> void:
	# NeoPHI: Enter sends only the caret line; empty last line
	# resends the previous line; focus stays in the chat window.
	var caret_line := _chat_edit.get_caret_line()
	var line := _chat_edit.get_line(caret_line) \
		if caret_line < _chat_edit.get_line_count() else ""
	if line.is_empty():
		if caret_line < _chat_edit.get_line_count() - 1:
			return
		line = _last_sent_text
		if line.is_empty():
			return
	if _loud and party == false:
		# Loud toggle already marks with * in _submit_chat_text.
		pass
	_submit_chat_text(line, party)


func _show_tag_popup() -> void:
	var popup := PopupMenu.new()
	popup.add_theme_font_size_override("font_size", 18)
	var items := PhiaFeatures.tag_items()
	for i in items.size():
		popup.add_item(String((items[i] as Array)[0]), i)
		_set_popup_icon(popup, popup.get_item_index(i), "TagInsert")
	popup.add_separator()
	popup.add_item("切り取り", 1000)
	_set_popup_icon(popup, popup.get_item_index(1000), "EditCut")
	popup.add_item("コピー", 1001)
	_set_popup_icon(popup, popup.get_item_index(1001), "EditCopy")
	popup.add_item("貼り付け", 1002)
	_set_popup_icon(popup, popup.get_item_index(1002), "EditPaste")
	popup.add_item("すべて選択", 1003)
	_set_popup_icon(popup, popup.get_item_index(1003), "EditSelectAll")
	popup.add_separator()
	popup.add_item("履歴をクリア", 1004)
	_set_popup_icon(popup, popup.get_item_index(1004), "EditClearHistory")
	popup.id_pressed.connect(func(id: int) -> void:
		if id < 1000:
			var item: Array = items[id]
			_insert_tag(String(item[1]), String(item[2]))
		elif id == 1000:
			_chat_edit.cut()
		elif id == 1001:
			_chat_edit.copy()
		elif id == 1002:
			_chat_edit.paste()
		elif id == 1003:
			_chat_edit.select_all()
		elif id == 1004:
			var draft := _chat_edit.text.substr(
				clampi(_history_boundary, 0, _chat_edit.text.length()))
			_chat_edit.text = draft
			_history_boundary = 0
			_last_sent_text = "")
	_ui_layer.add_child(popup)
	popup.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i(1, 1)))


func _insert_tag(tag: String, closetag: String) -> void:
	_chat_edit.grab_focus()
	var selected := _chat_edit.get_selected_text()
	if selected != "":
		_chat_edit.insert_text_at_caret(tag + selected + closetag)
		return
	var line := _chat_edit.get_caret_line()
	var col := _chat_edit.get_caret_column()
	_chat_edit.insert_text_at_caret(tag + closetag)
	_chat_edit.set_caret_line(line)
	_chat_edit.set_caret_column(col + tag.length())


# ------------------------------------------------------------ keys
## NeoPHI/Philly key operation. Camera uses Shift+WASD/QE/R/C/M,
## Shift+PageUp/PageDown/Home, free Shift+numpad keys and
## Ctrl+Shift+arrows. Shift+arrows and Shift+cardinal numpad stay
## NeoPHI movement, so they are deliberately not camera keys.

func _key_code_name(k: InputEventKey) -> String:
	if k.unicode >= 0x20 and k.unicode != 0x7F:
		if k.unicode == 0x20 or k.unicode == 0x3000:
			return "Space"
		if k.unicode >= 0x61 and k.unicode <= 0x7A:
			return "Key" + String.chr(k.unicode - 0x20)
		if k.unicode >= 0x41 and k.unicode <= 0x5A:
			return "Key" + String.chr(k.unicode)
		if k.unicode >= 0x30 and k.unicode <= 0x39:
			return "Digit" + String.chr(k.unicode)
	var code := k.physical_keycode
	if code == 0:
		code = k.keycode
	match code:
		KEY_UP: return "ArrowUp"
		KEY_DOWN: return "ArrowDown"
		KEY_LEFT: return "ArrowLeft"
		KEY_RIGHT: return "ArrowRight"
		KEY_KP_0: return "Numpad0"
		KEY_KP_1: return "Numpad1"
		KEY_KP_2: return "Numpad2"
		KEY_KP_3: return "Numpad3"
		KEY_KP_4: return "Numpad4"
		KEY_KP_5: return "Numpad5"
		KEY_KP_6: return "Numpad6"
		KEY_KP_7: return "Numpad7"
		KEY_KP_8: return "Numpad8"
		KEY_KP_9: return "Numpad9"
		KEY_KP_ADD: return "NumpadAdd"
		KEY_KP_SUBTRACT: return "NumpadSubtract"
		KEY_KP_MULTIPLY: return "NumpadMultiply"
		KEY_KP_DIVIDE: return "NumpadDivide"
		KEY_KP_ENTER: return "NumpadEnter"
		KEY_KP_PERIOD: return "NumpadDecimal"
		KEY_SPACE: return "Space"
		KEY_TAB: return "Tab"
		KEY_HOME: return "Home"
		KEY_END: return "End"
		KEY_PAGEUP: return "PageUp"
		KEY_PAGEDOWN: return "PageDown"
		KEY_INSERT: return "Insert"
		KEY_DELETE: return "Delete"
		KEY_PAUSE: return "Pause"
		KEY_MINUS: return "Minus"
		KEY_SEMICOLON: return "Semicolon"
		KEY_SLASH: return "Slash"
		KEY_APOSTROPHE: return "Quote"
		KEY_PERIOD: return "Period"
		KEY_COMMA: return "Comma"
		KEY_EQUAL: return "Equal"
	if code >= KEY_F1 and code <= KEY_F12:
		return "F%d" % (code - KEY_F1 + 1)
	if code >= KEY_A and code <= KEY_Z:
		return "Key" + String.chr(0x41 + code - KEY_A)
	if code >= KEY_0 and code <= KEY_9:
		return "Digit" + String.chr(0x30 + code - KEY_0)
	return ""


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _panel_drag != null and is_instance_valid(_panel_drag):
			_panel_drag.position = mm.global_position - _panel_offset
			get_viewport().set_input_as_handled()
			return
		if _float_drag != null:
			_float_drag.position = mm.global_position - _float_offset
			_clamp_float(_float_drag)
			get_viewport().set_input_as_handled()
			return
		if _float_resize != null:
			var min_size := Vector2(220, 130) if _float_resize == _log_panel else Vector2(220, 70)
			var ns := _float_start_size + (mm.global_position - _float_start_mouse)
			_float_resize.size = Vector2(maxf(min_size.x, ns.x), maxf(min_size.y, ns.y))
			_apply_float_fonts()
			get_viewport().set_input_as_handled()
			return
		if _toolbar_dragging:
			_toolbar_panel.position = mm.global_position - _toolbar_offset
			get_viewport().set_input_as_handled()
			return
		if _toolbar_resizing:
			_toolbar_cols = clampi(int((_toolbar_start_w + mm.global_position.x - _toolbar_start_mouse.x) / float(_toolbar_button_px() + 2)), 1, 9)
			if _toolbar_panel.has_meta("grid"):
				(_toolbar_panel.get_meta("grid") as GridContainer).columns = _toolbar_cols
			get_viewport().set_input_as_handled()
			return
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_panel_drag = null
			_end_float_drag()
			_toolbar_dragging = false
			_toolbar_resizing = false
		return
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed:
		_release_held(k)
		return
	if k.echo:
		return
	if _handle_key(k):
		get_viewport().set_input_as_handled()


func _text_focused() -> bool:
	var focus := get_viewport().gui_get_focus_owner()
	return focus is LineEdit or focus is TextEdit or focus is SpinBox


func _handle_key(k: InputEventKey) -> bool:
	var code := _key_code_name(k)
	var shift := k.shift_pressed
	var ctrl := k.ctrl_pressed
	var alt := k.alt_pressed
	var meta := k.meta_pressed
	# Global NeoPHI keys.
	if code == "Tab" and ctrl and not alt and not meta:
		if _tabs.size() > 1:
			_switch_tab((_active_tab + (-1 if shift else 1) + _tabs.size()) % _tabs.size())
		return true
	if alt and not shift and not ctrl and code == "KeyG":
		_send_command(_alt_g_word)
		return true
	if shift and not ctrl and not alt and code == "F6":
		_show_priv_window()
		return true
	if code == "Pause" and not ctrl and not meta and k.unicode == 0:
		if alt:
			_disconnect_all_tabs(true)
		else:
			_force_disconnect_active()
		return true
	if code == "F1" and shift and not ctrl and not alt and k.unicode == 0:
		_force_disconnect_active()
		return true
	# PHIA camera keys. Shift+arrows / Shift+cardinal numpad are
	# NeoPHI movement, so camera uses Shift+WASD (direction cluster),
	# free Shift+numpad keys, and Ctrl+Shift+arrows. Text input
	# (uppercase typing, selection) always wins.
	if not _text_focused() and _camera_key(code, shift, ctrl, alt, meta):
		return true
	# Alt magic (focus-independent in NeoPHI).
	if alt and not ctrl and not meta:
		if not shift and code.begins_with("Digit"):
			var digit_no := int(code.trim_prefix("Digit"))
			if digit_no >= 1 and digit_no <= 7:
				_magic_key(digit_no)
				return true
		var alt_action := _alt_action_for(code, shift)
		if alt_action != "":
			_suppress_lists = 1
			_do_action(alt_action)
			return true
		if not shift and code == "KeyH":
			_send_command("hi")
			return true
		if not shift and code == "KeyT":
			_log("3D表示は北固定の盤面をカメラで回します（回転マップは2D項目のため除外）")
			return true
	# Esc / Tab / Enter.
	if k.keycode == KEY_ESCAPE or k.physical_keycode == KEY_ESCAPE:
		if _chat_edit.has_focus():
			_chat_edit.release_focus()
			_held_moves.clear()
		elif _list_active:
			_send_list_answer(".")
		elif _generic_panel.visible:
			_generic_panel.visible = false
		return true
	if code == "Tab":
		if _chat_edit.has_focus():
			_chat_edit.release_focus()
			_held_moves.clear()
		else:
			_chat_edit.grab_focus()
		return true
	var is_enter := k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER \
		or k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER
	if is_enter:
		if _chat_edit.has_focus():
			if not shift:
				_submit_input(ctrl)
				return true
			return false
		if _list_active and not alt and not meta:
			_send_list_selected()
			return true
		if not _text_focused():
			_chat_edit.grab_focus()
			return true
		return false
	if ctrl and not shift and not alt and code == "KeyC" and not _chat_edit.has_focus():
		var selected := _log_label.get_selected_text()
		if selected != "":
			DisplayServer.clipboard_set(selected)
			return true
	# List keys first, except digits go to chat while it has focus.
	if _list_active and not (_chat_edit.has_focus() and code.begins_with("Digit")):
		if _handle_list_key(code, shift, ctrl, alt):
			return true
	if _text_focused():
		return false
	# F1-F12.
	if not shift and not ctrl and not alt and not meta and code.begins_with("F") \
			and code.length() <= 3 and code.substr(1).is_valid_int():
		var fno := int(code.substr(1))
		if fno >= 1 and fno <= 7:
			_magic_key(fno)
			return true
		if fno >= 8 and fno <= 12:
			_shortcut_key(fno)
			return true
	if _list_active and _handle_list_key(code, shift, ctrl, alt):
		return true
	# Movement.
	var moved := _move_input(code, shift, ctrl, alt, meta)
	if not moved.is_empty():
		if _press_held(k, String(moved[0]), String(moved[1])):
			_send_move_step(String(moved[0]), String(moved[1]))
		return true
	if code == "KeyP" and not shift and not ctrl and not alt and not meta:
		_do_action("Pay")
		return true
	var send := _key_send(code, shift, ctrl, alt, meta)
	if send == "#ex-map size=57":
		_log("7x7は選択できません（7マス世界では表示が追随します）")
		return true
	if send == "#ex-map size=121":
		_do_action("M11x11")
		return true
	if send != "":
		if code == "End":
			_suppress_lists = 1
		_send_command(send)
		return true
	return false



func _camera_key(code: String, shift: bool, ctrl: bool, alt: bool, meta: bool) -> bool:
	if alt or meta or not shift:
		return false
	if ctrl:
		match code:
			"ArrowLeft":
				_rotate_camera(45.0, 0.0)
			"ArrowRight":
				_rotate_camera(-45.0, 0.0)
			"ArrowUp":
				_rotate_camera(0.0, 5.0)
			"ArrowDown":
				_rotate_camera(0.0, -5.0)
			"Equal", "NumpadAdd", "PageUp":
				_zoom_camera(1.12)
			"Minus", "NumpadSubtract", "PageDown":
				_zoom_camera(1.0 / 1.12)
			"KeyR", "Home":
				_reset_camera()
			"KeyC":
				_cycle_roof()
			"KeyM":
				return false
			_:
				return false
		return true
	match code:
		"KeyA", "Numpad1":
			_rotate_camera(15.0, 0.0)
		"KeyD", "Numpad3":
			_rotate_camera(-15.0, 0.0)
		"KeyW":
			_rotate_camera(0.0, 5.0)
		"KeyS":
			_rotate_camera(0.0, -5.0)
		"KeyE", "PageUp", "NumpadAdd":
			_zoom_camera(1.12)
		"KeyQ", "PageDown", "NumpadSubtract":
			_zoom_camera(1.0 / 1.12)
		"KeyR", "Home", "Numpad0":
			_reset_camera()
		"KeyC":
			_cycle_roof()
		_:
			return false
	return true

func _alt_action_for(code: String, shift: bool) -> String:
	if shift:
		return String({"KeyA": "Appear", "KeyC": "ChargeSpell", "KeyD": "Destroy",
			"KeyE": "EagleEyeText", "KeyL": "List", "KeyU": "Disappear",
			"KeyW": "WizardLight"}.get(code, ""))
	return String({"KeyA": "Analyze", "KeyB": "Call", "KeyC": "Create",
		"KeyD": "Detect", "KeyE": "EagleEye", "KeyF": "Forget",
		"KeyI": "Identify", "KeyL": "WizardLock", "KeyP": "PartyEye",
		"KeyR": "Return", "KeyS": "Search", "KeyU": "Unlock",
		"KeyW": "WizardEye"}.get(code, ""))


func _magic_key(no: int) -> void:
	_suppress_lists = 1
	if _func_magic_fix and String(_magic_f[no - 1]) != "":
		_send_command("cast\n" + String(_magic_f[no - 1]))
	else:
		_send_command("cast\n%d" % no)


func _shortcut_key(no: int) -> void:
	var idx := no - 8
	var text := String(_list_shortcut_f[idx]) if _list_active else String(_shortcut_f[idx])
	if text.is_empty():
		return
	if not _list_active:
		_suppress_lists = int(_shortcut_cancel[idx])
	_send_command(text)


func _normalize_key(code: String, shift: bool, ctrl: bool, alt: bool, meta: bool) -> Array:
	if meta or (ctrl and (shift or alt)):
		return []
	var mods := "none"
	if alt:
		mods = "shiftAlt" if shift else "alt"
	elif shift:
		mods = "shift"
	elif ctrl:
		mods = "ctrl"
	if not alt:
		var full := {"KeyM": "Numpad0", "KeyJ": "Numpad1", "KeyK": "Numpad2",
			"KeyL": "Numpad3", "KeyU": "Numpad4", "KeyI": "Numpad5",
			"KeyO": "Numpad6", "Digit7": "Numpad7", "Digit8": "Numpad8",
			"Digit9": "Numpad9", "Minus": "NumpadSubtract",
			"Semicolon": "NumpadAdd", "Slash": "NumpadDivide",
			"Quote": "NumpadMultiply"}
		code = String(full.get(code, code))
	return [code, mods]


func _move_input(code: String, shift: bool, ctrl: bool, alt: bool, meta: bool) -> Array:
	var norm := _normalize_key(code, shift, ctrl, alt, meta)
	if norm.is_empty():
		return []
	var ncode := String(norm[0])
	var mods := String(norm[1])
	if mods in ["alt", "shiftAlt"]:
		return []
	if mods == "shift" and ncode == "Space":
		return []
	var table := {"Numpad2": "2", "Numpad4": "4", "Numpad5": "5",
		"Numpad6": "6", "Numpad7": "7", "Numpad8": "8", "Numpad9": "9",
		"ArrowUp": "up", "ArrowDown": "down", "ArrowLeft": "left",
		"ArrowRight": "right"}
	if not table.has(ncode):
		return []
	return [String(table[ncode]), mods]


func _move_command(key: String, mods: String) -> String:
	# North-fix table (PHIA board is north-fixed; camera rotates).
	var tables := {
		"none": {"2": "go S", "4": "go W", "5": "turn b", "6": "go E",
			"7": "turn l", "8": "go N", "9": "turn r", "down": "go S",
			"up": "go N", "left": "go W", "right": "go E"},
		"shift": {"2": "go S", "4": "go W", "5": "turn b", "6": "go E",
			"7": "turn l", "8": "go N", "9": "turn r", "down": "go b",
			"up": "go", "left": "turn l", "right": "turn r"},
		"ctrl": {"2": "go s", "4": "go w", "5": "turn b", "6": "go e",
			"7": "turn l", "8": "go n", "9": "turn r", "down": "go s",
			"up": "go n", "left": "go w", "right": "go e"},
	}
	return String((tables[mods] as Dictionary).get(key, ""))


func _key_send(code: String, shift: bool, ctrl: bool, alt: bool, meta: bool) -> String:
	var norm := _normalize_key(code, shift, ctrl, alt, meta)
	if norm.is_empty():
		return ""
	var ncode := String(norm[0])
	var mods := String(norm[1])
	if mods == "shift":
		return "hit" if ncode == "Space" else ""
	if mods == "ctrl":
		return String({"Numpad1": "hit", "Numpad3": "cast", "Space": "hit"}.get(ncode, ""))
	if mods == "alt":
		return "hi" if ncode == "KeyH" else ""
	if mods == "shiftAlt":
		return String({"Digit7": "#ex-map size=57", "Numpad7": "#ex-map size=57",
			"Digit9": "#ex-map size=121", "Numpad9": "#ex-map size=121"}.get(ncode, ""))
	var table := {
		"KeyA": "read", "KeyB": "board", "KeyC": "use", "KeyD": "erase",
		"KeyF": "floor item", "KeyM": "check\nlook", "KeyN": "n",
		"KeyQ": "equip", "KeyR": "spells", "KeyS": "write", "KeyV": "sort",
		"KeyW": "unequip", "KeyX": "put", "KeyY": "y", "KeyZ": "get",
		"Period": ".", "Space": "hit", "Home": "equip\nsort",
		"End": "unequip\n1", "Digit1": "1", "Digit2": "2", "Digit3": "3",
		"Digit4": "4", "Digit5": "5", "Digit6": "6", "Digit7": "7",
		"Digit8": "8", "Digit9": "9", "Digit0": ".",
		"Numpad0": "check\nlook", "Numpad1": "hit", "Numpad3": "cast",
		"NumpadAdd": "get", "NumpadSubtract": "put", "NumpadEnter": "cast",
		"NumpadDivide": "equip", "NumpadMultiply": "use",
		"NumpadDecimal": ".",
	}
	if ncode.begins_with("F") and ncode.length() <= 3:
		var fno := int(ncode.substr(1))
		if fno >= 1 and fno <= 7:
			return "cast\n%d" % fno
	return String(table.get(ncode, ""))


func _direction_of(key: String) -> String:
	match key:
		"8", "up": return "N"
		"2", "down": return "S"
		"4", "left": return "W"
		"6", "right": return "E"
	return ""


func _held_identity(k: InputEventKey) -> int:
	var code := _key_code_name(k)
	var table := {"ArrowUp": KEY_UP, "ArrowDown": KEY_DOWN, "ArrowLeft": KEY_LEFT,
		"ArrowRight": KEY_RIGHT, "Space": KEY_SPACE, "Tab": KEY_TAB}
	if table.has(code):
		return int(table[code])
	if code.begins_with("Numpad") and code.length() == 7 and code[6].is_valid_int():
		return KEY_KP_0 + int(code[6])
	if code.begins_with("Key") and code.length() == 4:
		return KEY_A + code.unicode_at(3) - 0x41
	if code.begins_with("Digit"):
		return KEY_0 + int(code[5])
	if int(k.physical_keycode) != 0:
		return int(k.physical_keycode)
	return int(k.keycode)


func _collapse_key(key: String) -> String:
	var dir := _direction_of(key)
	return dir if dir != "" else key


func _press_held(k: InputEventKey, key: String, mods: String) -> bool:
	_prune_held()
	var identity := _held_identity(k)
	if _held_moves.is_empty():
		_held_seq_sent = false
		_held_repeat_started = false
		_held_last_dir = ""
		_held_gate = false
	for i in _held_moves.size():
		if int((_held_moves[i] as Dictionary)["code"]) == identity:
			var rec: Dictionary = _held_moves[i]
			_held_moves.remove_at(i)
			rec["key"] = key
			rec["mods"] = mods
			_held_moves.append(rec)
			return false
	var same := false
	for held_v in _held_moves:
		if _collapse_key(String((held_v as Dictionary)["key"])) == _collapse_key(key):
			same = true
	_held_moves.append({"code": identity, "key": key, "mods": mods})
	if same:
		return false
	if not _held_repeat_started:
		_held_base_msec = Time.get_ticks_msec()
		_held_gate = _move_repeat_start_ms > 0
	else:
		_held_gate = false
	return true


func _release_held(k: InputEventKey) -> void:
	var identity := _held_identity(k)
	var before: Array = []
	for held_v in _held_moves:
		var ck := _collapse_key(String((held_v as Dictionary)["key"]))
		if ck not in before:
			before.append(ck)
	var removed := false
	for i in _held_moves.size():
		if int((_held_moves[i] as Dictionary)["code"]) == identity:
			_held_moves.remove_at(i)
			removed = true
			break
	if not removed:
		return
	if _held_moves.is_empty():
		_held_seq_sent = false
		_held_base_msec = 0
		_held_repeat_started = false
		_held_last_dir = ""
		_held_gate = false
	elif not _held_repeat_started:
		var after: Array = []
		for held_v in _held_moves:
			var ck2 := _collapse_key(String((held_v as Dictionary)["key"]))
			if ck2 not in after:
				after.append(ck2)
		if after != before:
			_held_base_msec = Time.get_ticks_msec()
			_held_gate = _move_repeat_start_ms > 0


func _prune_held() -> void:
	var kept: Array = []
	for held_v in _held_moves:
		var code := int((held_v as Dictionary)["code"])
		if code == 0 or Input.is_physical_key_pressed(code as Key):
			kept.append(held_v)
	_held_moves = kept
	if _held_moves.is_empty():
		_held_seq_sent = false
		_held_repeat_started = false
		_held_gate = false


func _send_move_step(key: String, mods: String) -> void:
	var cmd := _move_command(key, mods)
	if cmd == "":
		return
	if _direction_of(key) != "":
		_note_movement_started()
	if _online and _net != null:
		_send_command(cmd)
	else:
		# Offline sample town: same directions, local move.
		var dir := _direction_of(key)
		if dir != "":
			var delta: Vector2i = {"N": Vector2i(0, -1), "S": Vector2i(0, 1),
				"W": Vector2i(-1, 0), "E": Vector2i(1, 0)}[dir]
			_move_player(delta.x, delta.y, dir)
	_held_seq_sent = true
	_held_map_since_send = false
	_held_last_dir = _direction_of(key)
	_held_last_send = Time.get_ticks_msec()
	_last_step_msec = _held_last_send
	_step_times.append(_held_last_send)
	while _step_times.size() > 0 \
			and _held_last_send - int(_step_times[0]) > 1000:
		_step_times.pop_front()


func _repeat_held_step() -> Array:
	if _held_moves.is_empty():
		return []
	for i in range(_held_moves.size() - 1, -1, -1):
		var key := String((_held_moves[i] as Dictionary)["key"])
		if key in ["7", "9", "5"]:
			return [key, String((_held_moves[i] as Dictionary)["mods"])]
	var dirs: Array = []
	for held_v in _held_moves:
		if _direction_of(String((held_v as Dictionary)["key"])) != "":
			dirs.append(held_v)
	if dirs.is_empty():
		return []
	if dirs.size() == 1:
		return [String((dirs[0] as Dictionary)["key"]), String((dirs[0] as Dictionary)["mods"])]
	var last: Dictionary = dirs[dirs.size() - 1]
	var prev: Dictionary = dirs[dirs.size() - 2]
	var d_last := _direction_of(String(last["key"]))
	var d_prev := _direction_of(String(prev["key"]))
	var last_v := d_last in ["N", "S"]
	var prev_v := d_prev in ["N", "S"]
	if last_v != prev_v:
		var vertical: Dictionary = prev if prev_v else last
		var horizontal: Dictionary = last if prev_v else prev
		var chosen: Dictionary
		if _held_last_dir == _direction_of(String(vertical["key"])):
			chosen = horizontal
		elif _held_last_dir == _direction_of(String(horizontal["key"])):
			chosen = vertical
		else:
			chosen = horizontal
		return [String(chosen["key"]), String(chosen["mods"])]
	return [String(last["key"]), String(last["mods"])]


func _repeat_effective_start() -> int:
	if _move_repeat_start_ms <= 0:
		return 0
	return (_move_repeat_start_ms / 100 + 1) * 100


func _repeat_ready() -> bool:
	if _held_moves.is_empty() or not _held_seq_sent or _list_active:
		return false
	if _chat_edit != null and _chat_edit.has_focus():
		return false
	var now := Time.get_ticks_msec()
	if _held_last_send > 0 and now - _held_last_send < maxi(_move_repeat_ms, 16):
		return false
	if not _held_repeat_started and _held_base_msec > 0 \
			and now - _held_base_msec < _repeat_effective_start():
		return false
	if _held_gate and not _held_repeat_started and _move_repeat_start_ms > 0:
		return false
	return true


func _send_held_repeat() -> void:
	var step := _repeat_held_step()
	if step.is_empty():
		return
	_send_move_step(String(step[0]), String(step[1]))
	_held_repeat_started = true
	_held_gate = false


func _repeat_on_map() -> void:
	_prune_held()
	_held_map_since_send = true
	if _held_gate and not _held_repeat_started and _move_repeat_start_ms > 0:
		_held_gate = false
		return
	if _repeat_ready():
		_send_held_repeat()


func _repeat_ticks() -> void:
	# Start tick + 500ms fallback, as in NeoPHI.
	if _held_moves.is_empty() or not _held_seq_sent:
		return
	if not _held_repeat_started:
		if _held_base_msec > 0 and Time.get_ticks_msec() - _held_base_msec >= _repeat_effective_start():
			if _held_gate and _move_repeat_start_ms > 0:
				_held_gate = false
				return
			_prune_held()
			if _repeat_ready():
				_send_held_repeat()
		return
	# Repeat pacing: at most one step may be outstanding.
	# Sending every 60ms at physics rate regardless of the
	# server's map response queued steps ahead of the server,
	# so releasing the key still walked the backlog out
	# (2026-12-25 live report: long press does not stop).
	# NeoPHI sends the next step on map receipt with a 500ms
	# fallback; keep that, plus the interval timer so a fast
	# response still paces at the configured interval.
	var interval := maxi(_move_repeat_ms, 16)
	var now := Time.get_ticks_msec()
	if now - _held_last_send >= interval \
			and (_held_map_since_send or now - _held_last_send >= 500):
		_prune_held()
		if _repeat_ready():
			_send_held_repeat()


# ------------------------------------------------------------ list overlay
func _show_list_overlay(lines: Array) -> void:
	_list_lines_v012 = []
	for line_v in lines:
		_list_lines_v012.append(PhiTags.plain_text(String(line_v)))
	_list_selected = 0
	_list_checks.clear()
	_list_active = true
	if _list_panel == null:
		return
	# NeoPHI list panel size/appearance formula exactly:
	# width = map width - 16 (clamp 200..560), row height =
	# font height + 6 (min 24), height = rows + header +
	# cancel button + margins, box width = panel - 16.
	var size := maxi(_menu_font_size - 5, 15)
	var font := ThemeDB.fallback_font
	var row_h := maxi(int(font.get_height(size)) + 6, 24)
	var rows := mini(lines.size(), 9)
	var map_w := get_viewport().get_visible_rect().size.x * 0.72
	var panel_w := clampf(map_w - 16.0, 200.0, 560.0)
	var panel_h := rows * row_h + (size + 12) + (size + 16) + 20.0
	_list_panel.size = Vector2(panel_w, panel_h)
	_list_box.custom_minimum_size = Vector2(panel_w - 16.0, rows * row_h)
	_refresh_list_overlay()
	_list_panel.visible = true
	_list_panel.move_to_front()


func _check_icon(checked: bool) -> Texture2D:
	var img := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	var border := Color(0.72, 0.72, 0.72)
	for x in range(3, 17):
		img.set_pixel(x, 3, border)
		img.set_pixel(x, 16, border)
	for y in range(3, 17):
		img.set_pixel(3, y, border)
		img.set_pixel(16, y, border)
	if checked:
		var green := Color(0.35, 0.95, 0.45)
		for i in range(9):
			img.set_pixel(5 + i, 10 + (i if i < 4 else 6 - i), green)
			img.set_pixel(6 + i, 10 + (i if i < 4 else 6 - i), green)
	return ImageTexture.create_from_image(img)


func _on_list_box_gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	var index := _list_box.get_item_at_position(mb.position)
	if index < 0 or not _list_active:
		return
	if mb.position.x < 30.0:
		_list_checks[index] = not bool(_list_checks.get(index, false))
		_refresh_list_overlay()
		return
	_list_selected = index
	_send_list_row(index)


func _refresh_list_overlay() -> void:
	_list_box.clear()
	for i in _list_lines_v012.size():
		_list_box.add_item(String(_list_lines_v012[i]).strip_edges(),
			_check_icon(bool(_list_checks.get(i, false))))
	if not _list_lines_v012.is_empty():
		_list_box.select(clampi(_list_selected, 0, _list_lines_v012.size() - 1))


func _close_list() -> void:
	_list_active = false
	if _list_panel != null:
		_list_panel.visible = false


func _send_list_answer(text: String) -> void:
	_close_list()
	_send_command(text)


func _send_list_row(index: int) -> void:
	if index < 0 or index >= _list_lines_v012.size():
		_send_list_answer(".")
		return
	var checked: Array = []
	for key in _list_checks:
		if bool(_list_checks[key]):
			checked.append(int(key) + 1)
	if not checked.is_empty():
		checked.sort()
		var parts: Array = []
		for n in checked:
			parts.append(str(n))
		_send_list_answer(",".join(parts))
		return
	var line := String(_list_lines_v012[index]).strip_edges()
	var re := RegEx.new()
	re.compile("^(\\d+)\\s*[:.)]?\\s")
	var m := re.search(line)
	_send_list_answer(m.get_string(1) if m != null else str(index + 1))


func _send_list_selected() -> void:
	_send_list_row(_list_selected)


func _handle_list_key(code: String, shift: bool, ctrl: bool, alt: bool) -> bool:
	if alt:
		return false
	if shift or ctrl:
		if code in ["Digit0", "Numpad0", "Period", "NumpadDecimal"]:
			_list_checks.clear()
			_refresh_list_overlay()
			return true
		if code in ["Minus", "NumpadSubtract", "NumpadAdd"]:
			for i in _list_lines_v012.size():
				_list_checks[i] = not bool(_list_checks.get(i, false))
			_refresh_list_overlay()
			return true
		if code == "ArrowUp":
			_list_checks[_list_selected] = not bool(_list_checks.get(_list_selected, false))
			_list_selected = clampi(_list_selected - 1, 0, maxi(0, _list_lines_v012.size() - 1))
			_refresh_list_overlay()
			return true
		if code == "ArrowDown":
			_list_checks[_list_selected] = not bool(_list_checks.get(_list_selected, false))
			_list_selected = clampi(_list_selected + 1, 0, maxi(0, _list_lines_v012.size() - 1))
			_refresh_list_overlay()
			return true
		var digit := _list_digit(code)
		if digit >= 1 and digit <= 8:
			_list_checks[digit - 1] = not bool(_list_checks.get(digit - 1, false))
			_refresh_list_overlay()
			return true
		return false
	if code == "ArrowUp":
		_list_selected = clampi(_list_selected - 1, 0, maxi(0, _list_lines_v012.size() - 1))
		_refresh_list_overlay()
		return true
	if code == "ArrowDown":
		_list_selected = clampi(_list_selected + 1, 0, maxi(0, _list_lines_v012.size() - 1))
		_refresh_list_overlay()
		return true
	if code == "Space":
		_list_checks[_list_selected] = not bool(_list_checks.get(_list_selected, false))
		_list_selected = clampi(_list_selected + 1, 0, maxi(0, _list_lines_v012.size() - 1))
		_refresh_list_overlay()
		return true
	if code in ["Digit0", "Numpad0", "Period", "NumpadDecimal", "ArrowLeft", "ArrowRight"]:
		_send_list_answer(".")
		return true
	if code in ["Minus", "NumpadSubtract", "NumpadAdd"]:
		_send_list_answer("-")
		return true
	var digit2 := _list_digit(code)
	if digit2 >= 1 and digit2 <= 9:
		if digit2 - 1 < _list_lines_v012.size():
			_send_list_row(digit2 - 1)
		else:
			_send_list_answer(".")
		return true
	return false


func _list_digit(code: String) -> int:
	if code.length() == 6 and code.begins_with("Digit"):
		return int(code[5])
	if code.length() == 7 and code.begins_with("Numpad"):
		return int(code[6])
	return -1


# ------------------------------------------------------------ priv / master / sign
func _show_priv_window() -> void:
	# NeoPHI priv window as-is (phi_priv_window.gd): recipient
	# checkboxes (self excluded), history, send field, tag menu,
	# title-band drag, single x, toggle from menu / Shift+F6.
	if _priv_window != null and _priv_window.visible:
		_priv_window.hide()
		return
	if _priv_window == null:
		_priv_window = PhiPrivWindow.new()
		_priv_window.transparent = true
		_priv_window.title_font = ThemeDB.fallback_font
		_priv_window.title_size = _menu_font_size
		_apply_tool_window_theme(_priv_window)
		_priv_window.send_requested.connect(_send_priv)
		_priv_window.refresh_requested.connect(func() -> void:
			if _online:
				_send_command("#ulist"))
		add_child(_priv_window)
		_priv_window.apply_font_size(maxi(_menu_font_size - 5, 15))
	_priv_window.title_size = _menu_font_size
	var users: Array = []
	for user_v in _users:
		var user: Dictionary = user_v
		users.append({"name": String(user.get("name", "")),
			"key": str(int(user.get("no", 0)))})
	_priv_window.rebuild_recipients(users, _self_name)
	var hist: Array[String] = []
	for line_v in _priv_history:
		hist.append(String(line_v))
	_priv_window.set_history(hist)
	_priv_window.show_window()
	if _online:
		_send_command("#ulist")


func _send_priv() -> void:
	var text := _priv_window.send_text().strip_edges()
	if text.is_empty():
		return
	_priv_window.clear_send_text()
	var recipients := _priv_window.checked_entries()
	if recipients.is_empty():
		_priv_window.log_line("宛先がありません", true)
		return
	var sent_names: Array[String] = []
	for recipient in recipients:
		var no := int(String(recipient["key"]))
		if no <= 0:
			_priv_window.log_line("宛先が見つかりません: " + String(recipient["name"]), true)
			(recipient["box"] as CheckBox).button_pressed = false
			continue
		_send_command("priv %d %s" % [no, text])
		sent_names.append(String(recipient["name"]))
	if not sent_names.is_empty():
		var line := "[送信 → " + ", ".join(sent_names) + "] " + text
		_priv_history.append(line)
		_priv_window.append_history(line)
	_priv_window.update_title()


func _show_master_magic() -> void:
	# NeoPHI has no separate master-magic window; the menu is it.
	_update_master_magic_visibility()
	if _master_menu_button != null and _master_menu_button.visible:
		_master_menu_button.show_popup()


func _run_master_steps(steps: Array, index: int, int_value: String, string_value: String) -> void:
	if index >= steps.size():
		_generic_panel.visible = false
		return
	var step: Array = steps[index]
	match String(step[0]):
		"send":
			var text := String(step[1]).replace("%int", int_value).replace("%string", string_value)
			_send_command(text)
			_run_master_steps(steps, index + 1, int_value, string_value)
		"int":
			_ask("超魔法", String(step[1]), func(a: String, _b: String) -> void:
				_run_master_steps(steps, index + 1, a, string_value))
		"string":
			_ask("超魔法", String(step[1]), func(a: String, _b: String) -> void:
				_run_master_steps(steps, index + 1, int_value, a))
		"ok":
			_confirm(String(step[1]), func() -> void:
				_run_master_steps(steps, index + 1, int_value, string_value))


func _on_edit_event(mode: String) -> void:
	# NeoPHI exactly: #m-edit (multi) alone opens the signboard
	# editor (phi_medit_window.gd). #s-edit (single) is the list /
	# gate / magic one-line answer: log line only, no window, no
	# focus move. End closes only the signboard editor, never any
	# other window. Unknown modes open nothing.
	if mode == "multi":
		_log_message("system", "看板を書いています。")
		if _medit_window == null:
			_medit_window = PhiMEditWindow.new()
			_medit_window.transparent = true
			_medit_window.title_font = ThemeDB.fallback_font
			_medit_window.body_font = ThemeDB.fallback_font
			_medit_window.bold_font = ThemeDB.fallback_font
			_medit_window.italics_font = ThemeDB.fallback_font
			_medit_window.bold_italics_font = ThemeDB.fallback_font
			_medit_window.title_size = _menu_font_size
			_apply_tool_window_theme(_medit_window)
			_medit_window.send_requested.connect(func(lines: Array) -> void:
				for line_v in lines:
					_send_command(String(line_v))
				_send_command("."))
			_medit_window.cancel_requested.connect(func() -> void:
				_send_command(".!"))
			add_child(_medit_window)
		_medit_window.theme = _tool_window_theme()
		_medit_window.title_size = _menu_font_size
		_medit_window.show_editor(_self_name)
	elif mode == "single":
		_log_message("system", "1行の答えを打ってください。")
	elif mode == "end":
		if _medit_window != null:
			_medit_window.close_silent()
			_log_message("system", "エディタを閉じました。")


# ------------------------------------------------------------ appraisal / bubbles
func _sync_appraisal_context() -> void:
	if _appr_item == null:
		return
	for store in [_appr_item, _appr_magic]:
		store.set_context(_world_name, _area_name)
	if _self_name != "" and _appr_bound_name != _self_name:
		_appr_bound_name = _self_name
		_appr_item.bind(_self_name)
		_appr_magic.bind(_self_name)


func _feed_v012_server_line(raw: String, plain: String) -> void:
	if _appr_item != null:
		_sync_appraisal_context()
		_appr_item.feed_line(plain)
		_appr_magic.feed_line(plain)
	if plain.begins_with("[") and plain.contains("] > "):
		_priv_history.append(plain)
	_maybe_bubble(plain)
	var url_re := RegEx.new()
	url_re.compile("https?://[^\\s<>\"']+")
	for m in url_re.search_all(plain):
		var url := m.get_string().trim_suffix(".,;:!?)]}")
		if _image_refs.size() < 100 and url not in _image_refs:
			_image_refs.append(url)


func _appraisal_store(kind: String) -> PhiAppraisal:
	return _appr_magic if kind == PhiAppraisal.KIND_MAGIC else _appr_item


func _show_appraisal(kind: String) -> void:
	# NeoPHI appraisal window as-is (phi_appraisal_window.gd):
	# character line, search, list + detail, memo, count, merge
	# policy, import/export, Philly-format export.
	var window := _detect_list_window if kind == PhiAppraisal.KIND_ITEM \
		else _analyze_list_window
	if window == null:
		window = PhiAppraisalWindow.new()
		window.transparent = true
		window.title_font = ThemeDB.fallback_font
		window.title_size = _menu_font_size
		_apply_tool_window_theme(window)
		window.setup_kind(kind)
		add_child(window)
		if kind == PhiAppraisal.KIND_ITEM:
			_detect_list_window = window
		else:
			_analyze_list_window = window
	window.title_size = _menu_font_size
	_sync_appraisal_context()
	_appr_item.flush()
	_appr_magic.flush()
	window.bind(_self_name,
		func(k: String) -> Array: return _appraisal_store(k).entries_sorted(),
		func(k: String, entry_name: String) -> void:
			_appraisal_store(k).remove(entry_name),
		func(k: String, entry_name: String, note: String) -> bool:
			return _appraisal_store(k).set_note(entry_name, note),
		func(k: String, path: String, policy: String) -> Dictionary:
			return _appraisal_store(k).import_from_file(path, policy),
		func(k: String, path: String) -> Dictionary:
			return _appraisal_store(k).export_to_file(path),
		func(k: String, dir: String) -> Dictionary:
			return _appraisal_store(k).export_philly_to_dir(dir))
	window.show_viewer()



func _maybe_bubble(plain: String) -> void:
	if _in_more:
		# Board search results and documents arrive inside
		# #more..#end-more; quoted speech in them is not a
		# person speaking here.
		return
	# Bubbles are speech only (user 2026-12-23): talk from a
	# visible name, object speech, and dialogue "DM > Name「..」".
	# DM messages (attack/equip/system/action lines) never bubble;
	# they stay in the log.
	var names: Array = []
	if _self_name != "":
		names.append(_self_name)
	for key in _actor_nodes:
		var nm := String(key).split("|")[0]
		if nm != "" and nm not in names:
			names.append(nm)
	for u_v in _users:
		var un := String((u_v as Dictionary).get("name", ""))
		if un != "" and un not in names:
			names.append(un)
	for key in _obj_holders:
		var on := String((_obj_holders[key] as Dictionary).get("name", ""))
		if on != "" and on not in names:
			names.append(on)
	var found: Variant = PhiBubbles.bubble_from_log_line(plain, names)
	if found == null and plain.strip_edges().begins_with("DM > "):
		# Switch speech "名前 > 本文" arrives wrapped as
		# "DM > 名前 > 本文" (Murder Club staff).  Unwrap one
		# DM layer and parse the inner speech line; ordinary
		# DM lines have no second " > " and stay bubble-less.
		found = PhiBubbles.bubble_from_object_speech_line(
			plain.strip_edges().substr(5))
	if found == null:
		found = PhiBubbles.bubble_from_object_speech_line(plain)
	if found == null:
		found = PhiBubbles.bubble_from_dialogue_line(plain)
	if found == null:
		return
	if _bubble_is_signboard(String(found[0])):
		# Reading a signboard is not speech (2026-12-25 live
		# report: the sign text came out as a bubble).  The
		# line stays in the log only, like DM messages.
		return
	_show_bubble(String(found[0]), String(found[1]))


func _bubble_is_signboard(speaker: String) -> bool:
	if speaker == _self_name:
		return false
	for key in _actor_nodes:
		if String(key).begins_with(speaker + "|"):
			return false
	if speaker in ["看板", "掲示板", "案内板", "石碑", "道標", "signboard"]:
		return true
	var sign_parts := ["signboard", "notice_board", "sign_inn",
		"sign_weapon", "sign_armor", "sign_magic", "sign_potion",
		"sign_shield", "sign_food", "stele"]
	for key in _obj_holders:
		var entry: Dictionary = _obj_holders[key]
		if String(entry.get("name", "")) == speaker and (
				String(entry.get("part", "")) in sign_parts
				or int(entry.get("default", 0)) == 0x81):
			return true
	# Unnamed object speech anchors to the faced cell; if that
	# cell holds a signboard (object or board overlay), the
	# line is the sign's text, not a person speaking.
	if _player_cell.x >= 0:
		var d: Vector2i = {"N": Vector2i(0, -1), "S": Vector2i(0, 1),
			"E": Vector2i(1, 0), "W": Vector2i(-1, 0)}.get(
			_player_dir, Vector2i(0, 1))
		var faced_abs := _origin + _player_cell + d
		if _board_cells.has("%d,%d" % [faced_abs.x, faced_abs.y]):
			return true
		for key in _obj_holders:
			var parts := String(key).split(",")
			if parts.size() >= 2 and int(parts[0]) == faced_abs.x \
					and int(parts[1]) == faced_abs.y:
				var entry2: Dictionary = _obj_holders[key]
				if String(entry2.get("part", "")) in sign_parts \
						or int(entry2.get("default", 0)) == 0x81:
					return true
	return false


func _show_bubble(speaker: String, body: String) -> void:
	if not _map_overlays_allowed():
		return
	var root: Node3D = null
	if speaker == _self_name and _player_root != null:
		root = _player_root
	else:
		for key in _actor_nodes:
			if String(key).begins_with(speaker + "|"):
				root = (_actor_nodes[key] as Dictionary)["root"]
				break
		if root == null:
			for key in _obj_holders:
				var entry: Dictionary = _obj_holders[key]
				if String(entry.get("name", "")) == speaker:
					root = entry.get("anchor")
					break
	if root == null and _player_cell.x >= 0:
		# Unnamed placed-object NPCs (Murder Club staff: the
		# object name is empty, the speech line carries the
		# name) have no anchor by name.  NeoPHI anchors such
		# object speech to the faced cell; do the same, or
		# their bubbles never show (NEO actors are named, so
		# they worked).  2026-12-23 live report.
		var d: Vector2i = {"N": Vector2i(0, -1), "S": Vector2i(0, 1),
			"E": Vector2i(1, 0), "W": Vector2i(-1, 0)}.get(_player_dir, Vector2i(0, 1))
		var faced := _player_cell + d
		if _bubble_faced_anchor == null or not is_instance_valid(_bubble_faced_anchor):
			_bubble_faced_anchor = Node3D.new()
			add_child(_bubble_faced_anchor)
		_bubble_faced_anchor.position = _cell_pos(faced.x, faced.y)
		root = _bubble_faced_anchor
	if root == null or not is_instance_valid(root):
		return
	# NeoPHI stacking: a new line does not replace the old
	# one; the previous bubbles move up and stay until
	# their own time runs out (base 2.5s + 60ms/char, max
	# 8s), at most 4 per speaker.  The same text again
	# only extends its life.
	var ms := minf(8000.0, 2500.0 + 60.0 * body.length())
	var entry: Dictionary = _bubbles.get(speaker, {"stack": []})
	var stack: Array = entry.get("stack", [])
	if not stack.is_empty() \
			and String((stack[stack.size() - 1] as Dictionary).get("text", "")) == body:
		(stack[stack.size() - 1] as Dictionary)["until"] = _time + ms / 1000.0
		entry["root"] = root
		_bubbles[speaker] = entry
		_update_bubbles()
		return
	# NeoPHI bubble: white rounded box, black border, tail to the
	# head, black text.  Drawn in screen space over the 3D view.
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tail := Polygon2D.new()
	tail.color = Color.WHITE
	holder.add_child(tail)
	var tail_line := Line2D.new()
	tail_line.default_color = Color.BLACK
	tail_line.width = 2.0
	tail_line.closed = false
	holder.add_child(tail_line)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.WHITE
	sb.border_color = Color.BLACK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.text = body
	label.add_theme_color_override("font_color", Color.BLACK)
	label.add_theme_font_size_override("font_size", 18)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(minf(320.0, 18.0 + body.length() * 18.0), 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	holder.add_child(panel)
	_ui_layer.add_child(holder)
	stack.append({"node": holder, "panel": panel, "tail": tail,
		"tail_line": tail_line, "text": body,
		"until": _time + ms / 1000.0})
	while stack.size() > 4:
		var dropped: Dictionary = stack.pop_front()
		if is_instance_valid(dropped.get("node")):
			(dropped["node"] as Node).queue_free()
	entry["stack"] = stack
	entry["root"] = root
	# Compatibility for checks that look at the newest panel.
	entry["panel"] = panel
	entry["node"] = holder
	_bubbles[speaker] = entry
	_update_bubbles()

func _update_bubbles() -> void:
	if not _map_overlays_allowed():
		if not _bubbles.is_empty():
			_clear_transient_overlays()
		return
	for speaker in _bubbles.keys():
		var entry: Dictionary = _bubbles[speaker]
		var root: Node3D = entry.get("root")
		var stack: Array = entry.get("stack", [])
		var kept: Array = []
		for item_v in stack:
			var item: Dictionary = item_v
			var holder: Control = item.get("node")
			if _time > float(item.get("until", 0.0)) or holder == null \
					or not is_instance_valid(holder):
				if holder != null and is_instance_valid(holder):
					holder.queue_free()
				continue
			kept.append(item)
		if kept.is_empty() or root == null or not is_instance_valid(root):
			for item_v in kept:
				var h2: Variant = (item_v as Dictionary).get("node")
				if h2 != null and is_instance_valid(h2):
					(h2 as Node).queue_free()
			_bubbles.erase(speaker)
			continue
		entry["stack"] = kept
		entry["panel"] = (kept[kept.size() - 1] as Dictionary)["panel"]
		entry["node"] = (kept[kept.size() - 1] as Dictionary)["node"]
		if _camera == null:
			for item_v in kept:
				((item_v as Dictionary)["node"] as Control).visible = false
			continue
		var head := root.global_position + Vector3(0, 1.85, 0)
		if _camera.is_position_behind(head):
			for item_v in kept:
				((item_v as Dictionary)["node"] as Control).visible = false
			continue
		var sp := _camera.unproject_position(head)
		var view := get_viewport().get_visible_rect().size
		var gap := 4.0
		var sizes: Array = []
		var total_h := 0.0
		for item_v in kept:
			var panel: PanelContainer = (item_v as Dictionary)["panel"]
			var sz := panel.get_combined_minimum_size()
			panel.size = sz
			sizes.append(sz)
			total_h += sz.y
		total_h += gap * float(maxi(kept.size() - 1, 0))
		# Newest bubble sits over the head; older ones stack
		# above it (NeoPHI).  If the stack would leave the
		# top, shift the whole stack down.
		var bottom_y := sp.y - 14.0
		var top_y := bottom_y - total_h
		if top_y < 76.0:
			top_y = 76.0
			bottom_y = top_y + total_h
		var y := top_y
		for i in kept.size():
			var item: Dictionary = kept[i]
			var holder: Control = item["node"]
			holder.visible = true
			var panel: PanelContainer = item["panel"]
			var sz: Vector2 = sizes[i]
			var x0 := clampf(sp.x - sz.x * 0.5, 4.0,
				maxf(4.0, view.x - sz.x - 4.0))
			var y0 := y
			var y1 := y0 + sz.y
			panel.position = Vector2(x0, y0)
			var is_newest := i == kept.size() - 1
			var tip_y := sp.y - 2.0 if is_newest else y1 + 12.0
			var tail: Polygon2D = item["tail"]
			var base_x := clampf(sp.x, x0 + 14.0, x0 + sz.x - 14.0)
			tail.polygon = PackedVector2Array([
				Vector2(base_x - 9.0, y1 - 2.0),
				Vector2(base_x + 9.0, y1 - 2.0),
				Vector2(sp.x, tip_y)])
			var tl: Line2D = item["tail_line"]
			tl.points = PackedVector2Array([
				Vector2(base_x - 9.0, y1 - 2.0),
				Vector2(sp.x, tip_y),
				Vector2(base_x + 9.0, y1 - 2.0)])
			y = y1 + gap

# ------------------------------------------------------------ BGM / sound
func _stop_bgm() -> void:
	_bgm_focus_paused = false
	_bgm_gate_paused = false
	if _bgm_player != null and is_instance_valid(_bgm_player):
		_bgm_player.stop()
	_bgm_current = ""
	_bgm_path = ""


func _play_bgm_named(name: String) -> void:
	if not _bgm_enabled or name == "":
		_stop_bgm()
		return
	if name == _bgm_current:
		return
	if name == _bgm_missing:
		# Already scanned every root and logged once.  Old DMs
		# re-send #bgm on area/map updates; rescanning (and
		# relogging) each time froze the UI (2026-12-25 report).
		# Toggling BGM or reloading graphics clears this.
		return
	var path := _find_sound(name)
	if path == "":
		_bgm_missing = name
		_stop_bgm()
		_log("BGMファイルが見つかりません: " + name)
		return
	_bgm_missing = ""
	_play_bgm_path(path, name)


func _play_bgm_path(path: String, label: String = "") -> bool:
	_stop_bgm()
	var ext := path.get_extension().to_lower()
	if ext in ["mid", "midi"]:
		# No realtime MIDI synthesis any more: resolve the
		# pre-recorded twin, or stay silent with a clear log.
		var recorded := _find_sound(path.get_file())
		if recorded == "" or recorded == path:
			_log("録音済みBGMが見つかりません: " + path.get_file())
			return false
		path = recorded
		if label == "":
			label = recorded.get_file()
	var stream := _load_audio(path)
	if stream == null:
		_log("BGM形式未対応: " + path)
		return false
	if stream is AudioStreamWAV:
		var wav_stream := stream as AudioStreamWAV
		wav_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav_stream.loop_begin = 0
		wav_stream.loop_end = int(wav_stream.get_length() * wav_stream.mix_rate)
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	_bgm_player.stream = stream
	_bgm_player.volume_db = -8.0
	_bgm_player.pitch_scale = clampf(float(_bgm_speed) / 100.0, 0.1, 4.0)
	_bgm_player.stream_paused = false
	_bgm_player.play()
	_bgm_current = label if label != "" else path.get_file()
	_bgm_path = path
	return true

func _scan_sound_files() -> Dictionary:
	var bgm: Array = []
	var se: Array = []
	var seen := {}
	for root_v in _sound_roots():
		var root := String(root_v)
		for sub in ["sound/bgm", "sound/se", "bgm", "se", "sound"]:
			var dir := DirAccess.open(root.path_join(sub))
			if dir == null:
				continue
			for file_name in dir.get_files():
				var ext := file_name.get_extension().to_lower()
				if ext not in ["wav", "ogg", "mp3"]:
					continue
				var path := root.path_join(sub).path_join(file_name)
				if seen.has(path):
					continue
				seen[path] = true
				if sub.contains("se"):
					se.append(path)
				else:
					bgm.append(path)
	bgm.sort()
	se.sort()
	return {"bgm": bgm, "se": se}


func _show_sound_test_window() -> void:
	_show_sound_test()


func _play_se_path(path: String) -> void:
	# Sound-test audition: plays even when the SE setting is off,
	# like NeoPHI's sound test window.
	_ensure_assets_sound()
	_sound_engine.play_se_entry(path, true)


func _data_root() -> String:
	# unew extraction root: user:// by default so chara_*/chip_*/
	# sound packs land where runtime search already looks
	# (user://graphics is searched; user:// itself is a sound root
	# and graphics candidates include user://graphics subfolders).
	# Packs whose dest is chara_*/chip_* go under <root>/graphics.
	return _unew_root_path


func _unew_dest_root(_item: Dictionary) -> String:
	return _unew_root_path


func _show_unew() -> void:
	_ensure_assets_sound()
	if _unew_window == null:
		_unew_window = PhiUnewPanel.new(_asset_bases())
		_unew_window.transparent = true
		_unew_window.title_font = ThemeDB.fallback_font
		_apply_tool_window_theme(_unew_window)
		add_child(_unew_window)
	else:
		_unew_window.set_roots(_asset_bases())
	_unew_window.body_size = _menu_font_size
	_unew_window.show_window()


func _fetch_unew_ini() -> void:
	_http_kind = "unew_ini"
	_log("unew一覧を取得中...")
	var err := _http.request(PhiaFeatures.UNEW_URL)
	if err != OK:
		_log("unew一覧を取得できませんでした")


func _download_unew_item(item: Dictionary) -> void:
	_unew_pending = item.duplicate()
	var url := String(item.get("url", ""))
	var twin := PhiaFeatures.unew_zip_twin(url)
	_http_kind = "unew_zip" if twin != "" else "unew_file"
	_log("unew取得中: " + String(item.get("title", "")))
	var err := _http.request(twin if twin != "" else url)
	if err != OK:
		_log("unew取得を開始できませんでした")


func _check_update(manual: bool) -> void:
	# NeoPHI form: a dedicated HTTPRequest (never shared with unew,
	# so a busy unew fetch cannot swallow the check), a busy guard,
	# manual checks always report, automatic checks retry once.
	# PHIA has no GitHub Release yet, so releases/latest is 404;
	# that must not end in silence (user report 2026-12-23): fall
	# back to the tags list and report the newest tag / no release.
	if _update_busy:
		if manual:
			_log("更新を確認中です")
		return
	if _update_http == null or not is_instance_valid(_update_http):
		_update_http = HTTPRequest.new()
		_update_http.timeout = 15.0
		_update_http.request_completed.connect(_on_update_completed)
		add_child(_update_http)
	_update_busy = true
	_update_manual = manual
	if manual:
		_log("更新を確認しています...")
	var headers := PackedStringArray(["Accept: application/vnd.github+json",
		"User-Agent: PHIA/" + VERSION])
	var err := _update_http.request(PhiaFeatures.UPDATE_API_URL, headers)
	if err != OK:
		_update_busy = false
		_update_failed("開始できませんでした")


func _update_failed(reason: String) -> void:
	if _update_manual:
		_log("更新を確認できませんでした（%s）。現在 v%s" % [reason, VERSION])
	else:
		_schedule_update_retry()


func _schedule_update_retry() -> void:
	if _update_retried:
		return
	_update_retried = true
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = 30.0
	timer.timeout.connect(func() -> void: _check_update(false))
	add_child(timer)
	timer.start()


func _on_update_completed(result: int, code: int,
		_headers: PackedStringArray, body: PackedByteArray) -> void:
	var manual := _update_manual
	if result == HTTPRequest.RESULT_SUCCESS and code == 404:
		# No release published yet: ask the tags list instead.
		var headers := PackedStringArray(
			["Accept: application/vnd.github+json",
			"User-Agent: PHIA/" + VERSION])
		var err := _update_http.request(PhiaFeatures.UPDATE_TAGS_URL, headers)
		if err == OK:
			_update_http.request_completed.disconnect(_on_update_completed)
			_update_http.request_completed.connect(_on_update_tags_completed)
			return
		_update_busy = false
		_update_failed("リリース未公開")
		return
	_update_busy = false
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		_update_failed("HTTP %d" % code if code > 0 else "接続失敗")
		return
	var rel := PhiaFeatures.parse_latest_release(body.get_string_from_utf8())
	if rel.is_empty():
		_update_failed("最新リリース情報がありません")
		return
	_update_retried = false
	if PhiaFeatures.version_is_newer(String(rel["tag"]), VERSION):
		_show_update_dialog(String(rel["tag"]),
			String(rel.get("url", PhiaFeatures.UPDATE_RELEASES_URL)), true)
	elif manual:
		_log("PHIA v%s は最新です（最新リリース %s）" % [VERSION, String(rel["tag"])])


func _on_update_tags_completed(result: int, code: int,
		_headers: PackedStringArray, body: PackedByteArray) -> void:
	_update_http.request_completed.disconnect(_on_update_tags_completed)
	_update_http.request_completed.connect(_on_update_completed)
	_update_busy = false
	var manual := _update_manual
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		_update_failed("リリース未公開・タグ確認も失敗 HTTP %d" % code)
		return
	var tag := PhiaFeatures.parse_latest_tag(body.get_string_from_utf8())
	_update_retried = false
	if tag != "" and PhiaFeatures.version_is_newer(tag, VERSION):
		_show_update_dialog(tag, PhiaFeatures.UPDATE_RELEASES_URL, false)
	elif manual:
		if tag == "":
			_log("GitHubにリリースもバージョンタグもまだありません。現在 v%s が最新です" % VERSION)
		else:
			_log("PHIA v%s は最新です（GitHubの最新タグ %s、リリース未公開）" % [VERSION, tag])


func _show_update_dialog(tag: String, url: String, has_release: bool) -> void:
	_show_generic("更新があります")
	var lab := Label.new()
	lab.text = "PHIA %s が公開されています（現在 v%s）。%s" % [tag, VERSION,
		"" if has_release else "\nリリース資産はまだ公開されていないため、配布zipはリリースページで確認してください。"]
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_generic_box.add_child(lab)
	_generic_button("リリースページを開く", func() -> void:
		OS.shell_open(url if url != "" else PhiaFeatures.UPDATE_RELEASES_URL))
	_generic_close_button()
	_log("更新があります: PHIA %s（現在 v%s）" % [tag, VERSION])


func _on_http_completed(result: int, code: int, _headers: PackedStringArray,
		body: PackedByteArray) -> void:
	var kind := _http_kind
	_http_kind = ""
	if kind == "unew_ini":
		if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300 \
				or not PhiaFeatures.unew_valid_ini(body):
			_log("unew一覧を取得できませんでした")
			return
		_unew_items = PhiaFeatures.unew_parse_items(Cp932.decode(body))
		_log("unew一覧 %d件" % _unew_items.size())
		_show_unew()
		return
	if kind in ["unew_zip", "unew_file"]:
		if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300 \
				or body.size() > PhiaFeatures.UNEW_MAX_BYTES:
			if kind == "unew_zip":
				_http_kind = "unew_file"
				_log("ZIP版が無いためLZH版を取得します")
				_http.request(String(_unew_pending.get("url", "")))
			else:
				_log("unew取得に失敗しました")
			return
		var url := String(_unew_pending.get("url", ""))
		var extract_url := PhiaFeatures.unew_zip_twin(url) if kind == "unew_zip" else url
		var report := PhiaFeatures.unew_extract(body, extract_url)
		if not bool(report.get("ok", false)):
			if kind == "unew_zip":
				_http_kind = "unew_file"
				_http.request(url)
			else:
				_log("unew展開に失敗: " + String(report.get("error", "")))
			return
		var root := _unew_dest_root(_unew_pending)
		var count := PhiaFeatures.unew_write_files(root, _unew_pending, report["files"])
		if count < 0:
			_log("unew書き込みに失敗しました")
			return
		var record := PhiaFeatures.unew_load_record()
		record[url.get_file()] = String(_unew_pending.get("date", ""))
		PhiaFeatures.unew_save_record(record)
		_reload_graphics()
		_log("unew取得完了: %s（%dファイル、%s配下）" % [
			String(_unew_pending.get("title", "")), count, root])
		_show_unew()


# ------------------------------------------------------------ automap list
func _load_automap_store() -> void:
	for path in [_app_dir().path_join("automap/phia.json"), "user://automap.json"]:
		if FileAccess.file_exists(path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				_automap_store = parsed
				return


func _save_automap_store() -> void:
	var dir := _app_dir().path_join("automap")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("phia.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_automap_store))
		f.close()

func _automap_segments(cells: Dictionary) -> Array:
	var seen := {}
	var segments: Array = []
	for key_v in cells:
		var key := String(key_v)
		if seen.has(key):
			continue
		var parts := key.split(",")
		var start := Vector2i(int(parts[0]), int(parts[1]))
		var queue: Array = [start]
		seen[key] = true
		var count := 0
		var min_p := start
		var max_p := start
		while not queue.is_empty():
			var cell: Vector2i = queue.pop_back()
			count += 1
			min_p = Vector2i(mini(min_p.x, cell.x), mini(min_p.y, cell.y))
			max_p = Vector2i(maxi(max_p.x, cell.x), maxi(max_p.y, cell.y))
			for delta in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var next: Vector2i = cell + delta
				var nkey := "%d,%d" % [next.x, next.y]
				if cells.has(nkey) and not seen.has(nkey):
					seen[nkey] = true
					queue.append(next)
		segments.append({"count": count, "min": min_p, "max": max_p})
	segments.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["count"]) > int(b["count"]))
	return segments


func _show_automap_size_dialog() -> void:
	_show_generic("オートマッピングのサイズ")
	var spin := _spin_row("縮小マップの一辺 px", _automap_size_px, 128, 512)
	_generic_button("適用して保存", func() -> void:
		_automap_size_px = clampi(int(spin.value), 128, 512)
		_layout_neophi_chrome()
		_update_automap_image()
		_save_config()
		_generic_panel.visible = false)
	_generic_close_button()


func _show_automap_list() -> void:
	_show_generic("マッピング一覧")
	var vb := _generic_scroll()
	if _automap_store.is_empty():
		var lab := Label.new()
		lab.text = "記録がありません。歩くと自動で記録されます。"
		vb.add_child(lab)
	for world in _automap_store:
		var cells: Dictionary = _automap_store[world]
		var segments := _automap_segments(cells)
		_scroll_button(vb, "%s  記録%dセル  区画%d" % [String(world), cells.size(), segments.size()],
			_show_automap_world.bind(String(world)))
	_generic_close_button()


func _show_automap_world(world: String) -> void:
	_show_generic("マッピング: " + world)
	var cells: Dictionary = _automap_store.get(world, {})
	var segments := _automap_segments(cells)
	var lab := Label.new()
	lab.text = "記録%dセル / 区画%d" % [cells.size(), segments.size()]
	_generic_box.add_child(lab)
	var vb := _generic_scroll()
	for i in segments.size():
		var seg: Dictionary = segments[i]
		_scroll_button(vb, "区画%d  %dセル  (%d,%d)-(%d,%d)" % [i + 1,
			int(seg["count"]), (seg["min"] as Vector2i).x, (seg["min"] as Vector2i).y,
			(seg["max"] as Vector2i).x, (seg["max"] as Vector2i).y],
			func() -> void:
				_automap_world = world
				_automap_cells = cells.duplicate()
				_update_automap_image()
				_automap_panel.visible = true)
	_generic_button("この世界の記録を削除", func() -> void:
		_confirm(world + " のマッピング記録を削除しますか？", func() -> void:
			_automap_store.erase(world)
			# Clear the on-screen mapping too, or the next
			# record re-saved the deleted world from the
			# still-displayed cells (2026-12-23 report).
			if _automap_world == world:
				_automap_cells.clear()
				_automap_dirty = false
				_update_automap_image()
			_save_automap_store()
			_show_automap_list()))
	_generic_button("一覧へ戻る", func() -> void: _show_automap_list())
	_generic_close_button()



# ------------------------------------------------------------ size dialogs / chip viewer
func _spin_row(label_text: String, value: int, min_v: int, max_v: int) -> SpinBox:
	var row := HBoxContainer.new()
	var lab := Label.new()
	lab.text = label_text
	lab.custom_minimum_size.x = 340
	row.add_child(lab)
	var spin := SpinBox.new()
	spin.min_value = min_v
	spin.max_value = max_v
	spin.step = 1
	spin.value = value
	spin.custom_minimum_size.x = 140
	row.add_child(spin)
	_generic_box.add_child(row)
	return spin


func _apply_display_sizes() -> void:
	_apply_chrome_size()


func _show_display_size_setting() -> void:
	_show_generic("フォント・アイコンのサイズ")
	var menu_spin := _spin_row("メニュー・タブのフォントサイズ", _menu_font_size, 10, 48)
	var icon_spin := _spin_row("コマンドパレットのアイコンサイズ px (0 = 自動)", _palette_icon_size, 0, 64)
	var repeat_spin := _spin_row("移動キーの繰り返し間隔 (0〜500ms、0 はサーバの応答ペース)", _move_repeat_ms, 0, 500)
	var start_spin := _spin_row("長押しリピート開始までの待ち (0〜1000ms、0 は待ちなし、キーは実効+約100ms)", _move_repeat_start_ms, 0, 1000)
	_generic_button("適用して保存", func() -> void:
		_menu_font_size = int(menu_spin.value)
		_tab_font_size = _menu_font_size
		_palette_icon_size = int(icon_spin.value)
		_move_repeat_ms = int(repeat_spin.value)
		_move_repeat_start_ms = int(start_spin.value)
		_apply_display_sizes()
		_save_config()
		_generic_panel.visible = false)
	_generic_close_button()


func _request_map_zoom_growth() -> void:
	# NeoPHI MapView.request_zoom_growth: allow one growth step,
	# and keep driving for 1s so layout settling cannot eat it.
	_map_zoom_grow = true
	_map_zoom_grow_until = Time.get_ticks_msec() + 1000


static func _map_zoom_fit_window(dims: Vector2i, canvas_area: Vector2,
		content_scale: float) -> int:
	# Fit is judged in physical pixels: enlarging the window
	# keeping its aspect leaves the canvas area unchanged and
	# only raises the content scale, so fitting against the
	# canvas area pinned fit mode at zoom 1 forever while the
	# distance scaling cancelled the enlargement exactly
	# (fixed-1x look, 2026-12-24 live report).
	var cs := content_scale if content_scale > 0.01 else 1.0
	return _map_zoom_fit(dims, canvas_area * cs)


static func _map_zoom_fit(dims: Vector2i, area: Vector2) -> int:
	# NeoPHI MapView._update_zoom fit: largest integer zoom whose
	# board (32px chips, +16px headroom) fits the map area.
	if dims.x <= 0 or dims.y <= 0 or area.x < 1.0 or area.y < 1.0:
		return 1
	var zw := int(area.x / float(dims.x * 32))
	var zh := int(area.y / float(dims.y * 32 + 16))
	return clampi(mini(zw, zh), 1, 8)


func _apply_map_zoom_distance() -> void:
	# 3D form of the integer zoom: cell apparent size is
	# proportional to zoom, so camera distance is inverse.
	# 24.0 is the zoom-1 distance (21x15 at the usual window
	# size, as before); zoom 2 halves it, so an 11x11 board's
	# cells double instead of the board merely shrinking.
	var eff_zoom := float(maxi(_map_zoom, 1))
	if _map_zoom_mode == 0 and _map_w_now > 0 and _map_w_now <= 11 \
			and _map_h_now <= 11:
		# 11x11 / 7-cell worlds: NeoPHI fit zoom rises to 2 / 3
		# (cells 2x / 3x the 21x15 zoom-1 size), which in 3D put
		# the camera at distance 12 / 8 and read as far too
		# large (2026-12-23 live reports, both sizes).  Cap the
		# fit zoom at 1.5 there (distance 16).  Fixed-zoom mode
		# is the user's explicit choice and is untouched.
		eff_zoom = minf(eff_zoom, 1.5 * maxf(1.0, _content_scale()))
	_dist_target = _zoom_distance(eff_zoom, _content_scale(),
			_camera_zoom_factor)


static func _content_scale_for(win: Vector2i) -> float:
	# Stretch is canvas_items/expand over a 1280x1024 base:
	# enlarging the window keeping its aspect leaves the
	# visible rect at 1280x1024 and only raises the physical
	# pixels per canvas unit (the content scale, the smaller
	# of the two ratios; the other axis expands instead).
	# The previous fix scaled distance with visible-rect
	# height, which does not change in that case, so fixed
	# magnification still grew with the window (2026-12-24
	# live report).  Distance must scale with content scale.
	if win.x < 100 or win.y < 100:
		return 1.0
	return minf(float(win.x) / 1280.0, float(win.y) / 1024.0)


func _content_scale() -> float:
	return _content_scale_for(get_window().size)


static func _zoom_distance(eff_zoom: float, content_scale: float,
		camera_factor: float) -> float:
	# Fixed magnification keeps the cell's pixel size when
	# the window is resized: distance scales with the
	# content scale (1.0 at 1280x1024, where zoom 1 =
	# distance 24).  Fit mode then also changes apparent
	# size only at integer zoom steps, like NeoPHI.
	var cs := content_scale if content_scale > 0.01 else 1.0
	return clampf(24.0 / maxf(eff_zoom, 0.01)
			/ maxf(camera_factor, 0.01) * cs, 3.0, 128.0)


func _zoom_camera(factor: float) -> void:
	# PHIA camera zoom (wheel / Shift+Q,E): a multiplier on top
	# of the NeoPHI map zoom, preserved across map-size changes
	# and camera reset.
	_camera_zoom_factor = clampf(_camera_zoom_factor * factor, 0.35, 2.8)
	_apply_map_zoom_distance()


func _update_map_zoom(dims: Vector2i, area: Vector2 = Vector2.ZERO) -> void:
	# NeoPHI MapView._update_zoom, verbatim rules: fixed mode
	# pins the zoom whatever the board size; fit mode grows one
	# step only when growth was requested (window resize, map
	# size change, setting change) and shrinks immediately to
	# the fitting step when the board no longer fits.
	if dims.x <= 0 or dims.y <= 0:
		return
	var avail := area if area.x >= 1.0 and area.y >= 1.0 \
		else _map_area_rect().size * _content_scale()
	if avail.x < 1.0 or avail.y < 1.0:
		return
	var before := _map_zoom
	if _map_zoom_mode == 1:
		_map_zoom = clampi(_map_zoom_fixed, 1, 8)
	else:
		var fit := _map_zoom_fit(dims, avail)
		if fit > _map_zoom:
			if _map_zoom_grow:
				_map_zoom_grow = false
				_map_zoom += 1
		elif fit < _map_zoom:
			_map_zoom_grow = false
			_map_zoom = fit
	_apply_map_zoom_distance()
	if _map_zoom != before:
		_layout_neophi_chrome()


func _drive_map_zoom_growth() -> void:
	# NeoPHI MapView._process growth drive: for 1s after a
	# request, re-issue it while there is still room to grow.
	if _map_zoom_mode == 1 or _map_w_now <= 0 or _map_h_now <= 0:
		return
	if Time.get_ticks_msec() > _map_zoom_grow_until:
		return
	var dims := Vector2i(_map_w_now, _map_h_now)
	if _map_zoom_fit_window(dims, _map_area_rect().size,
				_content_scale()) > _map_zoom:
		_map_zoom_grow = true
		_update_map_zoom(dims)


func _apply_map_size_setting(dims: Vector2i = Vector2i.ZERO,
		area: Vector2 = Vector2.ZERO) -> void:
	# NeoPHI apply_map_zoom: switching modes takes effect at
	# once both ways (2026-12-24 user instruction): fit ->
	# fixed pins the chosen magnification whatever the window,
	# fixed -> fit re-fits to the window (growth requested and
	# driven, shrink immediate).  dims/area are test hooks.
	_request_map_zoom_growth()
	var use_dims := dims if dims.x > 0 and dims.y > 0 \
		else Vector2i(_map_w_now, _map_h_now)
	if use_dims.x > 0 and use_dims.y > 0:
		_update_map_zoom(use_dims, area)
	else:
		# No board yet: fixed pins its value, fit restarts
		# from 1 so a leftover fixed value cannot stick.
		_map_zoom = clampi(_map_zoom_fixed, 1, 8) \
			if _map_zoom_mode == 1 else 1
		_apply_map_zoom_distance()


func _show_map_size_setting() -> void:
	# NeoPHI MapSizeSetting dialog: mode + fixed zoom 1..8 only.
	_show_generic("マップサイズ設定")
	var mode_option := OptionButton.new()
	mode_option.add_item("窓に合わせる", 0)
	mode_option.add_item("固定倍率", 1)
	mode_option.selected = _map_zoom_mode
	_generic_box.add_child(mode_option)
	var zoom_spin := _spin_row("倍率", _map_zoom_fixed, 1, 8)
	_generic_button("設定", func() -> void:
		_map_zoom_mode = mode_option.selected
		_map_zoom_fixed = int(zoom_spin.value)
		_apply_map_size_setting()
		_save_config()
		_generic_panel.visible = false)
	_generic_close_button()


func _scan_chip_sheets() -> Array:
	var found: Dictionary = {}
	for dir_v in _graphics_candidates():
		var dir_name := String(dir_v).get_file().to_lower()
		if not dir_name.begins_with("chip"):
			continue
		var dir := DirAccess.open(String(dir_v))
		if dir == null:
			continue
		for file_name in dir.get_files():
			if file_name.get_extension().to_lower() == "bmp":
				var base := file_name.get_basename()
				if not found.has(base.to_lower()):
					found[base.to_lower()] = [base, String(dir_v).path_join(file_name)]
	var keys := found.keys()
	keys.sort()
	var out: Array = []
	for key in keys:
		out.append(found[key])
	return out


func _show_chip_viewer() -> void:
	_ensure_assets_sound()
	if _chip_window == null:
		_chip_window = PhiChipViewer.new()
		_chip_window.transparent = true
		_chip_window.title_font = ThemeDB.fallback_font
		_chip_window.body_font = ThemeDB.fallback_font
		_apply_tool_window_theme(_chip_window)
		add_child(_chip_window)
	_chip_window.title_size = _menu_font_size
	_chip_window.builder = _build_chip_preview
	var names: Array = []
	for entry_v in _scan_chip_sheets():
		names.append(String((entry_v as Array)[0]))
	if not names.has(_mapset) and _mapset != "":
		names.insert(0, _mapset)
	_chip_window.setup(_assets, names, _mapset)
	_chip_window.show_viewer()


# ------------------------------------------- 3D tool-window previews
## Character / map-chip confirmation windows show the 3D form, not
## the BMP sheet (user request 2026-12-23): the character is the
## front+back inflated solid in B/R/F/L, small and large, and each
## chip is its corresponding 3D part with its number and server
## character labelled.  The builders return a Node3D the viewer
## puts in its own SubViewport world.

func _preview_label(text: String, pos: Vector3, size: int = 64) -> Label3D:
	var lab := Label3D.new()
	lab.text = text
	lab.font_size = size
	lab.pixel_size = 0.006
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.no_depth_test = true
	lab.modulate = Color(1, 1, 0.75)
	lab.outline_size = 10
	lab.outline_modulate = Color(0.05, 0.05, 0.08)
	lab.position = pos
	return lab


func _build_chara_sample() -> void:
	# Character-graphic proposal sample (2026-12-24 user request):
	# current vs enhanced (part materials / rounded normals /
	# contact shadow / walk bob+tilt / face protection), same
	# graphics, same angle, on a plain platform above the town.
	# The enhanced path is the live default for all characters
	# since v0.1.77; this sample keeps the old variant for compare.
	if _ui_layer != null:
		_ui_layer.visible = false
	var base_y := 9.0
	var holder := Node3D.new()
	add_child(holder)
	_box(holder, Vector3(0, base_y - 0.26, 0), Vector3(11.5, 0.5, 7.2),
		Color(0.42, 0.38, 0.33))
	var backdrop := MeshInstance3D.new()
	var bplane := PlaneMesh.new()
	bplane.size = Vector2(13.0, 6.5)
	backdrop.mesh = bplane
	backdrop.position = Vector3(0, base_y + 2.2, -3.4)
	backdrop.rotation_degrees.x = 90.0
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.16, 0.19, 0.26)
	bmat.roughness = 1.0
	backdrop.material_override = bmat
	holder.add_child(backdrop)
	var graphics := ["LANU_Vknight", "LANU_Rmage", "LANU_TravelerF"]
	for gi in graphics.size():
		var gx := -3.8 + float(gi) * 3.8
		for variant in 2:
			var enhanced := variant == 1
			var root := Node3D.new()
			root.position = Vector3(gx + (-1.15 if variant == 0 else 0.0),
				base_y, 0.0)
			root.scale = Vector3.ONE * 1.60
			holder.add_child(root)
			var before := _walk_actors.size()
			_build_voxel_actor(root, {"graphic": graphics[gi],
				"name": graphics[gi], "dir": "S", "debu": false}, enhanced)
			if _walk_actors.size() > before:
				_walk_actors.remove_at(_walk_actors.size() - 1)
			var lab := _preview_label("新質感" if enhanced else "現行",
				root.position + Vector3(0, 2.45, 0.3), 60)
			holder.add_child(lab)
		# Walk bob + tilt, enhanced frame 1 (proposal item 4).
		var wroot := Node3D.new()
		wroot.position = Vector3(gx + 1.15, base_y + 0.055, 0.0)
		wroot.rotation_degrees.x = -3.0
		wroot.scale = Vector3.ONE * 1.60
		holder.add_child(wroot)
		var wbefore := _walk_actors.size()
		_build_voxel_actor(wroot, {"graphic": graphics[gi],
			"name": graphics[gi], "dir": "S", "debu": false}, true)
		if _walk_actors.size() > wbefore:
			var entry: Dictionary = _walk_actors[_walk_actors.size() - 1]
			_walk_actors.remove_at(_walk_actors.size() - 1)
			var frames: Array = entry.get("frames", [])
			if frames.size() >= 2:
				(frames[0] as Node3D).visible = false
				(frames[1] as Node3D).visible = true
		var wlab := _preview_label("歩行上下動",
			wroot.position + Vector3(0, 2.45, 0.3), 44)
		holder.add_child(wlab)
	_focus = Vector3(0, base_y + 0.85, -0.2)
	_focus_target = _focus
	_yaw = 0.0
	_yaw_target = 0.0
	_pitch = 13.0
	_dist = 13.0
	_dist_target = 13.0
	_update_camera()


func _build_front_sample() -> void:
	# Front->side view-switch sample: rows are graphics
	# (non-humanoid, bird, humanoid, wolf), columns are
	# actor rotation 0/30/45/60/90 degrees against a
	# fixed camera, debu frames.  Used to judge the
	# front picture, the diagonal crossfade ghost and
	# the side picture in one shot.
	if _ui_layer != null:
		_ui_layer.visible = false
	var base_y := 9.0
	var holder := Node3D.new()
	_front_holder = holder
	add_child(holder)
	_box(holder, Vector3(0, base_y - 0.26, 0), Vector3(13.5, 0.5, 8.5),
		Color(0.42, 0.38, 0.33))
	var backdrop := MeshInstance3D.new()
	var bplane := PlaneMesh.new()
	bplane.size = Vector2(15.0, 8.0)
	backdrop.mesh = bplane
	backdrop.position = Vector3(0, base_y + 2.6, -3.8)
	backdrop.rotation_degrees.x = 90.0
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.16, 0.19, 0.26)
	bmat.roughness = 1.0
	backdrop.material_override = bmat
	holder.add_child(backdrop)
	var graphics := ["elb_cat", "konbu_cockatiel", "LANU_Oyaji", "LANU_WolfK", "t_goddess"]
	var env_graphics := OS.get_environment("PHI_FRONT_GRAPHICS")
	if env_graphics != "":
		graphics = env_graphics.split(",", false)
	var angles := [0.0, 30.0, 45.0, 60.0, 90.0]
	var env_angles := OS.get_environment("PHI_FRONT_ANGLES")
	if env_angles != "":
		angles = []
		for av in env_angles.split(",", false):
			angles.append(float(av))
	for gi in graphics.size():
		for ai in angles.size():
			var root := Node3D.new()
			root.position = Vector3((float(ai) - float(angles.size() - 1) / 2.0) * 2.6,
				base_y + float(graphics.size() - 1 - gi) * 2.3, 0.0)
			root.rotation_degrees.y = angles[ai]
			root.set_meta("view_fixed_yaw", 0.0)
			root.scale = Vector3.ONE * 1.25
			holder.add_child(root)
			# Keep walk actors: the movie sample toggles the
			# two frames + bob while rotating, so animation
			# defects (frame mismatch, popping parts) show.
			_build_voxel_actor(root, {"graphic": graphics[gi],
				"name": graphics[gi], "dir": "S",
				"debu": OS.get_environment("PHI_FRONT_DEBU") != "0"}, true)
		var lab := _preview_label(graphics[gi],
			Vector3(-6.6, base_y + float(graphics.size() - 1 - gi) * 2.3 + 0.8, 0.3), 44)
		holder.add_child(lab)
	for ai in angles.size():
		var alab := _preview_label(str(int(angles[ai])) + "deg",
			Vector3((float(ai) - float(angles.size() - 1) / 2.0) * 2.6, base_y + 6.6, 0.3), 48)
		holder.add_child(alab)
	_focus = Vector3(0, base_y + float(graphics.size()) * 1.15, -0.2)
	_focus_target = _focus
	_yaw = 0.0
	_yaw_target = 0.0
	_pitch = _front_pitch
	_dist = 13.0 + float(graphics.size()) * 1.6
	_dist_target = _dist
	_update_camera()


func _build_chara_preview(graphic: String) -> Dictionary:
	var holder := Node3D.new()
	var pairs: Array = []
	var dirs := [["B", 180.0], ["R", 90.0], ["F", 0.0], ["L", -90.0]]
	# The viewer must judge person vs thing exactly as the real
	# map does (object_parts.json, per B/R/F/L variant): a thing
	# shows its real-map part and stands still, only a person
	# sheet gets the walk frames.  Building every sheet as a
	# voxel person made slot machines, trees and trash bins
	# walk here while they stood still in game (2026-12-25).
	# The kb-set05 safe/board split depends on the live area
	# name; the preview shows the board form, not whichever
	# room the player happens to stand in.
	var area_before := _area_name
	_area_name = ""
	for row in 2:
		var debu := row == 0
		for i in 4:
			var variant := String(dirs[i][0])
			var pos := Vector3(-2.4 + i * 1.6,
				0.0 if debu else 1.55, 1.1 if debu else -0.9)
			var preview_scale := 1.30 if debu else 1.05
			var explicit := _object_entry_explicit(graphic, variant, debu)
			var part := String(explicit.get("part", ""))
			var root: Node3D = null
			if not explicit.is_empty() and part != "person":
				# Thing: build through the real-map object path
				# (same part, same row variant, static), then
				# move the built root into the preview holder.
				var before_children := get_child_count()
				var before_walk := _walk_actors.size()
				_build_object({"x": 0, "y": 0, "graphic": graphic,
					"dir": variant + ("D" if debu else ""),
					"name": ""})
				while _walk_actors.size() > before_walk:
					_walk_actors.remove_at(_walk_actors.size() - 1)
				if get_child_count() > before_children:
					root = get_child(get_child_count() - 1) as Node3D
					remove_child(root)
					var built_scale := root.scale.x
					root.position = pos
					root.scale = Vector3.ONE * preview_scale * built_scale
					holder.add_child(root)
			if root == null:
				root = Node3D.new()
				root.position = pos
				root.rotation_degrees.y = float(dirs[i][1])
				# Preview camera is fixed south; the main
				# board camera yaw must not flip the
				# front/side weight here (B/F slivers).
				root.set_meta("view_fixed_yaw", 0.0)
				root.scale = Vector3.ONE * preview_scale
				holder.add_child(root)
				var before := _walk_actors.size()
				var ok := _build_voxel_actor(root, {"graphic": graphic,
					"name": graphic, "dir": "S", "debu": debu})
				if ok and _walk_actors.size() > before:
					var entry: Dictionary = _walk_actors[_walk_actors.size() - 1]
					_walk_actors.remove_at(_walk_actors.size() - 1)
					pairs.append(entry.get("frames", []))
			# Direction labels only on the front (large) row: the
			# small row's labels hid behind the large bodies and
			# doubled the letters on screen.
			if debu:
				var lab := _preview_label(String(dirs[i][0]),
					root.position + Vector3(0, -0.28, 0.35))
				holder.add_child(lab)
	_area_name = area_before
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8.4, 4.6)
	ground.mesh = plane
	ground.position = Vector3(0, -0.02, 0)
	ground.material_override = _mat(Color(0.30, 0.34, 0.30))
	holder.add_child(ground)
	_box(holder, Vector3(0, 1.48, -0.9), Vector3(7.4, 0.12, 1.7),
		Color(0.36, 0.38, 0.36))
	return {"root": holder, "frames": pairs}


func _build_chip_preview(sheet: String) -> Dictionary:
	# Build the 32 chips (16x2) as their 3D parts on a synthetic
	# board, reusing the real cell builder and the sheet palette,
	# then restore the live board state untouched.
	var holder := Node3D.new()
	var cls := _mapset_style(sheet)
	# Sheet index -> terrain category, following the actual chip
	# pictures (viewed Base/default/2syoku/cyber sheets): 0 space,
	# 1 grass, 2 flower, 3 tree, 4 water, 5 plate, 6 rock,
	# 7 brick wall, 8 metal wall, 9 bars, 10 glass, 11 door,
	# 12 locked door, 13 window, 14 circle, 15 locked circle,
	# 16 mist, 17 magic circle (gate), 18 signpost, 19 orb,
	# 20 wall plaque, 21/22 circle variants, 23 sheet credit,
	# 24-30 water variants, 31 unknown.  Indexing the category table
	# by sheet number directly showed every chip as the wrong
	# part (2026-12-23 live report: non-base sheets were not
	# replacements of the original chips at all).
	var sheet_cid := [0, 17, 18, 13, 15, 1, 14, 2, 3, 10, 5, 6, 7, 4,
		19, 20, 22, 32, 0, 19, 0, 19, 20, 0, 15, 15, 15, 15, 15,
		15, 15, 25]
	var cells: Array = sheet_cid.slice(0, 16)
	for blank in 32:
		cells.append(0)
	cells.append_array(sheet_cid.slice(16, 32))
	var sample := {"width": 16, "height": 4, "cells": cells,
		"mapset": String(cls.get("mapset", "RealTown")),
		"style": String(cls.get("style", "town")),
		"chip_sheet": sheet, "palette": _sample_palette(sheet)}
	var saved := {
		"map_w": _map_w, "map_h": _map_h, "part_grid": _part_grid.duplicate(),
		"ground_h": _ground_h.duplicate(), "chip_opts": _chip_opts_grid.duplicate(),
		"chip_id": _chip_id_grid.duplicate(), "cell_palette": _cell_palette_grid.duplicate(),
		"cell_space": _cell_space_part_grid.duplicate(), "cell_sheet": _cell_sheet_grid.duplicate(),
		"stairs": _stairs_dir_grid.duplicate(), "palette": _palette.duplicate(),
		"wall_pal": _wall_pal_entry.duplicate(), "metal_pal": _metal_pal_entry.duplicate(),
		"space_pal": _space_pal_entry.duplicate(), "water_pal": _water_pal_entry.duplicate(),
		"space_part": _space_part, "style": _map_style,
		"chip_sheet": _chip_sheet, "overlays": _sample_overlays.duplicate(),
		"circle": _circle_items.duplicate(), "terrain_h": _terrain_h.duplicate(),
		"buildings": _buildings.duplicate(), "cell_building": _cell_building.duplicate(),
		"cell_pocket": _cell_pocket.duplicate(), "pocket_serial": _pocket_serial,
		"focus": _focus, "focus_target": _focus_target,
		"lava": _lava_nodes.duplicate(),
		"board_profile": _board_profile.duplicate(),
		"cell_profile": _cell_profile_grid.duplicate(),
		"ctx_profile": _ctx_profile.duplicate(),
	}
	var mapping := _load_json("res://data/chip_parts.json")
	_setup_board(sample, mapping)
	# Every one of the 32 sheet chips shows the 3D part that
	# mimics that original chip, by sheet index directly (not
	# only chips reachable from a server byte; decorative and
	# indistinguishable-in-game chips included, user 2026-12-23).
	set_meta("chip_preview", true)
	for i in 32:
		_chip_id_grid[(i / 16) * 48 + (i % 16)] = 100 + i
	# Decorative chips with no terrain category of their own.
	var sheet_low := sheet.to_lower()
	_part_grid[50] = "signpost"
	if sheet_low == "library":
		_part_grid[50] = "book"
	elif sheet_low in ["invadership01", "invadership02", "spaceship01",
			"spaceship02", "spaceship03", "universe01", "universe02", "cyber"]:
		_part_grid[50] = "sign_electronic"
	elif sheet_low in ["default-r", "x'mas"]:
		_part_grid[50] = "statue"
	elif sheet_low == "town_v":
		_part_grid[50] = "lamp_post"
	_part_grid[51] = "orb_marker"
	if sheet_low == "kb_ruin":
		_part_grid[51] = "console"
	elif sheet_low == "primordial":
		_part_grid[51] = "crystal"
	_part_grid[52] = "plaque"
	if sheet_low == "library":
		_part_grid[52] = "book"
	elif sheet_low in ["cyber", "default-r", "x'mas"]:
		_part_grid[52] = "statue" if sheet_low != "cyber" else "device"
	elif sheet_low in ["kb_ruin", "primordial"]:
		_part_grid[52] = "sign_electronic"
	elif sheet_low == "shiro":
		_part_grid[52] = "pillar"
	# 21 open+orb / 22 closed+gem keep circle parts; 23 credit;
	# 24 pool, 25 ornament water, 26 checker, 27 plain water,
	# 28 shore edge, 29 pool, 30 ornament water, 31 black.
	if sheet_low == "kb_ruin":
		_part_grid[53] = "red_door"
		_part_grid[54] = "bollard"
	_part_grid[55] = "credit"
	_part_grid[56] = "pool"
	_part_grid[57] = "water_ornament"
	_part_grid[58] = "checker_floor"
	_part_grid[59] = "water"
	_part_grid[60] = "water_edge"
	_part_grid[61] = "pool"
	_part_grid[62] = "water_ornament"
	_part_grid[63] = "unknown_black"
	var before_children := get_child_count()
	for y in 4:
		for x in 16:
			_build_cell(x, y, _chip_opts_grid[y * 16 + x])
	var built: Array = []
	for i in range(before_children, get_child_count()):
		built.append(get_child(i))
	for node_v in built:
		var node: Node = node_v
		remove_child(node)
		holder.add_child(node)
	# Number + server character over each part.
	var labels: Array = []
	labels.resize(MapView.CHIP_COUNT)
	for i in labels.size():
		labels[i] = ""
	for byte_value in MapView.CHIP_BYTE_TO_INDEX:
		if int(byte_value) in [0x20, 0x73]:
			continue  # space / storehouse: no label character
		for idx in MapView.CHIP_BYTE_TO_INDEX[byte_value]:
			if int(idx) < labels.size():
				labels[int(idx)] = (str(labels[int(idx)]) + " " + char(byte_value)).strip_edges()
	for i in 32:
		var x := i % 16
		var y := (i / 16) * 3
		var text := str(i)
		if String(labels[i]) != "":
			text += " " + String(labels[i])
		holder.add_child(_preview_label(text,
			_cell_pos(x, y) + Vector3(-0.32, 1.62, 0.30), 56))
	_map_w = int(saved["map_w"])
	_map_h = int(saved["map_h"])
	_part_grid = saved["part_grid"]
	_ground_h = saved["ground_h"]
	_chip_opts_grid = saved["chip_opts"]
	_chip_id_grid = saved["chip_id"]
	_cell_palette_grid = saved["cell_palette"]
	_cell_space_part_grid = saved["cell_space"]
	_cell_sheet_grid = saved["cell_sheet"]
	_stairs_dir_grid = saved["stairs"]
	_palette = saved["palette"]
	_wall_pal_entry = saved["wall_pal"]
	_metal_pal_entry = saved["metal_pal"]
	_space_pal_entry = saved["space_pal"]
	_water_pal_entry = saved["water_pal"]
	_space_part = String(saved["space_part"])
	_map_style = String(saved["style"])
	_chip_sheet = String(saved["chip_sheet"])
	_sample_overlays = saved["overlays"]
	_circle_items = saved["circle"]
	_terrain_h = saved["terrain_h"]
	_buildings = saved["buildings"]
	_cell_building = saved["cell_building"]
	_cell_pocket = saved["cell_pocket"]
	_pocket_serial = int(saved["pocket_serial"])
	_focus = saved["focus"]
	_focus_target = saved["focus_target"]
	_lava_nodes = saved["lava"]
	_board_profile = saved["board_profile"]
	_cell_profile_grid = saved["cell_profile"]
	_ctx_profile = saved["ctx_profile"]
	set_meta("chip_preview", false)
	return {"root": holder, "frames": []}


func _scan_chara_graphics() -> Array:
	var found: Dictionary = {}
	for dir_v in _graphics_candidates():
		if String(dir_v).get_file().to_lower().begins_with("chip"):
			continue
		var dir := DirAccess.open(String(dir_v))
		if dir == null:
			continue
		for file_name in dir.get_files():
			if file_name.get_extension().to_lower() == "bmp":
				var base := file_name.get_basename()
				if not found.has(base):
					found[base] = String(dir_v).path_join(file_name)
	var names := found.keys()
	names.sort()
	var out: Array = []
	for name in names:
		out.append([String(name), String(found[name])])
	return out


func _show_chara_viewer() -> void:
	_ensure_assets_sound()
	if _chara_window == null:
		_chara_window = PhiCharaViewer.new()
		_chara_window.transparent = true
		_chara_window.title_font = ThemeDB.fallback_font
		_chara_window.body_font = ThemeDB.fallback_font
		_apply_tool_window_theme(_chara_window)
		add_child(_chara_window)
	_chara_window.title_size = _menu_font_size
	_chara_window.builder = _build_chara_preview
	var names: Array = []
	for entry_v in _scan_chara_graphics():
		names.append(String((entry_v as Array)[0]))
	_chara_window.setup(_assets, names)
	_chara_window.show_viewer()


func _preview_chara(graphic: String) -> void:
	if _preview_root != null and is_instance_valid(_preview_root):
		_preview_root.queue_free()
	var actor := {"x": _map_w / 2, "y": _map_h / 2, "name": graphic,
		"dir": "S", "graphic": graphic, "debu": false, "color": "#4a7ab5"}
	_build_actor(actor, false)
	_preview_root = _last_actor_root
	_focus_target = _preview_root.position + Vector3(0, 0.55, 0)
	_dist_target = 6.0
	_generic_panel.visible = false
	_log("立体化プレビュー: " + graphic)


func _show_image_list() -> void:
	_show_generic("画像一覧")
	var vb := _generic_scroll()
	if _image_refs.is_empty():
		var lab := Label.new()
		lab.text = "ログ中の画像参照はまだありません。"
		vb.add_child(lab)
	for url_v in _image_refs:
		var url := String(url_v)
		_scroll_button(vb, url, func() -> void:
			_pending_image_url = url
			_image_http.request(url))
	_generic_close_button()


# ------------------------------------------------------------ v0.1.2 self test

func _run_bench_board() -> void:
	# Offline steady-movement benchmark: synthetic town board
	# shifted east one cell per step through the real _apply_map
	# path, so rebuild CPU is measured without a server.
	await get_tree().process_frame
	var dims := _bench_board.split(",")
	var w := int(dims[0]) if dims.size() > 0 else 21
	var h := int(dims[1]) if dims.size() > 1 else 15
	var steps := int(dims[2]) if dims.size() > 2 else 60
	_online = true
	_self_name = "Bench"
	_mapset = "default"
	_clear_world()
	_origin = Vector2i.ZERO
	var times: Array = []
	for step in steps + 5:
		var cells: Array = []
		for y in h:
			for x in w:
				var ax := x + step
				var chip := 0x20
				var r := absi((ax * 73856093) ^ (y * 19349663) ^ 31337) % 100
				if y == h / 2:
					chip = 0x20
				elif r < 10:
					chip = 0x23
				elif r < 18:
					chip = 0x54
				elif r < 22:
					chip = 0x5F
				elif r < 55:
					chip = 0x3A
				cells.append({"chip": chip, "attr": 0})
		var event := {"type": "map", "w": w, "h": h, "cells": cells,
			"chars": [{"x": w / 2, "y": h / 2, "name": "Bench",
				"gra": "LANU_Oyaji", "dir": "F", "layer": 12,
				"default": 1, "gigant": "", "status": 0, "cn": 0}],
			"pos": {"x": step + w / 2, "y": h / 2},
			"selfCell": {"x": w / 2, "y": h / 2}}
		var t0 := Time.get_ticks_usec()
		_apply_map(event)
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		if step >= 5:
			times.append(ms)
		await get_tree().process_frame
	times.sort()
	var sum := 0.0
	for t in times:
		sum += float(t)
	var prof_str := ""
	for key in ["setup", "cells", "roofs", "objects", "edges", "built_cells", "reused_cells"]:
		prof_str += " %s=%.2f" % [key,
			float(_prof.get(key, 0.0)) / float(maxi(_perf_rebuilds, 1))]
	print("PHIA bench: board=%dx%d steps=%d apply_avg=%.2fms apply_p50=%.2fms apply_max=%.2fms nodes=%d draw_calls=%d sections_ms_per_rebuild:%s" % [
		w, h, times.size(), sum / float(maxi(times.size(), 1)),
		float(times[times.size() / 2]) if not times.is_empty() else 0.0,
		float(times[times.size() - 1]) if not times.is_empty() else 0.0,
		_count_nodes(self),
		RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		prof_str])
	get_tree().quit()


func _run_stress_7() -> void:
	# Crash stress (2026-12-25 macOS report: character select ->
	# 7-cell board shown -> immediate EXC_BAD_ACCESS): cycle
	# 7x7 / 11x11 / 21x15 boards with out-of-view '?' cells
	# toggling (vis crossfade incl. water/cloud shader parts),
	# walls/trees (occlusion + roof ghost), actors, and periodic
	# _clear_world (login / tab switch), through _apply_map.
	await get_tree().process_frame
	_online = true
	_self_name = "Stress"
	_mapset = "default"
	_clear_world()
	var sizes := [Vector2i(7, 7), Vector2i(7, 7), Vector2i(11, 11),
		Vector2i(21, 15), Vector2i(7, 7)]
	var chips_cycle := [0x20, 0x23, 0x54, 0x5F, 0x3A, 0x2B, 0x78, 0x48]
	for step in _stress_7:
		if step > 0 and step % 40 == 0:
			_clear_world()
			_origin = Vector2i.ZERO
		var dims: Vector2i = sizes[step % sizes.size()]
		var w := dims.x
		var h := dims.y
		var cells: Array = []
		for y in h:
			for x in w:
				var chip: int = chips_cycle[(x * 3 + y * 5 + step) % chips_cycle.size()]
				if (x + y + step) % 4 == 0:
					chip = 0x3F
				if x == w / 2 and y == h / 2:
					chip = 0x20
				cells.append({"chip": chip, "attr": 0})
		var event := {"type": "map", "w": w, "h": h, "cells": cells,
			"chars": [
				{"x": w / 2, "y": h / 2, "name": "Stress",
					"gra": "LANU_Oyaji", "dir": "F", "layer": 12,
					"default": 1, "gigant": "", "status": 0, "cn": 0},
				{"x": maxi(w / 2 - 1, 0), "y": h / 2, "name": "Npc",
					"gra": "LANU_Oyaji", "dir": "B", "layer": 12,
					"default": 0, "gigant": "", "status": 0, "cn": 1}],
			"pos": {"x": step + w / 2, "y": h / 2},
			"selfCell": {"x": w / 2, "y": h / 2}}
		_apply_map(event)
		_update_vis_fades(0.05)
		_update_roofs(0.05)
		_apply_tod(0.05)
		await get_tree().process_frame
	print("PHIA stress7: steps=%d nodes=%d mats=%d meshes=%d alpha_mats=%d occl=%d door_cache=%d holders=%d vis_fades=%d" % [
		_stress_7, _count_nodes(self), _mats.size(), _mesh_cache.size(),
		_alpha_mats.size(), _occl_alpha.size(),
		_door_metal_cache.size(), _cell_holders.size(),
		_vis_fades.size()])
	get_tree().quit()

func _run_audit_graphics(path: String) -> void:
	# Full-set mesh audit (2026-12-26 user: full check
	# however long it takes): every bundled graphic, debu
	# and small, both walk frames, front and side solids.
	# CSV of AABB sizes + vertex counts; outliers (empty,
	# sliver, frame jump) are judged from the CSV.
	var lines: Array = ["graphic,debu,frame,view,x,y,z,verts,nonhuman,side_diff"]
	var graphics := _scan_chara_graphics()
	var done := 0
	for entry_v in graphics:
		var gname := String((entry_v as Array)[0])
		var gpath := _find_graphic(gname)
		if gpath == "":
			continue
		var img := Image.load_from_file(gpath)
		if img == null or img.get_width() < 96 or img.get_height() < 128:
			lines.append("%s,skip,0,0,0,0,0,0,0,0" % gname)
			continue
		var nonhuman := _nonhumanoid_side_mode(img, 0) \
			or _nonhumanoid_side_mode(img, 1)
		for debu in [true, false]:
			var sdiff := _side_frame_diff(img, debu)
			for frame in 2:
				for view_mode in [1, 2]:
					var mesh := _voxel_mesh(img, debu, frame,
						_voxel_centers(img, debu), true, -1, view_mode)
					var size := mesh.get_aabb().size if mesh != null else Vector3.ZERO
					var verts := 0
					if mesh != null and mesh.get_surface_count() > 0:
						verts = (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
					lines.append("%s,%d,%d,%d,%.3f,%.3f,%.3f,%d,%d,%.3f" % [
						gname, 1 if debu else 0, frame, view_mode,
						size.x, size.y, size.z, verts,
						1 if nonhuman else 0, sdiff])
		done += 1
		if done % 100 == 0:
			print("PHIA audit graphics ", done, "/", graphics.size())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
	print("PHIA audit graphics saved: ", path, " rows=", lines.size())


func _run_test_v012() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_chrome_visible = true
	_refresh_connection_chrome()
	_log_rect_cfg = Rect2()
	_chat_rect_cfg = Rect2()
	_place_log_chat()
	_apply_float_fonts()
	var failures: Array = []
	var check := func(name: String, ok: bool) -> void:
		print("PHIA v012 test: ", name, " ", "OK" if ok else "FAIL")
		if not ok:
			failures.append(name)
	check.call("version", VERSION == "0.1.115")
	check.call("cloud shader fade uniform",
		_cloud_mat(Color(0.3, 0.6, 1.0)).shader.code.contains(
			"uniform float fade_alpha"))
	check.call("log window", _log_panel != null and _log_panel.visible
		and _log_title.text == "Log Window")
	check.call("chat window", _chat_panel != null and _chat_panel.visible
		and _chat_title.text == "Chat Window"
		and _chat_edit.placeholder_text.begins_with("入力欄"))
	check.call("command pallet", _toolbar_panel != null and _toolbar_panel.visible
		and _toolbar_buttons.size() >= 30)
	check.call("talk button", _talk_button != null and _talk_button.visible
		and _talk_button.icon != null)
	check.call("camera guide hidden", _camera_guide != null
		and not _camera_guide.visible and _camera_guide.text.contains("Shift+WASD"))
	# Camera: north default, Shift+WASD rotates, Shift+arrows stay
	# NeoPHI movement, FIX locks, auto returns north on move start.
	_camera_fixed = false
	_reset_camera()
	_yaw = 0.0
	check.call("camera north default", _yaw_target == 0.0 and _pitch == BASE_PITCH)
	check.call("shift WASD camera", _camera_key("KeyA", true, false, false, false)
		and _yaw_target == 15.0)
	check.call("shift arrow not camera", not _camera_key("ArrowUp", true, false, false, false))
	check.call("shift arrow is NeoPHI move",
		_move_command("up", "shift") == "go"
		and _move_command("down", "shift") == "go b")
	check.call("ctrl shift arrow camera",
		_camera_key("ArrowRight", true, true, false, false) and _yaw_target == -30.0)
	_last_step_msec = 0
	_note_movement_started()
	check.call("move keeps camera", not _auto_camera_returning
		and _yaw_target == -30.0)
	_rotate_camera(60.0, 10.0)
	_set_camera_fixed(true)
	check.call("camera fix snaps north", _camera_fixed and _yaw_target == 0.0)
	check.call("camera fix blocks keys",
		_camera_key("KeyA", true, false, false, false) and _yaw_target == 0.0)
	_yaw_target = 40.0
	_last_step_msec = 0
	_note_movement_started()
	check.call("camera fix returns on move", _auto_camera_returning)
	for i in 240:
		_update_auto_camera(1.0 / 60.0)
	check.call("camera fix back north", not _auto_camera_returning
		and absf(_yaw_target) < 0.1 and absf(_pitch - BASE_PITCH) < 0.1)
	_set_camera_fixed(false)
	# NeoPHI keys / repeat.
	check.call("move north table", _move_command("8", "none") == "go N"
		and _move_command("up", "ctrl") == "go n")
	check.call("send keys", _key_send("KeyA", false, false, false, false) == "read"
		and _key_send("Space", true, false, false, false) == "hit")
	check.call("repeat timing", _repeat_effective_start() == 300
		and _move_repeat_ms == 60)
	check.call("alt magic", _alt_action_for("KeyW", false) == "WizardEye"
		and _alt_action_for("KeyW", true) == "WizardLight")
	# Features (pure logic).
	check.call("unew parse", PhiaFeatures.unew_parse_items(
		"[Schedule1]\nTitle=T\nURL=https://example.invalid/chara_x.lzh\nexOption=chara_x\\\nDate=20261222\n").size() == 1)
	check.call("unew zip twin", PhiaFeatures.unew_zip_twin(
		"https://example.invalid/a.lzh").ends_with("a.zip"))
	check.call("update compare", PhiaFeatures.version_is_newer("v0.1.21", "0.1.9")
		and not PhiaFeatures.version_is_newer("v0.1.5", "0.1.5"))
	check.call("log html", PhiaFeatures.log_html("t", ["<x>"]).contains("&lt;x&gt;"))
	check.call("log filter", PhiaFeatures.log_filter_patterns("desc\n/priv/\n").size() == 1)
	check.call("tags", PhiaFeatures.tag_items().size() >= 10)
	check.call("master magic", PhiaFeatures.master_magic_items().size() >= 20)
	check.call("recorded bgm only", _find_sound("NEO_field_dimma.mid") == "" or _find_sound("NEO_field_dimma.mid").get_extension().to_lower() in ["ogg", "mp3", "wav"])
	check.call("action inventory", _action_defs().has("CameraFix")
		and _action_defs().has("ChipViewer")
		and _action_defs().has("MapSizeSetting")
		and _action_defs().has("DisplaySizeSetting"))
	# v0.1.5: tab reorder keeps the active tab.
	var saved_tabs := _tabs.duplicate()
	var saved_active := _active_tab
	_tabs = [_blank_tab("A"), _blank_tab("B"), _blank_tab("C")]
	_active_tab = 1
	_move_tab(0, 2)
	check.call("tab drag reorder", String((_tabs[0] as Dictionary)["title"]) == "B"
		and String((_tabs[2] as Dictionary)["title"]) == "A"
		and String((_tabs[_active_tab] as Dictionary)["title"]) == "B")
	_tabs = saved_tabs
	_active_tab = saved_active
	_refresh_tab_bar()
	check.call("gate byte magic circle", int(_BYTE_TO_CHIP_ID[0x3E]) == 32
		and int(_BYTE_TO_CHIP_ID[0x3C]) == 32)
	check.call("kb parts", String(_object_entry("kb-set01", "B").get("part", "")) == "sign_inn"
		and String(_object_entry("kb-set03", "F").get("part", "")) == "stairs_down_obj"
		and String(_object_entry("kb-set04", "L").get("part", "")) == "flames"
		and String(_object_entry("kb-set06", "L").get("part", "")) == "sign_inn")
	check.call("corpse detect", _is_corpse_name("mc_body1")
		and not _is_corpse_name("npc2"))
	check.call("chip sheets scan", _scan_chip_sheets().size() >= 0)
	_show_map_size_setting()
	check.call("map size dialog", _generic_panel.visible
		and _generic_title.text == "マップサイズ設定")
	_show_display_size_setting()
	check.call("display size dialog", _generic_panel.visible
		and _generic_title.text == "フォント・アイコンのサイズ")
	_show_chip_viewer()
	check.call("chip viewer", _chip_window != null and _chip_window.visible)
	if _chip_window != null:
		_chip_window.hide()
	# NeoPHI chrome: menu order, character menu, connect dialog.
	var menu_names: Array = []
	for menu_v in _menu_defs():
		menu_names.append(String((menu_v as Array)[0]))
	check.call("menu order", menu_names == ["ファイル", "操作", "行動", "魔法", "表示", "ツール"]
		and _character_menu_popup != null and _master_menu_button != null)
	_rebuild_character_menu()
	check.call("character menu", _character_menu_popup.get_item_text(0) == "新規キャラクター作成..."
		and _character_menu_popup.get_item_text(1) == "キャラデータを読み込む...")
	# Character import must copy dotfiles (.phirc/.phidomain)
	# and repair a destination left without .phirc by the old
	# import, which reported success but left the menu empty.
	var imp_base := ProjectSettings.globalize_path(
		"user://phia_import_test_%d" % Time.get_ticks_msec())
	var imp_src := imp_base.path_join("src/01_Test.chara")
	var imp_dest_root := imp_base.path_join("dest")
	var imp_dest := imp_dest_root.path_join("01_Test.chara")
	DirAccess.make_dir_recursive_absolute(imp_src)
	DirAccess.make_dir_recursive_absolute(imp_dest)
	var imp_f := FileAccess.open(imp_src.path_join(".phirc"), FileAccess.WRITE)
	imp_f.store_string("testid\n127.0.0.1:20017\n")
	imp_f.close()
	imp_f = FileAccess.open(imp_src.path_join(".phidomain"), FileAccess.WRITE)
	imp_f.store_string("Domain=example.invalid\nPair=127.0.0.1:20017\n")
	imp_f.close()
	imp_f = FileAccess.open(imp_dest.path_join("visible.txt"), FileAccess.WRITE)
	imp_f.store_string("old")
	imp_f.close()
	var imp_result := _import_characters_from(
		imp_base.path_join("src"), imp_dest_root)
	var imp_again := _import_characters_from(
		imp_base.path_join("src"), imp_dest_root)
	var imp_scan: Array = []
	_scan_character_root(imp_dest_root, imp_scan, {})
	check.call("character import dotfiles+repair",
		int(imp_result["found"]) == 1
		and int(imp_result["imported"]) == 1
		and int(imp_result["failed"]) == 0
		and FileAccess.file_exists(imp_dest.path_join(".phirc"))
		and FileAccess.file_exists(imp_dest.path_join(".phidomain"))
		and imp_scan.size() == 1
		and int(imp_again["skipped"]) == 1)
	for imp_path in [imp_src.path_join(".phirc"),
			imp_src.path_join(".phidomain"),
			imp_dest.path_join(".phirc"),
			imp_dest.path_join(".phidomain"),
			imp_dest.path_join("visible.txt")]:
		DirAccess.remove_absolute(imp_path)
	for imp_dir in [imp_src, imp_base.path_join("src"), imp_dest,
			imp_dest_root, imp_base]:
		DirAccess.remove_absolute(imp_dir)
	_show_connect_dialog(-1)
	check.call("connect dialog", _connect_panel.visible and _id_edit.text == ""
		and _char_option.get_item_text(0) == "（手入力）")
	_connect_panel.visible = false
	_show_register_dialog()
	check.call("register dialog", _register_panel.visible
		and _register_world_select.item_count >= 1
		and _register_help.text == REGISTER_HELP_NAME)
	_register_panel.visible = false
	check.call("config beside app", _global_path(_config_file_path).get_base_dir() == _app_dir()
		or _config_file_path == "user://phia.ini")
	check.call("paths text", _paths_text().contains("設定ファイル:")
		and _paths_text().contains("グラフィックス:"))
	check.call("graphics status", _graphics_status().contains("キャラグラ:"))
	check.call("graphics candidates", _graphics_candidates().size() > 0)
	# Appraisal capture + bubble.
	_self_name = "Guest"
	_sync_appraisal_context()
	_feed_v012_server_line("  Name  : Test Sword   Wp  : 10", "  Name  : Test Sword   Wp  : 10")
	_feed_v012_server_line("  Type  : sword", "  Type  : sword")
	_feed_v012_server_line(" Effect : none", " Effect : none")
	_feed_v012_server_line("done", "done")
	check.call("appraisal capture", _appr_item.entries_sorted().size() >= 1)
	_feed_v012_server_line("Guest > hello", "Guest > hello")
	var rb := {"walls": {5: true, 6: true}, "min_x": 5, "min_y": 0}
	var rc1 := _roof_color_index(rb)
	_origin += Vector2i(1, 0)
	var rb2 := {"walls": {4: true, 5: true}, "min_x": 4, "min_y": 0}
	var rc2 := _roof_color_index(rb2)
	_origin -= Vector2i(1, 0)
	_generic_panel.visible = false
	_on_edit_event("single")
	check.call("single edit no sign window", _medit_window == null or not _medit_window.visible)
	_on_edit_event("multi")
	check.call("multi edit opens sign window", _medit_window != null and _medit_window.visible)
	_on_edit_event("end")
	check.call("end edit closes sign window", not _medit_window.visible)
	var plates_before := _name_plates.size()
	_actor_label(Node3D.new(), {"name": _self_name})
	check.call("self no constant name plate", _name_plates.size() == plates_before)
	_actor_label(Node3D.new(), {"name": "Other"})
	check.call("other name plate shown", _name_plates.size() == plates_before + 1)
	_actor_label(Node3D.new(), {"name": "/*太陽神ラー*/"})
	check.call("hidden tag name no plate", _name_plates.size() == plates_before + 1)
	_actor_label(Node3D.new(), {"name": "ラー/*太陽神*/"})
	check.call("hidden tag stripped from plate", _name_plates.size() == plates_before + 2
		and String(_name_plates[_name_plates.size() - 1].get("text", "")) == "ラー")
	check.call("hidden tag hover empty", _hover_text_for("/*太陽神ラー*/") == "")
	_pets["Other"] = {"type": "bird", "name": "Piyo", "active": true}
	_jobs_by_chr["Other"] = {"job": "魔法使い", "sex": "女性"}
	check.call("hover text NeoPHI lines", _hover_text_for("Other") == "Other\nPiyo (鳥)\n魔法使い 女性")
	_self_job = "剣士"
	_self_sex = "男性"
	check.call("hover text self no world", _hover_text_for(_self_name) == _self_name + "\n剣士 男性")
	_pets.erase("Other")
	_jobs_by_chr.erase("Other")
	_door_metal_cache.clear()
	check.call("iron door material stable", _resolve_door_metal(3, 3, 8, 0)
		and _resolve_door_metal(3, 3, 4, 4)
		and not _resolve_door_metal(4, 3, 0, 8)
		and not _resolve_door_metal(3, 3, 0, 8)
		and _resolve_door_metal(3, 3, 8, 0))
	_door_metal_cache.clear()
	check.call("gate is magic circle", String((_object_table.get("entries", {}) as Dictionary).get("bm_gate", {}).get("part", "")) == "magic_circle")
	check.call("t_gate is portal bowl", _object_entry("t_gate", "F").get("part", "") == "portal_bowl")
	check.call("barrier not stairs", int(_BYTE_TO_CHIP_ID.get(0x21, -1)) == 0 and int(_BYTE_TO_CHIP_ID.get(0x2E, -1)) == 0)
	check.call("roof color stable %d=%d" % [rc1, rc2], rc1 == rc2)
	check.call("speech bubble", _bubbles.has("Guest")
		and (_bubbles["Guest"]["panel"] as PanelContainer).visible)
	# Log follow: stop OFF keeps scroll_following and pins next frame.
	_log_scroll = true
	_log_label.scroll_following = true
	for i in 40:
		_log_message("log", "scroll test %d" % i)
	check.call("log follow pending p=%s f=%s s=%s" % [_pin_bottom_pending, _log_label.scroll_following, _log_scroll], _log_label.scroll_following)
	_process(0.016)
	await get_tree().process_frame
	await get_tree().process_frame
	var lbar := _log_label.get_v_scroll_bar()
	check.call("log scrolled to bottom %s/%s" % [lbar.value, lbar.max_value - lbar.page],
		lbar.value >= lbar.max_value - lbar.page - 2.0)
	# Recorded BGM only (2026-12-23 user decision): no realtime
	# MIDI synthesis.  A generated 8-second WAV stands in for the
	# bundled Ogg recordings; a .mid request must be refused when
	# no recorded twin exists, and playback position must track
	# the wall clock through fast-movement main-thread bursts.
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	var pcm := PackedByteArray()
	pcm.resize(22050 * 40 * 2)
	for i in 22050 * 40:
		var v := int(sin(TAU * 440.0 * float(i) / 22050.0) * 8000.0)
		pcm.encode_s16(i * 2, v)
	wav.data = pcm
	wav.save_to_wav(ProjectSettings.globalize_path("user://phia_test_bgm.wav"))
	var bgm_ok := _play_bgm_path(ProjectSettings.globalize_path("user://phia_test_bgm.wav"))
	await get_tree().create_timer(0.5).timeout
	check.call("recorded bgm plays", bgm_ok and _bgm_player != null
		and _bgm_player.playing and _bgm_player.stream is AudioStreamWAV)
	check.call("recorded bgm loops", _bgm_player != null
		and (_bgm_player.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD)
	check.call("audio output buffer widened",
		int(ProjectSettings.get_setting("audio/driver/output_latency", 15)) >= 50)
	var t0 := Time.get_ticks_msec()
	var pos0 := _bgm_player.get_playback_position() if _bgm_player != null else 0.0
	for i in 20:
		# ~45ms main-thread bursts (high-speed movement rebuilds)
		# plus one 250ms stall: the recorded stream is fed by the
		# audio server, so tempo cannot bunch or stretch.
		var busy_until := Time.get_ticks_usec() + (250000 if i == 10 else 45000)
		while Time.get_ticks_usec() < busy_until:
			pass
		await get_tree().process_frame
	var wall := float(Time.get_ticks_msec() - t0) / 1000.0
	var pos_delta := (_bgm_player.get_playback_position() - pos0) if _bgm_player != null else 0.0
	print("PHIA bgm load test: wall=", wall, " pos0=", pos0, " pos1=", _bgm_player.get_playback_position(), " len=", _bgm_player.stream.get_length(), " pos_delta=", pos_delta, " driver=", AudioServer.get_driver_name())
	# Headless dummy / ALSA-null devices do not consume samples
	# in real time, so exact wall tracking cannot be measured
	# here; on a real device it must track.  Either way the
	# stream must keep playing through the bursts (checked
	# next) and its position must have moved.
	var driver := AudioServer.get_driver_name()
	check.call("bgm position tracks wall under load",
		wall > 0.5 and (driver in ["Dummy", "ALSA"]
			or absf(pos_delta - wall) <= wall * 0.15 + 0.12))
	check.call("bgm still playing under load", _bgm_player != null and _bgm_player.playing)
	var mid_refused := not _play_bgm_path(ProjectSettings.globalize_path("user://phia_no_such_track.mid"))
	check.call("midi not played realtime", mid_refused)
	# NeoPHI BGM gate: suspended while connecting / settling.
	var saved_online := _online
	var saved_connecting := _connecting
	_online = true
	_connecting = true
	check.call("bgm gate connecting", _bgm_suspended())
	_connecting = false
	_bgm_busy_until = Time.get_ticks_msec() + BGM_SETTLE_MSEC
	check.call("bgm gate settling", _bgm_suspended())
	_bgm_busy_until = 0
	check.call("bgm gate open", not _bgm_suspended())
	# Missing BGM: one scan/log, then cached; root lists must not
	# grow per lookup (2026-12-25 freeze).
	var roots_before := _asset_bases().size()
	var log_before := _log_entries.size()
	var saved_bgm_enabled := _bgm_enabled
	_bgm_enabled = true
	_play_bgm_named("phia_no_such_track_20261225.mp3")
	_play_bgm_named("phia_no_such_track_20261225.mp3")
	_play_bgm_named("phia_no_such_track_20261225.mp3")
	check.call("missing bgm logged once",
		_log_entries.size() == log_before + 1
		and _bgm_missing == "phia_no_such_track_20261225.mp3")
	check.call("sound roots do not grow",
		_asset_bases().size() == roots_before)
	_bgm_missing = ""
	_bgm_enabled = saved_bgm_enabled
	# Gate-freeze regressions (2026-12-25): log appends batch
	# to one flush, tab save is dirty-flagged not per event,
	# graphic lookup goes through the shared filename index.
	_log_pending_bbcode = ""
	_log_message("system", "phia gate freeze probe")
	check.call("log append batched", _log_pending_bbcode.contains("phia gate freeze probe"))
	_flush_log_buffer()
	check.call("log buffer flushed", _log_pending_bbcode == "")
	_tab_save_dirty = false
	if not _tabs.is_empty():
		_on_tab_net_event({"type": "message", "text": "phia gate freeze probe"}, int((_tabs[_active_tab] as Dictionary)["id"]))
	check.call("tab save coalesced", _tabs.is_empty() or _tab_save_dirty)
	_graphic_index_build()
	check.call("graphic index built", _no_graphics or not _graphic_index.is_empty())
	_pending_map = {"type": "map", "w": 1, "h": 1, "cells": [{"chip": 0x20, "attr": 0}], "chars": []}
	check.call("pending map coalesces", not _pending_map.is_empty())
	_pending_map = {}
	_online = saved_online
	_connecting = saved_connecting
	var job_ev := PhiNet._parse_ex_job('#ex-job self "剣士" "男性"')
	check.call("ex-job self parse", String(job_ev.get("type", "")) == "jobSelf"
		and String(job_ev.get("job", "")) == "剣士"
		and String(job_ev.get("sex", "")) == "男性")
	var job_chr := PhiNet._parse_ex_job('#ex-job chr "KURO" "魔法使い" "女性"')
	check.call("ex-job chr parse", String(job_chr.get("chr", "")) == "KURO"
		and String(job_chr.get("job", "")) == "魔法使い")
	var mag_net := PhiNet.new()
	mag_net._parse_ex_obj("#ex-obj S 64 64 16 Blue dragon")
	mag_net._parse_ex_obj("#ex-obj S 24 24 00 Baby rat")
	var mag_chara := {"name": "Blue dragon", "gra": "NK"}
	mag_net._note_char(mag_chara)
	check.call("ex-obj S parse and attach",
		mag_chara.get("magnify") != null
		and int((mag_chara["magnify"] as Dictionary).get("w", 0)) == 64
		and int((mag_chara["magnify"] as Dictionary).get("z", 0)) == 16)
	var mag_plain := {"name": "Blue dragon statue", "gra": "NK"}
	mag_net._note_char(mag_plain)
	check.call("ex-obj S exact name only",
		mag_plain.get("magnify") == null)
	check.call("ex-obj S scale debu 64",
		_magnify_scale({"w": 64, "h": 64, "z": 16}, true)
		== Vector3(2, 2, 2))
	check.call("ex-obj S scale small 24",
		_magnify_scale({"w": 24, "h": 24, "z": 0}, false)
		== Vector3(1.5, 0.75, 1.5))
	check.call("ex-obj S lift",
		absf(_magnify_lift({"w": 64, "h": 64, "z": 16})
			- (16.0 - 32.0 / 6.0) * 0.036) < 0.0001)
	# Spirit statue (obje ED, phi.bb "#ex-obj S 64 64 00
	# 精霊の像"): Japanese name must attach and the built
	# object root must actually scale 2x.  The table must
	# also survive a transfer (phi.bb is login-only; the
	# arrival batch sends phi.inf alone), which is why
	# _complete_transfer no longer clears it.
	var mag_jp := PhiNet.new()
	mag_jp._parse_ex_obj("#ex-obj S 64 64 00 精霊の像")
	var mag_statue := {"name": "精霊の像", "gra": "obje"}
	mag_jp._note_char(mag_statue)
	check.call("ex-obj S japanese name attaches",
		mag_statue.get("magnify") != null
		and int((mag_statue["magnify"] as Dictionary).get("w", 0)) == 64)
	var statue_before := get_child_count()
	_build_object({"x": 0, "y": 0, "graphic": "obje", "dir": "ED",
		"default": 0x80, "name": "精霊の像",
		"magnify": mag_statue.get("magnify")})
	var statue_root := get_child(get_child_count() - 1) as Node3D
	check.call("spirit statue magnified 2x",
		get_child_count() == statue_before + 1
		and statue_root.scale.is_equal_approx(Vector3(2, 2, 2)))
	statue_root.free()
	check.call("obje spirit statue part",
		String(_object_entry("obje", "R").get("part", "")) == "inflate_row")
	# Pack priority matches NeoPHI: obje.bmp differs between
	# chara_tofup (spirit statue) and chara_guran (red circle
	# sheet); the tofup picture must win (2026-12-26 report).
	check.call("pack priority order",
		_pack_priority("chara_tofup") < _pack_priority("chara_guran")
		and _pack_priority("chara_typecall") < _pack_priority("chara_guran")
		and _pack_priority("chip_tofup") < _pack_priority("chip_ryur"))
	var obje_path := _find_graphic("obje")
	check.call("obje resolves to tofup pack",
		_no_graphics or obje_path == ""
		or obje_path.to_lower().contains("chara_tofup"))
	# Large side-motion sheets keep the single solid.
	var wing_path := _find_graphic("LANU_eagle")
	var oyaji_path := _find_graphic("LANU_Oyaji")
	check.call("side frame diff gates wing flap",
		_no_graphics or wing_path == "" or oyaji_path == ""
		or (_side_frame_diff(Image.load_from_file(wing_path), true) > 0.42
			and _side_frame_diff(Image.load_from_file(oyaji_path), true) <= 0.42))
	check.call("bgm deactivate default", not _bgm_deactivate)
	var tw_theme := _tool_window_theme()
	check.call("tool window single frame", tw_theme.get_constant("title_height", "Window") == 0
		and tw_theme.get_stylebox("embedded_border", "Window") != null)
	# Shortcut dialog matches NeoPHI (F1-F7 + fix check, F8-F12 +
	# list strings, Alt+G) and carries no move-repeat setting;
	# that lives in the font/icon size dialog only.
	_show_shortcut_config()
	var sc_texts: Array = []
	var stack: Array = [_generic_box]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Label:
			sc_texts.append((node as Label).text)
		if node is CheckBox:
			sc_texts.append((node as CheckBox).text)
		for child in node.get_children():
			stack.append(child)
	var sc_joined := "\n".join(sc_texts)
	check.call("about text NeoPHI form",
		PhiVersion.about_text().contains("バージョン " + VERSION)
		and PhiVersion.about_text().contains("作者 Master NEO")
		and PhiVersion.about_text().contains("Godot "))
	check.call("update check tag fallback",
		PhiaFeatures.parse_latest_tag(
			'[{"name":"v0.1.9"},{"name":"v0.2.0"},{"name":"test"}]')
			== "v0.2.0"
		and PhiaFeatures.version_is_newer("v0.2.0", VERSION)
		and not PhiaFeatures.version_is_newer("v" + VERSION, VERSION))
	check.call("shortcut dialog NeoPHI contents",
		sc_joined.contains("Alt+G") and sc_joined.contains("リスト")
		and sc_joined.contains("魔法名で送る")
		and not sc_joined.contains("リピート"))
	_generic_panel.visible = false
	# 3D confirmation previews build real parts.
	var chip_preview := _build_chip_preview("Base")
	var chip_root: Node3D = chip_preview.get("root")
	check.call("chip viewer 3D parts", chip_root != null
		and chip_root.get_child_count() > 32)
	# Non-base sheets follow their own chips (2026-12-23 reports:
	# 2syoku is black-and-white, cyber is a cyber-space panel
	# sheet, and in general non-base sheets were not replacements
	# of the original chips).
	var mono_pal := _sample_palette("2syoku")
	var mono_prof := _profile_of(mono_pal)
	_ctx_profile = mono_prof
	var mono_col := _adapt_color(Color(0.60, 0.34, 0.24))
	_ctx_profile = {}
	check.call("2syoku mono profile", mono_pal.is_empty()
		or (bool(mono_prof.get("mono", false))
			and absf(mono_col.r - mono_col.g) < 0.01
			and absf(mono_col.g - mono_col.b) < 0.01))
	var cyber_pal := _sample_palette("cyber")
	var cyber_prof := _profile_of(cyber_pal)
	check.call("cyber panel profile", cyber_pal.is_empty()
		or bool(cyber_prof.get("panel", false)))
	check.call("per-chip variants viewed", String((CHIP_VARIANTS["mansion"] as Dictionary)[1]) == "bed"
		and String((CHIP_VARIANTS["stairs_heaven"] as Dictionary)[14]) == "crystal"
		and String((CHIP_VARIANTS["kaitei"] as Dictionary)[13]) == "coral")
	check.call("all sheet chips sampled", mono_pal.is_empty()
		or (mono_pal.has("sheet0") and mono_pal.has("sheet31")
			and mono_pal.has("_sheet")))
	if chip_root != null:
		chip_root.free()
	var chara_names := _scan_chara_graphics()
	if not chara_names.is_empty():
		var chara_preview := _build_chara_preview(
			String((chara_names[0] as Array)[0]))
		var chara_root: Node3D = chara_preview.get("root")
		check.call("chara viewer 3D inflated", chara_root != null
			and (chara_preview.get("frames", []) as Array).size() == 8)
		if chara_root != null:
			chara_root.free()
	_stop_bgm()
	# Window-opening smoke (offline-safe).
	_show_priv_window()
	_show_master_magic()
	_on_edit_event("multi")
	_on_edit_event("end")
	_show_appraisal("item")
	_show_automap_list()
	_show_image_list()
	_show_sound_test_window()
	_show_chara_viewer()
	_show_unew()
	_generic_panel.visible = false
	_show_list_overlay(["1: one", "2: two"])
	_bubbles.erase("Guest")
	_maybe_bubble("DM > Guestは High Soldier's Crestを装備した。")
	check.call("equip line no bubble", not _bubbles.has("Guest"))
	_maybe_bubble("DM > Guest は KURO を Mad soldier swordで攻撃した。[106 hp]")
	check.call("attack DM line no bubble", not _bubbles.has("Guest"))
	var atk: Variant = PhiCombatFx.parse_attack(
		"DM > Mad soldier は KURO を swordで攻撃した。[106 hp]")
	check.call("combat attack parse", atk != null
		and String(atk["attacker"]) == "Mad soldier"
		and String(atk["target"]) == "KURO")
	_maybe_bubble("DM > Guest「ようこそ」")
	check.call("dialogue bubble", _bubbles.has("Guest"))
	_bubbles.erase("Guest")
	_maybe_bubble("Guest > hello")
	check.call("talk bubble again", _bubbles.has("Guest"))
	_show_bubble("Guest", "second line")
	_show_bubble("Guest", "third line")
	check.call("bubbles stack like NeoPHI",
		(_bubbles["Guest"]["stack"] as Array).size() == 3)
	_show_bubble("Guest", "third line")
	check.call("same bubble text refreshes only",
		(_bubbles["Guest"]["stack"] as Array).size() == 3)
	_show_bubble("Guest", "fourth line")
	_show_bubble("Guest", "fifth line")
	check.call("bubble stack max 4",
		(_bubbles["Guest"]["stack"] as Array).size() == 4)
	_maybe_bubble("DM > 緑川 > ようこそ")
	check.call("unnamed object npc bubble", _bubbles.has("緑川"))
	_maybe_bubble("コック > いらっしゃい")
	check.call("object speech bubble", _bubbles.has("コック"))
	_bubbles.erase("コック")
	_maybe_bubble("看板 > ALBA ROSE は Elisa の力を見定めた。")
	check.call("signboard no bubble", not _bubbles.has("看板"))
	var board_cells_before := _board_cells.duplicate()
	var player_cell_before := _player_cell
	var player_dir_before := _player_dir
	_player_cell = Vector2i(5, 5)
	_player_dir = "S"
	_board_cells = {"%d,%d" % [_origin.x + 5, _origin.y + 6]: true}
	_bubbles.erase("緑川")
	_maybe_bubble("DM > 緑川 > ようこそ")
	check.call("faced signboard no bubble", not _bubbles.has("緑川"))
	var bubbles_before_board := _bubbles.size()
	_maybe_bubble("1) [ 5] ALBA ROSE       (Sun Jul  6 20:13) DM > ALBA ROSE は Elisa の力を見定めた.")
	check.call("board list line no bubble",
		_bubbles.size() == bubbles_before_board)
	_maybe_bubble("[ 5] ALBA ROSE       (Sun Jul  6 20:13) DM > ALBA ROSE は Elisa の力を見定めた.")
	check.call("board list rphiwin no bubble",
		PhiBubbles.bubble_from_object_speech_line(
			"[ 5] ALBA ROSE (Sun Jul  6 20:13) DM > text") == null)
	check.call("board search line no bubble",
		PhiBubbles.bubble_from_object_speech_line(
			" [ +3W,+3N] ALBA ROSE (Sun Jul  6 20:13) DM > text") == null)
	check.call("object speech still bubbles",
		PhiBubbles.bubble_from_object_speech_line("コック > いらっしゃい") != null)
	_in_more = true
	_bubbles.erase("緑川")
	_maybe_bubble("DM > 緑川 > ようこそ")
	check.call("more block no bubble", not _bubbles.has("緑川"))
	_in_more = false
	_board_cells = board_cells_before
	_player_cell = player_cell_before
	_player_dir = player_dir_before
	_apply_pet({"self": true, "pet_type": "bird", "name": "こんぶ", "mp": 100, "st": 100, "mpMax": 100, "stMax": 100, "active": true})
	check.call("pet mp/st kept", int(_self_pet.get("mp", 0)) == 100 and int(_self_pet.get("st", 0)) == 100)
	_online = false
	_clear_transient_overlays()
	check.call("disconnect clears bubbles/plates", _bubbles.is_empty() and _name_plates.is_empty())
	_show_list_overlay(["[ 1] /*CW*/High Soldier's Crest"])
	check.call("list tags hidden", _list_box.get_item_text(0).contains("High") and not _list_box.get_item_text(0).contains("/*"))
	check.call("list overlay", _list_active and _list_panel.visible and _list_box is ItemList and _list_box.item_count == 1 and _list_header.text == "リスト")
	_close_list()
	_write_log_file(ProjectSettings.globalize_path("user://logs/phia_test.html"), true)
	check.call("log file written", FileAccess.file_exists("user://logs/phia_test.html"))
	_choose_config_load()
	await get_tree().process_frame
	check.call("file dialog opens", _file_dialog != null and _file_dialog.visible)
	_file_dialog.hide()
	# v0.1.7 NeoPHI parity checks.
	check.call("no command search action", not _action_defs().has("PaletteSearch"))
	_users = [{"name": "Guest", "no": 1}]
	check.call("log classify talk", String(_classify_server_line("Guest > hi")["channel"]) == "talk")
	check.call("log classify priv", String(_classify_server_line("[Guest] > hi")["channel"]) == "priv")
	check.call("log classify dm", String(_classify_server_line("DM > hello")["channel"]) == "log")
	check.call("log prefixes", _log_prefix("talk") == "[発言] " and _log_prefix("priv") == "[priv] " and _log_prefix("system") == "[お知らせ] " and _log_prefix("log") == "")
	var before_entries := _log_entries.size()
	_send_command("go S")
	check.call("no movement echo", _log_entries.size() == before_entries)
	_menu_font_size = 26
	_apply_chrome_size()
	check.call("menu font applies", _menu_buttons.size() > 0 and (_menu_buttons[0] as Button).get_theme_font_size("font_size") == 26)
	_menu_font_size = 20
	_apply_chrome_size()
	_layout_neophi_chrome()
	check.call("automap top right avoids log", _automap_panel != null
		and _automap_panel.position.y < 200.0
		and not Rect2(_automap_panel.position, _automap_panel.size).intersects(
			Rect2(_log_panel.position, _log_panel.size)))
	var pallet_btn := _toolbar_buttons[0] as Button
	var pallet_bg := pallet_btn.get_theme_stylebox("normal") as StyleBoxFlat
	check.call("pallet button dark", pallet_bg != null and pallet_bg.bg_color.r < 0.3)
	check.call("pallet button size", pallet_btn.custom_minimum_size.x >= 28.0)
	_chrome_visible = false
	_refresh_connection_chrome()
	var missing_icons: Array = []
	for popup_v in _menu_popups:
		var pp := popup_v as PopupMenu
		for i in pp.item_count:
			if not pp.is_item_separator(i) and pp.get_item_icon(i) == null:
				missing_icons.append(pp.get_item_text(i))
	check.call("all menu items have icons " + str(missing_icons), missing_icons.is_empty())
	check.call("title keeps menu", _menu_bar_panel.visible
		and _menu_bar_panel.get_index() > _title_overlay.get_index())
	_layout_title_overlay()
	check.call("title logo full bleed", _title_logo != null
		and _title_logo.offset_left == 0.0 and _title_logo.offset_right == 0.0
		and _title_logo.offset_bottom <= 0.0
		and _title_logo.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED
		and _title_logo.offset_top >= _menu_bar_panel.position.y + _menu_bar_panel.size.y - 1.0)
	var plates_offline := _name_plates.size()
	_actor_label(Node3D.new(), {"name": "Master"})
	_show_bubble("Master", "hello")
	check.call("no plates/bubbles on title", _name_plates.size() == plates_offline
		and not _bubbles.has("Master"))
	check.call("disconnect title state", not _chrome_visible and not _title_overlay.visible
		and _log_panel.visible and _chat_panel.visible
		and _toolbar_panel.visible and _talk_button.visible
		and _status_view.visible and not _compass_view.visible
		and not _automap_panel.visible
		and _log_panel.get_index() > _title_overlay.get_index()
		and _chat_panel.get_index() > _title_overlay.get_index())
	_chrome_visible = true
	_refresh_connection_chrome()
	_automap_size_px = 384
	_layout_neophi_chrome()
	check.call("automap frame size", _automap_panel != null and absf(_automap_panel.size.x - 384.0) < 2.0)
	_automap_size_px = 256
	_layout_neophi_chrome()
	_master_always = false
	_current_exp = 0
	_update_master_magic_visibility()
	check.call("master hidden", _master_menu_button != null and not _master_menu_button.visible)
	_current_exp = 99999999
	_update_master_magic_visibility()
	check.call("master shown for master", _master_menu_button.visible)
	_current_exp = 0
	_shadow_enabled = false
	_apply_shadow()
	check.call("shadow off keeps brightness path", _sun == null \
		or (_sun.shadow_enabled and _sun.shadow_opacity == 0.0))
	_shadow_enabled = true
	_apply_shadow()
	check.call("shadow on", _sun == null or _fast_mode \
		or (_sun.shadow_enabled and _sun.shadow_opacity == 1.0))
	# Eagle Eye: separate top-down window, main board untouched.
	var eagle_cells: Array = []
	for i in 11 * 7:
		eagle_cells.append({"chip": 0x20, "attr": 0x58 if i == 38 else 0})
	var map_w_before := _map_w
	_apply_eagle({"w": 11, "h": 7, "cells": eagle_cells,
		"self": {"x": 5, "y": 3}})
	check.call("eagle window top-down separate", _eagle_window != null \
		and _eagle_window.visible and _map_w == map_w_before \
		and _eagle_window._dim == 11)
	if _eagle_window != null:
		_eagle_window.hide()
	# Roof inference: a plaza/street floor pocket enclosed by
	# house walls with many doors is outdoors, never roofed; a
	# small room with one door is roofable (2026-12-23 report).
	var saved_w := _map_w
	var saved_h := _map_h
	var saved_parts := _part_grid.duplicate()
	var saved_opts := _chip_opts_grid.duplicate()
	_map_w = 15
	_map_h = 11
	_part_grid.clear()
	_chip_opts_grid.clear()
	for i in 15 * 11:
		_part_grid.append("cobble")
		_chip_opts_grid.append({})
	# Plaza: floor_stone 7x5 ringed by walls with 4 doors.
	for yy in range(2, 9):
		for xx in range(2, 11):
			_part_grid[yy * 15 + xx] = "wall"
	for yy in range(3, 8):
		for xx in range(3, 10):
			_part_grid[yy * 15 + xx] = "floor_stone"
	_part_grid[2 * 15 + 4] = "door"
	_part_grid[2 * 15 + 8] = "door"
	_part_grid[8 * 15 + 4] = "door"
	_part_grid[8 * 15 + 8] = "door"
	# Small room east: 3x3 wood floor, one door.
	for yy in range(3, 8):
		for xx in range(11, 15):
			_part_grid[yy * 15 + xx] = "wall"
	for yy in range(4, 7):
		for xx in range(12, 14):
			_part_grid[yy * 15 + xx] = "wood_floor"
	_part_grid[3 * 15 + 12] = "door"
	_detect_buildings()
	var plaza_roofed := false
	var room_roofed := false
	for b_v in _buildings:
		var rf: Dictionary = (b_v as Dictionary).get("roofable", {})
		if rf.has(5 * 15 + 6):
			plaza_roofed = true
		if rf.has(5 * 15 + 12):
			room_roofed = true
	_layout_neophi_chrome()
	_show_about()
	var vp_size := Vector2i(get_viewport().get_visible_rect().size)
	check.call("about dialog centred inside",
		_about_dialog != null and _about_dialog.visible \
			and _about_dialog.position.x >= 0 and _about_dialog.position.y >= 0 \
			and _about_dialog.position.x + _about_dialog.size.x <= vp_size.x \
			and _about_dialog.position.y + _about_dialog.size.y <= vp_size.y)
	if _about_dialog != null:
		_about_dialog.hide()
	check.call("compass fits bottom-right",
		_compass_view == null or (_compass_view.custom_minimum_size == _compass_view.size \
			and _compass_view.position.x + _compass_view.size.x \
				<= _map_area_rect().position.x + _map_area_rect().size.x - 7.0))
	check.call("roof not over plaza, room roofable",
		not plaza_roofed and room_roofed)
	_map_w = saved_w
	_map_h = saved_h
	_part_grid = saved_parts
	_chip_opts_grid = saved_opts
	_detect_buildings()
	_dist_target = 24.0
	_yaw_target = 90.0
	_reset_camera()
	check.call("camera reset keeps zoom", _dist_target == 24.0 and _yaw_target == 0.0)
	# NeoPHI map zoom: 21x15 -> 11x11 grows a step (cells double,
	# board does not merely shrink); back to 21x15 shrinks at once.
	var zoom_area := Vector2(1268, 850)
	_map_zoom_mode = 0
	_camera_zoom_factor = 1.0
	_map_zoom = 4
	_update_map_zoom(Vector2i(21, 15), zoom_area)
	check.call("map zoom 21x15 fit", _map_zoom == 1 and absf(_dist_target - 24.0) < 0.01)
	_request_map_zoom_growth()
	_update_map_zoom(Vector2i(11, 11), zoom_area)
	check.call("map zoom 11x11 grows", _map_zoom == 2 and absf(_dist_target - 12.0) < 0.01)
	_request_map_zoom_growth()
	_update_map_zoom(Vector2i(7, 7), zoom_area)
	check.call("map zoom 7x7 grows", _map_zoom == 3 and absf(_dist_target - 8.0) < 0.01)
	_update_map_zoom(Vector2i(21, 15), zoom_area)
	check.call("map zoom back shrinks", _map_zoom == 1 and absf(_dist_target - 24.0) < 0.01)
	_map_zoom_mode = 1
	_map_zoom_fixed = 3
	_update_map_zoom(Vector2i(21, 15), zoom_area)
	check.call("map zoom fixed", _map_zoom == 3 and absf(_dist_target - 8.0) < 0.01)
	# Mode switching both ways (2026-12-24 user instruction):
	# fixed -> fit re-fits, fit -> fixed pins, and back again.
	_map_zoom_mode = 0
	_apply_map_size_setting(Vector2i(21, 15), zoom_area)
	var switch_fit := _map_zoom == 1
	_map_zoom_mode = 1
	_map_zoom_fixed = 2
	_apply_map_size_setting(Vector2i(21, 15), zoom_area)
	var switch_fixed := _map_zoom == 2
	_map_zoom_mode = 0
	_apply_map_size_setting(Vector2i(21, 15), zoom_area * 2.0)
	var switch_fit_big := _map_zoom == 3
	_map_zoom_mode = 1
	_map_zoom_fixed = 1
	_apply_map_size_setting(Vector2i(21, 15), zoom_area * 2.0)
	var switch_fixed_big := _map_zoom == 1
	_map_zoom_mode = 0
	_apply_map_size_setting(Vector2i(21, 15), zoom_area * 2.0)
	_request_map_zoom_growth()
	_update_map_zoom(Vector2i(21, 15), zoom_area * 2.0)
	check.call("map zoom mode switching", switch_fit and switch_fixed
		and switch_fit_big and switch_fixed_big and _map_zoom == 3)
	# Fixed magnification: enlarging the window keeping its
	# aspect doubles the content scale (visible rect stays
	# 1280x1024), so distance must double with it; widening
	# or heightening alone expands the rect at scale 1.
	check.call("fit zoom grows with window",
		_map_zoom_fit_window(Vector2i(21, 15), zoom_area, 1.0) == 1
		and _map_zoom_fit_window(Vector2i(21, 15), zoom_area, 2.0) == 3
		and _map_zoom_fit_window(Vector2i(11, 11), zoom_area, 2.0) >= 3
		and absf(_zoom_distance(3.0, 2.0, 1.0) - 16.0) < 0.01)
	check.call("fixed zoom resize invariant",
		absf(_content_scale_for(Vector2i(2560, 2048)) - 2.0) < 0.01
		and absf(_content_scale_for(Vector2i(2560, 1024)) - 1.0) < 0.01
		and absf(_content_scale_for(Vector2i(1280, 2048)) - 1.0) < 0.01
		and absf(_zoom_distance(3.0, 2.0, 1.0)
			- 2.0 * _zoom_distance(3.0, 1.0, 1.0)) < 0.01
		and absf(_zoom_distance(1.0, 1.0, 1.0) - 24.0) < 0.01)
	var cube := PackedVector3Array([
		Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0),
		Vector3(0, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0),
		Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(1, 1, 1),
		Vector3(1, 0, 0), Vector3(1, 1, 1), Vector3(1, 1, 0)])
	var sm := _smooth_voxel_arrays(cube)
	var sm_verts: PackedVector3Array = sm["verts"]
	var sm_normals: PackedVector3Array = sm["normals"]
	var enh_root := Node3D.new()
	add_child(enh_root)
	var enh_before := _walk_actors.size()
	var enh_ok := _build_voxel_actor(enh_root, {"graphic": "LANU_Oyaji",
			"name": "", "dir": "S", "debu": false})
	var enh_entry: Dictionary = _walk_actors[_walk_actors.size() - 1] \
			if _walk_actors.size() > enh_before else {}
	if _walk_actors.size() > enh_before:
		_walk_actors.remove_at(_walk_actors.size() - 1)
	check.call("enhanced chara all live", enh_ok
		and enh_root.get_child_count() >= 3
		and ((enh_root.get_child(0) as Node3D).get_child(0) as MeshInstance3D).material_override \
			is ShaderMaterial
		and bool(enh_entry.get("bob", false)))
	enh_root.free()
	var sm_max_x := -INF
	var sm_smooth_n := false
	for vi in sm_verts.size():
		sm_max_x = maxf(sm_max_x, sm_verts[vi].x)
		if absf(sm_normals[vi].x) > 0.2 and sm_normals[vi].z > 0.2:
			sm_smooth_n = true
	check.call("chara dots rounded",
		sm_verts.size() == 48 and sm_max_x < 1.08 and sm_smooth_n)
	# Face/detail sharpness (v0.1.88): two adjacent front
	# (z-planar) quads, red | blue, must emit only the pure
	# sprite colours -- no purple gradient corners -- while
	# the geometry still subdivides/smooths.
	var sharp_verts := PackedVector3Array([
		Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0),
		Vector3(0, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0),
		Vector3(1, 0, 0), Vector3(2, 0, 0), Vector3(2, 1, 0),
		Vector3(1, 0, 0), Vector3(2, 1, 0), Vector3(1, 1, 0)])
	var sharp_normals := PackedVector3Array()
	var sharp_colors := PackedColorArray()
	for si in 12:
		sharp_normals.append(Vector3(0, 0, 1))
		sharp_colors.append(Color(1, 0, 0, 0.12) if si < 6
			else Color(0, 0, 1, 0.12))
	var sm_sharp := _smooth_voxel_arrays(sharp_verts, sharp_normals,
		sharp_colors, true)
	var sm_sharp_colors: PackedColorArray = sm_sharp["colors"]
	var sharp_pure := sm_sharp_colors.size() == 48
	var sharp_has_red := false
	var sharp_has_blue := false
	for sc in sm_sharp_colors:
		if sc.is_equal_approx(Color(1, 0, 0, 0.12)):
			sharp_has_red = true
		elif sc.is_equal_approx(Color(0, 0, 1, 0.12)):
			sharp_has_blue = true
		else:
			sharp_pure = false
	check.call("chara face colours sharp",
		sharp_pure and sharp_has_red and sharp_has_blue)
	# WM gate signboard: graphic signbd has no BMP; the type
	# code 0x81 must make a signboard, never a villager.
	if _object_table.is_empty():
		_object_table = _load_json("res://data/object_parts.json")
	check.call("castle gate not pillar", not (CHIP_VARIANTS2.get("castle", {}) as Dictionary).has(6))
	# Rock shell must be double-sided or a slit / occlusion
	# fade shows the hollow interior (2026-12-25 live report).
	check.call("rock double sided",
		_rock_mat().cull_mode == BaseMaterial3D.CULL_DISABLED)
	check.call("signbd is signboard",
		String(_object_entry("signbd", "F").get("part", "")) == "signboard")
	var sb_before := get_child_count()
	_build_object({"x": 0, "y": 0, "graphic": "no_such_gra_xyz",
		"dir": "F", "default": 0x81, "name": "gate"})
	var sb_root := get_child(get_child_count() - 1) as Node3D
	check.call("missing board graphic not a person",
		get_child_count() == sb_before + 1 and sb_root.get_child_count() >= 2)
	sb_root.free()
	# Unknown named graphic (no BMP): "?" solid for persons and
	# objects, still, never the villager default; an empty
	# graphic keeps the type default (2026-12-25 user request).
	var unk_walk_before := _walk_actors.size()
	var unk_root := Node3D.new()
	add_child(unk_root)
	var unk_ok := _build_voxel_actor(unk_root,
		{"graphic": "no_such_gra_xyz", "name": "Unknown",
			"dir": "S", "default_code": 1})
	check.call("unknown person graphic is question solid",
		unk_ok and bool(unk_root.get_meta("unknown_graphic", false))
		and unk_root.get_child_count() >= 2
		and String((unk_root.get_child(0) as Node).name) == "UnknownQuestion"
		and _walk_actors.size() == unk_walk_before)
	unk_root.free()
	var unk_obj_before := get_child_count()
	_build_object({"x": 0, "y": 0, "graphic": "no_such_gra_xyz",
		"dir": "F", "default": 0x70, "name": "UnknownThing"})
	var unk_obj_root := get_child(get_child_count() - 1) as Node3D
	var unk_obj_body := unk_obj_root.get_child(0) as Node3D \
		if unk_obj_root.get_child_count() > 0 else null
	check.call("unknown object graphic is question solid",
		get_child_count() == unk_obj_before + 1
		and unk_obj_body != null
		and bool(unk_obj_body.get_meta("unknown_graphic", false)))
	unk_obj_root.free()
	var def_root := Node3D.new()
	add_child(def_root)
	var def_ok := _build_voxel_actor(def_root,
		{"graphic": "", "name": "", "dir": "S",
			"default_code": 1, "static": true})
	check.call("empty graphic keeps type default",
		def_ok and not bool(def_root.get_meta("unknown_graphic", false))
		and def_root.get_child_count() >= 1)
	def_root.free()
	# Graphic rule (2026-12-26 user): specified graphic with
	# no BMP = "?", no graphic setting = initial graphic.
	# Whitespace-only counts as no setting; the type table
	# covers 0x70 / 0x75 (skin Chara/Index.txt) too; a table
	# part does not rescue a specified missing BMP.
	var ws_root := Node3D.new()
	add_child(ws_root)
	var ws_ok := _build_voxel_actor(ws_root,
		{"graphic": "   ", "name": "", "dir": "S",
			"default_code": 1, "static": true})
	check.call("whitespace graphic is no setting",
		ws_ok and not bool(ws_root.get_meta("unknown_graphic", false))
		and String(ws_root.get_meta("graphic_used", "")) == "LANU_Oyaji")
	ws_root.free()
	for code_case in [[0x70, "LANU_Oyaji"], [0x75, "Defboardobj"],
			[0x81, "Defboardobj"], [0x82, "Defmagicobj"]]:
		var code_root := Node3D.new()
		add_child(code_root)
		var code_ok := _build_voxel_actor(code_root,
			{"graphic": "", "name": "", "dir": "S",
				"default_code": int(code_case[0]), "static": true})
		var want_gra := String(code_case[1])
		if _find_graphic(want_gra) == "":
			want_gra = "LANU_Oyaji"
		check.call("empty graphic initial by type %02x" % int(code_case[0]),
			code_ok
			and not bool(code_root.get_meta("unknown_graphic", false))
			and String(code_root.get_meta("graphic_used", ""))
				== want_gra)
		code_root.free()
	var td_before := get_child_count()
	_build_object({"x": 0, "y": 0, "graphic": "TrainingDummy",
		"dir": "F", "default": 0x70, "name": "Dummy"})
	var td_root := get_child(get_child_count() - 1) as Node3D
	var td_body := td_root.get_child(0) as Node3D \
		if td_root.get_child_count() > 0 else null
	check.call("specified missing bmp object is question solid",
		get_child_count() == td_before + 1 and td_body != null
		and bool(td_body.get_meta("unknown_graphic", false)))
	td_root.free()
	var eo_before := get_child_count()
	_build_object({"x": 0, "y": 0, "graphic": "",
		"dir": "F", "default": 0x75, "name": ""})
	var eo_root := get_child(get_child_count() - 1) as Node3D
	var eo_body := eo_root.get_child(0) as Node3D \
		if eo_root.get_child_count() > 0 else null
	check.call("empty graphic object keeps initial graphic",
		get_child_count() == eo_before + 1 and eo_body != null
		and not bool(eo_body.get_meta("unknown_graphic", false))
		and String(eo_body.get_meta("graphic_used", ""))
			== ("Defboardobj" if _find_graphic("Defboardobj") != ""
				else "LANU_Oyaji"))
	eo_root.free()
	# WM guest (2026-12-26 live report): no graphic setting
	# arrives as gra="human" with type code 00 (CHRGRA
	# placeholder), and must be the initial character, not
	# "?".  Measured on a local NEO copy with a guest at
	# the spirit statue: "#m57 O C0001:3 3 F Guest ... 70
	# human # 00".  An explicitly set human (code 0x40)
	# with no BMP stays a specified missing graphic.
	if _find_graphic("human") == "":
		var guest_root := Node3D.new()
		add_child(guest_root)
		var guest_ok := _build_voxel_actor(guest_root,
			{"graphic": "human", "name": "Guest", "dir": "S",
				"default_code": 0, "static": true})
		check.call("human placeholder is initial character",
			guest_ok
			and not bool(guest_root.get_meta("unknown_graphic", false))
			and String(guest_root.get_meta("graphic_used", ""))
				== "LANU_Oyaji")
		guest_root.free()
		var setcg_root := Node3D.new()
		add_child(setcg_root)
		var setcg_ok := _build_voxel_actor(setcg_root,
			{"graphic": "human", "name": "Setcg", "dir": "S",
				"default_code": 0x40, "static": true})
		check.call("setcg human missing bmp is question",
			setcg_ok
			and bool(setcg_root.get_meta("unknown_graphic", false)))
		setcg_root.free()
	# kb-set05 B is a notice board (dark board, pale writing),
	# not a safe: the same graphic is guide boards/signposts,
	# and making it a safe turned every board into one
	# (2026-12-25 live report).  L is the Food sign.
	check.call("kb-set05 B is notice board",
		String(_object_entry("kb-set05", "B").get("part", "")) == "notice_board")
	var area_before := _area_name
	_area_name = "Murder Club・支配人室"
	check.call("kb-set05 B safe in manager room",
		_kb_safe_context("kb-set05", "B", ""))
	_area_name = "Murder Club・ロビー"
	check.call("kb-set05 B board in lobby",
		not _kb_safe_context("kb-set05", "B", ""))
	check.call("kb-set05 B safe by name",
		_kb_safe_context("kb-set05", "B", "金庫"))
	check.call("kb-set05 R not safe in manager room",
		not _kb_safe_context("kb-set05", "R", ""))
	_area_name = area_before
	check.call("t_gomi is trash bin",
		String(_object_entry("t_gomi", "B").get("part", "")) == "trash_bin")
	# Mixed sheet t_gate: small = waitress (person),
	# debu = portal bowl (2026-12-26 live report).
	check.call("t_gate small person debu bowl",
		String(_object_entry("t_gate", "R", false).get("part", "")) == "person"
		and String(_object_entry("t_gate", "R", true).get("part", "")) == "portal_bowl")
	check.call("bm_kguk R is trash bin",
		String(_object_entry("bm_kguk", "R").get("part", "")) == "trash_bin")
	check.call("bm_kguk F is red flower pot",
		String(_object_entry("bm_kguk", "F").get("part", "")) == "flowers_pot_red")
	var held_before: Array = _held_moves.duplicate()
	var seq_before := _held_seq_sent
	var started_before := _held_repeat_started
	var last_send_before := _held_last_send
	_held_moves = [{"code": 0, "key": "8", "mods": "none"}]
	_held_seq_sent = true
	_held_repeat_started = true
	_held_map_since_send = false
	_held_last_send = Time.get_ticks_msec() - 100
	var probe_send := _held_last_send
	_repeat_ticks()
	check.call("repeat waits for map response",
		_held_last_send == probe_send)
	_held_moves = held_before
	_held_seq_sent = seq_before
	_held_repeat_started = started_before
	_held_last_send = last_send_before
	_held_map_since_send = false
	check.call("bm_kguk B is tree",
		String(_object_entry("bm_kguk", "B").get("part", "")) == "tree_obj")
	# All-graphic object audit (2026-12-25): every thing sheet
	# in the bundle has an entry; t_* things must not fall into
	# the t_* person pattern (slot machines walked), and
	# row-variant things inflate only their own row.
	check.call("t_slot is machine not person",
		String(_object_entry("t_slot", "F").get("part", "")) == "machine")
	check.call("t_Mtree1 is row inflate",
		String(_object_entry("t_Mtree1", "F").get("part", "")) == "inflate_row")
	check.call("LANU_BookB is book",
		String(_object_entry("LANU_BookB", "F").get("part", "")) == "book_red")
	check.call("LANU_BashaK is carriage",
		String(_object_entry("LANU_BashaK", "F").get("part", "")) == "carriage")
	check.call("bm_ubbn B is lantern L is row inflate",
		String(_object_entry("bm_ubbn", "B").get("part", "")) == "lantern"
		and String(_object_entry("bm_ubbn", "L").get("part", "")) == "inflate_row")
	var row_root := Node3D.new()
	add_child(row_root)
	var row_ok := _build_voxel_actor(row_root, {"graphic": "Pudding",
		"debu": true, "dir": "S", "default_code": 1,
		"static": true, "row": 2, "name": "pudding"})
	check.call("row inflate builds still",
		row_ok and row_root.get_child_count() >= 1)
	row_root.free()
	check.call("obje rows inflate own sheet",
		String(_object_entry("obje", "B").get("part", "")) == "inflate_row"
		and String(_object_entry("obje", "R").get("part", "")) == "inflate_row"
		and String(_object_entry("t_koma", "F").get("part", "")) == "inflate_row"
		and String(_object_entry("t_dwo", "F").get("part", "")) == "inflate_row")
	var walk_before := _walk_actors.size()
	var static_root := Node3D.new()
	add_child(static_root)
	_build_voxel_actor(static_root, {"graphic": "LANU_Oyaji",
		"debu": false, "dir": "S", "default_code": 1,
		"static": true, "name": "thing"})
	check.call("thing object stays still",
		_walk_actors.size() == walk_before)
	static_root.free()
	# Character viewer judges person vs thing by the same table
	# as the real map: things stand still there too (no walk
	# frame pairs), persons keep walking (2026-12-25 report).
	var viewer_walk_before := _walk_actors.size()
	var thing_preview := _build_chara_preview("bm_kguk")
	var thing_root: Node3D = thing_preview.get("root")
	check.call("chara viewer thing stands still",
		thing_root != null
		and (thing_preview.get("frames", []) as Array).is_empty()
		and _walk_actors.size() == viewer_walk_before)
	if thing_root != null:
		thing_root.free()
	var slot_preview := _build_chara_preview("t_slot")
	var slot_root: Node3D = slot_preview.get("root")
	check.call("chara viewer slot machine stands still",
		slot_root != null
		and (slot_preview.get("frames", []) as Array).is_empty()
		and _walk_actors.size() == viewer_walk_before)
	if slot_root != null:
		slot_root.free()
	var person_preview := _build_chara_preview("LANU_Oyaji")
	var person_root: Node3D = person_preview.get("root")
	check.call("chara viewer person still walks",
		person_root != null
		and (person_preview.get("frames", []) as Array).size() == 8
		and _walk_actors.size() == viewer_walk_before)
	if person_root != null:
		person_root.free()
	var basket_preview := _build_chara_preview("LANU_Basket")
	var basket_root: Node3D = basket_preview.get("root")
	check.call("chara viewer basket woman still walks",
		basket_root != null
		and (basket_preview.get("frames", []) as Array).size() == 8)
	if basket_root != null:
		basket_root.free()
	# Side-width thickness (2026-12-25): elb_cat debu is 21px
	# wide from the front but 29-30px from the side, so its
	# solid must be far deeper than the old 19px cap; a human
	# (LANU_Oyaji) measures narrower from the side and comes
	# out a little thinner than the old inferred depth.
	for depth_case in [["elb_cat", 0.85, 1.20],
			["LANU_WolfK", 0.80, 1.20],
			["LANU_Slime", 0.85, 1.20],
			["zbm_miko", 0.38, 0.55],
			["LANU_Oyaji", 0.45, 0.65],
			["bm_uma", 0.65, 1.20]]:
		var dpath := _find_graphic(String(depth_case[0]))
		if dpath == "":
			continue
		var dimg := Image.load_from_file(dpath)
		if dimg == null:
			continue
		var dmesh := _voxel_mesh(dimg, true, 0,
			_voxel_centers(dimg, true), true)
		var dz := dmesh.get_aabb().size.z
		check.call("side width depth %s dz=%.3f" % [depth_case[0], dz],
			dz > float(depth_case[1]) and dz < float(depth_case[2]))
	# Quadruped leg separation (2026-12-25 live report):
	# elb_cat / wolf / horse front leg columns extruded
	# through the whole depth joined front and hind legs
	# into one slab from the side.  The side silhouette
	# below the belly now masks the depth, so the legs
	# separate; humanoids must not be carved.
	for quad_case in [["elb_cat", true], ["LANU_WolfK", true],
			["LANU_HorseK", true], ["bm_uma", true],
			["LANU_Oyaji", false], ["zbm_miko", false],
			["LANU_Slime", false],
			["LANU_TravelerM", false]]:
		var qpath := _find_graphic(String(quad_case[0]))
		if qpath == "":
			continue
		var qimg := Image.load_from_file(qpath)
		if qimg == null:
			continue
		for qframe in 2:
			var qmask := _quadruped_leg_mask(qimg, true, qframe)
			check.call("quadruped mask %s f%d y0=%d" % [
					quad_case[0], qframe,
					int(qmask.get("y0", -1))],
				qmask.is_empty() != bool(quad_case[1]))
	# Mesh-level: elb_cat debu lower vertices must leave a
	# depth gap where the side belly gap is (d 9..11), with
	# leg material on both sides of it.
	var cpath := _find_graphic("elb_cat")
	if cpath != "":
		var cimg := Image.load_from_file(cpath)
		if cimg != null:
			var cmesh := _voxel_mesh(cimg, true, 0,
				_voxel_centers(cimg, true), true)
			var carr := cmesh.surface_get_arrays(0)
			var cverts: PackedVector3Array = carr[Mesh.ARRAY_VERTEX]
			var low_back := 0
			var low_gap := 0
			var low_front := 0
			for v in cverts:
				if v.y > 0.23:
					continue
				if v.z < -0.24:
					low_back += 1
				elif v.z > -0.12:
					low_front += 1
				else:
					low_gap += 1
			# Body caps (v0.1.111, elb_cat debu block): front
			# solid keeps the front width but not the body
			# length as depth; side solid keeps the body
			# length but not the head width as body width.
			var fmesh := _voxel_mesh(cimg, true, 0,
				_voxel_centers(cimg, true), true, -1, 1)
			var smesh := _voxel_mesh(cimg, true, 0,
				_voxel_centers(cimg, true), true, -1, 2)
			check.call("elb_cat front solid not block x=%.3f z=%.3f"
				% [fmesh.get_aabb().size.x, fmesh.get_aabb().size.z],
				fmesh.get_aabb().size.x > 0.65
				and fmesh.get_aabb().size.z < 0.72)
			check.call("elb_cat side solid not block x=%.3f z=%.3f"
				% [smesh.get_aabb().size.x, smesh.get_aabb().size.z],
				smesh.get_aabb().size.x < 0.55
				and smesh.get_aabb().size.z > 0.80)
			check.call("elb_cat legs separated back=%d gap=%d front=%d"
					% [low_back, low_gap, low_front],
				low_back > 20 and low_front > 20
				and low_gap < (low_back + low_front) / 4)
			# Collar arc behind the head must not sit on the
			# forehead / across the eyes (2026-12-26 report):
			# no pink vertices in the centre above eye height
			# on either walk frame's front solid.
			for cframe in 2:
				var cm2 := _voxel_mesh(cimg, true, cframe,
					_voxel_centers(cimg, true), true, -1, 1)
				var ca := cm2.surface_get_arrays(0)
				var cv: PackedVector3Array = ca[Mesh.ARRAY_VERTEX]
				var cc: PackedColorArray = ca[Mesh.ARRAY_COLOR]
				var pink_fore := 0
				for vi in cv.size():
					if absf(cv[vi].x) < 0.18 and cv[vi].y > 0.66 and cv[vi].z > 0.05 \
							and cc[vi].r > 0.6 \
							and cc[vi].r > cc[vi].g + 0.2:
						pink_fore += 1
				check.call("elb_cat collar not on face f%d pink=%d"
					% [cframe, pink_fore], pink_fore == 0)
	for face_case in [["LANU_Oyaji", true], ["elb_cat", false],
			["konbu_cockatiel", false], ["LANU_WolfK", false]]:
		var fpath := _find_graphic(String(face_case[0]))
		if fpath != "":
			var fimg := Image.load_from_file(fpath)
			check.call("humanoid face %s" % face_case[0],
				_humanoid_face(fimg) == bool(face_case[1]))
	check.call("top-down height compensation y=%.3f" % _y_edge(0),
		_y_edge(0) > 32.0 * PX * 1.10 and _y_edge(32) == 0.0)
	for prof_case in ["LANU_Oyaji", "konbu_cockatiel", "elb_cat"]:
		var ppath := _find_graphic(prof_case)
		if ppath != "":
			var pimg := Image.load_from_file(ppath)
			var prof := _side_outline_profile(pimg, true, 0, 32, -1)
			var pshifts: Array = prof["shifts"]
			var max_step := 0.0
			for yy in range(1, 32):
				max_step = maxf(max_step,
					absf(float(pshifts[yy]) - float(pshifts[yy - 1])))
			check.call("layer shift smooth %s step=%.2f"
				% [prof_case, max_step], max_step <= 0.36)
	# All quadruped / bird side solids stay body-shaped:
	# side width capped, front depth capped (v0.1.111
	# elb_cat block; side re-check 2026-12-26).
	for gname in ["elb_cat", "LANU_WolfK", "LANU_HorseK",
			"bm_uma", "bm_tora", "bm_hituzi", "dog",
			"konbu_cockatiel", "niboshi"]:
		var apath := _find_graphic(gname)
		if apath == "":
			continue
		var aimg := Image.load_from_file(apath)
		if aimg == null:
			continue
		var af := _voxel_mesh(aimg, true, 0,
			_voxel_centers(aimg, true), true, -1, 1)
		var asd := _voxel_mesh(aimg, true, 0,
			_voxel_centers(aimg, true), true, -1, 2)
		check.call("quad side caps %s fx=%.2f fz=%.2f sx=%.2f sz=%.2f"
			% [gname, af.get_aabb().size.x, af.get_aabb().size.z,
				asd.get_aabb().size.x, asd.get_aabb().size.z],
			af.get_aabb().size.z < 0.72
			and asd.get_aabb().size.x < 0.55
			and asd.get_aabb().size.z > 0.55)
	# Biped suspects whose side stride / staff can look
	# quadruped-like: any mask must start at the feet /
	# lower body, never carve the torso.
	for gname in ["will", "LANU_KingP", "t_ranx", "LANU_Shamshir"]:
		var bpath := _find_graphic(gname)
		if bpath == "":
			continue
		var bimg := Image.load_from_file(bpath)
		if bimg != null:
			var bmask := _quadruped_leg_mask(bimg, true, 0)
			check.call("biped mask low " + gname,
				bmask.is_empty() or int(bmask.get("y0", 0)) >= 21)
	# Secondary quadruped form (front almost as wide as
	# the side, or a 2px belly gap): tiger / sheep / dog /
	# unicorn must still separate their legs.
	for gname in ["bm_tora", "bm_hituzi", "dog", "lanu_ikkaku"]:
		var spath := _find_graphic(gname)
		if spath == "":
			continue
		var simg := Image.load_from_file(spath)
		if simg != null:
			check.call("quadruped mask secondary " + gname,
				not _quadruped_leg_mask(simg, true, 0).is_empty())
	# Biped side-outline profile: a mounted knight's head
	# sits behind the horse (negative depth shift up top)
	# while the torso stays centred, and an ordinary
	# villager's profile barely moves anything.
	var kpath := _find_graphic("t_knightx")
	if kpath != "":
		var kimg := Image.load_from_file(kpath)
		if kimg != null:
			var kprof := _side_outline_profile(kimg, true, 0, 32, -1)
			var kshifts: Array = kprof.get("shifts", [])
			check.call("biped profile mounted head back %.2f"
					% float(kshifts[2]),
				kshifts.size() == 32 and float(kshifts[2]) < -0.5)
			check.call("biped profile torso centred %.2f"
					% float(kshifts[20]),
				absf(float(kshifts[20])) < 1.5)
	var opath := _find_graphic("LANU_Oyaji")
	if opath != "":
		var oimg := Image.load_from_file(opath)
		if oimg != null:
			var oprof := _side_outline_profile(oimg, true, 0, 32, -1)
			var omax := 0.0
			for v in oprof.get("shifts", []):
				omax = maxf(omax, absf(float(v)))
			check.call("biped profile oyaji max %.2f" % omax,
				omax < 2.0)
	# Non-humanoid side-picture mode (v0.1.104): animals
	# and birds take it, humanoids must not.
	for side_case in [["elb_cat", true], ["LANU_WolfK", true],
			["bm_uma", true], ["konbu_cockatiel", true],
			["niboshi", true], ["LANU_Oyaji", false],
			["zbm_miko", false], ["girl2", false],
			["t_kimonop", false], ["LANU_TravelerM", false],
			["LANU_Slime", false]]:
		var spath2 := _find_graphic(String(side_case[0]))
		if spath2 == "":
			continue
		var simg2 := Image.load_from_file(spath2)
		if simg2 != null:
			check.call("side picture mode %s" % side_case[0],
				_nonhumanoid_side_mode(simg2, 0)
					== bool(side_case[1]))
	# Front->side view switching (v0.1.105 sample): weight
	# is exact front at 0/180, exact side at 90, blended
	# only on the diagonal; every person/monster graphic
	# builds both solids, row-variant objects one.
	check.call("view weight front/side/back",
		_side_view_weight(0.0) == 0.0 and _side_view_weight(90.0) == 1.0
		and _side_view_weight(180.0) == 0.0
		and _side_view_weight(30.0) == 0.0
		and _side_view_weight(45.0) > 0.4 and _side_view_weight(45.0) < 0.6
		and _side_view_weight(60.0) == 1.0
		and _side_view_weight(-90.0) == 1.0)
	check.call("view switch narrow range",
		_side_view_weight(34.0) == 0.0
		and _side_view_weight(56.0) == 1.0)
	var dual_root := Node3D.new()
	add_child(dual_root)
	var view_before := _view_actors.size()
	var dual_ok := _build_voxel_actor(dual_root,
		{"graphic": "LANU_Oyaji", "name": "dual", "dir": "S", "debu": true})
	check.call("view dual humanoid builds both",
		dual_ok and _view_actors.size() == view_before + 1
		and dual_root.get_child_count() >= 2
		and (dual_root.get_child(0) as Node3D).get_child_count() == 2)
	dual_root.free()
	# Non-humanoids stay dual even when the side walk
	# cycle differs a lot (wolf debu / elb_cat small):
	# single side solid = front/back sliver + thin back
	# (2026-12-26 live reports).
	for dual_case in [["LANU_WolfK", true], ["bm_uma", true],
			["elb_cat", false], ["LANU_WolfK", false]]:
		var droot := Node3D.new()
		add_child(droot)
		var vbefore := _view_actors.size()
		var dok := _build_voxel_actor(droot,
			{"graphic": dual_case[0], "name": "dual2",
			"dir": "S", "debu": bool(dual_case[1])})
		check.call("view dual nonhuman %s debu=%s" % dual_case,
			dok and _view_actors.size() == vbefore + 1
			and (droot.get_child(0) as Node3D).get_child_count() == 2)
		droot.free()
	# Bird solid: depth from the side picture (tail to
	# beak), and the side picture's own colours (orange
	# cheek / beak) present on the mesh.
	var bpath2 := _find_graphic("konbu_cockatiel")
	if bpath2 != "":
		var bimg2 := Image.load_from_file(bpath2)
		if bimg2 != null:
			var bmesh := _voxel_mesh(bimg2, true, 0,
				_voxel_centers(bimg2, true), true)
			var barr := bmesh.surface_get_arrays(0)
			var bcols: PackedColorArray = barr[Mesh.ARRAY_COLOR]
			var orange := 0
			for c in bcols:
				if c.r > 0.75 and c.g > 0.35 and c.g < 0.75 \
						and c.b < 0.35:
					orange += 1
			check.call("bird side profile dz=%.3f orange=%d"
					% [bmesh.get_aabb().size.z, orange],
				bmesh.get_aabb().size.z > 0.62 and orange > 20)
	# Corpse plate: flat textured board, not an inflated
	# solid (v0.1.104).
	if _find_graphic("mc_body1") != "":
		var plate_root := Node3D.new()
		add_child(plate_root)
		var plate_ok := _build_corpse_plate(plate_root,
			"mc_body1", 2)
		var plate_flat := false
		for child in plate_root.get_children():
			if child is MeshInstance3D \
					and bool(child.get_meta("corpse_plate", false)):
				var paabb := (child as MeshInstance3D).get_aabb()
				plate_flat = paabb.size.y < 0.05 \
					and paabb.size.x > 0.5
		check.call("corpse plate flat", plate_ok and plate_flat)
		plate_root.free()
	# Out-of-view cell styles: hatch+translucent is the
	# default (2026-12-26 user decision); black /
	# unchecked is translucent black (menu toggle only).
	var saved_void := _void_style
	_void_style = "black"
	var vm_black := _void_mat() as StandardMaterial3D
	check.call("void style black opaque",
		vm_black != null and vm_black.albedo_color.a > 0.99)
	_void_style = "trans"
	var vm_trans := _void_mat() as StandardMaterial3D
	check.call("void style trans alpha",
		vm_trans != null and vm_trans.albedo_color.a > 0.3
		and vm_trans.albedo_color.a < 0.8
		and vm_trans.transparency
			== BaseMaterial3D.TRANSPARENCY_ALPHA)
	_void_style = "hatch"
	check.call("void style hatch shader",
		_void_mat() is ShaderMaterial)
	_void_style = "hatchtrans"
	var vm_ht := _void_mat() as ShaderMaterial
	check.call("void style hatchtrans alpha shader",
		vm_ht != null and vm_ht.shader != null
		and vm_ht.shader.code.contains("ALPHA = 0.35"))
	check.call("void style menu toggle only",
		_action_defs().has("VoidHatchTrans")
		and not _action_defs().has("VoidBlack")
		and not _action_defs().has("VoidTrans")
		and not _action_defs().has("VoidHatch")
		and _menu_check_state("VoidHatchTrans") == 1)
	_void_style = "trans"
	check.call("name plate font small",
		_name_plates.is_empty()
		or int((_name_plates[0] as Dictionary).get("font", 99)) <= 12)
	check.call("void style unchecked is trans",
		_menu_check_state("VoidHatchTrans") == 0)
	_void_style = saved_void
	# Lying-sprite corpses (mc_body1-3) and birds
	# (konbu_cockatiel / niboshi), when the graphics are
	# present in the test environment.
	if _find_graphic("mc_body1") != "":
		check.call("lying sprite mc_body1",
			_is_lying_sprite("mc_body1"))
	if _find_graphic("LANU_Oyaji") != "":
		check.call("lying sprite oyaji no",
			not _is_lying_sprite("LANU_Oyaji"))
	if _find_graphic("west_obj01") != "":
		var wb: Color = _object_bmp_palette("west_obj01", "B", true)["main"]
		var wr: Color = _object_bmp_palette("west_obj01", "R", true)["main"]
		var wf: Color = _object_bmp_palette("west_obj01", "F", true)["main"]
		var wl: Color = _object_bmp_palette("west_obj01", "L", true)["main"]
		check.call("object palette flag rows",
			wb.r > wb.b and wr.b > wr.r and wf.g > wf.r
			and wl.r > wl.g and wl.b > wl.g)
	if _find_graphic("LANU_Crystal") != "":
		var cb: Color = _object_bmp_palette("LANU_Crystal", "B", true)["main"]
		var cf: Color = _object_bmp_palette("LANU_Crystal", "F", true)["main"]
		check.call("object palette crystal rows",
			cb.r > cb.b and cf.b > cf.g)
	check.call("goddess statue part",
		String(_object_entry_explicit("t_goddess", "F").get(
			"part", "")) == "goddess_statue"
		and String(_object_entry_explicit("t_goddessb", "F").get(
			"part", "")) == "goddess_statue")
	# Front/back layer alignment (2026-12-25 live report,
	# =M= Montreux / Polyantha / Sirius debu): the body is
	# drawn off the frame centre, so mirroring the back
	# around the frame centre stacked the layers shifted.
	# After alignment the debu solid must sit centred on x
	# and stay narrow (front and back layers overlapping,
	# not side by side).
	for align_case in ["=M= Montreux", "=M= Polyantha",
			"=M= Sirius", "=M= Tatra", "LANU_Oyaji"]:
		var apath := _find_graphic(align_case)
		if apath == "":
			continue
		var aimg := Image.load_from_file(apath)
		if aimg == null:
			continue
		for aframe in 2:
			var amesh := _voxel_mesh(aimg, true, aframe,
				_voxel_centers(aimg, true), true)
			var aabb := amesh.get_aabb()
			check.call("fb layers aligned %s f%d cx=%.3f sx=%.3f"
				% [align_case, aframe,
				aabb.position.x + aabb.size.x / 2.0, aabb.size.x],
				absf(aabb.position.x + aabb.size.x / 2.0) < 0.16
				and aabb.size.x < 1.05)
	check.call("kb-set05 L is food sign",
		String(_object_entry("kb-set05", "L").get("part", "")) == "sign_food")
	# Window view red: a background tab's mapset-define must be
	# stored with the tab and restored on switch, so slot-1
	# Town_Night sea outside a Mansion room never renders in
	# the centre sheet (Mansion water = red carpet).
	var tabs_before := _tabs.duplicate()
	var active_before := _active_tab
	_tabs = [_blank_tab("a"), _blank_tab("b")]
	_active_tab = 0
	_mapset = "Mansion"
	_mapset_defines = {}
	_on_tab_net_event({"type": "notice", "mapset": "Mansion",
		"mapsetDefine": [1, "Town_Night"]},
		int(_tabs[1]["id"]))
	_switch_tab(1)
	check.call("background define kept per tab",
		String(_mapset_defines.get(1, "")) == "Town_Night"
		and _mapset == "Mansion")
	_switch_tab(0)
	check.call("define not leaked to other tab",
		not _mapset_defines.has(1))
	# Slot-cell colours come from the cell's own sheet, not the
	# centre sheet: Mansion centre + Town_Night sea must not
	# take Mansion's red-carpet water entry (2026-12-25).
	var pal_w_before := _map_w
	var pal_grid_before := _cell_palette_grid.duplicate()
	_map_w = 2
	_cell_palette_grid = [{"15": {"base": [0.8, 0.1, 0.1]}},
		{"15": {"base": [0.05, 0.1, 0.3]}}]
	var sea_entry := _cell_pal_entry(1, 0, "15",
		{"base": [0.8, 0.1, 0.1]})
	check.call("slot water colour from own sheet",
		float((sea_entry["base"] as Array)[2]) > 0.25)
	_map_w = pal_w_before
	_cell_palette_grid = pal_grid_before
	# Black map-area mask: quad is fixed under scroll lag and
	# reshapes when the 3D camera angle changes.
	_map_w_now = 11
	_map_h_now = 11
	_yaw = 0.0
	_pitch = BASE_PITCH
	_focus = Vector3(2, 0.55, 1)
	_focus_target = Vector3(0, 0.55, 0)
	_update_camera()
	var quad_lag := _map_mask_quad()
	_focus = _focus_target
	_update_camera()
	var quad_rest := _map_mask_quad()
	_yaw = 45.0
	_update_camera()
	var quad_yaw := _map_mask_quad()
	_yaw = 0.0
	_update_camera()
	check.call("map mask fixed under scroll lag",
		quad_lag.size() == 4 and quad_lag == quad_rest)
	check.call("map mask reshapes with camera angle",
		quad_yaw.size() == 4 and quad_yaw != quad_rest)
	# Hard outer mask (user correction 2026-12-24): no fade
	# on the navy plate.  Show/hide is instant, a walk step
	# and a size change do not animate it, and the shader
	# carries no blend/fade/feather uniforms any more.
	var mask_online_before := _online
	var mask_origin_before := _origin
	var mask_mapset_before := _mapset
	_online = true
	_map_w_now = 11
	_map_h_now = 11
	_origin = Vector2i(100, 100)
	_update_map_mask(0.016)
	check.call("map mask shows instantly", _map_mask.visible)
	_origin = Vector2i(101, 100)
	_update_map_mask(0.016)
	var mask_mat := _map_mask.material as ShaderMaterial
	check.call("map mask hard on walk step", _map_mask.visible
		and mask_mat.get_shader_parameter("blend") == null
		and mask_mat.get_shader_parameter("fade") == null
		and mask_mat.get_shader_parameter("feather") == null)
	_map_w_now = 21
	_map_h_now = 15
	_update_map_mask(0.016)
	check.call("map mask hard on size change", _map_mask.visible)
	_online = false
	_update_map_mask(0.016)
	check.call("map mask hides instantly", not _map_mask.visible)
	# Out-of-view cell black fade: a visible cell turning '?'
	# crossfades to black over about 0.20 s (smoothstep),
	# follows the absolute cell across an origin step,
	# reverses from the current blackness, and completes
	# back to the plain opaque holder with no transparent
	# material left.  '?'-to-visible is the mirror image.
	_online = true
	_mapset = "default"
	_mapset_defines = {}
	_clear_board_holders()
	_board_sig = ""
	var vis_self := [{"x": 5, "y": 5, "name": _self_name,
		"gra": "LANU_Oyaji", "dir": "F", "layer": 12,
		"default": 1, "gigant": "", "status": 0, "cn": 0}]
	var vis_cells: Array = []
	for i in 121:
		vis_cells.append({"chip": 0x20, "attr": 0})
	_apply_map({"type": "map", "w": 11, "h": 11, "cells": vis_cells,
		"chars": vis_self, "pos": {"x": 105, "y": 105},
		"selfCell": {"x": 5, "y": 5}})
	var vis_key := "108,105"
	check.call("vis fade none at first sight",
		not _vis_fades.has(vis_key)
		and int((_cell_holders[vis_key] as Dictionary)["chip_byte"]) == 0x20)
	var vis_cells_q := vis_cells.duplicate()
	vis_cells_q[5 * 11 + 8] = {"chip": 0x3F, "attr": 0}
	_apply_map({"type": "map", "w": 11, "h": 11, "cells": vis_cells_q,
		"chars": vis_self, "pos": {"x": 105, "y": 105},
		"selfCell": {"x": 5, "y": 5}})
	check.call("vis fade starts to black", _vis_fades.has(vis_key)
		and float((_vis_fades[vis_key] as Dictionary)["target"]) == 1.0
		and float((_vis_fades[vis_key] as Dictionary)["black"]) == 0.0
		and is_instance_valid((_vis_fades[vis_key] as Dictionary)["other"]))
	_update_vis_fades(0.05)
	var vis_stack: Array = [(_cell_holders[vis_key] as Dictionary)["holder"]]
	var vis_alpha_mid := -1.0
	while not vis_stack.is_empty():
		var vn: Node = vis_stack.pop_back()
		if vn is MeshInstance3D:
			var vm := (vn as MeshInstance3D).material_override
			if vm is StandardMaterial3D:
				vis_alpha_mid = maxf(vis_alpha_mid,
					(vm as StandardMaterial3D).albedo_color.a)
			elif vm is ShaderMaterial:
				vis_alpha_mid = maxf(vis_alpha_mid,
					1.0 - (vn as MeshInstance3D).transparency)
		for vc in vn.get_children():
			vis_stack.append(vc)
	# black=0.25 after 0.05/0.20 s; smoothstep(0.25)=0.156,
	# clearly below the linear 0.25.
	check.call("vis fade smoothstep 0.20s",
		absf(float((_vis_fades[vis_key] as Dictionary)["black"]) - 0.25) < 0.001
		and vis_alpha_mid > 0.10 and vis_alpha_mid < 0.22)
	_update_vis_fades(0.05)
	# Walk east: the same absolute cell is now at board x=7
	# and still '?'; the fade and both holders follow it.
	var vis_cells_q2: Array = []
	for i in 121:
		vis_cells_q2.append({"chip": 0x20, "attr": 0})
	vis_cells_q2[5 * 11 + 7] = {"chip": 0x3F, "attr": 0}
	_apply_map({"type": "map", "w": 11, "h": 11, "cells": vis_cells_q2,
		"chars": vis_self, "pos": {"x": 106, "y": 105},
		"selfCell": {"x": 5, "y": 5}})
	var vis_main := (_cell_holders[vis_key] as Dictionary)["holder"] as Node3D
	var vis_other := (_vis_fades[vis_key] as Dictionary)["other"] as Node3D
	check.call("vis fade follows origin step", _origin == Vector2i(101, 100)
		and _vis_fades.has(vis_key)
		and absf(vis_main.position.x + 1.0) < 0.001
		and absf(vis_other.position.x + 1.0) < 0.001)
	# Reverse mid-fade: visible again at the same absolute
	# cell; blackness continues from 0.5, not from 1.
	_apply_map({"type": "map", "w": 11, "h": 11, "cells": vis_cells,
		"chars": vis_self, "pos": {"x": 106, "y": 105},
		"selfCell": {"x": 5, "y": 5}})
	var vis_black_holder := (_vis_fades[vis_key] as Dictionary)["other"] as Node3D
	check.call("vis fade reverses from current", _vis_fades.has(vis_key)
		and float((_vis_fades[vis_key] as Dictionary)["target"]) == 0.0
		and absf(float((_vis_fades[vis_key] as Dictionary)["black"]) - 0.5) < 0.001)
	_update_vis_fades(0.10)
	vis_main = (_cell_holders[vis_key] as Dictionary)["holder"] as Node3D
	var vis_stack2: Array = [vis_main]
	var vis_mesh_seen := false
	var vis_transparent_left := false
	while not vis_stack2.is_empty():
		var vn2: Node = vis_stack2.pop_back()
		if vn2 is MeshInstance3D:
			vis_mesh_seen = true
			var vm2 := (vn2 as MeshInstance3D).material_override
			if vm2 != null and vm2.has_meta("phia_orig_mat"):
				vis_transparent_left = true
		for vc2 in vn2.get_children():
			vis_stack2.append(vc2)
	check.call("vis fade completes plain", not _vis_fades.has(vis_key)
		and not is_instance_valid(vis_black_holder)
		and vis_main.position.y == 0.0
		and vis_mesh_seen and not vis_transparent_left)
	# Full run to black takes the whole 0.20 s, then the
	# cell is the plain black slab (chip_byte '?' recorded).
	_apply_map({"type": "map", "w": 11, "h": 11, "cells": vis_cells_q2,
		"chars": vis_self, "pos": {"x": 106, "y": 105},
		"selfCell": {"x": 5, "y": 5}})
	_update_vis_fades(0.19)
	var vis_still := _vis_fades.has(vis_key)
	_update_vis_fades(0.02)
	check.call("vis fade to black full 0.20s", vis_still
		and not _vis_fades.has(vis_key)
		and int((_cell_holders[vis_key] as Dictionary)["chip_byte"]) == 0x3F)
	# The black '?' sheet follows the terrain height field
	# (diffused from visible neighbours), not a flat slab at
	# +0.12: its height sits between its neighbours and the
	# sheet mesh is thin, so no step / side face reads as a
	# hole in undulating ground (2026-12-25 live image).
	var void_h := _terrain_h_at(7, 5)
	var void_neigh := (_terrain_h_at(6, 5) + _terrain_h_at(8, 5)
		+ _terrain_h_at(7, 4) + _terrain_h_at(7, 6)) / 4.0
	var void_sheet := false
	var void_stack: Array = [(_cell_holders[vis_key] as Dictionary)["holder"]]
	while not void_stack.is_empty():
		var vn3: Node = void_stack.pop_back()
		if vn3 is MeshInstance3D:
			var vmi := vn3 as MeshInstance3D
			var vmat := vmi.material_override
			if vmat != null and vmi.mesh != null \
					and ((vmat is StandardMaterial3D \
						and (vmat as StandardMaterial3D).shading_mode \
							== BaseMaterial3D.SHADING_MODE_UNSHADED \
						and (vmat as StandardMaterial3D).albedo_color \
							== Color.BLACK) \
					or vmat is ShaderMaterial):
				var vaabb := vmi.mesh.get_aabb()
				if vaabb.size.y < 0.20 and vaabb.position.y > -0.30:
					void_sheet = true
		for vc3 in vn3.get_children():
			void_stack.append(vc3)
	check.call("void sheet follows terrain height",
		absf(void_h - void_neigh) < 0.03 and void_sheet)
	# Board-size change snaps any fade instead of carrying it.
	_apply_map({"type": "map", "w": 11, "h": 11, "cells": vis_cells,
		"chars": vis_self, "pos": {"x": 106, "y": 105},
		"selfCell": {"x": 5, "y": 5}})
	var vis_fading := _vis_fades.has(vis_key)
	var vis_cells7: Array = []
	for i in 49:
		vis_cells7.append({"chip": 0x20, "attr": 0})
	_apply_map({"type": "map", "w": 7, "h": 7, "cells": vis_cells7,
		"chars": [{"x": 3, "y": 3, "name": _self_name,
			"gra": "LANU_Oyaji", "dir": "F", "layer": 12,
			"default": 1, "gigant": "", "status": 0, "cn": 0}],
		"pos": {"x": 106, "y": 105}, "selfCell": {"x": 3, "y": 3}})
	check.call("vis fade cleared on size change", vis_fading
		and _vis_fades.is_empty())
	# Board-size promotion (gate transfer 7x7 -> 11x11 -> 21x15):
	# reused holders must keep their ground on its own cell.
	# The offset used to be the origin shift alone, but
	# _cell_pos centres on the board, so reused ground sat
	# (centre difference) cells south-east and the north-west
	# strip was missing over the black base slab (2026-12-25
	# live report).  11->21 here keeps the origin shift small
	# (selfCell off-centre) so holders really are reused.
	_clear_board_holders()
	_board_sig = ""
	var promo_cells7: Array = []
	for i in 49:
		promo_cells7.append({"chip": 0x3A, "attr": 0})
	_apply_map({"type": "map", "w": 7, "h": 7, "cells": promo_cells7,
		"chars": [{"x": 3, "y": 3, "name": _self_name,
			"gra": "LANU_Oyaji", "dir": "F", "layer": 12,
			"default": 1, "gigant": "", "status": 0, "cn": 0}],
		"pos": {"x": 105, "y": 105}, "selfCell": {"x": 3, "y": 3}})
	var promo_cells11: Array = []
	for i in 121:
		promo_cells11.append({"chip": 0x3A, "attr": 0})
	_apply_map({"type": "map", "w": 11, "h": 11,
		"cells": promo_cells11,
		"chars": [{"x": 5, "y": 5, "name": _self_name,
			"gra": "LANU_Oyaji", "dir": "F", "layer": 12,
			"default": 1, "gigant": "", "status": 0, "cn": 0}],
		"pos": {"x": 105, "y": 105}, "selfCell": {"x": 5, "y": 5}})
	var promo_ground_at := func(key: String, expect: Vector3) -> bool:
		var promo_stack: Array = [
			(_cell_holders[key] as Dictionary)["holder"]]
		while not promo_stack.is_empty():
			var pn: Node = promo_stack.pop_back()
			if pn is MeshInstance3D and pn.has_meta("no_fade") \
					and (pn as MeshInstance3D).visible:
				var gp: Vector3 = (pn as Node3D).global_position
				if absf(gp.x - expect.x) < 0.6 \
						and absf(gp.z - expect.z) < 0.6:
					return true
			for pc in pn.get_children():
				promo_stack.append(pc)
		return false
	check.call("promotion 7 to 11 ground stays on cell",
		promo_ground_at.call("108,108", _cell_pos(8, 8))
		and promo_ground_at.call("102,102", _cell_pos(2, 2)))
	var promo_cells21: Array = []
	for i in 315:
		promo_cells21.append({"chip": 0x3A, "attr": 0})
	_apply_map({"type": "map", "w": 21, "h": 15,
		"cells": promo_cells21,
		"chars": [{"x": 8, "y": 6, "name": _self_name,
			"gra": "LANU_Oyaji", "dir": "F", "layer": 12,
			"default": 1, "gigant": "", "status": 0, "cn": 0}],
		"pos": {"x": 105, "y": 105}, "selfCell": {"x": 8, "y": 6}})
	check.call("promotion 11 to 21 ground stays on cell",
		promo_ground_at.call("108,108", _cell_pos(11, 9))
		and promo_ground_at.call("100,100", _cell_pos(3, 1)))
	_online = mask_online_before
	_origin = mask_origin_before
	_mapset = mask_mapset_before
	_map_w_now = 11
	_map_h_now = 11
	_tabs = tabs_before
	_active_tab = active_before
	_mapset_defines = {}
	# Oversized frame crop + centre self cell.
	var v6net := PhiNet.new()
	var v6ev: Array = []
	v6net.event_received.connect(func(ev: Dictionary) -> void: v6ev.append(ev))
	v6net._process_line("#v6 M S 0 31 21".to_ascii_buffer())
	for row in 21:
		var line := PackedByteArray()
		line.append_array(("#v6 R %02d " % row).to_ascii_buffer())
		for i in 31:
			line.append(0x20); line.append(0)
		line.append(0x20)
		v6net._process_line(line)
	v6net._process_line("#v6 .".to_ascii_buffer())
	check.call("oversized frame cropped centred", v6ev.size() == 1
		and int(v6ev[0].get("w", 0)) == 21 and int(v6ev[0].get("h", 0)) == 15
		and int((v6ev[0]["selfCell"] as Dictionary)["x"]) == 10
		and int((v6ev[0]["selfCell"] as Dictionary)["y"]) == 7)
	# Jump: focus snaps, never glides from the previous world.
	_origin = Vector2i(5, 5)
	_player_cell = Vector2i(5, 5)
	_focus = Vector3(500, 0, 500)
	_camera_focus_valid = false
	_update_camera_focus(11, 11)
	check.call("jump focus snaps", _focus == _focus_target
		and _focus.length() < 20.0)
	_map_zoom_mode = 0
	_map_zoom = 1
	_apply_map_zoom_distance()
	# Dead zone: focus stays inside central 7x7.
	_origin = Vector2i(100, 100)
	_player_cell = Vector2i(10, 7)
	_camera_focus_valid = false
	_update_camera_focus(21, 15)
	var focus0 := _camera_focus_abs
	_player_cell = Vector2i(12, 7)
	_update_camera_focus(21, 15)
	check.call("dead zone holds", _camera_focus_abs == focus0)
	for step_x in [13, 14, 15]:
		_player_cell = Vector2i(step_x, 7)
		_update_camera_focus(21, 15)
	check.call("dead zone follows axis", _camera_focus_abs.x == focus0.x + 2 and _camera_focus_abs.y == focus0.y)
	# Smooth scroll (2026-12-24): a one-step origin shift puts
	# the focus one cell behind its target and the self visual
	# carries the same lag (no adjacent-cell teleport); the
	# next board completes the previous glide first, so lag
	# never accumulates over a long hold.  Inferred origin
	# (no pos, 7-cell form) must shift the focus too.
	_online = true
	_smooth_scroll = true
	_origin = Vector2i(50, 50)
	_prev_chip_ids.clear()
	_focus = Vector3.ZERO
	_focus_target = Vector3.ZERO
	_player_pos = Vector3.ZERO
	_player_visual_pos = Vector3.ZERO
	_player_visual_valid = true
	var cells7: Array = []
	for i in 49:
		cells7.append({"chip": 0x20, "attr": 0})
	# Prime one 7x7 board first (board-size change snaps).
	_apply_map({"type": "map", "w": 7, "h": 7, "cells": cells7,
		"chars": [{"x": 3, "y": 3, "name": _self_name,
			"gra": "LANU_Oyaji", "dir": "F", "layer": 12,
			"default": 1, "gigant": "", "status": 0, "cn": 0}],
		"pos": {"x": 53, "y": 53}, "selfCell": {"x": 3, "y": 3}})
	_focus = _focus_target
	_player_visual_pos = _player_pos
	_player_visual_valid = true
	_apply_map({"type": "map", "w": 7, "h": 7, "cells": cells7,
		"chars": [{"x": 3, "y": 3, "name": _self_name,
			"gra": "LANU_Oyaji", "dir": "F", "layer": 12,
			"default": 1, "gigant": "", "status": 0, "cn": 0}],
		"pos": {"x": 54, "y": 53}, "selfCell": {"x": 3, "y": 3}})
	check.call("scroll lag one cell", _focus.distance_to(_focus_target) > 0.9
		and _focus.distance_to(_focus_target) < 1.1)
	# Trailing side stays drawn until the move finishes:
	# after one step east the exiting west column (abs x=50)
	# is still held, one cell outside the board.
	var trail_west := 0
	for key in _cell_holders.keys():
		if int(String(key).split(",")[0]) == _origin.x - 1:
			trail_west += 1
	check.call("trailing column kept during glide", trail_west == 7)
	var lag_target := _player_pos + (_focus - _focus_target)
	check.call("self visual carries lag",
		Vector2(_player_visual_pos.x, _player_visual_pos.z).distance_to(
			Vector2(lag_target.x, lag_target.z)) < 0.01)
	for step_i in range(55, 75):
		_apply_map({"type": "map", "w": 7, "h": 7, "cells": cells7,
			"chars": [{"x": 3, "y": 3, "name": _self_name,
				"gra": "LANU_Oyaji", "dir": "F", "layer": 12,
				"default": 1, "gigant": "", "status": 0, "cn": 0}],
			"pos": {"x": step_i, "y": 53}, "selfCell": {"x": 3, "y": 3}})
	check.call("scroll lag never accumulates",
		_focus.distance_to(_focus_target) < 1.1)
	# Only one trailing ring is kept, however long the hold:
	# 7x7 board plus the 7-cell exiting column.
	check.call("trailing ring bounded", _cell_holders.size() == 56)
	check.call("trailing ring excludes interior",
		not _in_trailing_ring(_origin + Vector2i(3, 3), 7, 7, 1)
		and _in_trailing_ring(_origin + Vector2i(-1, 3), 7, 7, 1))
	# Inferred origin: uniform board, hint east, no pos.
	_held_last_dir = "E"
	var origin_before := _origin
	var focus_before := _focus
	_apply_map({"type": "map", "w": 7, "h": 7, "cells": cells7,
		"chars": [{"x": 3, "y": 3, "name": _self_name,
			"gra": "LANU_Oyaji", "dir": "F", "layer": 12,
			"default": 1, "gigant": "", "status": 0, "cn": 0}]})
	check.call("inferred origin shifts focus",
		_origin == origin_before + Vector2i(1, 0)
		and _focus.distance_to(_focus_target) > 0.9
		and _focus.x <= focus_before.x + 0.01)
	_held_last_dir = ""
	var pet_node := _pet_node("bird")
	check.call("pet inflated mesh", pet_node.get_child_count() >= 1 and pet_node.get_child(0) is MeshInstance3D)
	pet_node.free()
	var zzz_root := Node3D.new()
	add_child(zzz_root)
	var zzz_entry := {"root": zzz_root}
	_actor_markers(zzz_entry, 0, 0x70)
	var zzz_pair: Array = _zzz_frames[_zzz_frames.size() - 1] \
		if not _zzz_frames.is_empty() else []
	_time = 0.0
	_update_zzz()
	var zzz_first: bool = zzz_pair.size() == 2 \
		and (zzz_pair[0] as Node3D).visible \
		and not (zzz_pair[1] as Node3D).visible
	_time = 0.6
	_update_zzz()
	var zzz_tex := _items_cell_texture(14)
	check.call("zzz cell cropped 32x32", zzz_tex == null \
		or (zzz_tex.get_width() == 32 and zzz_tex.get_height() == 32))
	check.call("sleeping zzz alternates", zzz_first \
		and not (zzz_pair[0] as Node3D).visible \
		and (zzz_pair[1] as Node3D).visible)
	zzz_root.free()
	_update_zzz()
	check.call("status panel", _status_view != null)
	check.call("sound engine", _sound_engine != null)
	_show_connect_dialog(-1)
	_log_message("system", "PHIA v" + VERSION + " テストログ /*color=cyan*/色付き/*.*/ https://example.invalid/")
	print("PHIA v012 test: failures=", failures.size(), " ", failures)
	if _shot_path != "":
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		print("PHIA screenshot saved: ", _shot_path, " ", img.get_size())
	get_tree().quit(1 if not failures.is_empty() else 0)


# ------------------------------------------------------------ file dialogs
## Every file choose / save-destination operation goes through a
## real FileDialog (Godot's own, so it appears on every OS even
## without a native portal). Defaults are shown in the dialog and
## chosen paths are saved to the config.

func _global_path(path: String) -> String:
	if path.begins_with("user://") or path.begins_with("res://"):
		return ProjectSettings.globalize_path(path)
	return path


func _show_file_dialog(title: String, mode: FileDialog.FileMode,
		current_dir: String, current_file: String, filters: Array,
		callback: Callable) -> void:
	if _file_dialog == null:
		_file_dialog = FileDialog.new()
		_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_file_dialog.use_native_dialog = false
		_file_dialog.show_hidden_files = true
		_file_dialog.file_selected.connect(func(path: String) -> void:
			if _file_dialog_callback.is_valid():
				_file_dialog_callback.call(path))
		_file_dialog.dir_selected.connect(func(path: String) -> void:
			if _file_dialog_callback.is_valid():
				_file_dialog_callback.call(path))
		_apply_tool_window_theme(_file_dialog)
		_ui_layer.add_child(_file_dialog)
	_file_dialog_callback = callback
	_file_dialog.title = title
	_file_dialog.file_mode = mode
	_file_dialog.filters = PackedStringArray(filters)
	var dir := _global_path(current_dir)
	DirAccess.make_dir_recursive_absolute(dir)
	_file_dialog.current_dir = dir
	_file_dialog.current_file = current_file
	_file_dialog.popup_centered(Vector2i(920, 640))
	_log(title)


func _choose_config_load() -> void:
	_show_file_dialog("設定ファイルを選択", FileDialog.FILE_MODE_OPEN_FILE,
		_config_file_path.get_base_dir(), _config_file_path.get_file(),
		["*.ini ; 設定ファイル", "* ; すべてのファイル"],
		func(path: String) -> void:
			if _load_config(path):
				_apply_config_to_ui()
				_place_log_chat()
				_apply_float_fonts()
				_save_config()
				_log("設定ファイルを読み込みました: " + path)
			else:
				_log("設定ファイルを読み込めませんでした: " + path))


func _choose_config_save() -> void:
	_show_file_dialog("設定ファイルの保存先を選択", FileDialog.FILE_MODE_SAVE_FILE,
		_config_file_path.get_base_dir(), _config_file_path.get_file(),
		["*.ini ; 設定ファイル"],
		func(path: String) -> void:
			_config_file_path = path
			_save_config()
			_log("設定ファイルを保存しました: " + path))


func _choose_character_load(connect_now: bool = false) -> void:
	_show_file_dialog("キャラデータを選択（.charaフォルダ／.phirc）",
		FileDialog.FILE_MODE_OPEN_ANY, _character_dir_path, "",
		[".phirc ; キャラデータ", "* ; すべてのファイル"],
		func(path: String) -> void:
			var entry := _character_entry_from_path(path)
			if entry.is_empty():
				_log("キャラデータを読み込めませんでした: " + path)
				return
			_character_dir_path = path.get_base_dir()
			_save_config()
			_open_character(entry, connect_now))


func _character_entry_from_path(path: String) -> Dictionary:
	var phirc := path
	var name := ""
	if DirAccess.open(path) != null:
		phirc = path.path_join(".phirc")
		name = path.get_file()
		if name.to_lower().ends_with(".chara"):
			name = name.substr(0, name.length() - 6)
	else:
		name = path.get_base_dir().get_file()
		if name.to_lower().ends_with(".chara"):
			name = name.substr(0, name.length() - 6)
	return _parse_phirc(phirc, name)

func _choose_character_save() -> void:
	var display_name := _self_name if _self_name != "" else _id_edit.text
	_show_file_dialog("キャラデータの保存先フォルダを選択",
		FileDialog.FILE_MODE_OPEN_DIR, _character_dir_path, "", [],
		func(path: String) -> void:
			_character_dir_path = path
			var saved := _save_character_data(display_name, _id_edit.text,
				_host_edit.text, int(_port_edit.text), path)
			_save_config()
			_refresh_characters()
			_log("キャラデータを保存しました: " + path.path_join(saved + ".chara")
				if saved != "" else "キャラデータを保存できませんでした"))


func _copy_character_tree(src: String, dest: String, depth: int = 0) -> bool:
	# .phirc / .phidomain are dotfiles. DirAccess.get_files()
	# omits hidden files by default, so the old import copied
	# only visible files and reported success while the menu
	# scan found no .phirc at all (2026-12-23 live report:
	# "21 件読み込みました" but no registered characters).
	# Copy hidden files too, recursively, and never overwrite
	# a file that is already at the destination: re-importing
	# repairs a folder left broken by the old import.
	if depth > 8:
		return false
	if DirAccess.make_dir_recursive_absolute(dest) != OK:
		return false
	var dir := DirAccess.open(src)
	if dir == null:
		return false
	dir.include_hidden = true
	var ok := true
	for file_name in dir.get_files():
		var target := dest.path_join(file_name)
		if FileAccess.file_exists(target):
			continue
		if DirAccess.copy_absolute(src.path_join(file_name), target) != OK:
			ok = false
	for sub in dir.get_directories():
		if sub == "." or sub == "..":
			continue
		if not _copy_character_tree(src.path_join(sub),
				dest.path_join(sub), depth + 1):
			ok = false
	return ok


func _import_characters_from(src_root: String, dest_root: String) -> Dictionary:
	var found := 0
	var imported := 0
	var skipped := 0
	var failed := 0
	DirAccess.make_dir_recursive_absolute(dest_root)
	var dir := DirAccess.open(src_root)
	if dir != null:
		dir.include_hidden = true
		for sub in dir.get_directories():
			if not sub.to_lower().ends_with(".chara"):
				continue
			var src := src_root.path_join(sub)
			if not FileAccess.file_exists(src.path_join(".phirc")):
				continue
			found += 1
			var dest := dest_root.path_join(sub)
			if FileAccess.file_exists(dest.path_join(".phirc")):
				skipped += 1
				continue
			# A destination folder without .phirc is the broken
			# remnant of the old import; fill in what is missing.
			var display := sub.substr(0, sub.length() - 6)
			if _copy_character_tree(src, dest) \
					and not _parse_phirc(dest.path_join(".phirc"),
						display).is_empty():
				imported += 1
			else:
				failed += 1
	return {"found": found, "imported": imported,
		"skipped": skipped, "failed": failed}


func _choose_character_import() -> void:
	# NeoPHI: choose the Philly folder; *.chara under it are
	# imported into the character folder without overwriting.
	_show_file_dialog("Philly のフォルダを選択", FileDialog.FILE_MODE_OPEN_DIR,
		_character_dir_path, "", [],
		func(path: String) -> void:
			var result := _import_characters_from(path,
				_global_path(_character_dir_path))
			var found := int(result["found"])
			var imported := int(result["imported"])
			var skipped := int(result["skipped"])
			var failed := int(result["failed"])
			_refresh_characters()
			_rebuild_character_menu()
			if found == 0:
				_log("選択したフォルダにキャラクターデータ (*.chara) が見つかりませんでした。")
			elif imported > 0:
				var notes: Array = []
				if skipped > 0:
					notes.append("%d 件は既に登録済みのためスキップしました。" % skipped)
				if failed > 0:
					notes.append("%d 件はコピーできませんでした（保存先に書き込めるか確認してください）。" % failed)
				_log("%d 件のキャラクターを読み込みました。%s" % [imported,
					" ".join(notes)])
			elif failed > 0:
				_log("キャラクターを読み込めませんでした。保存先に書き込めるか確認してください: "
					+ _global_path(_character_dir_path))
			else:
				_log("見つかった %d 件はすべて既に登録済みでした。" % found))


func _choose_neophi_settings() -> void:
	_show_file_dialog("NeoPHI設定を選択（フォルダ／.chara／.phirc／NeoPHI.ini）",
		FileDialog.FILE_MODE_OPEN_ANY, _app_dir(), "",
		["*.ini ; NeoPHI.ini", ".phirc ; キャラデータ", "* ; すべてのファイル"],
		func(path: String) -> void:
			var entries := _entries_from_path(path)
			if entries.is_empty():
				_log("NeoPHIの接続設定が見つかりませんでした: " + path)
				return
			var chara_entries: Array = []
			for entry_v in entries:
				var entry: Dictionary = entry_v
				if String(entry.get("name", "")) == "NeoPHI.ini":
					_config["host"] = String(entry.get("host", ""))
					_config["port"] = str(int(entry.get("port", 20017)))
					_host_edit.text = String(entry.get("host", ""))
					_port_edit.text = str(int(entry.get("port", 20017)))
				else:
					chara_entries.append(entry)
			if not chara_entries.is_empty():
				_character_dir_path = path.get_base_dir() if FileAccess.file_exists(path) else path
			_save_config()
			_refresh_characters()
			_rebuild_character_menu()
			_log("NeoPHI設定を読み込みました: %s（%d件、保存先 %s）" % [
				path, entries.size(), _global_path(_config_file_path)])
			_show_connect_dialog(-1))

func _entries_from_path(path: String) -> Array:
	var out: Array = []
	if FileAccess.file_exists(path):
		if path.get_file() == "NeoPHI.ini":
			var cfg := ConfigFile.new()
			if cfg.load(path) == OK:
				var host := String(cfg.get_value("Connection", "Host", ""))
				var port := int(cfg.get_value("Connection", "Port", 0))
				if host != "" and port > 0:
					out.append({"name": "NeoPHI.ini", "host": host,
						"port": port, "id": "guest"})
			return out
		var entry := _character_entry_from_path(path)
		if not entry.is_empty():
			out.append(entry)
		return out
	var entry2 := _character_entry_from_path(path)
	if not entry2.is_empty():
		out.append(entry2)
		return out
	_scan_phirc(path, out, 0)
	var ini := path.path_join("NeoPHI.ini")
	if FileAccess.file_exists(ini):
		out.append_array(_entries_from_path(ini))
	return out


func _choose_log_save() -> void:
	var dt := Time.get_datetime_dict_from_system()
	var ext := "html" if _log_html else "log"
	var file_name := "phia_%04d%02d%02d_%02d%02d%02d.%s" % [
		int(dt.year), int(dt.month), int(dt.day), int(dt.hour),
		int(dt.minute), int(dt.second), ext]
	_show_file_dialog("ログの保存先を選択", FileDialog.FILE_MODE_SAVE_FILE,
		_log_dir_path, file_name,
		["*.html ; HTML", "*.log ; テキスト"],
		func(path: String) -> void:
			_log_dir_path = path.get_base_dir()
			_save_config()
			_write_log_file(path, path.get_extension().to_lower() == "html"))


func _write_log_file(path: String, html: bool) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_log("ログを保存できませんでした: " + path)
		return
	if html:
		f.store_string(PhiaFeatures.log_html("PHIA log", _log_lines))
	else:
		f.store_string("\n".join(_log_lines))
	f.close()
	_log("ログを保存しました: " + path)


func _choose_log_dir() -> void:
	_show_file_dialog("ログの保存先フォルダを選択", FileDialog.FILE_MODE_OPEN_DIR,
		_log_dir_path, "", [],
		func(path: String) -> void:
			_log_dir_path = path
			_save_config()
			_log("ログ保存先: " + path))


func _choose_screenshot_save() -> void:
	# Capture first so the dialog itself is not in the picture.
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var dt := Time.get_datetime_dict_from_system()
	var file_name := "phia_%04d%02d%02d_%02d%02d%02d.png" % [
		int(dt.year), int(dt.month), int(dt.day), int(dt.hour),
		int(dt.minute), int(dt.second)]
	_show_file_dialog("スクリーンショットの保存先を選択",
		FileDialog.FILE_MODE_SAVE_FILE, _screenshot_dir_path, file_name,
		["*.png ; PNG画像"],
		func(path: String) -> void:
			_screenshot_dir_path = path.get_base_dir()
			_save_config()
			DirAccess.make_dir_recursive_absolute(path.get_base_dir())
			if img.save_png(path) == OK:
				_log("スクリーンショットを保存しました: " + path)
			else:
				_log("スクリーンショットを保存できませんでした: " + path))


func _choose_graphics_dir() -> void:
	_show_file_dialog("素材フォルダを選択（NeoPHIと同じ実行ファイル隣の構成）",
		FileDialog.FILE_MODE_OPEN_DIR,
		_graphics_dir if _graphics_dir != "" else _app_dir(), "", [],
		func(path: String) -> void:
			_graphics_dir = path
			_save_config()
			_reload_graphics()
			_log("グラフィックスフォルダ: " + path + "（設定に保存: " + _global_path(_config_file_path) + "）"))

func _choose_config_folder() -> void:
	OS.shell_open(_global_path(_config_file_path).get_base_dir())
	_log("設定フォルダ: " + _global_path(_config_file_path).get_base_dir())
