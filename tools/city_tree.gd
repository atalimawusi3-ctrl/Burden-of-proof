extends SceneTree
## Lists the city's top-level nodes by class, plus collision stats.
##   godot --headless --path . --script res://tools/city_tree.gd
func _initialize() -> void:
	var city: Node = (load("res://assets/city/city.glb") as PackedScene).instantiate()
	root.add_child(city)
	await process_frame
	var counts := {}
	for n in city.find_children("*", "", true, false):
		counts[n.get_class()] = counts.get(n.get_class(), 0) + 1
	print("class counts: ", counts)
	var names: Array[String] = []
	for c in city.get_child(0).get_children():
		var extra := ""
		if c is StaticBody3D:
			var shapes := c.find_children("*", "CollisionShape3D", true, false)
			extra = " shapes=%d %s" % [shapes.size(), shapes[0].shape.get_class() if shapes.size() > 0 else ""]
		elif c is MeshInstance3D:
			extra = " tris~%d" % (c.mesh.get_faces().size() / 3)
		names.append("%s [%s]%s children=%d" % [c.name, c.get_class(), extra, c.get_child_count()])
	for line in names:
		print("  ", line)
	quit(0)
