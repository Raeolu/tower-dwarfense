class_name RangeIndicator
extends MeshInstance3D

const GLOBE_SHADER: Shader = preload("res://Assets/Shaders/range_indicator_globe.gdshader")

static var _shared_sphere_mesh: SphereMesh
static var _scene_range_cache: Dictionary = {}

var _material: ShaderMaterial


func _init() -> void:
	if _shared_sphere_mesh == null:
		_shared_sphere_mesh = SphereMesh.new()
		_shared_sphere_mesh.radius = 1.0
		_shared_sphere_mesh.height = 2.0
		_shared_sphere_mesh.radial_segments = 48
		_shared_sphere_mesh.rings = 24

	name = "RangeIndicator"
	mesh = _shared_sphere_mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_material = ShaderMaterial.new()
	_material.shader = GLOBE_SHADER
	material_override = _material


func configure(radius: float, offset: Vector3 = Vector3.ZERO, color: Color = Color(0.25, 0.75, 1.0, 1.0)) -> void:
	set_radius(radius)
	position = offset
	set_indicator_color(color)


func set_radius(radius: float) -> void:
	var clamped: float = max(radius, 0.01)
	scale = Vector3.ONE * clamped


func set_indicator_color(color: Color) -> void:
	_material.set_shader_parameter("indicator_color", color)


static func get_range_info_from_turret(turret: Node) -> Dictionary:
	if turret == null:
		return { "radius": 0.0, "offset": Vector3.ZERO }

	var range_area := turret.get("range") as Area3D
	if range_area == null:
		range_area = turret.get_node_or_null("Range") as Area3D
	if range_area == null:
		return { "radius": 0.0, "offset": Vector3.ZERO }

	var collision_shape: CollisionShape3D = null
	for child in range_area.get_children():
		if child is CollisionShape3D:
			collision_shape = child
			break

	if collision_shape == null or collision_shape.shape == null:
		return { "radius": 0.0, "offset": Vector3.ZERO }

	var base_radius: float = 0.0
	var shape := collision_shape.shape
	if shape is SphereShape3D:
		base_radius = (shape as SphereShape3D).radius
	elif shape is CylinderShape3D:
		base_radius = (shape as CylinderShape3D).radius
	elif shape is CapsuleShape3D:
		base_radius = (shape as CapsuleShape3D).radius
	elif shape is BoxShape3D:
		var size := (shape as BoxShape3D).size
		base_radius = max(size.x, size.z) * 0.5

	var area_scale := range_area.scale
	var shape_scale := collision_shape.scale
	var horizontal_scale: float = max(abs(area_scale.x), abs(area_scale.z)) * max(abs(shape_scale.x), abs(shape_scale.z))
	var radius: float = base_radius * horizontal_scale
	var offset: Vector3 = range_area.position + collision_shape.position

	return { "radius": radius, "offset": offset }


static func get_range_info_from_scene(turret_scene: PackedScene) -> Dictionary:
	if turret_scene == null:
		return { "radius": 0.0, "offset": Vector3.ZERO }

	if _scene_range_cache.has(turret_scene):
		return _scene_range_cache[turret_scene]

	var temp := turret_scene.instantiate()
	var info := get_range_info_from_turret(temp)
	temp.free()

	_scene_range_cache[turret_scene] = info
	return info
