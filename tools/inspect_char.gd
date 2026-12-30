extends SceneTree
func _init() -> void:
	for f in ["whitaker/whitaker","reed/reed","mercer/mercer","receptionist/receptionist"]:
		var n: Node = load("res://assets/characters/%s.glb" % f).instantiate()
		root.add_child(n)
		await process_frame
		var sk := n.find_children("*","Skeleton3D",true,false)
		var tris := 0
		var low := INF
		var high := -INF
		for m in n.find_children("*","MeshInstance3D",true,false):
			var mi := m as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				tris += mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size()/3
			var b: AABB = mi.global_transform * mi.get_aabb()
			low = minf(low,b.position.y); high = maxf(high,b.end.y)
		var ap := n.find_children("*","AnimationPlayer",true,false)
		var names := []
		if ap.size()>0: names = (ap[0] as AnimationPlayer).get_animation_list()
		var bones := []
		if sk.size()>0:
			for i in sk[0].get_bone_count(): bones.append(sk[0].get_bone_name(i))
		print(f," skeletons ",sk.size()," meshes ",n.find_children("*","MeshInstance3D",true,false).size()," tris ",tris," y ",low," .. ",high," anims ",names)
		print("  bones ",bones)
		n.free()
	quit()
