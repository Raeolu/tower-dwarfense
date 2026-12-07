extends Node3D

signal turret_placed(turret: Node3D)

@export var camera: Camera3D

@export var cannon_turret: PackedScene
@export var turret_preview_scene: PackedScene
@export var cannon_turret_cost: int = 1

@export var artillery_turret: PackedScene
@export var artillery_turret_preview_scene: PackedScene
@export var artillery_turret_cost: int = 3

@export var homing_turret: PackedScene
@export var homing_turret_preview_scene: PackedScene
@export var homing_turret_cost: int = 5

@export var valid_range_color: Color = Color(0.2, 0.95, 0.35, 1.0)
@export var invalid_range_color: Color = Color(0.95, 0.2, 0.2, 1.0)


var current_turret: PackedScene
var current_turret_preview: PackedScene
var current_turret_cost: int

@onready var build_raycast = $BuildRaycast
@onready var build_area_check = $BuildAreaCheck

var build_mode = false
var ghost_turret: Node3D
var preview_range_indicator: RangeIndicator

func _ready() -> void:
	select_turret("cannon")

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("build_mode"):
		if build_mode:
			exit_build_mode()
		else:
			start_build_mode()
	
	if !build_mode:
		return
	
	update_preview_position()
	update_build_raycast_and_area_position()
	
	if Input.is_action_just_pressed("attack"):
		place_turret()

func start_build_mode():
	build_mode = true
	_spawn_ghost_turret()
	get_tree().call_group("turrets", "set_range_indicator_visible", true)

func exit_build_mode():
	build_mode = false
	if ghost_turret:
		ghost_turret.queue_free()
		ghost_turret = null
	preview_range_indicator = null
	get_tree().call_group("turrets", "set_range_indicator_visible", false)

func _exit_tree() -> void:
	if build_mode and is_inside_tree():
		get_tree().call_group("turrets", "set_range_indicator_visible", false)

func _spawn_ghost_turret() -> void:
	if ghost_turret:
		ghost_turret.queue_free()
	ghost_turret = null
	preview_range_indicator = null

	ghost_turret = current_turret_preview.instantiate()
	add_child(ghost_turret)

	var range_info := RangeIndicator.get_range_info_from_scene(current_turret)
	if range_info.radius > 0.0:
		preview_range_indicator = RangeIndicator.new()
		preview_range_indicator.configure(range_info.radius, range_info.offset, valid_range_color)
		ghost_turret.add_child(preview_range_indicator)

func update_build_raycast_and_area_position():
	build_raycast.global_position = get_mouse_ground_position() + Vector3(0, .5, 0)
	build_area_check.global_position = get_mouse_ground_position() + Vector3(0, .5, 0)

func place_turret():
	#if can_place returns a negative value, dont place turret
	if !can_place():
		return
	
	#CHECK IF PLAYER HAS ENOUGH MONEY
	if ResourceManager.gold < current_turret_cost:
		print("NOT ENOUGH GOLD")
		return
	
	#TAKE THE GOLD FROM THE RESOURCE MANAGER
	ResourceManager.adjust_gold(-current_turret_cost)
	
	#ADD THE TURRET TO THE SCENE
	var turret = current_turret.instantiate()
	turret.position = get_mouse_ground_position()
	get_tree().current_scene.add_child(turret)
	if turret.has_method("set_range_indicator_visible"):
		turret.set_range_indicator_visible(build_mode)
	turret_placed.emit(turret)

func can_place():
	var terrain = get_tree().get_first_node_in_group("terrain")
	if terrain and terrain.get_cell_type(get_mouse_ground_position()) in ["path", "spawn"]:
		return false

	if build_raycast.is_colliding():
		var colliding_surface = build_raycast.get_collider()
		if colliding_surface.get_collision_layer_value(5):
			if build_area_check.get_overlapping_bodies().is_empty() && ResourceManager.gold >= current_turret_cost:
				return true
	
	return false

func select_turret(type: String):
	match type:
		"cannon":
			current_turret = cannon_turret
			current_turret_preview = turret_preview_scene
			current_turret_cost = cannon_turret_cost
		"artillery":
			current_turret = artillery_turret
			current_turret_preview = artillery_turret_preview_scene
			current_turret_cost = artillery_turret_cost
		"homing":
			current_turret = homing_turret
			current_turret_preview = homing_turret_preview_scene
			current_turret_cost = homing_turret_cost
		
	update_ghost_turret()

func update_ghost_turret():
	if !build_mode:
		return
	
	_spawn_ghost_turret()
	update_preview_position()

func update_preview_position():
	if !ghost_turret:
		return
	
	var hit_position = get_mouse_ground_position()
	
	if hit_position == Vector3.ZERO:
		return
	ghost_turret.global_position = hit_position
	
	update_preview_color()

func update_preview_color():
	var valid = can_place()
	set_preview_material_color(Color.GREEN if valid else Color.RED)
	if preview_range_indicator:
		preview_range_indicator.set_indicator_color(valid_range_color if valid else invalid_range_color)

func set_preview_material_color(color: Color):
	var mesh_instances = ghost_turret.find_children("*", "MeshInstance3D")
	
	for mesh_instance in mesh_instances:
		if mesh_instance is RangeIndicator:
			continue
		var mat = mesh_instance.material_override
		
		if mat == null:
			mat = StandardMaterial3D.new()
			mesh_instance.material_override = mat
		
		mat.albedo_color = color
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = 0.5

func get_mouse_ground_position() -> Vector3:
	# With a captured mouse we aim from the middle of the screen.
	var mouse_pos = get_viewport().get_mouse_position()
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		mouse_pos = get_viewport().get_visible_rect().size / 2

	var ray_origin = camera.project_ray_origin(mouse_pos)
	var ray_direction = camera.project_ray_normal(mouse_pos)

	var query = PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_direction * 1000.0)
	query.exclude = [get_parent().get_rid()]   # don't hit our own player
	var result = get_world_3d().direct_space_state.intersect_ray(query)

	if result:
		return result.position
	return Vector3.ZERO
	
	if result:
		return result.position
	
	return Vector3.ZERO
