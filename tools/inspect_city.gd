extends SceneTree
## Summarizes an imported city scene: node counts, triangles, materials, collision and SITE_ markers.
##   godot --headless --path . --script res://tools/inspect_city.gd -- res://assets/city/city.glb


func _initialize() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	var root_node: Node = (load(path) as PackedScene).instantiate()
	root.add_child(root_node)
	await process_frame
	var meshes := 0
	var tris := 0
	var col_meshes := 0
	var materials := {}
	var textures := {}
	var lights := 0
	var sites: Array[String] = []
	var bounds := AABB()
	var first := true
	var big: Array[String] = []
	var surfaces := 0
	for node in root_node.find_children("*", "", true, false):
		if node is Light3D:
			lights += 1
		if node.name.begins_with("SITE_"):
			sites.append("%s at %s (%s)" % [node.name, (node as Node3D).global_position, node.get_class()])
		if node is MeshInstance3D and node.mesh != null:
			meshes += 1
			if str(node.name).ends_with("-col"):
				col_meshes += 1
			var node_tris := 0
			for s in node.mesh.get_surface_count():
				surfaces += 1
				var arrays = node.mesh.surface_get_arrays(s)
				var idx = arrays[Mesh.ARRAY_INDEX]
				node_tris += (idx.size() if idx != null else arrays[Mesh.ARRAY_VERTEX].size()) / 3
				var mat = node.mesh.surface_get_material(s)
				if mat != null:
					materials[mat.resource_name + str(mat.get_instance_id() if mat.resource_name == "" else 0)] = mat
					if mat is BaseMaterial3D and mat.albedo_texture != null:
						textures[mat.albedo_texture.resource_path + str(mat.albedo_texture.get_size())] = true
			tris += node_tris
			var box: AABB = (node as MeshInstance3D).global_transform * node.mesh.get_aabb()
			bounds = box if first else bounds.merge(box)
			first = false
			if node_tris > 3000:
				big.append("%s %d tris" % [node.name, node_tris])
	print("top-level children: ", root_node.get_child_count())
	for child in root_node.get_children():
		print("  ", child.name, " [", child.get_class(), "] children=", child.get_child_count())
	print("mesh instances: ", meshes, " surfaces: ", surfaces, " triangles: ", tris, " -col meshes: ", col_meshes)
	print("unique materials: ", materials.size(), " unique textures: ", textures.size(), " lights: ", lights)
	print("bounds: ", bounds)
	print("SITES:")
	for s in sites:
		print("  ", s)
	print("big meshes: ", big)
	root_node.free()
	quit(0)
