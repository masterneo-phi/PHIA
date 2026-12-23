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
var casts: Array = []
var bolts: Array = []
var impacts: Array = []
const BOLT_STEPS := 10
const BOLT_STEP := 0.028
const BOLT_COLOR := Color(0.310, 0.765, 0.969)
const BOLT_TAIL_LEN := 42.0
const BOLT_TAIL_WIDTH := 7.0
const BOLT_ORBIT_R := 7.0
const BOLT_ORBIT_STEP := 1.1
const IMPACT_FRAMES := 6
const IMPACT_FRAME := 0.03
const IMPACT_COLORS := [Color.WHITE, Color(0.882, 0.961, 0.996), Color(0.702, 0.898, 0.988), Color(0.506, 0.831, 0.980), Color(0.310, 0.765, 0.969), Color(0.161, 0.714, 0.965)]
const IMPACT_SPARKS := 8
const CAST_DURATION := 0.9
const CAST_RING_COUNT := 3
const CAST_RING_DELAY := 0.16
const CAST_RING_MAX_R := 34.0
const CAST_COLORS := IMPACT_COLORS
const CAST_SPARKS := 10
var now := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _real_now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0


func _process(_delta: float) -> void:
	# Own real clock: effects must expire even if the main loop
	# is offline/background or its _time stalls (slash lingered
	# forever, 2026-12-23 report).
	tick(_real_now())


func add_swing(from_c: Vector2, to_c: Vector2, z: float) -> void:
	now = _real_now()
	swings.append({"from": from_c, "to": to_c, "spawned": now, "z": z})
	queue_redraw()


func add_slash(center: Vector2, z: float) -> void:
	now = _real_now()
	slashes.append({"center": center, "spawned": now, "z": z})
	queue_redraw()


func add_cast(center: Vector2, z: float) -> void:
	now = _real_now()
	casts.append({"center": center, "spawned": now, "z": z})
	queue_redraw()


func add_bolt(from_c: Vector2, to_c: Vector2, z: float) -> void:
	now = _real_now()
	bolts.append({"start": from_c, "end": to_c, "spawned": now, "z": z})
	queue_redraw()


func add_impact(center: Vector2, z: float) -> void:
	now = _real_now()
	impacts.append({"center": center, "spawned": now, "z": z})
	queue_redraw()


func tick(_t: float) -> void:
	now = _real_now()
	var had := not swings.is_empty() or not slashes.is_empty() or not casts.is_empty() or not bolts.is_empty() or not impacts.is_empty()
	swings = swings.filter(func(f: Dictionary) -> bool:
		return now - float(f["spawned"]) < SWING_FRAME * SWING_FRAMES)
	slashes = slashes.filter(func(f: Dictionary) -> bool:
		return now - float(f["spawned"]) < SLASH_FRAME * SLASH_FRAMES)
	casts = casts.filter(func(f: Dictionary) -> bool:
		return now - float(f["spawned"]) < CAST_DURATION)
	bolts = bolts.filter(func(f: Dictionary) -> bool:
		return now - float(f["spawned"]) < BOLT_STEP * BOLT_STEPS)
	impacts = impacts.filter(func(f: Dictionary) -> bool:
		return now - float(f["spawned"]) < IMPACT_FRAME * IMPACT_FRAMES)
	# Redraw also on the frame the last effect expires, or the
	# final streak polygon stays on screen (2026-12-23 report:
	# attack effect lingered).
	if had:
		queue_redraw()


func _draw() -> void:
	for s in swings:
		_draw_swing(s)
	for s in slashes:
		_draw_slash(s)
	for s in casts:
		_draw_cast(s)
	for s in bolts:
		_draw_bolt(s)
	for s in impacts:
		_draw_impact(s)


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


