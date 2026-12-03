class_name TutorialHighlightOverlay
extends Control

@export var highlight_color: Color = Color(1.0, 0.78, 0.22, 0.95)
@export var outline_color: Color = Color(0.08, 0.06, 0.04, 0.85)
@export var ring_radius: float = 42.0
@export var viewport_margin: float = 56.0

var _target: Node3D
var _target_label: String = ""
var _target_offset: Vector3 = Vector3(0.0, 1.0, 0.0)
var _pulse_time: float = 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_target(target: Node3D, label: String = "", offset: Vector3 = Vector3(0.0, 1.0, 0.0)) -> void:
	_target = target
	_target_label = label
	_target_offset = offset
	_pulse_time = 0.0
	queue_redraw()


func clear_target() -> void:
	_target = null
	_target_label = ""
	queue_redraw()


func _process(delta: float) -> void:
	if _target == null:
		return

	if not is_instance_valid(_target):
		clear_target()
		return

	_pulse_time += delta
	queue_redraw()


func _draw() -> void:
	if _target == null or not is_instance_valid(_target):
		return

	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return

	var world_pos := _target.global_position + _target_offset
	var local := cam.global_transform.affine_inverse() * world_pos
	var rect := get_viewport_rect()
	var inner_rect := rect.grow(-viewport_margin)
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 5.0)

	# In Godot cameras, -Z is forward.
	if local.z < -0.05:
		var screen_pos := cam.unproject_position(world_pos)
		if inner_rect.has_point(screen_pos):
			_draw_on_screen_highlight(screen_pos, pulse)
			return

	_draw_directional_arrow(local, rect, pulse)


func _draw_on_screen_highlight(screen_pos: Vector2, pulse: float) -> void:
	var r := ring_radius + pulse * 6.0
	draw_arc(screen_pos, r + 2.0, 0.0, TAU, 48, outline_color, 5.0, true)
	draw_arc(screen_pos, r, 0.0, TAU, 48, highlight_color, 3.0, true)

	# Four corner ticks around the target.
	var tick_inner := r + 4.0
	var tick_outer := r + 13.0
	for angle in [0.0, PI * 0.5, PI, PI * 1.5]:
		var dir := Vector2(cos(angle), sin(angle))
		draw_line(screen_pos + dir * tick_inner, screen_pos + dir * tick_outer, highlight_color, 3.0, true)

	# Bouncing downward chevron above the ring.
	var bob := pulse * 7.0
	var tip := screen_pos + Vector2(0.0, -r - 12.0 - bob)
	var chevron := PackedVector2Array([
		tip,
		tip + Vector2(-10.0, -14.0),
		tip + Vector2(10.0, -14.0),
	])
	draw_colored_polygon(chevron, highlight_color)
	draw_polyline(PackedVector2Array([chevron[0], chevron[1], chevron[2], chevron[0]]), outline_color, 2.0, true)

	if not _target_label.is_empty():
		var font := ThemeDB.fallback_font
		var font_size := 16
		var text_size := font.get_string_size(_target_label, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
		var text_pos := tip + Vector2(-text_size.x * 0.5, -20.0)
		_draw_label_with_shadow(font, text_pos, _target_label, font_size)


func _draw_directional_arrow(local: Vector3, rect: Rect2, pulse: float) -> void:
	var center := rect.size * 0.5
	# local.x is screen right; local.y is screen up (so -local.y is screen down).
	var dir := Vector2(local.x, -local.y)
	if dir.length_squared() < 0.0001:
		dir = Vector2.RIGHT
	else:
		dir = dir.normalized()

	var half_w := maxf(rect.size.x * 0.5 - viewport_margin, 20.0)
	var half_h := maxf(rect.size.y * 0.5 - viewport_margin, 20.0)
	var tx := half_w / absf(dir.x) if absf(dir.x) > 0.0001 else INF
	var ty := half_h / absf(dir.y) if absf(dir.y) > 0.0001 else INF
	var edge_pos := center + dir * minf(tx, ty)

	var bounce := dir * (pulse * 6.0)
	var tip := edge_pos + bounce
	var perp := Vector2(-dir.y, dir.x)
	var arrow_len := 28.0
	var arrow_half_w := 16.0

	var poly := PackedVector2Array([
		tip,
		tip - dir * arrow_len + perp * arrow_half_w,
		tip - dir * (arrow_len * 0.68),
		tip - dir * arrow_len - perp * arrow_half_w,
	])
	draw_colored_polygon(poly, highlight_color)
	draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), outline_color, 2.5, true)

	var label_text := _target_label if not _target_label.is_empty() else "Look here"
	var font := ThemeDB.fallback_font
	var font_size := 15
	var text_size := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	var label_center := edge_pos - dir * 50.0
	var text_pos := label_center - Vector2(text_size.x * 0.5, -text_size.y * 0.35)
	text_pos.x = clampf(text_pos.x, 12.0, maxf(rect.size.x - text_size.x - 12.0, 12.0))
	text_pos.y = clampf(text_pos.y, 24.0, maxf(rect.size.y - 12.0, 24.0))
	_draw_label_with_shadow(font, text_pos, label_text, font_size)


func _draw_label_with_shadow(font: Font, pos: Vector2, text: String, font_size: int) -> void:
	draw_string(font, pos + Vector2(1.5, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_color)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, highlight_color)
