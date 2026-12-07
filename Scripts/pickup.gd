extends RigidBody3D

@export var force_acceleration := 35.0
@export var max_force := 200.0
@export var max_speed := 15.0

@onready var pickup_sound: AudioStreamPlayer = $PickupSound

var player: CharacterBody3D
var current_force := 5.0
var collected := false

func _ready():
	player = get_tree().get_first_node_in_group("player")

func _physics_process(delta):
	if !player:
		return

	current_force = min(
		current_force + force_acceleration * delta,
		max_force
	)

	var direction = player.global_position - global_position
	var distance = direction.length()

	if distance < 0.1:
		return

	apply_central_force(direction.normalized() * current_force)

	# Prevent overshooting the player
	if linear_velocity.length() > max_speed:
		linear_velocity = linear_velocity.normalized() * max_speed

func _on_pickup_box_body_entered(body: Node3D) -> void:
	if collected or not body.is_in_group("player"):
		return

	collected = true
	ResourceManager.adjust_gold(1)
	pickup_sound.finished.connect(queue_free, CONNECT_ONE_SHOT)
	pickup_sound.play()
