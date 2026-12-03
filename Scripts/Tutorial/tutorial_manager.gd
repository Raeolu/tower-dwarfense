class_name TutorialManager
extends Node

const PICKUP_SCRIPT := preload("res://Scripts/pickup.gd")

@export var enabled: bool = true
@export var tutorial_ui: TutorialUI
@export var day_night: DayNightCycle
@export var wave_spawner: WaveSpawner
@export var player: Player
@export var power_generator: PowerGenerator
@export var tutorial_paths: Array[Path3D] = []
@export var tutorial_enemy_distance_from_end: float = 18.0

var _pausing_game: bool = false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	add_to_group("tutorial_manager")

	if not enabled:
		return

	if wave_spawner != null:
		wave_spawner.stop_spawning()
		wave_spawner.pause()

	call_deferred("_run_storyboard_tutorial")


func is_pausing_game() -> bool:
	return _pausing_game


func set_game_paused(paused: bool) -> void:
	_pausing_game = paused
	get_tree().paused = paused


func show_dialogue_beat(
	text: String,
	pause_game: bool = true,
	target: Node3D = null,
	target_label: String = "",
	target_offset: Vector3 = Vector3(0.0, 1.2, 0.0),
	auto_hide_seconds: float = 0.0
) -> void:
	if tutorial_ui == null:
		return

	if target != null and is_instance_valid(target):
		tutorial_ui.highlight_target(target, target_label, target_offset)
	else:
		tutorial_ui.clear_highlight()

	if pause_game:
		set_game_paused(true)
		tutorial_ui.show_dialogue(text, true)
		await tutorial_ui.dialogue_confirmed
		tutorial_ui.hide_dialogue()
		set_game_paused(false)
	else:
		tutorial_ui.show_dialogue(text, false, "Clippy", auto_hide_seconds)


func register_moment_trigger(target_signal: Signal, callback: Callable, one_shot: bool = true) -> void:
	var flags := CONNECT_ONE_SHOT if one_shot else 0
	if not target_signal.is_connected(callback):
		target_signal.connect(callback, flags)


