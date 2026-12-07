extends RigidBody3D

@export var speed: float = 20.0
@export var turn_speed: float = 6.0
@export var damage: int = 15
@export var lifetime: float = 10.0

var current_target: Node3D
var _has_hit := false


func _ready() -> void:
	await get_tree().create_timer(lifetime).timeout
	if is_inside_tree():
		queue_free()


func _physics_process(delta: float) -> void:
	# Keep the projectile level
	linear_velocity.y = 0.0

	# If our assigned target is dead, find a new one
	if !is_instance_valid(current_target):
		current_target = get_nearest_enemy()

	# Home toward the current target
	if is_instance_valid(current_target):
		home_towards_target(delta)


func home_towards_target(delta: float) -> void:
	var desired_direction := global_position.direction_to(
		current_target.global_position
	)

	var current_direction := linear_velocity.normalized()

	# Handle the case where the projectile is nearly stationary
	if current_direction.length_squared() < 0.01:
		current_direction = desired_direction

	var new_direction := current_direction.slerp(
		desired_direction,
		clamp(turn_speed * delta, 0.0, 1.0)
	).normalized()

	linear_velocity = new_direction * speed
	look_at(global_position + new_direction, Vector3.UP)


func get_nearest_enemy() -> Node3D:
	var closest_enemy: Node3D = null
	var closest_distance := INF

	for enemy in get_tree().get_nodes_in_group("enemy"):
		if !is_instance_valid(enemy):
			continue

		var distance := global_position.distance_squared_to(
			enemy.global_position
		)

		if distance < closest_distance:
			closest_distance = distance
			closest_enemy = enemy

	return closest_enemy


func _on_hitbox_body_entered(body: Node3D) -> void:
	if _has_hit:
		return

	if body.is_in_group("enemy"):
		_has_hit = true

		if body.has_method("take_damage"):
			body.take_damage(damage)

		queue_free()
