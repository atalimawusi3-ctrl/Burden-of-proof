extends SceneTree
func _init() -> void:
	var s := load("res://assets/story/argent_hotel_lobby.glb") as PackedScene
	var m := s.instantiate()
	root.add_child(m)
	var tris := 0
	for n in m.find_children("*", "Node3D", true, false):
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var t := 0
			for i in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(i)
				t += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arr[Mesh.ARRAY_INDEX] != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			tris += t
			var bb := mi.global_transform * mi.get_aabb()
			print("M ", mi.name, " tris=", t, " pos=", bb.position.snapped(Vector3(0.1,0.1,0.1)), " size=", bb.size.snapped(Vector3(0.1,0.1,0.1)))
		else:
			print("N ", n.name, " ", n.get_class(), " ", n.position)
	print("TOTAL ", tris)
	quit()
