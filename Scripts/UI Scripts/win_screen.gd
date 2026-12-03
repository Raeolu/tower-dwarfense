class_name WinScreen
extends CanvasLayer

@export var wave_spawner: WaveSpawner
@export var generator: PowerGenerator
@export var show_delay: float = 0.8

@onready var root_control: Control = $Root
@onready var play_again_button: Button = %PlayAgainButton

var _shown: bool = false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	add_to_group("win_screen")

	root_control.visible = false
	root_control.modulate.a = 0.0

	if wave_spawner == null:
		wave_spawner = get_tree().get_first_node_in_group("wave_spawner") as WaveSpawner
	if generator == null and get_tree().current_scene != null:
		generator = get_tree().current_scene.find_child("PowerGenerator", true, false) as PowerGenerator

	if wave_spawner != null and not wave_spawner.all_waves_cleared.is_connected(_on_all_waves_cleared):
		wave_spawner.all_waves_cleared.connect(_on_all_waves_cleared)


func is_showing() -> bool:
	return _shown


func _on_all_waves_cleared() -> void:
	if _shown:
		return

	# Wait one frame so a simultaneous final-enemy crystal hit resolves first.
	await get_tree().process_frame
	if not is_inside_tree():
		return

	if _is_defeat_active() or _has_living_enemies():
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

	if wave_spawner != null:
		wave_spawner.pause()

	await get_tree().create_timer(show_delay).timeout
	if not is_inside_tree() or _is_defeat_active():
		_shown = false
		return

	root_control.modulate.a = 0.0
	root_control.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var tween: Tween = create_tween()
	tween.tween_property(root_control, "modulate:a", 1.0, 0.35) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_OUT)

	play_again_button.grab_focus()


func _is_defeat_active() -> bool:
	if generator != null and is_instance_valid(generator) and generator.health <= 0:
		return true
	var lose_screen: Node = get_tree().get_first_node_in_group("lose_screen")
	if lose_screen != null and lose_screen.has_method("is_showing") and bool(lose_screen.call("is_showing")):
		return true
	return false


func _has_living_enemies() -> bool:
	for node in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			return true
	return false


func _on_play_again_pressed() -> void:
	ResourceManager.reset_resources()
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().reload_current_scene()
