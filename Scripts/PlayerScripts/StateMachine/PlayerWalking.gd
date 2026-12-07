extends PlayerState

@onready var walk_sfx: AudioStreamPlayer3D = $"../../SFX/WalkGrass"

var _last_walk_animation_position := 0.0


func enter():
	if player.anim_player != null:
		player.anim_player.play("WALK", 0.2)
		_last_walk_animation_position = player.anim_player.current_animation_position
		
	player.is_sprinting = false

func exit():
	pass

func physics_update(delta: float):
	if not player.is_on_floor():
		transition.emit("Fall")
	elif player.is_jump_buffered():
		transition.emit("Jump")
	elif Input.is_action_just_pressed("attack"):
		transition.emit("attack")

	elif Input.is_action_just_pressed("slide") and $"../Slide".can_slide():
		transition.emit("Slide")

	elif Input.is_action_just_pressed("bash") and player.can_dash == true:
		transition.emit("Dash")

	elif Input.is_action_pressed("sprint") and player.direction:
		transition.emit("Sprint")
	
	#Sets the state to idle if no direction is currently being given by the player script.
	elif !player.direction:
		transition.emit("Idle")

	# Switched to another state above: let that state do the moving
	if $"..".current_state != self:
		return

	# Smooth accelerationnn
	player.apply_horizontal_movement(delta)
	#rotates the player to the direction. Check the player script for more info.
	player.rotate_to_direction(player.direction)
	_play_footstep_if_due()


func _play_footstep_if_due() -> void:
	if player.anim_player == null:
		return

	var animation_length: float = player.anim_player.current_animation_length
	if animation_length <= 0.0:
		return

	var current_position: float = player.anim_player.current_animation_position
	var step_interval: float = animation_length / 2.0
	var animation_looped: bool = current_position < _last_walk_animation_position
	var crossed_step: bool = int(current_position / step_interval) > int(_last_walk_animation_position / step_interval)

	if player.is_on_floor() and player.direction != Vector3.ZERO and (animation_looped or crossed_step):
		walk_sfx.pitch_scale = randf_range(0.9, 1.3)
		walk_sfx.play()

	_last_walk_animation_position = current_position
