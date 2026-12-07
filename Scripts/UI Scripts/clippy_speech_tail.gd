extends Control

const FILL_COLOR := Color(1.0, 0.96, 0.72, 0.98)
const BORDER_COLOR := Color(0.08, 0.08, 0.08, 1.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 1


func _draw() -> void:
	# Pointed curved speech tail pointing left toward Clippy.
	var right_x := size.x + 2.5
	var top_y := clampf(size.y * 0.24, 14.0, size.y - 26.0)
	var bot_y := top_y + 18.0
	var tip := Vector2(-2.0, top_y - 6.0)

	var top_curve := PackedVector2Array([
		Vector2(right_x, top_y),
		Vector2(size.x * 0.45, top_y - 4.0),
		tip,
	])
	var bot_curve := PackedVector2Array([
		tip,
		Vector2(size.x * 0.38, top_y + 6.0),
		Vector2(right_x, bot_y),
	])

	var poly := PackedVector2Array()
	for p in top_curve:
		poly.append(p)
	for i in range(1, bot_curve.size()):
		poly.append(bot_curve[i])

	draw_colored_polygon(poly, FILL_COLOR)
	draw_polyline(top_curve, BORDER_COLOR, 2.0, true)
	draw_polyline(bot_curve, BORDER_COLOR, 2.0, true)
