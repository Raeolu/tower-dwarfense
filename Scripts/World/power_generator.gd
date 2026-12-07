class_name PowerGenerator
extends StaticBody3D

signal health_changed(health: int)
signal destroyed

@export var max_health := 100
@export var explosion_scene: PackedScene = preload("res://Assets/ExplosionFXFree/assets/BinbunVFX_Vol2/ExplosionFX/effects/nuke/vfx_nuke_explosion_01.tscn")
@export var explosion_scale: float = 1.0

@onready var explosion_sfx: AudioStreamPlayer3D = $ExplosionSFX


var health := 0
var _is_destroyed: bool = false
var _prewarmed_explosion: Node3D = null


func _ready() -> void:
	health = max_health
	_prewarm_explosion()


# HitArea's signals are connected to these two in the scene
func _on_hit_area_area_entered(area: Area3D) -> void:
	hit_by(area.get_parent())


func _on_hit_area_body_entered(body: Node3D) -> void:
	hit_by(body)


func hit_by(enemy: Node) -> void:
	if _is_destroyed or not enemy.is_in_group("enemy"):
		return
	# its area and its body can both touch in the same frame, only count it once
	if enemy.is_queued_for_deletion():
		return

	var damage: int = int(enemy.attack)
	enemy.queue_free()
	take_damage(damage)


func take_damage(amount: int) -> void:
	if _is_destroyed or amount <= 0:
		return

	health = maxi(health - amount, 0)
	health_changed.emit(health)

	if health <= 0:
		_is_destroyed = true
		explosion_sfx.play()
		_trigger_explosion()
		destroyed.emit()


func _prewarm_explosion() -> void:
	if explosion_scene == null:
		return

	var instance: Node = explosion_scene.instantiate()
	var explosion: Node3D = instance as Node3D
	if explosion == null:
		instance.queue_free()
		return

	if "one_shot" in explosion:
		explosion.set("one_shot", true)
	if "autoplay" in explosion:
		explosion.set("autoplay", false)
	explosion.process_mode = Node.PROCESS_MODE_ALWAYS
	explosion.position = Vector3(0.0, 1.0, 0.0)
	explosion.scale = Vector3(0.001, 0.001, 0.001)
	add_child(explosion)
	_prewarmed_explosion = explosion

	var light_node: OmniLight3D = explosion.get_node_or_null("VFXOmniLightBB") as OmniLight3D
	if light_node != null:
		light_node.visible = false

	var mesh_scales: Dictionary = {}
	for child in explosion.get_children():
		if child is GPUParticles3D:
			var gp: GPUParticles3D = child as GPUParticles3D
			gp.emitting = true
		elif child is MeshInstance3D:
			var mi: MeshInstance3D = child as MeshInstance3D
			mesh_scales[mi] = mi.scale
			if mi.scale.is_zero_approx():
				mi.scale = Vector3.ONE

	await get_tree().process_frame
	if not is_inside_tree() or _is_destroyed or not is_instance_valid(explosion):
		return
	await get_tree().process_frame
	if not is_inside_tree() or _is_destroyed or not is_instance_valid(explosion):
		return

	var anim: AnimationPlayer = explosion.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if anim != null:
		if anim.has_animation("RESET"):
			anim.play("RESET")
			anim.advance(0.0)
		anim.stop()

	for child in explosion.get_children():
		if child is GPUParticles3D:
			var gp: GPUParticles3D = child as GPUParticles3D
			gp.emitting = false
		elif child is MeshInstance3D and mesh_scales.has(child):
			var mi: MeshInstance3D = child as MeshInstance3D
			mi.scale = mesh_scales[child]

	if light_node != null:
		light_node.visible = true

	explosion.position = Vector3.ZERO
	explosion.scale = Vector3.ONE * explosion_scale
	explosion.visible = false


func _trigger_explosion() -> void:
	var body_mesh: Node3D = get_node_or_null("Body") as Node3D
	if body_mesh != null:
		body_mesh.visible = false
	var core_mesh: Node3D = get_node_or_null("Core") as Node3D
	if core_mesh != null:
		core_mesh.visible = false
	var col_shape: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col_shape != null:
		col_shape.set_deferred("disabled", true)
	var hit_area: Area3D = get_node_or_null("HitArea") as Area3D
	if hit_area != null:
		hit_area.set_deferred("monitoring", false)

	var explosion: Node3D = _prewarmed_explosion
	_prewarmed_explosion = null

	if is_instance_valid(explosion):
		var light_node: OmniLight3D = explosion.get_node_or_null("VFXOmniLightBB") as OmniLight3D
		if light_node != null:
			light_node.visible = true
		explosion.position = Vector3.ZERO
		explosion.scale = Vector3.ONE * explosion_scale
		explosion.visible = true
	else:
		if explosion_scene == null:
			return
		var instance: Node = explosion_scene.instantiate()
		explosion = instance as Node3D
		if explosion == null:
			instance.queue_free()
			return
		if "one_shot" in explosion:
			explosion.set("one_shot", true)
		if "autoplay" in explosion:
			explosion.set("autoplay", false)
		explosion.process_mode = Node.PROCESS_MODE_ALWAYS
		explosion.scale = Vector3.ONE * explosion_scale
		add_child(explosion)
		explosion.position = Vector3.ZERO

	if explosion.has_method("play"):
		explosion.call("play")
	if explosion.has_signal("finished"):
		explosion.connect("finished", explosion.queue_free, CONNECT_ONE_SHOT)
