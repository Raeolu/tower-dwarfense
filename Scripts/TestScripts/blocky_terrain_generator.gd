@tool
class_name BlockyTerrain
extends Node3D

## A blocky map made of square cells. Draw the paths with Path3D children.
## Press "Bake maps": it saves one map for each difficulty (1, 2 and 3 enemy paths),
## and the game loads the one that fits the difficulty picked in the menu.

@export_tool_button("New random map") var new_map_button := new_map
@export_tool_button("Smooth all paths") var smooth_paths_button := smooth_paths
@export_tool_button("Bake maps") var bake_button := bake_map

const BakedTerrain := preload("res://Scripts/World/baked_terrain.gd")

## The enemy paths, in order: easy only uses the first one, normal the first two, hard all three.
## Path3D children that are not in this list are always on the map.
@export var spawn_paths: Array[Path3D] = []
@export_dir var bake_folder := "res://Assets/Terrain Generation"

@export_group("Size")
@export var cells_per_side := 80
@export var cell_size := 2.0

@export_group("Heights")
@export var platform_height := 5.0
@export var hole_depth := 0.75
@export var island_depth := 8.0
@export var hill_height := 1.5
@export var platform_hill_height := 4.0
@export var step_height := 0.5

@export_group("Noise")
@export var noise: FastNoiseLite
@export var hill_noise_frequency := 0.06
@export var world_seed := 0 ## 0 = random map every time
@export_range(-1.0, 1.0) var hole_below := -0.25
@export_range(-1.0, 1.0) var platform_above := 0.25

@export_group("Flat areas")
@export var spawn_radius := 10.0
@export var path_width := 4.0
@export var path_flat_width := 8.0

@export_group("Colours")
@export var color_ground := Color(0.36, 0.62, 0.26)
@export var color_platform := Color(0.55, 0.72, 0.34)
@export var color_hole := Color(0.27, 0.5, 0.22)
@export var color_path := Color(0.56, 0.44, 0.29)
@export var color_spawn := Color(0.5, 0.47, 0.42)
@export var color_rock_wall := Color(0.5, 0.5, 0.52)

@export_group("Ores")
@export var ore_scene: PackedScene
@export_range(0.0, 100.0, 0.1, "suffix:%") var ore_chance := 2.0

var heights := {} # cell -> height in metres
var cell_types := {} # cell -> "spawn", "path", "flat", "hole", "ground" or "platform"
var map_seed := 0
var paths_changed := false
var path_count := 3 # how many of the spawn paths are on this map

var mesh_instance: MeshInstance3D
var collision_shape: Shape3D
var ore_container: Node3D


func _ready() -> void:
	add_to_group("terrain")
	for child in get_children():
		if child is Path3D:
			child.curve_changed.connect(func(): paths_changed = true)

	# in the game, the difficulty from the menu decides how many paths there are
	# (the editor always shows the map with all paths)
	if not Engine.is_editor_hint():
		path_count = GameSettings.path_count

	if ResourceLoader.exists(bake_file()):
		load_baked()
	else:
		new_map()


func _process(_delta: float) -> void:
	# only happens in the editor: wait until the mouse is let go, so dragging a path point stays smooth
	if paths_changed and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		paths_changed = false
		generate()


func new_map() -> void:
	if world_seed == 0:
		map_seed = randi()
	else:
		map_seed = world_seed
	generate()


func generate() -> void:
	pick_heights()
	build_mesh()
	place_ores()


# the saved map for the current number of paths, for example baked_map_2_paths.res
func bake_file() -> String:
	return bake_folder.path_join("baked_map_%d_paths.res" % path_count)


# makes and saves three maps: with 1, 2 and 3 enemy paths
func bake_map() -> void:
	for count in [1, 2, 3]:
		path_count = count
		new_map()
		if heights.is_empty():
			push_error("The map came out empty, so it was not saved. Restart Godot and bake again.")
			return

		var data := BakedTerrain.new()
		data.mesh = mesh_instance.mesh
		data.collision = collision_shape
		data.cell_types = cell_types
		for ore in ore_container.get_children():
			data.ore_positions.append(ore.position)

		ResourceSaver.save(data, bake_file(), ResourceSaver.FLAG_COMPRESS)
		print("Map with ", count, " paths saved to ", bake_file())


