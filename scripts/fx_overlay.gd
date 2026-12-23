class_name FxOverlay
extends Control
## NeoPHI combat effects in screen space, same shapes, frames
## and colours as NeoPHI map_view.gd _draw_swing/_draw_slash
## (wind-cut streaks: white main line, blue lines trailing).
## Positions are screen points supplied by main each frame
## from the 3D actor positions.

const SWING_FRAMES := 6
const SWING_FRAME := 0.03
const SWING_COLORS := [Color.WHITE, Color(0.890, 0.949, 0.992),
	Color(0.733, 0.871, 0.984), Color(0.565, 0.792, 0.976),
	Color(0.392, 0.710, 0.965), Color(0.259, 0.647, 0.961)]
const SWING_START := -1.9
const SWING_SWEEP := 2.6
const SWING_STREAKS := [[21.0, 0.0, 3.0], [16.0, 0.3, 2.0], [25.0, 0.55, 1.5]]
const SLASH_FRAMES := 5
const SLASH_FRAME := 0.036
const SLASH_COLORS := [Color.WHITE, Color.WHITE, Color(0.890, 0.949, 0.992),
	Color(0.733, 0.871, 0.984), Color(0.565, 0.792, 0.976)]

var swings: Array = [] # {from: Vector2, to: Vector2, spawned: float, z: float}
var slashes: Array = [] # {center: Vector2, spawned: float, z: float}
var now := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func add_swing(from_c: Vector2, to_c: Vector2, z: float) -> void:
	swings.append({"from": from_c, "to": to_c, "spawned": now, "z": z})
	queue_redraw()


func add_slash(center: Vector2, z: float) -> void:
	slashes.append({"center": center, "spawned": now, "z": z})
	queue_redraw()


func tick(t: float) -> void:
	now = t
	swings = swings.filter(func(f: Dictionary) -> bool:
		return now - float(f["spawned"]) < SWING_FRAME * SWING_FRAMES)
	slashes = slashes.filter(func(f: Dictionary) -> bool:
		return now - float(f["spawned"]) < SLASH_FRAME * SLASH_FRAMES)
	if not swings.is_empty() or not slashes.is_empty():
		queue_redraw()


func _draw() -> void:
	for s in swings:
		_draw_swing(s)
	for s in slashes:
		_draw_slash(s)


func _draw_swing(s: Dictionary) -> void:
	var step := int((now - float(s["spawned"])) / SWING_FRAME)
	if step >= SWING_FRAMES:
		return
	var z := float(s["z"])
	var from_c: Vector2 = s["from"]
	var to_c: Vector2 = s["to"]
	var facing := -PI / 2.0
	if to_c != from_c:
		facing = atan2(to_c.y - from_c.y, to_c.x - from_c.x)
	var pivot := from_c + Vector2(6.0 * z * cos(facing), 6.0 * z * sin(facing))
	var start := facing + SWING_START
	var front := start + SWING_SWEEP * step / float(SWING_FRAMES - 1)
	for i in SWING_STREAKS.size():
		var st: Array = SWING_STREAKS[i]
		var end := maxf(front - float(st[1]), start + 0.12)
		var pts := PhiCombatFx.streak_points(pivot.x, pivot.y, z,
			float(st[0]), start, end, float(st[2]))
		var color_step := mini(step + (0 if i == 0 else 1), SWING_FRAMES - 1)
		draw_colored_polygon(pts, SWING_COLORS[color_step])


func _draw_slash(s: Dictionary) -> void:
	var step := int((now - float(s["spawned"])) / SLASH_FRAME)
	if step >= SLASH_FRAMES:
		return
	var z := float(s["z"])
	var c: Vector2 = s["center"]
	var scale := pow(1.04, step)
	var main := PhiCombatFx.slash_points(c.x, c.y, z)
	var echo := PhiCombatFx.slash_points(c.x + 3.0 * z, c.y - 3.0 * z, z, 0.7)
	draw_colored_polygon(_scaled(main, c, scale), SLASH_COLORS[step])
	draw_colored_polygon(_scaled(echo, c, scale),
		SLASH_COLORS[mini(step + 1, SLASH_FRAMES - 1)])


static func _scaled(pts: PackedVector2Array, c: Vector2,
		scale: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(Vector2(c.x + (p.x - c.x) * scale, c.y + (p.y - c.y) * scale))
	return out
