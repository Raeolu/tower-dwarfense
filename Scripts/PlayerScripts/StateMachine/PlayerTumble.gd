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

func physics_update(delta: float) -> void:
	# Faster falling
	player.apply_gravity(delta, player.fall_gravity_multiplier)
	
	player.apply_horizontal_movement(delta)
	player.rotate_to_direction(player.direction)
	
	if player.is_on_floor():
		transition.emit("Idle")
	elif Input.is_action_just_pressed("bash") and player.can_dash == true:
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
