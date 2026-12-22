class_name PhiaCompassView
extends Control
## 方角コンパス（NeoPHI と同じ見た目）。スキンの
## `Images/Direction.bmp`（50x50 が8つ並ぶ）があればそのセルを出し、
## 無ければ円＋方角文字＋針を描く。針は北を指し、カメラ方位で回る。
## 基本は北向き固定、カメラ回転時は北の画面方向へ針が回り、
## カメラFIX時は北向きのまま。

var direction_tex: Texture2D = null
var label_font: Font = null
var north_angle_deg := 0.0  # screen angle of north, clockwise from up
var mode_text := "北固定"


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(76, 76)


func set_north_angle(deg: float, p_mode_text: String) -> void:
	if absf(deg - north_angle_deg) < 0.05 and p_mode_text == mode_text:
		return
	north_angle_deg = deg
	mode_text = p_mode_text
	queue_redraw()


func _draw() -> void:
	# Skin cell: N=0, W=2, S=4, E=6 (counter-clockwise cells).
	var idx := int(round(fposmod(-north_angle_deg, 360.0) / 45.0)) % 8
	if direction_tex != null and direction_tex.get_width() >= (idx + 1) * 50 \
			and direction_tex.get_height() >= 50:
		draw_texture_rect_region(direction_tex,
			Rect2(Vector2((size.x - minf(size.x, size.y - 18.0)) * 0.5, 0), Vector2.ONE * minf(size.x, size.y - 18.0)), Rect2(idx * 50, 0, 50, 50))
	else:
		_draw_fallback()
	# Mode plate (北固定 / 回転), opaque over the translucent dial.
	var plate_h := 18.0
	var plate := Rect2(0, size.y - plate_h, size.x, plate_h)
	draw_rect(plate, Color(0, 0, 0, 0.68))
	if label_font != null:
		var fs := 13
		var w := label_font.get_string_size(mode_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(label_font,
			Vector2((size.x - w) * 0.5, size.y - 4),
			mode_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


func _draw_fallback() -> void:
	var center := Vector2(size.x * 0.5, (size.y - 18.0) * 0.5)
	var radius := minf(size.x, size.y - 18.0) * 0.5
	draw_circle(center, radius, Color(0.92, 0.89, 0.80, 0.85))
	draw_arc(center, radius - 1.0, 0, TAU, 48, Color(0.25, 0.20, 0.15), 2.0)
	draw_arc(center, radius * 0.62, 0, TAU, 48,
		Color(0.25, 0.20, 0.15, 0.4), 1.0)
	if label_font != null:
		var fs := 13
		var inset := radius * 0.72
		# Letters rotate with the dial so N stays at the needle tip.
		var base := deg_to_rad(north_angle_deg)
		var letters := {"N": 0.0, "E": PI * 0.5, "S": PI, "W": -PI * 0.5}
		for letter in letters:
			var a := base + float(letters[letter])
			var at := center + Vector2(sin(a), -cos(a)) * inset
			var w := label_font.get_string_size(letter,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var col := Color(0.85, 0.20, 0.15) if letter == "N" \
				else Color(0.2, 0.16, 0.12)
			draw_string(label_font, at + Vector2(-w * 0.5, 5),
				letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	var angle := deg_to_rad(north_angle_deg)
	var dir_vec := Vector2(sin(angle), -cos(angle))
	var side := Vector2(-dir_vec.y, dir_vec.x)
	var tip := center + dir_vec * radius * 0.82
	var tail := center - dir_vec * radius * 0.55
	var half := side * radius * 0.16
	draw_colored_polygon(PackedVector2Array(
		[tip, center + half, center - half]), Color(0.85, 0.20, 0.15))
	draw_colored_polygon(PackedVector2Array(
		[tail, center + half, center - half]), Color(0.95, 0.95, 0.95))
	draw_circle(center, radius * 0.10, Color(0.25, 0.20, 0.15))
