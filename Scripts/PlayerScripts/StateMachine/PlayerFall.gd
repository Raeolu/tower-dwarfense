extends PlayerState

@onready var land_grass: AudioStreamPlayer3D = $"../../SFX/LandGrass"


func enter():
	if player.anim_player != null:
		player.anim_player.play("FALLING", 0.4)

func physics_update(delta: float) -> void:
	# Faster falling
	player.apply_gravity(delta, player.fall_gravity_multiplier)

	player.apply_horizontal_movement(delta)
	player.rotate_to_direction(player.direction)

	# Coyote time jump: look at miro for more info
	if Input.is_action_just_pressed("jump"):
		if player.coyote_timer > 0.0:
			transition.emit("Jump")
			return
		elif player.can_wall_jump():
			transition.emit("WallJump")
			return
		elif player.will_land_soon():
			pass # Keep the press buffered: it becomes a ground jump on landing instead of a double jump.
		elif player.can_double_jump():
			player.trigger_double_jump()
			transition.emit("Jump")
			return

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

	# Land on the floor.
	if player.is_on_floor():
		land_grass.play()
		# Buffered jump: hop straight away so no speed or animation is lost on landing.
		if player.is_jump_buffered():
			# Only keep sprint speed if sprint is still held (Walking normally resets this).
			player.is_sprinting = player.is_sprinting and Input.is_action_pressed("sprint")
			transition.emit("Jump")
		elif player.direction != Vector3.ZERO and Input.is_action_pressed("sprint"):
			transition.emit("Sprint")
		elif player.direction != Vector3.ZERO:
			transition.emit("Walking")
		else:
			transition.emit("Idle")
		return
