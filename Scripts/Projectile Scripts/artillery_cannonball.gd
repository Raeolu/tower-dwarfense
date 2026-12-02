extends RigidBody3D

@export var speed: float = 20.0
@export var turn_speed: float = 6.0
@export var damage: int = 15

var _has_hit: bool = false
var homing_enabled := false
var target: Node3D


func _ready() -> void:
	# Destroy after 10 seconds
	await get_tree().create_timer(10.0).timeout
	queue_free()


func _physics_process(delta: float) -> void:
	linear_velocity.y = 0.0

	# Enable homing after 2 seconds
	if !homing_enabled:
		homing_enabled = true
		await get_tree().create_timer(2.0).timeout

	if !homing_enabled:
		return

	# Find a new target if needed
	if !is_instance_valid(target):
		target = get_nearest_enemy()

	if is_instance_valid(target):
		home_towards_target(delta)


func home_towards_target(delta: float) -> void:
	var desired_direction = global_position.direction_to(target.global_position)

	var current_direction = linear_velocity.normalized()

	var new_direction = current_direction.lerp(
		desired_direction,
		turn_speed * delta
	).normalized()

	linear_velocity = new_direction * speed

	look_at(global_position + new_direction, Vector3.UP)


func get_nearest_enemy() -> Node3D:
	var enemies = get_tree().get_nodes_in_group("enemy")

	var closest_enemy: Node3D = null
	var closest_distance := INF

	for enemy in enemies:
		if !is_instance_valid(enemy):
			continue

		var distance = global_position.distance_squared_to(enemy.global_position)

		if distance < closest_distance:
			closest_distance = distance
			closest_enemy = enemy

	return closest_enemy


func _on_hitbox_body_entered(body: Node3D) -> void:
	if _has_hit:
		return
	if body.is_in_group("enemy"):
		_has_hit = true
		body.take_damage(damage)
		queue_free()
