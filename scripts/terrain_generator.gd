extends StaticBody3D

@export var terrain_size: int = 120
@export var resolution: int = 150
@export var max_height: float = 9.0
@export var noise_scale: float = 0.028
@export var island_radius: float = 0.78
@export var seed: int = 12345

var noise := FastNoiseLite.new()


func _ready() -> void:
	generate_terrain()


func generate_terrain() -> void:
	clear_existing_terrain()

	if terrain_size <= 0:
		terrain_size = 120
	if resolution <= 2:
		resolution = 150
	if max_height <= 0.0:
		max_height = 9.0
	if noise_scale <= 0.0:
		noise_scale = 0.028
	if island_radius <= 0.0:
		island_radius = 0.78

	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = noise_scale
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.45
	noise.fractal_lacunarity = 2.0

	collision_layer = 1
	collision_mask = 1

	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var height_data := PackedFloat32Array()
	var heights := PackedFloat32Array()
	var centre_distances := PackedFloat32Array()

	var half_size: float = float(terrain_size) / 2.0
	var step: float = float(terrain_size) / float(resolution)

	for z in range(resolution + 1):
		for x in range(resolution + 1):
			var px: float = -half_size + float(x) * step
			var pz: float = -half_size + float(z) * step

			var nx: float = px / half_size
			var nz: float = pz / half_size
			var distance_from_centre: float = sqrt(nx * nx + nz * nz)

			var falloff: float = get_island_falloff(distance_from_centre)
			var height: float = get_height(px, pz) * falloff

			vertices.append(Vector3(px, height, pz))
			uvs.append(Vector2(float(x) / float(resolution), float(z) / float(resolution)))
			height_data.append(height)
			heights.append(height)
			centre_distances.append(distance_from_centre)

	for z in range(resolution):
		for x in range(resolution):
			var i: int = z * (resolution + 1) + x

			var a: int = i
			var b: int = i + 1
			var c: int = i + resolution + 1
			var d: int = i + resolution + 2

			indices.append(a)
			indices.append(c)
			indices.append(b)

			indices.append(b)
			indices.append(c)
			indices.append(d)

	var normals := calculate_normals(vertices, indices)

	var colours := PackedColorArray()
	for i in range(vertices.size()):
		colours.append(get_terrain_colour(heights[i], centre_distances[i], normals[i]))

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "GeneratedIsland"
	mesh_instance.mesh = mesh
	add_child(mesh_instance)

	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mesh_instance.material_override = material

	create_heightmap_collision(height_data, step)


func create_heightmap_collision(height_data: PackedFloat32Array, step: float) -> void:
	var collision_shape := CollisionShape3D.new()
	collision_shape.name = "GeneratedIslandCollision"

	var heightmap_shape := HeightMapShape3D.new()
	heightmap_shape.map_width = resolution + 1
	heightmap_shape.map_depth = resolution + 1
	heightmap_shape.map_data = height_data

	collision_shape.shape = heightmap_shape
	collision_shape.scale = Vector3(step, 1.0, step)

	add_child(collision_shape)


func clear_existing_terrain() -> void:
	for child in get_children():
		child.queue_free()


func get_height(x: float, z: float) -> float:
	var continent_shape: float = noise.get_noise_2d(x, z)
	var hill_detail: float = noise.get_noise_2d(x * 2.0 + 80.0, z * 2.0 - 60.0)
	var fine_detail: float = noise.get_noise_2d(x * 4.5 - 120.0, z * 4.5 + 30.0)

	var combined: float = continent_shape * 0.72 + hill_detail * 0.23 + fine_detail * 0.05
	combined = (combined + 1.0) * 0.5

	return pow(combined, 1.45) * max_height


func get_island_falloff(distance_from_centre: float) -> float:
	var edge_start: float = island_radius
	var edge_end: float = 1.08

	var t: float = inverse_lerp(edge_start, edge_end, distance_from_centre)
	t = clamp(t, 0.0, 1.0)

	return 1.0 - smoothstep(0.0, 1.0, t)


func calculate_normals(vertices: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(vertices.size())

	for i in range(normals.size()):
		normals[i] = Vector3.ZERO

	for i in range(0, indices.size(), 3):
		var ia: int = indices[i]
		var ib: int = indices[i + 1]
		var ic: int = indices[i + 2]

		var a: Vector3 = vertices[ia]
		var b: Vector3 = vertices[ib]
		var c: Vector3 = vertices[ic]

		var normal: Vector3 = (b - a).cross(c - a).normalized()

		normals[ia] += normal
		normals[ib] += normal
		normals[ic] += normal

	for i in range(normals.size()):
		normals[i] = normals[i].normalized()

	return normals


func get_terrain_colour(height: float, distance_from_centre: float, normal: Vector3) -> Color:
	var beach := Color(0.48, 0.41, 0.27)
	var low_grass := Color(0.07, 0.20, 0.09)
	var high_grass := Color(0.15, 0.31, 0.14)
	var rock := Color(0.24, 0.23, 0.23)
	var pale_peak := Color(0.55, 0.53, 0.49)
	var dream_shadow := Color(0.05, 0.03, 0.08)

	var h: float = height / max_height
	var steepness: float = 1.0 - clamp(normal.y, 0.0, 1.0)

	if distance_from_centre > island_radius * 0.93:
		return beach

	if steepness > 0.45 and h > 0.2:
		var rock_amount: float = clamp((steepness - 0.45) / 0.4, 0.0, 1.0)
		return high_grass.lerp(rock, rock_amount)

	if h < 0.35:
		var t0: float = inverse_lerp(0.0, 0.35, h)
		return beach.lerp(low_grass, t0)

	if h < 0.7:
		var t1: float = inverse_lerp(0.35, 0.7, h)
		return low_grass.lerp(high_grass, t1)

	if h < 0.9:
		var t2: float = inverse_lerp(0.7, 0.9, h)
		return rock.lerp(pale_peak, t2)

	var dream_amount: float = inverse_lerp(0.9, 1.0, h)
	return pale_peak.lerp(dream_shadow, dream_amount)