func _run_storyboard_tutorial() -> void:
	# Wait one frame so terrain, ores, and UI finish their _ready() setup.
	await get_tree().process_frame
	if not is_inside_tree():
		return

	if tutorial_ui == null or day_night == null or wave_spawner == null or player == null:
		push_warning("TutorialManager: Missing required node references; tutorial skipped.")
		return

	# Let DayNightCycle run for 1 second before pausing it for the tutorial.
	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree():
		return

	day_night.paused = true
	wave_spawner.stop_spawning()
	wave_spawner.pause()

	var build_manager := player.get_node_or_null("BuildManager")
	var min_turret_cost := 1
	if build_manager != null and "cannon_turret_cost" in build_manager:
		min_turret_cost = int(build_manager.cannon_turret_cost)
	if ResourceManager.gold < min_turret_cost:
		ResourceManager.adjust_gold(min_turret_cost - ResourceManager.gold)

	# Panel 1: Welcome message + highlight Magic Crystal.
	await show_dialogue_beat(
		"You've been assigned to guard this magic crystal.",
		true,
		power_generator,
		"Magic Crystal",
		Vector3(0.0, 1.5, 0.0)
	)
	if not is_inside_tree():
		return
	tutorial_ui.clear_highlight()

	# Panel 2: Spawn first enemy close to the player/crystal, pause and highlight it.
	var first_path := _get_first_valid_path()
	if first_path == null:
		_resume_normal_game()
		return

	var first_start_progress := _get_near_end_progress(first_path, tutorial_enemy_distance_from_end)
	var enemy1 := wave_spawner.spawn_single_enemy(EnemyGroup.EnemyType.TUTORIAL, first_path, first_start_progress)
	if enemy1 != null:
		await show_dialogue_beat(
			"Oh no! That's an evil goblin! Stop it from attacking the crystal.",
			true,
			enemy1,
			"Evil Goblin",
			Vector3(0.0, 1.2, 0.0)
		)
	if not is_inside_tree():
		return

	# Panel 3: Guide player to place a turret and watch it destroy the goblin.
	tutorial_ui.highlight_controls(["build", "attack"])
	await show_dialogue_beat(
		"Press Ctrl to enter build mode. When in build mode, press Left Mouse Button to place a turret.",
		true,
		enemy1,
		"Evil Goblin",
		Vector3(0.0, 1.2, 0.0)
	)
	if not is_inside_tree():
		return

	if is_instance_valid(enemy1):
		tutorial_ui.highlight_target(enemy1, "Evil Goblin", Vector3(0.0, 1.2, 0.0))

	var loop_enemy1 := func() -> void:
		if is_instance_valid(enemy1):
			enemy1.set_path(first_path, first_start_progress)
	if is_instance_valid(enemy1):
		enemy1.reached_end.connect(loop_enemy1)

	if build_manager != null and build_manager.has_signal("turret_placed"):
		await build_manager.turret_placed
	if not is_inside_tree():
		return

	tutorial_ui.highlight_controls([])

	if is_instance_valid(enemy1):
		if enemy1.reached_end.is_connected(loop_enemy1):
			enemy1.reached_end.disconnect(loop_enemy1)
	else:
		# Fallback if the player killed enemy1 before placing a turret.
		enemy1 = wave_spawner.spawn_single_enemy(EnemyGroup.EnemyType.TUTORIAL, first_path, first_start_progress)
		if enemy1 != null:
			tutorial_ui.highlight_target(enemy1, "Evil Goblin", Vector3(0.0, 1.2, 0.0))

	if is_instance_valid(enemy1):
		await enemy1.tree_exited
	if not is_inside_tree():
		return

	tutorial_ui.clear_highlight()

	# Panel 4: Relief + spawn second enemy close to the player, outside placed turret range.
	await show_dialogue_beat("Phew, that was a close one!", true)
	if not is_inside_tree():
		return

	var spawn2 := _find_spawn_outside_turrets()
	var path2: Path3D = spawn2["path"]
	var progress2: float = spawn2["progress"]
	var enemy2: Enemy = null
	if path2 != null:
		enemy2 = wave_spawner.spawn_single_enemy(EnemyGroup.EnemyType.TUTORIAL, path2, progress2)

	if enemy2 != null:
		await show_dialogue_beat(
			"Watch out, more are coming!",
			true,
			enemy2,
			"Evil Goblin",
			Vector3(0.0, 1.2, 0.0)
		)
	if not is_inside_tree():
		return

	# Panel 5: Teach manual pickaxe attack on the second enemy.
	if is_instance_valid(enemy2):
		tutorial_ui.highlight_controls(["attack"])
		await show_dialogue_beat(
			"If your turrets are overwhelmed, you can attack as well by pressing Left Mouse Button (pickaxe).",
			true,
			enemy2,
			"Evil Goblin",
			Vector3(0.0, 1.2, 0.0)
		)
		if not is_inside_tree():
			return

		if is_instance_valid(enemy2):
			tutorial_ui.highlight_target(enemy2, "Evil Goblin", Vector3(0.0, 1.2, 0.0))
			var loop_enemy2 := func() -> void:
				if is_instance_valid(enemy2):
					enemy2.set_path(path2, progress2)
			enemy2.reached_end.connect(loop_enemy2)
			await enemy2.tree_exited
	if not is_inside_tree():
		return

	tutorial_ui.highlight_controls([])
	tutorial_ui.clear_highlight()

	# Panels 6 & 7: Upgrade defenses & gather gold dialogue.
	await show_dialogue_beat(
		"Let's upgrade our defenses now that we're left alone. We'll need more money first.",
		true
	)
	if not is_inside_tree():
		return

	# Panels 8 & 9: Mine gold ore and collect the gold nugget.
	var initial_ore := _find_nearest_ore_or_pickup()
	tutorial_ui.highlight_controls(["attack"])
	await show_dialogue_beat(
		"Attack the gold ore with your pickaxe to mine it. Walk through the gold nugget to collect it.",
		true,
		initial_ore,
		"Gold Ore" if initial_ore != null else "",
		Vector3(0.0, 0.9, 0.0)
	)
	if not is_inside_tree():
		return

	await _wait_for_gold_collected()
	if not is_inside_tree():
		return

	tutorial_ui.highlight_controls([])
	tutorial_ui.clear_highlight()

	# Panel 10: Teach dash attack.
	var dash_state := player.get_node_or_null("StateMachine/Dash")
	if dash_state != null and dash_state.has_signal("dash_performed"):
		tutorial_ui.highlight_controls(["dash"])
		await show_dialogue_beat(
			"Speed up your resource gathering by pressing Right Mouse Button to perform a dash attack.",
			true
		)
		if not is_inside_tree():
			return
		await dash_state.dash_performed
		if not is_inside_tree():
			return
		tutorial_ui.highlight_controls([])

	# Panels 11 & 12: Start the 1-minute day timer, and trigger Clippy when night arrives.
	_resume_normal_game()
	register_moment_trigger(day_night.night_started, _on_first_night_started, true)


func _resume_normal_game() -> void:
	day_night.paused = false
	wave_spawner.resume()


func _on_first_night_started() -> void:
	if not is_inside_tree() or tutorial_ui == null:
		return
	show_dialogue_beat(
		"New enemies are coming. Make a stand, these will be tougher than last night!",
		true
	)


