extends CharacterBody3D
class_name Player

@export var speed: float = 6.0
@export var ground_acceleration: float = 30.0
@export var ground_deceleration: float = 24.0
@export var air_acceleration: float = 18.0
@export var air_deceleration: float = 8.0
## Extra acceleration multiplier when turning against current momentum
@export var turn_acceleration_multiplier: float = 2.0

@export var jump_velocity: float = 6.0
@export_range(0.0, 1.0, 0.05) var jump_cut_multiplier: float = 0.5
## Gravity multiplier applied while falling so descent feels less floaty.
@export var fall_gravity_multiplier: float = 1.4
## Grace time (in seconds) after walking off a ledge during which the player can still jump.
@export var coyote_time: float = 0.15
## How long (in seconds) a jump press is remembered, so pressing just before landing still jumps.
@export var jump_buffer_time: float = 0.12

@export var double_jump_velocity: float = 6.0
## Number of extra mid-air jumps allowed before touching the floor or wall-jumping.
@export var max_air_jumps: int = 1

@export var wall_jump_velocity: float = 6.0
@export var wall_jump_pushback: float = 3.0
@export var wall_jump_parallel_speed: float = 6.0
@export var wall_jump_control_lock_time: float = 0.1
@export var wall_coyote_time: float = 0.15
@export var sprint_multiplier: float = 1.6
var is_sprinting: bool = false

var direction: Vector3 = Vector3.ZERO
var can_dash: bool = true
## See miro for Celeste example
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var wall_coyote_timer: float = 0.0
var last_wall_normal: Vector3 = Vector3.ZERO
var air_jumps_remaining: int = 0
var _pending_double_jump: bool = false

@onready var anim_player = $Visuals/dwarf/AnimationPlayer
@onready var camera_pivot: Node3D = $CameraPivot


func _ready() -> void:
	air_jumps_remaining = max_air_jumps


func _physics_process(delta: float) -> void:
	# Get the input direction.
	var input_dir := Input.get_vector("left", "right", "up", "down")
	direction = (camera_pivot.global_basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	move_and_slide()

	# Remember jump presses for a short time (jump buffer).
	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = jump_buffer_time
	else:
		jump_buffer_timer = max(0.0, jump_buffer_timer - delta)

	# Update floor coyote timer and refresh air jumps when grounded.
	if is_on_floor():
		coyote_timer = coyote_time
		air_jumps_remaining = max_air_jumps
		wall_coyote_timer = 0.0
		last_wall_normal = Vector3.ZERO
	else:
		coyote_timer = max(0.0, coyote_timer - delta)

		if is_on_wall():
			var wall_normal := get_wall_normal()
			if Vector3(wall_normal.x, 0.0, wall_normal.z).length_squared() > 0.001:
				last_wall_normal = wall_normal
				wall_coyote_timer = wall_coyote_time
		else:
			wall_coyote_timer = max(0.0, wall_coyote_timer - delta)
			if wall_coyote_timer <= 0.0:
				last_wall_normal = Vector3.ZERO


func get_wall_jump_normal() -> Vector3:
	if is_on_wall():
		return get_wall_normal()
	if wall_coyote_timer > 0.0:
		return last_wall_normal
	return Vector3.ZERO


func can_wall_jump() -> bool:
	return not is_on_floor() and Vector3(get_wall_jump_normal().x, 0.0, get_wall_jump_normal().z).length_squared() > 0.001


func is_jump_buffered() -> bool:
	return jump_buffer_timer > 0.0


func consume_jump_buffer() -> void:
	jump_buffer_timer = 0.0


## True when falling and the floor will be reached within the jump buffer window.
func will_land_soon() -> bool:
	if velocity.y >= 0.0:
		return false
	return test_move(global_transform, Vector3(0.0, velocity.y * jump_buffer_time, 0.0))


func can_double_jump() -> bool:
	return air_jumps_remaining > 0


func trigger_double_jump() -> void:
	air_jumps_remaining = max(0, air_jumps_remaining - 1)
	_pending_double_jump = true


func consume_double_jump_request() -> bool:
	if _pending_double_jump:
		_pending_double_jump = false
		return true
	return false


func refresh_air_jumps() -> void:
	air_jumps_remaining = max_air_jumps


func apply_gravity(delta: float, gravity_multiplier: float = 1.0) -> void:
	if not is_on_floor():
		velocity += get_gravity() * gravity_multiplier * delta


func apply_horizontal_movement(delta: float, speed_multiplier: float = 1.0) -> void:
	var sprint_mult := sprint_multiplier if is_sprinting else 1.0
	
	var current_horizontal := Vector2(velocity.x, velocity.z)
	var target_horizontal := Vector2(direction.x, direction.z) * (speed * speed_multiplier * sprint_mult)

	var accel_rate: float
	if direction != Vector3.ZERO:
		accel_rate = ground_acceleration if is_on_floor() else air_acceleration
		# Extra acceleratie als je omkeert
		if current_horizontal.length_squared() > 0.1 and current_horizontal.dot(target_horizontal) < 0.0:
			accel_rate *= turn_acceleration_multiplier
	else:
		accel_rate = ground_deceleration if is_on_floor() else air_deceleration

	var new_horizontal := current_horizontal.move_toward(target_horizontal, accel_rate * delta)
	velocity.x = new_horizontal.x
	velocity.z = new_horizontal.y


func rotate_to_direction(direction):
	if direction:
		$Visuals/FaceDirection.look_at(position + direction)
		$Visuals.rotate_y(deg_to_rad($Visuals/FaceDirection.rotation.y * 10))