func load_baked() -> void:
	# CACHE_MODE_IGNORE: always read the file fresh, so a new bake shows up without restarting Godot
	var baked: Resource = ResourceLoader.load(bake_file(), "", ResourceLoader.CACHE_MODE_IGNORE)
	show_mesh(baked.mesh, baked.collision)
	spawn_ores(baked.ore_positions)
	cell_types = baked.cell_types


func pick_heights() -> void:
	heights.clear()
	cell_types.clear()

	# a copy, so the seed doesn't get saved into the noise in the scene
	var level_noise: FastNoiseLite = noise.duplicate()
	level_noise.seed = map_seed

	var hill_noise := FastNoiseLite.new()
	hill_noise.seed = map_seed + 1
	hill_noise.frequency = hill_noise_frequency

	var path_distances := measure_path_distances()

	for x in cells_per_side:
		for z in cells_per_side:
			var cell := Vector2i(x, z)
			var center := cell_center(cell)
			var distance_to_path: float = path_distances.get(cell, INF)
			var noise_value := level_noise.get_noise_2d(center.x, center.z)

			var type := "ground"
			var height := 0.0
			var max_hill := hill_height
			if center.length() < spawn_radius:
				type = "spawn"
			elif distance_to_path < path_width / 2:
				type = "path"
			elif distance_to_path < path_flat_width / 2:
				type = "flat"
			elif noise_value < hole_below:
				type = "hole"
				height = -hole_depth
			elif noise_value > platform_above:
				type = "platform"
				height = platform_height
				max_hill = platform_hill_height

			# hills are 0 on the flat areas and grow to full size over the next 4 metres
			var distance_to_flat := minf(distance_to_path - path_flat_width / 2, center.length() - spawn_radius)
			var grow := clampf(distance_to_flat / 4.0, 0.0, 1.0)

			# noise is between -1 and 1, so (noise + 1) / 2 is between 0 and 1
			var hill := (hill_noise.get_noise_2d(center.x, center.z) + 1) / 2 * max_hill * grow
			hill = floorf(hill / step_height) * step_height # round down to whole blocks

			cell_types[cell] = type
			heights[cell] = height + hill


# returns { cell: metres to the closest path }, only for cells close to a path
func measure_path_distances() -> Dictionary:
	var distances := {}
	var reach := ceili(path_flat_width / 2 / cell_size) + 1 # how many cells around a path point to check

	for child in get_children():
		if not (child is Path3D):
			continue
		if not is_path_used(child):
			continue
		for point in child.curve.get_baked_points():
			point = child.transform * point
			point.y = 0
			var path_cell := cell_at(point)
			for dx in range(-reach, reach + 1):
				for dz in range(-reach, reach + 1):
					var cell := path_cell + Vector2i(dx, dz)
					var distance := cell_center(cell).distance_to(point)
					if distance < distances.get(cell, INF):
						distances[cell] = distance
	return distances


# a path is on the map, unless it's one of the spawn paths that this difficulty leaves out
func is_path_used(path: Path3D) -> bool:
	var index := spawn_paths.find(path)
	if index == -1:
		return true
	return index < path_count


func build_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := cell_size / 2

	for cell in heights:
		var h: float = heights[cell]
		var c := cell_center(cell)

		# the four top corners of this block
		var nw := Vector3(c.x - half, h, c.z - half)
		var ne := Vector3(c.x + half, h, c.z - half)
		var se := Vector3(c.x + half, h, c.z + half)
		var sw := Vector3(c.x - half, h, c.z + half)
		add_square(st, nw, ne, se, sw, Vector3.UP, cell_color(cell))

		add_wall(st, cell + Vector2i(1, 0), ne, se, Vector3.RIGHT)
		add_wall(st, cell + Vector2i(-1, 0), nw, sw, Vector3.LEFT)
		add_wall(st, cell + Vector2i(0, 1), sw, se, Vector3.BACK)
		add_wall(st, cell + Vector2i(0, -1), nw, ne, Vector3.FORWARD)

	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	st.set_material(material)

	var mesh := st.commit()
	show_mesh(mesh, mesh.create_trimesh_shape())