func _wait_for_gold_collected() -> void:
	var gold_before: int = ResourceManager.gold
	var current_target := _find_nearest_ore_or_pickup()
	if current_target != null:
		var label := "Gold Nugget" if current_target.get_script() == PICKUP_SCRIPT else "Gold Ore"
		tutorial_ui.highlight_target(current_target, label, Vector3(0.0, 0.9, 0.0))

	while ResourceManager.gold <= gold_before:
		if not is_inside_tree():
			return

		if current_target == null or not is_instance_valid(current_target):
			current_target = _find_nearest_pickup_or_ore()
			if current_target != null:
				var label := "Gold Nugget" if current_target.get_script() == PICKUP_SCRIPT else "Gold Ore"
				tutorial_ui.highlight_target(current_target, label, Vector3(0.0, 0.9, 0.0))
			else:
				tutorial_ui.clear_highlight()

		await get_tree().process_frame


func _find_nearest_ore_or_pickup() -> Node3D:
	var ore := _find_nearest_in_group("resource")
	if ore != null:
		return ore
	return _find_nearest_pickup()


func _find_nearest_pickup_or_ore() -> Node3D:
	var pickup := _find_nearest_pickup()
	if pickup != null:
		return pickup
	return _find_nearest_in_group("resource")


func _find_nearest_in_group(group_name: String) -> Node3D:
	var best: Node3D = null
	var best_dist := INF
	for node in get_tree().get_nodes_in_group(group_name):
		var node3d := node as Node3D
		if node3d == null or not is_instance_valid(node3d):
			continue
		var d := player.global_position.distance_squared_to(node3d.global_position)
		if d < best_dist:
			best_dist = d
			best = node3d
	return best


func _find_nearest_pickup() -> Node3D:
	var current_scene := get_tree().current_scene
	if current_scene == null:
		return null

	var best: Node3D = null
	var best_dist := INF
	for child in current_scene.get_children():
		if child.get_script() == PICKUP_SCRIPT and is_instance_valid(child):
			var node3d := child as Node3D
			if node3d == null:
				continue
			var d := player.global_position.distance_squared_to(node3d.global_position)
			if d < best_dist:
				best_dist = d
				best = node3d
	return best


func _get_valid_tutorial_paths() -> Array[Path3D]:
	var valid: Array[Path3D] = []
	var source := tutorial_paths if not tutorial_paths.is_empty() else wave_spawner.paths
	for p in source:
		if p != null and is_instance_valid(p) and p.curve != null and p.curve.point_count > 0 and p.curve.get_baked_length() > 0.0:
			valid.append(p)
	return valid


func _get_first_valid_path() -> Path3D:
	var valid := _get_valid_tutorial_paths()
	if valid.is_empty():
		return null
	return valid[0]


func _get_near_end_progress(path: Path3D, distance_from_end: float) -> float:
	var length := path.curve.get_baked_length()
	return maxf(length - distance_from_end, 0.0)


func _find_spawn_outside_turrets() -> Dictionary:
	var valid_paths := _get_valid_tutorial_paths()
	if valid_paths.is_empty():
		return {"path": null, "progress": 0.0}

	var turrets: Array = []
	for node in get_tree().get_nodes_in_group("turrets"):
		if is_instance_valid(node) and node is Node3D:
			var range_info: Dictionary = RangeIndicator.get_range_info_from_turret(node)
			var radius: float = float(range_info.get("radius", 10.0))
			if radius <= 0.0:
				radius = 10.0
			turrets.append({"node": node as Node3D, "radius": radius})

	var candidate_distances: Array[float] = [16.0, 20.0, 24.0, 28.0, 32.0]
	var best_outside: Dictionary = {}
	var best_outside_player_dist := INF

	var fallback: Dictionary = {"path": valid_paths[0], "progress": _get_near_end_progress(valid_paths[0], 22.0)}
	var best_margin := -INF

	for p in valid_paths:
		for dist_from_end in candidate_distances:
			var prog := _get_near_end_progress(p, dist_from_end)
			var world_pos := p.to_global(p.curve.sample_baked(prog))

			var min_margin := INF
			var is_outside := true
			for t in turrets:
				var turret_node: Node3D = t["node"]
				var radius: float = t["radius"]
				var margin := world_pos.distance_to(turret_node.global_position) - radius
				min_margin = minf(min_margin, margin)
				if margin <= 4.0:
					is_outside = false

			if is_outside:
				var player_dist := world_pos.distance_to(player.global_position)
				if player_dist < best_outside_player_dist:
					best_outside_player_dist = player_dist
					best_outside = {"path": p, "progress": prog}

			if min_margin > best_margin:
				best_margin = min_margin
				fallback = {"path": p, "progress": prog}

	if not best_outside.is_empty():
		return best_outside
	return fallback
