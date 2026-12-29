extends StaticBody3D

var current_target = null
var can_shoot = true
var projectile = preload("res://Scenes/Projectiles/cannonball.tscn")
var artillery_projectile = preload("res://Scenes/Projectiles/artillery_cannonball.tscn")
var homing_projectile = preload("res://Scenes/Projectiles/homing_cannonball.tscn")

enum projectile_enum {
	CANNONBALL,
	ARTILLERY_PROJECTILE,
	HOMING_PROJECTILE
}

@export var shot_cooldown = 1.0
@export var attack_damage: int = 10

@export var projectile_type: projectile_enum = projectile_enum.CANNONBALL

@export var turret_base = MeshInstance3D
@export var turret_superstructure = MeshInstance3D
@export var bounce_pad_mesh: Node3D

@export var range: Area3D
@export var rotation_speed = 3.0
@export var turret_yaw_offset: float = 0.0
@export var projectile_spawn_position:Node3D
@export var projectile_force = 36
@export var projectile_direction_multiplier: float = -1.0
@export var range_indicator_color: Color = Color(0.25, 0.75, 1.0, 1.0)

#bouncepad
@export var bounce_velocity: float = 14.0
var bounce_pad_base_y_scale: float
var bounce_pad_tween: Tween
@onready var bounce_sfx: AudioStreamPlayer3D = $BouncePad/BounceSFX


var range_indicator: RangeIndicator



func _ready() -> void:
	add_to_group("turrets")
	_setup_range_indicator()
	if turret_yaw_offset != 0.0:
		turret_superstructure.rotation.y = turret_yaw_offset
	if bounce_pad_mesh:
		bounce_pad_base_y_scale = bounce_pad_mesh.scale.y


func _setup_range_indicator() -> void:
	var range_info := RangeIndicator.get_range_info_from_turret(self)
	if range_info.radius <= 0.0:
		return
	range_indicator = RangeIndicator.new()
	range_indicator.configure(range_info.radius, range_info.offset, range_indicator_color)
	range_indicator.visible = false
	add_child(range_indicator)


func set_range_indicator_visible(is_visible: bool) -> void:
	if range_indicator:
		range_indicator.visible = is_visible


func _physics_process(delta: float) -> void:
	if is_instance_valid(current_target):
		rotate_towards_target(delta)
		check_if_target_is_still_in_range()
		if can_shoot and is_instance_valid(current_target):
			instantiate_projectile()
			start_cooldown()
	else:
		current_target = null
		get_new_target()

func instantiate_projectile():
	
	var projectile_scene: PackedScene
	
	match projectile_type:
		projectile_enum.CANNONBALL:
			projectile_scene = projectile
		
		projectile_enum.ARTILLERY_PROJECTILE:
			projectile_scene = artillery_projectile
		
		projectile_enum.HOMING_PROJECTILE:
			projectile_scene = homing_projectile
	
	var instancedProjectile = projectile_scene.instantiate()
	instancedProjectile.damage = attack_damage
	instancedProjectile.position = projectile_spawn_position.global_position
	
	if instancedProjectile.get("current_target") != null:
		instancedProjectile.current_target = current_target
	
	get_tree().current_scene.add_child(instancedProjectile)
	var current_rotation = turret_superstructure.global_transform.basis.z.normalized()
	instancedProjectile.apply_central_impulse(current_rotation * projectile_force * projectile_direction_multiplier)

func start_cooldown():
	can_shoot = false
	await get_tree().create_timer(shot_cooldown).timeout
	can_shoot = true

func check_if_target_is_still_in_range():
	var targets_in_range = range.get_overlapping_bodies()
	if targets_in_range.has(current_target):
		return
	else:
		current_target = null

func get_new_target():
	var possible_targets = range.get_overlapping_bodies()
	var shortest_distance = INF
	
	for obj in possible_targets:
		if obj.is_in_group("enemy"):
			var distance = global_position.distance_to(obj.global_position)
			
			if distance < shortest_distance:
				shortest_distance = distance
				current_target = obj
	
	return current_target



func rotate_towards_target(delta):
	var target_pos = current_target.global_position
	target_pos.y = global_position.y
	
	var direction = (target_pos - global_position).normalized()
	if direction == Vector3.ZERO:
		return
	
	var target_angle = atan2(-direction.x, -direction.z) + turret_yaw_offset
	
	turret_superstructure.rotation.y = rotate_toward(turret_superstructure.rotation.y, target_angle, delta * rotation_speed)

func _on_bounce_pad_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D and body.is_in_group("player"):
		bounce_sfx.play()
		body.velocity.y = bounce_velocity
		_animate_bounce_pad()


func _animate_bounce_pad() -> void:
	if not bounce_pad_mesh:
		return

	if is_instance_valid(bounce_pad_tween) and bounce_pad_tween.is_running():
		bounce_pad_tween.kill()

	bounce_pad_mesh.scale.y = bounce_pad_base_y_scale
	bounce_pad_tween = create_tween()
	bounce_pad_tween.set_trans(Tween.TRANS_LINEAR)
	bounce_pad_tween.tween_property(bounce_pad_mesh, "scale:y", bounce_pad_base_y_scale * 5, 0.1)
	bounce_pad_tween.tween_property(bounce_pad_mesh, "scale:y", bounce_pad_base_y_scale, 0.45)