# NeoPHI 2D magic effects as-is (map_view.gd _draw_cast/_draw_bolt/
# _draw_impact), only the centre is already in screen pixels.
func _draw_cast(im: Dictionary) -> void:
	var age := now - float(im["spawned"])
	if age < 0.0 or age >= CAST_DURATION:
		return
	var z := float(im["z"])
	var t := age / CAST_DURATION
	var center: Vector2 = im["center"]
	var base: Color = CAST_COLORS[mini(int(t * CAST_COLORS.size()), CAST_COLORS.size() - 1)]
	var lead := _cast_ring_progress(age, 0)
	if lead > 0.0:
		draw_circle(center, _cast_ring_radius(lead) * z, Color(base.r, base.g, base.b, 0.16 * (1.0 - lead)))
	var flash_a := pow(1.0 - t, 1.5)
	if flash_a > 0.01:
		draw_circle(center, lerpf(15.0, 7.0, t) * z, Color(base.r, base.g, base.b, 0.55 * flash_a))
		draw_circle(center, lerpf(9.0, 4.0, t) * z, Color(1, 1, 1, 0.9 * flash_a))
	for i in CAST_RING_COUNT:
		var pr := _cast_ring_progress(age, i)
		if pr <= 0.0 or pr >= 1.0:
			continue
		draw_arc(center, _cast_ring_radius(pr) * z, 0.0, TAU, 64,
			Color(base.r, base.g, base.b, 0.95 * (1.0 - pr)),
			maxf(1.0, lerpf(3.2, 1.2, pr) * z), true)
	if lead > 0.0 and lead < 1.0:
		var spark := Color(base.r, base.g, base.b, 0.9 * (1.0 - lead))
		var r := _cast_ring_radius(lead) * z
		for i in CAST_SPARKS:
			var angle := i * TAU / CAST_SPARKS + age * 1.2
			draw_colored_polygon(PhiCombatFx.radial_spark_points(
				center.x + r * cos(angle), center.y + r * sin(angle), z,
				angle, lerpf(7.0, 3.0, lead), 1.2), spark)


static func _cast_ring_progress(age: float, index: int) -> float:
	var start := CAST_RING_DELAY * float(index)
	if age <= start:
		return 0.0
	return clampf((age - start) / (CAST_DURATION - start), 0.0, 1.0)


static func _cast_ring_radius(progress: float) -> float:
	var pr := clampf(progress, 0.0, 1.0)
	return lerpf(4.0, CAST_RING_MAX_R, 1.0 - (1.0 - pr) * (1.0 - pr))


func _draw_bolt(b: Dictionary) -> void:
	var step := int((now - float(b["spawned"])) / BOLT_STEP)
	if step >= BOLT_STEPS:
		return
	var z := float(b["z"])
	var start: Vector2 = b["start"]
	var end: Vector2 = b["end"]
	var d := (end - start) / BOLT_STEPS
	var head := start + d * (step + 1)
	var dist := d.length()
	var u := d / dist if dist > 0.000001 else Vector2.RIGHT
	var tail_len := minf((head - start).length(), BOLT_TAIL_LEN * z)
	var tail := head - u * tail_len
	draw_colored_polygon(PhiCombatFx.comet_tail_points(head.x, head.y, tail.x, tail.y, z, BOLT_TAIL_WIDTH), BOLT_COLOR)
	var inner := head - u * tail_len * 0.55
	draw_colored_polygon(PhiCombatFx.comet_tail_points(head.x, head.y, inner.x, inner.y, z, BOLT_TAIL_WIDTH * 0.45), Color.WHITE)
	draw_circle(head, 5.0 * z, BOLT_COLOR)
	draw_circle(head, 2.0 * z, Color.WHITE)
	var phases := [0.0, PI]
	var spark_colors := [Color.WHITE, Color(0.702, 0.898, 0.988)]
	for i in 2:
		var angle: float = step * BOLT_ORBIT_STEP + phases[i]
		draw_circle(head + Vector2(BOLT_ORBIT_R * z * cos(angle), BOLT_ORBIT_R * z * sin(angle)), 1.5 * z, spark_colors[i])


func _draw_impact(im: Dictionary) -> void:
	var step := int((now - float(im["spawned"])) / IMPACT_FRAME)
	if step >= IMPACT_FRAMES:
		return
	var z := float(im["z"])
	var c: Vector2 = im["center"]
	var color: Color = IMPACT_COLORS[step]
	if step < 3:
		draw_circle(c, (9.0 - 2.0 * step) * z, color)
	draw_arc(c, (4.0 + 4.0 * step) * z, 0.0, TAU, 64, color,
		maxf(1.0, 2.0 * z - floorf(step * z / 2.0)), true)
	if step >= 1:
		draw_arc(c, (4.0 + 3.0 * (step - 1)) * z, 0.0, TAU, 64, color, z, true)
	for i in IMPACT_SPARKS:
		var angle := i * PI * 2.0 / IMPACT_SPARKS
		draw_colored_polygon(PhiCombatFx.radial_spark_points(c.x, c.y, z, angle, 6.0 + 3.0 * step, 1.2), color)
