class_name TutorialUI
extends CanvasLayer

signal dialogue_confirmed

const CONTROL_ROWS: Array[Dictionary] = [
	{"id": "move", "key": "WASD", "action": "Move"},
	{"id": "jump", "key": "Space", "action": "Jump / Double Jump"},
	{"id": "sprint", "key": "Shift", "action": "Sprint"},
	{"id": "build", "key": "Tab", "action": "Build Mode"},
	{"id": "attack", "key": "LMB", "action": "Attack / Place Turret"},
	{"id": "dash", "key": "RMB", "action": "Dash Attack"},
	{"id": "groundpound", "key": "Ctrl", "action": "Slide / Ground Pound (in the air)"},
	{"id": "radial", "key": "Q", "action": "Turret Menu"},
	{"id": "pause", "key": "Esc", "action": "Pause"},
]

const NORMAL_KEY_COLOR := Color(0.85, 0.88, 0.94, 0.90)
const NORMAL_ACTION_COLOR := Color(0.76, 0.79, 0.86, 0.82)
const HIGHLIGHT_COLOR := Color(1.0, 0.82, 0.30, 1.0)

@onready var highlight_overlay: TutorialHighlightOverlay = $HighlightOverlay
@onready var dialogue_root: Control = $DialogueRoot
@onready var clippy_pivot: Node3D = $DialogueRoot/ClippyViewportContainer/ClippySubViewport/ClippyPivot
@onready var clippy_model: Node3D = $DialogueRoot/ClippyViewportContainer/ClippySubViewport/ClippyPivot/ClippyModel
@onready var clippy_camera: Camera3D = $DialogueRoot/ClippyViewportContainer/ClippySubViewport/ClippyCamera
@onready var speech_panel: PanelContainer = $DialogueRoot/SpeechPanel
@onready var message_label: Label = %MessageLabel
@onready var continue_label: Label = %ContinueLabel

@onready var controls_panel: PanelContainer = $ControlsPanel
@onready var controls_list: VBoxContainer = %ControlsList

var _waiting_for_confirm: bool = false
var _auto_hide_timer: float = 0.0
var _bob_time: float = 0.0
var _clippy_base_y: float = 0.0
var _pop_tween: Tween
var _control_row_labels: Dictionary = {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	dialogue_root.visible = false
	controls_panel.visible = true

	_build_controls_rows()
	call_deferred("_frame_clippy_model")


func _process(delta: float) -> void:
	if dialogue_root.visible:
		_bob_time += delta
		clippy_pivot.position.y = _clippy_base_y + sin(_bob_time * 3.0) * 0.05
		clippy_pivot.rotation.y = sin(_bob_time * 1.6) * 0.16

		if _auto_hide_timer > 0.0:
			_auto_hide_timer -= delta
			if _auto_hide_timer <= 0.0:
				hide_dialogue()


func _input(event: InputEvent) -> void:
	if not _waiting_for_confirm or not dialogue_root.visible:
		return

	var current_scene := get_tree().current_scene
	if current_scene != null:
		var pause_menu := current_scene.find_child("PauseMenu", true, false) as Control
		if pause_menu != null and pause_menu.visible:
			return

	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		if key_event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]:
			get_viewport().set_input_as_handled()
			_waiting_for_confirm = false
			dialogue_confirmed.emit()


func show_dialogue(text: String, wait_for_confirm: bool = true, _speaker: String = "Clippy", auto_hide_seconds: float = 0.0) -> void:
	message_label.text = text
	continue_label.visible = wait_for_confirm
	_waiting_for_confirm = wait_for_confirm
	_auto_hide_timer = auto_hide_seconds if not wait_for_confirm else 0.0

	dialogue_root.visible = true
	_play_dialogue_pop()


func hide_dialogue() -> void:
	_waiting_for_confirm = false
	_auto_hide_timer = 0.0
	dialogue_root.visible = false


func highlight_controls(controls: Array[String]) -> void:
	_apply_control_highlights(controls)


func highlight_target(target: Node3D, label: String = "", offset: Vector3 = Vector3(0.0, 1.0, 0.0)) -> void:
	highlight_overlay.set_target(target, label, offset)


func clear_highlight() -> void:
	highlight_overlay.clear_target()


