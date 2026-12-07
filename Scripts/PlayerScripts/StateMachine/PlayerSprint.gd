extends PlayerState

func enter():
	player.is_sprinting = true
	if player.anim_player != null:
		player.anim_player.play("SPRINT", 0.2)

func physics_update(delta: float):
	if not player.is_on_floor():
		transition.emit("Fall")
		return
	if player.is_jump_buffered():
		transition.emit("Jump")
		return
	if Input.is_action_just_pressed("attack"):
		transition.emit("Attack")
		return
	if Input.is_action_just_pressed("bash") and player.can_dash:
		transition.emit("Dash")
		return
	if player.direction == Vector3.ZERO:
		transition.emit("Idle")
		return
	if not Input.is_action_pressed("sprint"):
		transition.emit("Walking")
		return

	player.apply_horizontal_movement(delta)
	player.rotate_to_direction(player.direction)
