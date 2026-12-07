extends PlayerState

@export var attack_move_speed_factor = 0.5
@export var attack_duration = 1.0
@export var attack_damage: int = 15

@onready var attack_test_mesh = $"../../Visuals/AttackTestMesh"
@onready var pickaxe_hitbox = $"../../Visuals/dwarf/Armature/Skeleton3D/BoneAttachment3D/PickaxeHitbox"
@onready var attack_sfx: AudioStreamPlayer3D = $"../../SFX/AttackHit"
@onready var attack_miss_sfx: AudioStreamPlayer3D = $"../../SFX/AttackMiss"


var is_signal_connected = false
var _hit_bodies: Array[Node3D] = []


func enter():
	_hit_bodies.clear()
	player.is_sprinting = false
	pickaxe_hitbox.monitoring = true
	if player.anim_player != null:
		player.anim_player.play("ATTACK", 0.1)
		if is_signal_connected == false: #this connects the anim_player signal to the _on_animation_finished function
			player.anim_player.animation_finished.connect(_on_animation_finished)
			is_signal_connected = true


func exit():
	_hit_bodies.clear()
	pickaxe_hitbox.monitoring = false



func physics_update(delta: float):
	player.apply_gravity(delta)
	player.apply_horizontal_movement(delta, attack_move_speed_factor)
	player.rotate_to_direction(player.direction)

func _on_animation_finished(anim_name: StringName) -> void:
	if _hit_bodies.is_empty():
		attack_miss_sfx.play()

	if player.is_on_floor():
		transition.emit("Idle")
	else:
		transition.emit("Fall")

#func _on_attack_area_body_entered(body: Node3D) -> void: #this function is called when the animation finishes
	#if body in _hit_bodies:
#		return
	#if body.is_in_group("enemy") or body.is_in_group("resource"):
	#	_hit_bodies.append(body)
	#	body.take_damage(attack_damage)


func _on_pickaxe_hitbox_body_entered(body: Node3D) -> void:
	if $"..".current_state == $".": #Lees: als state_machine.current_state == this state.
		if body in _hit_bodies:
			return
		if body.is_in_group("enemy") or body.is_in_group("resource"):
			attack_sfx.play()
			_hit_bodies.append(body)
			body.take_damage(attack_damage)
