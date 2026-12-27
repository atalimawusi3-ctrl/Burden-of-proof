extends SceneTree
## Prints the structure of imported model files. Usage:
##   godot --headless --path . --script res://tools/inspect_model.gd -- res://path/model.fbx [more...]


func _initialize() -> void:
	for path in OS.get_cmdline_user_args():
		print("=== ", path)
		var scene: PackedScene = load(path)
		if scene == null:
			print("  could not load")
			continue
		var node := scene.instantiate()
		_dump(node, 0)
		node.free()
	quit(0)


func _dump(node: Node, depth: int) -> void:
	var line := "  ".repeat(depth) + node.name + " [" + node.get_class() + "]"
	if node is Skeleton3D:
		line += " bones=%d" % node.get_bone_count()
		if node.get_bone_count() > 0:
			line += " first=%s" % node.get_bone_name(0)
	elif node is MeshInstance3D and node.mesh != null:
		var mesh: Mesh = node.mesh
		var tris := 0
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var idx = arrays[Mesh.ARRAY_INDEX]
			if idx != null:
				tris += idx.size() / 3
			else:
				tris += arrays[Mesh.ARRAY_VERTEX].size() / 3
			var mat := mesh.surface_get_material(s)
			if mat is BaseMaterial3D:
				for tex_name in ["albedo_texture", "normal_texture", "orm_texture", "roughness_texture", "metallic_texture", "emission_texture", "ao_texture"]:
					var tex: Texture2D = mat.get(tex_name)
					if tex != null:
						line += "\n" + "  ".repeat(depth + 2) + "surface %d %s: %s %dx%d" % [s, tex_name, tex.resource_path.get_file(), tex.get_width(), tex.get_height()]
		line += " surfaces=%d tris=%d" % [mesh.get_surface_count(), tris]
	elif node is AnimationPlayer:
		for anim_name in node.get_animation_list():
			var anim: Animation = node.get_animation(anim_name)
			line += "\n" + "  ".repeat(depth + 2) + "anim '%s' length=%.2fs tracks=%d loop=%s" % [anim_name, anim.length, anim.get_track_count(), anim.loop_mode]
			if anim.get_track_count() > 0:
				line += " first_track=%s" % anim.track_get_path(0)
	print(line)
	for child in node.get_children():
		_dump(child, depth + 1)
