extends Area3D

## A big invisible box under the island. When the player falls off the map into the sea,
## they land in here and get put back at the respawn point.

@export var respawn_point: Marker3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		body.global_position = respawn_point.global_position
		body.velocity = Vector3.ZERO
