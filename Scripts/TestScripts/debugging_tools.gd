class_name DebuggingTools
extends Node

@export var power_generator: PowerGenerator
@export var wave_spawner: WaveSpawner
@export var win_screen: WinScreen
@export var debug_paths: Array[Path3D] = []

@export_group("Debug Settings")
@export var generator_damage_amount: int = 25
@export var gold_amount: int = 10
@export var spawn_distance_from_end: float = 12.0

@export_group("Debug Actions")
@export var trigger_win_now: bool = false:
	set(v):
		if v:
			trigger_win_now = false
			trigger_win()
			notify_property_list_changed()

@export var trigger_lose_now: bool = false:
	set(v):
		if v:
			trigger_lose_now = false
			trigger_lose()
			notify_property_list_changed()

@export var damage_generator_now: bool = false:
	set(v):
		if v:
			damage_generator_now = false
			damage_generator()
			notify_property_list_changed()

@export var spawn_tutorial_enemy_now: bool = false:
	set(v):
		if v:
			spawn_tutorial_enemy_now = false
			spawn_tutorial_enemy()
			notify_property_list_changed()

@export var give_gold_now: bool = false:
	set(v):
		if v:
			give_gold_now = false
			give_gold()
			notify_property_list_changed()


func trigger_win() -> void:
	if not _can_run_debug_action():
		return

	for node in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(node):
			node.queue_free()

	var spawner: WaveSpawner = _get_wave_spawner()
	if spawner != null:
		spawner.stop_spawning()
		spawner.pause()
		spawner.all_waves_cleared.emit()
		return

	var screen: WinScreen = _get_win_screen()
	if screen != null:
		screen.call("_on_all_waves_cleared")


func trigger_lose() -> void:
	if not _can_run_debug_action():
		return

	var gen: PowerGenerator = _get_power_generator()
	if gen == null:
		push_warning("DebuggingTools: No PowerGenerator found.")
		return

	gen.take_damage(maxi(gen.health, 1))


func damage_generator() -> void:
	if not _can_run_debug_action():
		return

	var gen: PowerGenerator = _get_power_generator()
	if gen == null:
		push_warning("DebuggingTools: No PowerGenerator found.")
		return

	gen.take_damage(generator_damage_amount)


func spawn_tutorial_enemy() -> void:
	if not _can_run_debug_action():
		return

	var spawner: WaveSpawner = _get_wave_spawner()
	if spawner == null:
		push_warning("DebuggingTools: No WaveSpawner found.")
		return

	var selected_path: Path3D = _pick_valid_path(spawner)
	if selected_path == null:
		push_warning("DebuggingTools: No valid Path3D found to spawn tutorial enemy.")
		return

	var path_length: float = selected_path.curve.get_baked_length()
	var start_progress: float = maxf(path_length - spawn_distance_from_end, 0.0)
	spawner.spawn_single_enemy(EnemyGroup.EnemyType.TUTORIAL, selected_path, start_progress)


func give_gold() -> void:
	if not _can_run_debug_action():
		return

	var res_mgr: Node = get_node_or_null("/root/ResourceManager")
	if res_mgr != null and res_mgr.has_method("adjust_gold"):
		res_mgr.call("adjust_gold", gold_amount)


func _can_run_debug_action() -> bool:
	if Engine.is_editor_hint():
		push_warning("DebuggingTools: Run the game and select DebuggingTools in the Remote scene tree to use debug buttons.")
		return false
	return is_inside_tree()


func _get_power_generator() -> PowerGenerator:
	if power_generator != null and is_instance_valid(power_generator):
		return power_generator
	if get_tree().current_scene != null:
		return get_tree().current_scene.find_child("PowerGenerator", true, false) as PowerGenerator
	return null


func _get_wave_spawner() -> WaveSpawner:
	if wave_spawner != null and is_instance_valid(wave_spawner):
		return wave_spawner
	return get_tree().get_first_node_in_group("wave_spawner") as WaveSpawner


func _get_win_screen() -> WinScreen:
	if win_screen != null and is_instance_valid(win_screen):
		return win_screen
	return get_tree().get_first_node_in_group("win_screen") as WinScreen


func _pick_valid_path(spawner: WaveSpawner) -> Path3D:
	var candidates: Array[Path3D] = debug_paths if not debug_paths.is_empty() else spawner.paths
	var valid: Array[Path3D] = []
	for p in candidates:
		if p != null and is_instance_valid(p) and p.curve != null and p.curve.point_count > 0 and p.curve.get_baked_length() > 0.0:
			valid.append(p)
	if valid.is_empty():
		return null
	return valid.pick_random()
