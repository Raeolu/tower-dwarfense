extends PlayerState
## Ground pound: press the groundpound key in the air. The player stops for a moment,
## then slams straight down. On landing, every enemy close by takes damage.

@export var hang_time := 0.15 # how long the player floats before slamming down
@export var slam_speed := 25.0
@export var damage := 15
@export var radius := 4.0

var timer := 0.0


func enter() -> void:
	timer = hang_time
	player.velocity = Vector3.ZERO
	if player.anim_player != null:
		player.anim_player.play("GROUNDPOUND", 0.2)


func physics_update(delta: float) -> void:
	timer -= delta
	if timer > 0.0:
		player.velocity = Vector3.ZERO
		return

	player.velocity = Vector3.DOWN * slam_speed

	if player.is_on_floor():
		land()
		# Still holding slide and a direction: slide out of the landing
		if Input.is_action_pressed("slide") and player.direction != Vector3.ZERO and $"../Slide".can_slide():
			transition.emit("Slide")
		else:
			transition.emit("Idle")


func land() -> void:
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy.global_position.distance_to(player.global_position) < radius:
			enemy.take_damage(damage)
