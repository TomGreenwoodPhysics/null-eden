extends StaticBody3D

@export var terrain_size: int = 120
@export var resolution: int = 120
@export var max_height: float = 18.0
@export var noise_scale: float = 0.045
@export var island_radius: float = 0.82
@export var seed: int = 12345

var noise := FastNoiseLite.new()


func _ready() -> void:
	generate_terrain()


func generate_terrain() -> void:
	clear_existing_terrain()

	if terrain_size <= 0:
		terrain_size = 120
	if resolution <= 2:
		resolution = 120
	if max_height <= 0.0:
		max_height = 18.0
	if noise_scale <= 0.0:
		noise_scale = 0.045
	if island_radius <= 0.0:
		island_radius = 0.82

	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = noise_scale
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.5
	noise.fractal_lacunarity = 2.0

	collision_layer = 1
	collision_mask = 1

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var height_data := PackedFloat32Array()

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
			normals.append(Vector3.UP)
			uvs.append(Vector2(float(x) / float(resolution), float(z) / float(resolution)))
			height_data.append(height)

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

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "GeneratedIsland"
	mesh_instance.mesh = mesh
	add_child(mesh_instance)

	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.16, 0.36, 0.18)
	material.roughness = 0.9
	mesh_instance.material_override = material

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
	var large_shape: float = noise.get_noise_2d(x, z)
	var small_detail: float = noise.get_noise_2d(x * 2.8 + 100.0, z * 2.8 - 50.0)

	var combined: float = large_shape * 0.75 + small_detail * 0.25
	combined = (combined + 1.0) * 0.5

	return pow(combined, 1.7) * max_height


func get_island_falloff(distance_from_centre: float) -> float:
	var edge_start: float = island_radius
	var edge_end: float = 1.05

	var t: float = inverse_lerp(edge_start, edge_end, distance_from_centre)
	t = clamp(t, 0.0, 1.0)

	return 1.0 - smoothstep(0.0, 1.0, t)
