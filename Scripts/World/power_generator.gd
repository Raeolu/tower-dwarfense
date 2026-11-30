class_name PowerGenerator
extends StaticBody3D

signal health_changed(health: int)
signal destroyed

@export var max_health := 100

var health := 0


func _ready() -> void:
	health = max_health


# HitArea's signals are connected to these two in the scene
func _on_hit_area_area_entered(area: Area3D) -> void:
	hit_by(area.get_parent())


func _on_hit_area_body_entered(body: Node3D) -> void:
	hit_by(body)


func hit_by(enemy: Node) -> void:
	if not enemy.is_in_group("enemy"):
		return
	# its area and its body can both touch in the same frame, only count it once
	if enemy.is_queued_for_deletion():
		return

	health -= enemy.attack
	health_changed.emit(health)
	if health <= 0:
		destroyed.emit()
	enemy.queue_free()
