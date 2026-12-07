extends PlayerState

@onready var tumble_hitbox = $"../../Visuals/TumbleHitbox"

var _hit_bodies: Array[Node3D] = []
@export var tumble_damage = 10
@export var tumble_velocity_bonus = 9

@onready var dash_hit: AudioStreamPlayer3D = $"../../SFX/DashHit"
@onready var attack_hit: AudioStreamPlayer3D = $"../../SFX/AttackHit"


func enter():
	if player.anim_player != null:
		player.anim_player.play("AIRDASH", 0.2)
	player.velocity.y += tumble_velocity_bonus
	# Hitting something with the dash is a reward: you get your dash and double jump back,
	# so you can chain out of the tumble.
	player.can_dash = true
	player.refresh_air_jumps()

func physics_update(delta: float) -> void:
	# Faster falling
	player.apply_gravity(delta, player.fall_gravity_multiplier)

	player.apply_horizontal_movement(delta)
	player.rotate_to_direction(player.direction)

	if player.is_on_floor():
		transition.emit("Idle")
		return

	# Ways out of the tumble: (double) jump, slide/ground pound, or dash again
	if Input.is_action_just_pressed("jump"):
		if player.can_wall_jump():
			transition.emit("WallJump")
			return
		elif player.can_double_jump():
			player.trigger_double_jump()
			transition.emit("Jump")
			return

	# Same as in Jump/Fall: no direction held = ground pound, a direction held = dive into a slide
	if Input.is_action_just_pressed("groundpound"):
		if player.direction == Vector3.ZERO:
			transition.emit("GroundPound")
			return
		elif $"../Slide".can_slide():
			transition.emit("Slide")
			return

	if Input.is_action_just_pressed("bash") and player.can_dash and player.direction != Vector3.ZERO:
		transition.emit("Dash")


func _on_tumble_hitbox_body_entered(body: Node3D) -> void:
	if $"..".current_state == $".": #Lees: als state_machine.current_state == this state.
		#if body in _hit_bodies:
			#return
		if body.is_in_group("enemy") or body.is_in_group("resource"):
			dash_hit.play()
			attack_hit.play()
			_hit_bodies.append(body)
			body.take_damage(tumble_damage)
			player.velocity.y = tumble_velocity_bonus
