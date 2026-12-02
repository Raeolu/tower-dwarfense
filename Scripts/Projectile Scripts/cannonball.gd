extends RigidBody3D

@export var damage: int = 10

var _has_hit: bool = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	await get_tree().create_timer(10.0).timeout
	queue_free()

func _physics_process(delta: float) -> void:
	linear_velocity.y = 0.0

func _on_hitbox_body_entered(body: Node3D) -> void:
	if _has_hit:
		return
	if body.is_in_group("enemy"):
		_has_hit = true
		body.take_damage(damage)
		queue_free()
