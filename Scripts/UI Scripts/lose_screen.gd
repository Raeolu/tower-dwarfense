class_name LoseScreen
extends CanvasLayer

@export var generator: PowerGenerator
@export var show_delay: float = 1.8

@onready var root_control: Control = $Root
@onready var retry_button: Button = %RetryButton

var _shown: bool = false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	add_to_group("lose_screen")

	root_control.visible = false
	root_control.modulate.a = 0.0

	if generator == null and get_tree().current_scene != null:
		generator = get_tree().current_scene.find_child("PowerGenerator", true, false) as PowerGenerator

	if generator != null and not generator.destroyed.is_connected(_on_generator_destroyed):
		generator.destroyed.connect(_on_generator_destroyed)


func is_showing() -> bool:
	return _shown


func _on_generator_destroyed() -> void:
	if _shown:
		return
	_shown = true

	var current_scene: Node = get_tree().current_scene
	if current_scene != null:
		var tutorial_ui: Node = current_scene.find_child("TutorialUI", true, false)
		if tutorial_ui != null:
			if tutorial_ui.has_method("hide_dialogue"):
				tutorial_ui.call("hide_dialogue")
			if tutorial_ui.has_method("clear_highlight"):
				tutorial_ui.call("clear_highlight")

		var day_night: Node = current_scene.find_child("DayNightCycle", true, false)
		if day_night != null and "paused" in day_night:
			day_night.set("paused", true)

	var wave_spawner: Node = get_tree().get_first_node_in_group("wave_spawner")
	if wave_spawner != null and wave_spawner.has_method("pause"):
		wave_spawner.call("pause")

	await get_tree().create_timer(show_delay).timeout
	if not is_inside_tree():
		return

	root_control.modulate.a = 0.0
	root_control.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var tween: Tween = create_tween()
	tween.tween_property(root_control, "modulate:a", 1.0, 0.35) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_OUT)

	retry_button.grab_focus()


func _on_retry_pressed() -> void:
	ResourceManager.reset_resources()
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().reload_current_scene()
