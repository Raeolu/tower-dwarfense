extends RigidBody3D

@export var damage: int = 10

var _has_hit: bool = false

var cannonball_particles = preload("res://Scenes/Particles/cannonball_explosion.tscn")
var vfx_explosion = preload("res://Scenes/Particles/explosion_vfx.tscn")

@onready var explosion_hitbox: Area3D = $ExplosionHitbox


func _ready() -> void:
	await get_tree().create_timer(10.0).timeout
	queue_free()


func _physics_process(delta: float) -> void:
	linear_velocity.y = 0.0


func _on_hitbox_body_entered(body: Node3D) -> void:
	if _has_hit:
		return

	_has_hit = true

	explode()


func explode() -> void:
	# Damage every enemy inside the explosion area
	for body in explosion_hitbox.get_overlapping_bodies():
		if body.is_in_group("enemy"):
			if body.has_method("take_damage"):
				body.take_damage(damage)

	spawn_damage_particles(global_position)
	spawn_explosion(global_position)
	queue_free()


func spawn_damage_particles(pos: Vector3) -> void:
	var particles = cannonball_particles.instantiate()

	get_tree().current_scene.add_child(particles)

	if particles is Node3D:
		particles.global_position = pos

func spawn_explosion(pos: Vector3):
	var explosion_effect = vfx_explosion.instantiate()
	
	get_tree().current_scene.add_child(explosion_effect)
	
	if explosion_effect is Node3D:
		explosion_effect.global_position = pos
