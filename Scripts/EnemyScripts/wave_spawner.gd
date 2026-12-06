class_name WaveSpawner
extends Node3D

signal wave_started(wave_index: int)
signal wave_finished_spawning(wave_index: int)
signal wave_cleared(wave_index: int)
signal all_waves_completed
signal all_waves_cleared
signal enemy_spawned(enemy: Node3D)

enum _State {
	IDLE,
	SPAWNING,
	WAITING_FOR_CLEAR,
	WAITING_NEXT_WAVE,
	FINISHED,
}

@export var paths: Array[Path3D] = []
@export var waves: Array[WaveData] = []
@export var auto_start: bool = true
@export_range(0.0, 60.0, 0.5, "or_greater", "suffix:s") var delay_between_waves: float = 5.0
@export var wait_for_wave_clear: bool = false

@export var simple_enemy_scene: PackedScene = preload("res://Scenes/Testing/enemy.tscn")
@export var fast_enemy_scene: PackedScene = preload("res://Scenes/Testing/enemy_fast_example.tscn")
@export var heavy_enemy_scene: PackedScene = preload("res://Scenes/Testing/enemy_heavy.tscn")
@export var tutorial_enemy_scene: PackedScene = preload("res://Scenes/Testing/tutorial_enemy.tscn")

var current_wave_index: int = -1

var _state: _State = _State.IDLE
var _spawn_queue: Array[PackedScene] = []
var _spawn_timer: float = 0.0
var _spawn_interval: float = 1.0
var _wave_delay_timer: float = 0.0
var _active_enemies: int = 0
var _wave_total_enemies: int = 0
var _wave_spawned_enemies: int = 0
var _last_path_name: String = "-"
var _paused: bool = false
var _all_waves_cleared_emitted: bool = false


func _ready() -> void:
	add_to_group("wave_spawner")

	# the difficulty from the menu decides how many paths enemies come from (easy 1, normal 2, hard 3)
	paths.resize(mini(paths.size(), GameSettings.path_count))

	if auto_start and not waves.is_empty():
		start_spawning()


func _process(delta: float) -> void:
	if _paused:
		return

	match _state:
		_State.SPAWNING:
			_spawn_timer -= delta
			while _state == _State.SPAWNING and _spawn_timer <= 0.0 and not _spawn_queue.is_empty():
				var next_scene: PackedScene = _spawn_queue.pop_front()
				_spawn_enemy(next_scene)
				_spawn_timer += _spawn_interval
			if _state == _State.SPAWNING and _spawn_queue.is_empty():
				_finish_current_wave_spawning()

		_State.WAITING_NEXT_WAVE:
			_wave_delay_timer -= delta
			if _wave_delay_timer <= 0.0:
				start_wave(current_wave_index + 1)


func start_spawning() -> void:
	_paused = false
	_active_enemies = 0
	_all_waves_cleared_emitted = false
	_spawn_queue.clear()
	start_wave(0)


func stop_spawning() -> void:
	_paused = false
	_state = _State.IDLE
	_spawn_queue.clear()


func pause() -> void:
	_paused = true


func resume() -> void:
	_paused = false


func is_paused() -> bool:
	return _paused


func start_wave(wave_index: int) -> void:
	if wave_index < 0 or wave_index >= waves.size():
		return

	var wave := waves[wave_index]

	current_wave_index = wave_index
	_all_waves_cleared_emitted = false
	_spawn_queue.clear()

	for group in wave.enemy_groups:
		var enemy_scene := _get_scene_for_type(group.enemy_type)

		for i in range(group.count):
			_spawn_queue.append(enemy_scene)

	_spawn_interval = 1.0 / maxf(wave.spawn_rate, 0.001)
	_spawn_timer = 0.0
	_wave_total_enemies = _spawn_queue.size()
	_wave_spawned_enemies = 0
	_last_path_name = "-"
	_state = _State.SPAWNING
	wave_started.emit(current_wave_index)

	if _spawn_queue.is_empty():
		_finish_current_wave_spawning()


func _get_scene_for_type(enemy_type: EnemyGroup.EnemyType) -> PackedScene:
	match enemy_type:
		EnemyGroup.EnemyType.SIMPLE:
			return simple_enemy_scene
		EnemyGroup.EnemyType.FAST:
			return fast_enemy_scene
		EnemyGroup.EnemyType.HEAVY:
			return heavy_enemy_scene
		EnemyGroup.EnemyType.TUTORIAL:
			return tutorial_enemy_scene
	return null


func _get_valid_paths() -> Array[Path3D]:
	var valid_paths: Array[Path3D] = []
	for path in paths:
		if path != null and is_instance_valid(path) and path.curve != null and path.curve.point_count > 0:
			valid_paths.append(path)
	return valid_paths


