extends PlayerState

signal dash_performed

@export var dash_velocity = 20.0
@export var dash_duration = 0.2
@export var dash_cooldown = 0.5
@export var dash_direction_influence_multiplier = 1.0
@export var dash_step_clearance: float = 0.8

var dash_direction = Vector3(0,0,0)

#DASH ATTACK STUFF
@onready var dash_attack_hitbox = $"../../Hitboxes/DashAttackArea"
@onready var collision_shape: CollisionShape3D = $"../../CollisionShape3D"
@export var dash_attack_damage: int = 10
var is_signal_connected = false
var _hit_bodies: Array[Node3D] = []
var _default_shape_y: float = 0.0
var _default_capsule_height: float = 0.0

@onready var dash: AudioStreamPlayer3D = $"../../SFX/Dash"
@onready var dash_hit: AudioStreamPlayer3D = $"../../SFX/DashHit"
@onready var attack_hit: AudioStreamPlayer3D = $"../../SFX/AttackHit"



func _ready() -> void:
	if collision_shape != null:
		_default_shape_y = collision_shape.position.y
		if collision_shape.shape is CapsuleShape3D:
			_default_capsule_height = (collision_shape.shape as CapsuleShape3D).height

func enter():
	_hit_bodies.clear()

	dash.play()
	dash_attack_hitbox.monitoring = true
	_lift_collider_for_dash()
	player.coyote_timer = 0.0
	player.wall_coyote_timer = 0.0
	player.last_wall_normal = Vector3.ZERO
	dash_direction = player.direction
	player.velocity = dash_direction * dash_velocity
	dash_performed.emit()
	start_dash_cooldown()
	
	if player.anim_player != null:
		player.anim_player.play("DASH", 0.1)
		if is_signal_connected == false: #this connects the anim_player signal to the _on_animation_finished function
			player.anim_player.animation_finished.connect(_on_animation_finished)
			is_signal_connected = true
	

func exit():
	_hit_bodies.clear()
	dash_attack_hitbox.set_deferred("monitoring", false)
	_unclip_from_ground()
	_restore_collider()


func physics_update(_delta: float):
	# Dash cancels: jump or slide out of the dash at any moment, keeping the dash speed.
	# The collider is lifted during the dash, so look a bit further down for the floor.
	var grounded := player.is_near_floor(dash_step_clearance + 0.15)
	if player.is_jump_buffered():
		if grounded:
			transition.emit("Jump")
			return
		elif player.can_wall_jump():
			transition.emit("WallJump")
			return
		elif player.can_double_jump():
			player.trigger_double_jump()
			transition.emit("Jump")
			return
	if Input.is_action_just_pressed("slide") and $"../Slide".can_slide():
		transition.emit("Slide") # in the air this becomes a dive that lands in a slide
		return

	#player.velocity.x = player.velocity.x * (player.direction.x * dash_direction_influence_multiplier)
	#player.velocity.y = player.velocity.y * (player.direction.y * dash_direction_influence_multiplier)
	if player.velocity.y < 0.0:
		player.velocity.y = 0.0
	_unclip_from_ground()

	#rotates the player to the direction. Check the player script for more info.
	player.rotate_to_direction(player.velocity)


func _lift_collider_for_dash() -> void:
	if collision_shape != null and collision_shape.shape is CapsuleShape3D:
		var capsule := collision_shape.shape as CapsuleShape3D
		capsule.height = maxf(_default_capsule_height - dash_step_clearance, capsule.radius * 2.0)
		collision_shape.position.y = dash_step_clearance + capsule.height * 0.5


func _restore_collider() -> void:
	if collision_shape != null and collision_shape.shape is CapsuleShape3D:
		var capsule := collision_shape.shape as CapsuleShape3D
		capsule.height = _default_capsule_height
		collision_shape.position.y = _default_shape_y


func _unclip_from_ground() -> void:
	var space_state := player.get_world_3d().direct_space_state
	var r: float = (collision_shape.shape as CapsuleShape3D).radius if (collision_shape != null and collision_shape.shape is CapsuleShape3D) else 0.4
	var offsets: Array[Vector3] = [
		Vector3.ZERO,
		Vector3(r * 0.9, 0.0, 0.0),
		Vector3(-r * 0.9, 0.0, 0.0),
		Vector3(0.0, 0.0, r * 0.9),
		Vector3(0.0, 0.0, -r * 0.9),
	]
	if dash_direction.length_squared() > 0.001:
		offsets.append(Vector3(dash_direction.x, 0.0, dash_direction.z).normalized() * r)

	var highest_y: float = player.global_position.y
	for offset in offsets:
		var base := player.global_position + offset
		var query := PhysicsRayQueryParameters3D.create(base + Vector3.UP * dash_step_clearance, base, player.collision_mask, [player.get_rid()])
		var hit := space_state.intersect_ray(query)
		if hit.is_empty():
			continue
		var collider: Object = hit["collider"]
		if collider is Node and (collider.is_in_group("enemy") or collider.is_in_group("resource")):
			continue
		highest_y = maxf(highest_y, hit["position"].y)

	var rise: float = highest_y - player.global_position.y
	if rise > 0.001 and not player.test_move(player.global_transform, Vector3.UP * rise):
		player.global_position.y = highest_y


func start_dash_cooldown():
	player.can_dash = false
	await get_tree().create_timer(dash_cooldown).timeout
	player.can_dash = true

func _on_animation_finished(anim_name: StringName) -> void:
	if $"..".current_state == $".": #Lees: als state_machine.current_state == this state.
		if player.is_on_floor():
			transition.emit("Idle")
		else:
			transition.emit("Fall")

func _on_dash_attack_area_body_entered(body: Node3D) -> void:
	if $"..".current_state == $".": #Lees: als state_machine.current_state == this state.
		if body in _hit_bodies:
			return
		if body.is_in_group("enemy") or body.is_in_group("resource"):
			dash_hit.play()
			attack_hit.play()
			_hit_bodies.append(body)
			body.take_damage(dash_attack_damage)
			transition.emit("Tumble")
