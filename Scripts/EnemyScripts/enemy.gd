class_name Enemy
extends CharacterBody3D

signal reached_end
signal health_changed(health: int)
signal died

@export var speed: float = 3.0
@export var max_health: int = 20
@export var path: Path3D
@export var face_path_direction: bool = true
@export var attack := 10

@export var anim_player: AnimationPlayer

var health: int = 0
var _progress: float = 0.0


func _ready() -> void:
	health = max_health
	if path != null:
		set_path(path)
	if anim_player == null:
		pass
	else: 
		anim_player.play("WALK")


func set_path(new_path: Path3D) -> void:
	path = new_path
	_progress = 0.0
	if _has_valid_curve():
		global_position = path.to_global(path.curve.sample_baked(0.0))


func take_damage(amount: int) -> void:
	if amount <= 0 or health <= 0 or is_queued_for_deletion():
		return

	health = maxi(health - amount, 0)
	health_changed.emit(health)
	if health <= 0:
		die()


func die() -> void:
	died.emit()
	queue_free()


func _physics_process(delta: float) -> void:
	if not _has_valid_curve():
		return

	var curve := path.curve
	var path_length := curve.get_baked_length()
	if path_length <= 0.0:
		return

	_progress += speed * delta
	if _progress >= path_length:
		global_position = path.to_global(curve.sample_baked(path_length))
		reached_end.emit()
		return

	var next_position := path.to_global(curve.sample_baked(_progress))
	var move_direction := next_position - global_position
	global_position = next_position

	if face_path_direction and move_direction.length_squared() > 0.0001:
		var flat_dir := Vector3(move_direction.x, 0.0, move_direction.z)
		if flat_dir.length_squared() > 0.0001:
			look_at(global_position + flat_dir, Vector3.UP)


func _has_valid_curve() -> bool:
	return path != null and is_instance_valid(path) and path.curve != null and path.curve.point_count > 0