func spawn_single_enemy(enemy_type: EnemyGroup.EnemyType, selected_path: Path3D = null, start_progress: float = 0.0) -> Enemy:
	var enemy_scene := _get_scene_for_type(enemy_type)
	if enemy_scene == null:
		return null

	if selected_path == null or not is_instance_valid(selected_path) or selected_path.curve == null or selected_path.curve.point_count == 0:
		var valid_paths := _get_valid_paths()
		if valid_paths.is_empty():
			push_warning("WaveSpawner: No valid Path3D with curve points assigned.")
			return null
		selected_path = valid_paths.pick_random()

	var instance := enemy_scene.instantiate()
	var enemy_node := instance as Node3D
	if enemy_node == null:
		push_warning("WaveSpawner: Spawned enemy scene root is not a Node3D.")
		instance.queue_free()
		return null

	var clamped_progress := clampf(start_progress, 0.0, selected_path.curve.get_baked_length())
	var spawn_global_pos := selected_path.to_global(selected_path.curve.sample_baked(clamped_progress))
	var parent := get_tree().current_scene
	if parent is Node3D:
		enemy_node.position = parent.to_local(spawn_global_pos)
	else:
		enemy_node.position = spawn_global_pos

	parent.add_child(enemy_node)
	if enemy_node.has_method("set_path"):
		enemy_node.set_path(selected_path, clamped_progress)

	_active_enemies += 1
	_last_path_name = selected_path.name
	enemy_node.tree_exited.connect(_on_enemy_removed, CONNECT_ONE_SHOT)
	enemy_spawned.emit(enemy_node)
	return enemy_node as Enemy


func _spawn_enemy(enemy_scene: PackedScene) -> void:
	var valid_paths := _get_valid_paths()
	if valid_paths.is_empty():
		push_warning("WaveSpawner: No valid Path3D with curve points assigned in 'paths'.")
		return

	var selected_path: Path3D = valid_paths.pick_random()
	var instance := enemy_scene.instantiate()
	var enemy := instance as Node3D
	if enemy == null:
		push_warning("WaveSpawner: Spawned enemy scene root is not a Node3D.")
		instance.queue_free()
		return

	var spawn_global_pos := selected_path.to_global(selected_path.curve.sample_baked(0.0))
	var parent := get_tree().current_scene
	if parent is Node3D:
		enemy.position = parent.to_local(spawn_global_pos)
	else:
		enemy.position = spawn_global_pos

	parent.add_child(enemy)
	if enemy.has_method("set_path"):
		enemy.set_path(selected_path)

	_active_enemies += 1
	_wave_spawned_enemies += 1
	_last_path_name = selected_path.name
	enemy.tree_exited.connect(_on_enemy_removed, CONNECT_ONE_SHOT)
	enemy_spawned.emit(enemy)


func _finish_current_wave_spawning() -> void:
	wave_finished_spawning.emit(current_wave_index)
	if wait_for_wave_clear and _active_enemies > 0:
		_state = _State.WAITING_FOR_CLEAR
	else:
		if _active_enemies == 0:
			wave_cleared.emit(current_wave_index)
		_advance_or_finish()


func _on_enemy_removed() -> void:
	_active_enemies = maxi(_active_enemies - 1, 0)
	if _state == _State.WAITING_FOR_CLEAR and _active_enemies == 0:
		wave_cleared.emit(current_wave_index)
		_advance_or_finish()
	elif _state == _State.FINISHED and _active_enemies == 0 and not _all_waves_cleared_emitted:
		_all_waves_cleared_emitted = true
		all_waves_cleared.emit()


func _advance_or_finish() -> void:
	if current_wave_index + 1 < waves.size():
		_wave_delay_timer = maxf(delay_between_waves, 0.0)
		_state = _State.WAITING_NEXT_WAVE
	else:
		_state = _State.FINISHED
		all_waves_completed.emit()
		if _active_enemies == 0 and not _all_waves_cleared_emitted:
			_all_waves_cleared_emitted = true
			all_waves_cleared.emit()


func get_state_name() -> String:
	if _paused and _state != _State.FINISHED:
		return "Paused"

	match _state:
		_State.IDLE:
			return "Idle"
		_State.SPAWNING:
			return "Spawning"
		_State.WAITING_FOR_CLEAR:
			return "Waiting for Clear"
		_State.WAITING_NEXT_WAVE:
			return "Next Wave Delay"
		_State.FINISHED:
			return "Finished"
	return "Unknown"


func get_debug_info() -> Dictionary:
	var current_spawn_rate := 0.0
	if current_wave_index >= 0 and current_wave_index < waves.size() and waves[current_wave_index] != null:
		current_spawn_rate = waves[current_wave_index].spawn_rate

	return {
		"state": get_state_name(),
		"wave_index": current_wave_index,
		"wave_count": waves.size(),
		"spawned": _wave_spawned_enemies,
		"total": _wave_total_enemies,
		"active_enemies": _active_enemies,
		"next_wave_in": maxf(_wave_delay_timer, 0.0) if _state == _State.WAITING_NEXT_WAVE else 0.0,
	}
