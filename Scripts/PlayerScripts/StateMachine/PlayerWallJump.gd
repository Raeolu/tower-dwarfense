extends PlayerState

var jump_cut_applied: bool = false
var control_lock_timer: float = 0.0
@onready var wall_jump: AudioStreamPlayer3D = $"../../SFX/WallJump"


func enter() -> void:
	jump_cut_applied = false
	player.coyote_timer = 0.0
	player.consume_jump_buffer()
	control_lock_timer = player.wall_jump_control_lock_time

	var wall_normal: Vector3 = player.get_wall_jump_normal()
	player.wall_coyote_timer = 0.0
	player.last_wall_normal = Vector3.ZERO
	player.refresh_air_jumps()

	var push_dir := Vector3(wall_normal.x, 0.0, wall_normal.z).normalized()

	# 1. Isolate current horizontal velocity
	var horiz_vel := Vector3(player.velocity.x, 0.0, player.velocity.z)

	# 2. Remove any velocity pushing INTO the wall, keeping only movement ALONG the wall
	var normal_speed := horiz_vel.dot(push_dir)
	var tangent_vel := horiz_vel - (push_dir * normal_speed)

	# 3. Project player input onto the wall so wall-jumps carry strongly parallel to the wall
	var input_horiz := Vector3(player.direction.x, 0.0, player.direction.z)
	var input_tangent := input_horiz - (push_dir * input_horiz.dot(push_dir))
	if input_tangent.length_squared() > 0.001:
		var input_tangent_dir := input_tangent.normalized()
		var parallel_speed: float = max(tangent_vel.dot(input_tangent_dir), player.wall_jump_parallel_speed)
		tangent_vel = input_tangent_dir * parallel_speed

	# 4. Combine the parallel momentum with the outward pushback
	var new_horiz_vel := tangent_vel + (push_dir * player.wall_jump_pushback)

	player.velocity.x = new_horiz_vel.x
	player.velocity.z = new_horiz_vel.z
	player.velocity.y = player.wall_jump_velocity
	wall_jump.play()

	# Face the actual direction of travel rather than strictly the wall normal
	if new_horiz_vel.length_squared() > 0.001:
		player.rotate_to_direction(new_horiz_vel.normalized())

	_spawn_wall_jump_particles(push_dir)


func _spawn_wall_jump_particles(push_dir: Vector3) -> void:
	var particles := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.96, 0.85)
	mesh.material = mat

	particles.emitting = false
	particles.mesh = mesh
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = 14
	particles.lifetime = 0.5
	particles.direction = (push_dir + Vector3(0.0, 0.4, 0.0)).normalized()
	particles.spread = 45.0
	particles.initial_velocity_min = 2.0
	particles.initial_velocity_max = 4.5

	player.get_tree().current_scene.add_child(particles)
	particles.global_position = player.global_position + Vector3(0.0, 0.5, 0.0)
	particles.finished.connect(particles.queue_free)
	particles.restart()


func physics_update(delta: float) -> void:
	player.apply_gravity(delta)

	# Variable jump height depending on how long you hold jump
	if not Input.is_action_pressed("jump") and not jump_cut_applied and player.velocity.y > 0.0:
		player.velocity.y *= player.jump_cut_multiplier
		jump_cut_applied = true

	# Zodat speler niet direct weer tegen de muur springt
	if control_lock_timer > 0.0:
		control_lock_timer = max(0.0, control_lock_timer - delta)
	else:
		player.apply_horizontal_movement(delta)
		player.rotate_to_direction(player.direction)

	if Input.is_action_just_pressed("jump"):
		if player.can_wall_jump():
			transition.emit("WallJump")
			return
		elif player.can_double_jump():
			player.trigger_double_jump()
			transition.emit("Jump")
			return

	# Other transitions
	if Input.is_action_just_pressed("attack"):
		transition.emit("Attack")
		return

	if Input.is_action_just_pressed("bash") and player.can_dash and player.direction != Vector3.ZERO:
		transition.emit("Dash")
		return

	# Transition to Fall when reaching the top of the jump.
	if player.velocity.y <= 0.0:
		transition.emit("Fall")
		return
