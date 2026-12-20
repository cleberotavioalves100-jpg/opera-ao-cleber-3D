extends RefCounted
class_name VisualUpgrade

static func apply(world: Node3D) -> void:
	_add_surface_detail(world)
	_add_tree_belts(world)
	_add_rock_clusters(world)

static func _noise_texture(seed_value: int, frequency: float, contrast: float = 1.0) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = frequency
	noise.fractal_octaves = 4
	noise.fractal_lacunarity = 2.1
	noise.fractal_gain = 0.48
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.noise = noise
	return texture

static func _add_surface_detail(world: Node3D) -> void:
	var ground_noise := _noise_texture(71, 0.035)
	for node in world.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node == null or mesh_node.mesh == null:
			continue
		var mat := mesh_node.get_active_material(0)
		if mat is StandardMaterial3D:
			var upgraded := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			upgraded.roughness = maxf(upgraded.roughness, 0.72)
			if mesh_node.mesh is PlaneMesh or mesh_node.name.to_lower().contains("floor") or mesh_node.name.to_lower().contains("ground"):
				upgraded.albedo_texture = ground_noise
			mesh_node.material_override = upgraded

static func _add_tree_belts(world: Node3D) -> void:
	var trunk_mat := _mat(Color("#79513a"), 1.0)
	var leaf_mats := [_mat(Color("#247a45"), 1.0), _mat(Color("#319653"), 1.0), _mat(Color("#1d633b"), 1.0)]
	var trees := MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.use_colors = true
	var crown := SphereMesh.new()
	crown.radius = 1.0
	crown.height = 2.0
	crown.radial_segments = 8
	crown.rings = 5
	crown.material = leaf_mats[0]
	trees.mesh = crown
	var positions: Array[Vector3] = []
	for x in range(-105, 106, 15):
		for z in range(-105, 106, 17):
			if abs(x) < 24 and abs(z) < 28:
				continue
			if (x * 3 + z * 5) % 4 == 0:
				positions.append(Vector3(x + randf_range(-4, 4), randf_range(2.0, 3.2), z + randf_range(-4, 4)))
	trees.instance_count = positions.size()
	for i in range(positions.size()):
		var p := positions[i]
		var s := randf_range(0.8, 1.45)
		trees.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s * randf_range(0.8, 1.25), s)), p))
		trees.set_instance_color(i, [Color("#ffffff"), Color("#d8f0d0"), Color("#bfe3bd")][i % 3])
	var crowns := MultiMeshInstance3D.new()
	crowns.name = "ScenicTreeCanopies"
	crowns.add_to_group("performance_decoration")
	crowns.multimesh = trees
	crowns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	world.add_child(crowns)
	for p in positions:
		var trunk := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.16
		cylinder.bottom_radius = 0.24
		cylinder.height = 2.7
		trunk.mesh = cylinder
		trunk.material_override = trunk_mat
		trunk.position = Vector3(p.x, 1.25, p.z)
		trunk.add_to_group("performance_decoration")
		world.add_child(trunk)

static func _add_rock_clusters(world: Node3D) -> void:
	var rock_mats := [_mat(Color("#777d83"), 0.95), _mat(Color("#8d887c"), 0.95), _mat(Color("#596a70"), 0.95)]
	for i in range(90):
		var rock := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = randf_range(0.35, 1.15)
		mesh.height = mesh.radius * randf_range(1.0, 1.8)
		mesh.radial_segments = 7
		mesh.rings = 4
		rock.mesh = mesh
		rock.material_override = rock_mats[i % rock_mats.size()]
		var x := randf_range(-116.0, 116.0)
		var z := randf_range(-116.0, 116.0)
		if abs(x) < 20.0 and abs(z) < 25.0:
			x += 28.0
		rock.position = Vector3(x, mesh.height * 0.32, z)
		rock.add_to_group("performance_decoration")
		rock.scale = Vector3(randf_range(0.8, 1.5), randf_range(0.65, 1.15), randf_range(0.8, 1.5))
		world.add_child(rock)

static func _mat(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material
