extends PlayerState
## Slide: press the slide key while walking. You get a burst of speed that slowly fades.
## Jumping out of a slide keeps the speed, so you fly further.

@export var slide_speed := 12.0 # the speed you get when the slide starts
@export var slide_friction := 8.0 # how fast the slide slows down
@export var steer_rate := 2.0 # how much you can steer while sliding
@export var cooldown := 0.6 # seconds before you can slide again

var last_slide_time := -100.0


func can_slide() -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	return now - last_slide_time > cooldown


func enter() -> void:
	last_slide_time = Time.get_ticks_msec() / 1000.0
	var horizontal := Vector2(player.velocity.x, player.velocity.z)
	var new_speed := maxf(horizontal.length(), slide_speed)
	var slide_direction := horizontal.normalized()
	if horizontal.length() < 0.1:
		slide_direction = Vector2(player.direction.x, player.direction.z)
	player.velocity.x = slide_direction.x * new_speed
	player.velocity.z = slide_direction.y * new_speed
	if player.anim_player != null:
		player.anim_player.play("SLIDE", 0.1)


func physics_update(delta: float) -> void:
	player.apply_gravity(delta)

	var horizontal := Vector2(player.velocity.x, player.velocity.z)
	var new_speed := horizontal.length() - slide_friction * delta
	var slide_direction := horizontal.normalized()
	if player.direction != Vector3.ZERO:
		var input_direction := Vector2(player.direction.x, player.direction.z)
		slide_direction = slide_direction.lerp(input_direction, steer_rate * delta).normalized()
	player.velocity.x = slide_direction.x * new_speed
	player.velocity.z = slide_direction.y * new_speed
	player.rotate_to_direction(player.velocity)

	if player.is_jump_buffered():
		transition.emit("Jump")
		return

	if not player.is_on_floor():
		transition.emit("Fall")
		return

	# Stop sliding when you let go of the key or when you are back at walking speed
	if not Input.is_action_pressed("slide") or new_speed <= player.speed:
		if player.direction != Vector3.ZERO:
			transition.emit("Walking")
		else:
			transition.emit("Idle")
