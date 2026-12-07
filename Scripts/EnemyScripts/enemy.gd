class_name Enemy
extends CharacterBody3D

signal reached_end
signal health_changed(health: int)
signal died

const DEFAULT_DAMAGE_OVERLAY: ShaderMaterial = preload("res://Assets/Shaders/enemy_scorched_overlay.tres")

@export var speed: float = 3.0
@export var max_health: int = 20
@export var path: Path3D
@export var face_path_direction: bool = true
@export var attack := 10

@export var anim_player: AnimationPlayer
@export var damage_overlay_material: ShaderMaterial = DEFAULT_DAMAGE_OVERLAY
@export var hit_flash_duration: float = 0.14

var damage_particles = preload("res://Scenes/Particles/goblin_blood_particles.tscn")
@onready var particle_spawn_position: Node3D = get_node_or_null("ParticleSpawnPosition") as Node3D

var health: int = 0
var _progress: float = 0.0
var _damage_meshes: Array[MeshInstance3D] = []
var _hit_flash_tween: Tween


func _ready() -> void:
	health = max_health
	_setup_damage_visuals()
	if path != null:
		set_path(path)
	if anim_player == null:
		pass
	else: 
		anim_player.play("WALK")


func set_path(new_path: Path3D, start_progress: float = 0.0) -> void:
	path = new_path
	_progress = 0.0
	if _has_valid_curve():
		_progress = clampf(start_progress, 0.0, path.curve.get_baked_length())
		global_position = path.to_global(path.curve.sample_baked(_progress))


func take_damage(amount: int) -> void:
	if amount <= 0 or health <= 0 or is_queued_for_deletion():
		return
	
	spawn_damage_particles(global_position)
	
	health = maxi(health - amount, 0)
	health_changed.emit(health)
	if health <= 0:
		die()
		return
	
	_update_damage_visuals()
	_trigger_hit_flash()

func spawn_damage_particles(pos: Vector3) -> void:
	if damage_particles == null:
		return

	var particles := damage_particles.instantiate()
	get_tree().current_scene.add_child(particles)

	if particles is Node3D:
		particles.global_position = particle_spawn_position.global_position if particle_spawn_position != null else pos


func die() -> void:
	died.emit()
	queue_free()


func _setup_damage_visuals() -> void:
	if damage_overlay_material == null:
		return

	var pattern_seed := randf() * 100.0
	for node in find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh == null or not mesh.visible:
			continue

		mesh.material_overlay = damage_overlay_material
		mesh.set_instance_shader_parameter("pattern_seed", pattern_seed)
		mesh.set_instance_shader_parameter("damage_ratio", 0.0)
		mesh.set_instance_shader_parameter("hit_flash", 0.0)
		_damage_meshes.append(mesh)


func _update_damage_visuals() -> void:
	if _damage_meshes.is_empty():
		return

	var ratio := 1.0 - (float(health) / float(maxi(max_health, 1)))
	ratio = clampf(ratio, 0.0, 1.0)
	for mesh in _damage_meshes:
		if is_instance_valid(mesh):
			mesh.set_instance_shader_parameter("damage_ratio", ratio)


func _trigger_hit_flash() -> void:
	if _damage_meshes.is_empty() or hit_flash_duration <= 0.0:
		return

	if _hit_flash_tween != null and _hit_flash_tween.is_running():
		_hit_flash_tween.kill()

	_set_hit_flash(1.0)
	_hit_flash_tween = create_tween()
	_hit_flash_tween.tween_method(_set_hit_flash, 1.0, 0.0, hit_flash_duration) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)


func _set_hit_flash(value: float) -> void:
	for mesh in _damage_meshes:
		if is_instance_valid(mesh):
			mesh.set_instance_shader_parameter("hit_flash", value)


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
