extends PlayerState

@onready var walk_sfx: AudioStreamPlayer3D = $"../../SFX/WalkGrass"

var _last_sprint_animation_position := 0.0


func enter():
	player.is_sprinting = true
	if player.anim_player != null:
		player.anim_player.play("SPRINT", 0.2)
		_last_sprint_animation_position = player.anim_player.current_animation_position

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
	if Input.is_action_just_pressed("slide") and $"../Slide".can_slide():
		transition.emit("Slide")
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
	_play_footstep_if_due()


# Same as in PlayerWalking: two footsteps per SPRINT animation loop.
func _play_footstep_if_due() -> void:
	if player.anim_player == null:
		return

	var animation_length: float = player.anim_player.current_animation_length
	if animation_length <= 0.0:
		return

	var current_position: float = player.anim_player.current_animation_position
	var step_interval: float = animation_length / 2.0
	var animation_looped: bool = current_position < _last_sprint_animation_position
	var crossed_step: bool = int(current_position / step_interval) > int(_last_sprint_animation_position / step_interval)

	if player.is_on_floor() and player.direction != Vector3.ZERO and (animation_looped or crossed_step):
		walk_sfx.pitch_scale = randf_range(0.9, 1.3)
		walk_sfx.play()

	_last_sprint_animation_position = current_position