func _play_dialogue_pop() -> void:
	if _pop_tween != null and _pop_tween.is_running():
		_pop_tween.kill()

	speech_panel.pivot_offset = speech_panel.size * 0.5
	speech_panel.scale = Vector2(0.92, 0.92)
	clippy_pivot.scale = Vector3.ONE * 0.85

	_pop_tween = create_tween()
	_pop_tween.set_parallel(true)
	_pop_tween.tween_property(speech_panel, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_tween.tween_property(clippy_pivot, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_controls_rows() -> void:
	for child in controls_list.get_children():
		child.queue_free()
	_control_row_labels.clear()

	for entry in CONTROL_ROWS:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)

		var key_label := Label.new()
		key_label.text = entry["key"]
		key_label.custom_minimum_size = Vector2(62.0, 0.0)
		key_label.add_theme_font_size_override("font_size", 13)
		key_label.add_theme_color_override("font_color", NORMAL_KEY_COLOR)
		key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var action_label := Label.new()
		action_label.text = entry["action"]
		action_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_label.add_theme_font_size_override("font_size", 13)
		action_label.add_theme_color_override("font_color", NORMAL_ACTION_COLOR)
		action_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

		row.add_child(key_label)
		row.add_child(action_label)
		controls_list.add_child(row)
		_control_row_labels[entry["id"]] = [key_label, action_label]


func _apply_control_highlights(highlighted_controls: Array[String]) -> void:
	for control_id in _control_row_labels.keys():
		var labels: Array = _control_row_labels[control_id]
		var key_label: Label = labels[0]
		var action_label: Label = labels[1]
		if control_id in highlighted_controls:
			key_label.add_theme_color_override("font_color", HIGHLIGHT_COLOR)
			action_label.add_theme_color_override("font_color", HIGHLIGHT_COLOR)
		else:
			key_label.add_theme_color_override("font_color", NORMAL_KEY_COLOR)
			action_label.add_theme_color_override("font_color", NORMAL_ACTION_COLOR)


func _frame_clippy_model() -> void:
	if clippy_model == null or clippy_camera == null:
		return

	var combined_aabb := AABB()
	var has_bounds := false
	var pivot_inv := clippy_pivot.global_transform.affine_inverse()

	# Measure unskinned meshes directly (e.g. eyes, eyebrows).
	for node in clippy_model.find_children("*", "MeshInstance3D", true, false):
		var mesh_inst := node as MeshInstance3D
		if mesh_inst == null or mesh_inst.mesh == null or mesh_inst.skin != null:
			continue
		var local_aabb := mesh_inst.get_aabb()
		var xform := pivot_inv * mesh_inst.global_transform
		var transformed := _transform_aabb(xform, local_aabb)
		if not has_bounds:
			combined_aabb = transformed
			has_bounds = true
		else:
			combined_aabb = combined_aabb.merge(transformed)

	# Measure skinned body bounds from Skeleton3D bone poses (bind-pose MeshInstance3D AABB is unscaled).
	for node in clippy_model.find_children("*", "Skeleton3D", true, false):
		var skeleton := node as Skeleton3D
		if skeleton == null:
			continue
		for bone_idx in range(skeleton.get_bone_count()):
			var bone_world := skeleton.global_transform * skeleton.get_bone_global_pose(bone_idx).origin
			var bone_local := pivot_inv * bone_world
			var bone_box := AABB(bone_local - Vector3.ONE * 0.35, Vector3.ONE * 0.70)
			if not has_bounds:
				combined_aabb = bone_box
				has_bounds = true
			else:
				combined_aabb = combined_aabb.merge(bone_box)

	if not has_bounds:
		clippy_camera.position = Vector3(0.0, 0.0, 4.0)
		clippy_camera.look_at(Vector3.ZERO, Vector3.UP)
		return

	var center := combined_aabb.get_center()
	clippy_model.position -= center
	var max_dim := maxf(combined_aabb.size.x, maxf(combined_aabb.size.y, combined_aabb.size.z))
	var dist := maxf(max_dim * 1.75, 2.0)
	clippy_camera.near = 0.05
	clippy_camera.far = maxf(dist * 10.0, 100.0)
	clippy_camera.position = Vector3(0.0, 0.0, dist)
	clippy_camera.look_at(Vector3.ZERO, Vector3.UP)
	_clippy_base_y = clippy_pivot.position.y


func _transform_aabb(xform: Transform3D, aabb: AABB) -> AABB:
	var result := AABB(xform * aabb.position, Vector3.ZERO)
	for ix in [0.0, 1.0]:
		for iy in [0.0, 1.0]:
			for iz in [0.0, 1.0]:
				var corner := aabb.position + aabb.size * Vector3(ix, iy, iz)
				result = result.expand(xform * corner)
	return result
