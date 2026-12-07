extends PlayerState

var jump_cut_applied: bool = false
@onready var jump: AudioStreamPlayer3D = $"../../SFX/Jump"



func enter() -> void:
	jump_cut_applied = false
	player.coyote_timer = 0.0
	player.consume_jump_buffer()
	if player.consume_double_jump_request():
		player.velocity.y = player.double_jump_velocity
		jump.play()
	else:
		player.velocity.y = player.jump_velocity
		jump.play()
		

	if player.anim_player != null:
		var restart_anim: bool = player.anim_player.current_animation == "JUMP"
		player.anim_player.play("JUMP", 0.2)
		if restart_anim:
			player.anim_player.seek(0.0, true)


func physics_update(delta: float) -> void:
	player.apply_gravity(delta)

	# Variable jump height dependign on how long you hold jump
	if not Input.is_action_pressed("jump") and not jump_cut_applied and player.velocity.y > 0.0:
		player.velocity.y *= player.jump_cut_multiplier
		jump_cut_applied = true

	player.apply_horizontal_movement(delta)
	player.rotate_to_direction(player.direction)

	# Wall jump (including wall coyote time) or double jump in mid-air
	if Input.is_action_just_pressed("jump"):
		if player.can_wall_jump():
			transition.emit("WallJump")
			return
		elif player.can_double_jump():
			player.trigger_double_jump()
			transition.emit("Jump")
			return

	# Other transitions
	# Slide button in the air: no direction held = ground pound, a direction held = dive into a slide
	if Input.is_action_just_pressed("groundpound"):
		if player.direction == Vector3.ZERO:
			transition.emit("GroundPound")
			return
		elif $"../Slide".can_slide():
			transition.emit("Slide")
			return

	if Input.is_action_just_pressed("attack"):
		transition.emit("Attack")
		return

	if Input.is_action_just_pressed("bash") and player.can_dash and player.direction != Vector3.ZERO:
		transition.emit("Dash")
		return

	# Transition to Fall when at top of jump
	if player.velocity.y <= 0.0:
		transition.emit("Fall")
		return