# a rock wall from the top of this block down to the neighbour, if the neighbour is lower
func add_wall(st: SurfaceTool, neighbour: Vector2i, top_a: Vector3, top_b: Vector3, facing: Vector3) -> void:
	# at the edge of the map there is no neighbour, so the wall goes all the way down
	var bottom: float = heights.get(neighbour, -island_depth)
	if bottom >= top_a.y:
		return
	var bottom_a := Vector3(top_a.x, bottom, top_a.z)
	var bottom_b := Vector3(top_b.x, bottom, top_b.z)
	add_square(st, top_a, top_b, bottom_b, bottom_a, facing, color_rock_wall)


func add_square(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, facing: Vector3, color: Color) -> void:
	# triangles are only visible from the front, so flip the corner order if it faces the wrong way
	if (b - a).cross(c - a).dot(facing) > 0:
		var temp := b
		b = d
		d = temp
	st.set_normal(facing)
	st.set_color(color)
	for corner in [a, b, c, a, c, d]:
		st.add_vertex(corner)


func show_mesh(mesh: ArrayMesh, shape: Shape3D) -> void:
	if is_instance_valid(mesh_instance):
		mesh_instance.queue_free()

	mesh_instance = MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.add_to_group("NavSource")
	add_child(mesh_instance)

	var body := StaticBody3D.new()
	body.set_collision_layer_value(5, true) # layer 5 = ground you can build on
	mesh_instance.add_child(body)

	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	collision_shape = shape


func cell_color(cell: Vector2i) -> Color:
	match cell_types[cell]:
		"spawn":
			return color_spawn
		"path":
			return color_path
		"hole":
			return color_hole
		"platform":
			return color_platform
	return color_ground


func place_ores() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed
	var positions := PackedVector3Array()

	for cell in heights:
		if cell_types[cell] != "ground":
			continue
		if rng.randf() * 100 < ore_chance:
			var pos := cell_center(cell)
			pos.y = heights[cell] + 0.6
			positions.append(pos)

	spawn_ores(positions)


func spawn_ores(positions: PackedVector3Array) -> void:
	if is_instance_valid(ore_container):
		ore_container.queue_free()

	ore_container = Node3D.new()
	ore_container.name = "Ores"
	add_child(ore_container)

	for pos in positions:
		var ore := ore_scene.instantiate()
		ore.position = pos
		ore.rotation.y = randf_range(0,360)
		ore_container.add_child(ore)


func smooth_paths() -> void:
	for child in get_children():
		if not (child is Path3D):
			continue
		var curve: Curve3D = child.curve
		var last := curve.point_count - 1
		for i in curve.point_count:
			var before := curve.get_point_position(maxi(i - 1, 0))
			var after := curve.get_point_position(mini(i + 1, last))
			var handle := (after - before) * 0.25
			curve.set_point_in(i, -handle)
			curve.set_point_out(i, handle)


# the middle of a cell, with the whole map centred on (0, 0)
func cell_center(cell: Vector2i) -> Vector3:
	var map_half := cells_per_side * cell_size / 2
	return Vector3((cell.x + 0.5) * cell_size - map_half, 0, (cell.y + 0.5) * cell_size - map_half)


# which cell a position is in
func cell_at(pos: Vector3) -> Vector2i:
	var map_half := cells_per_side * cell_size / 2
	return Vector2i(floori((pos.x + map_half) / cell_size), floori((pos.z + map_half) / cell_size))


# the type of the cell at a position, for example "path" or "ground"
func get_cell_type(pos: Vector3) -> String:
	return cell_types.get(cell_at(pos), "")
