extends SceneTree
func _initialize() -> void:
	var city: Node = (load("res://assets/city/city.glb") as PackedScene).instantiate()
	root.add_child(city)
	await process_frame
	var seen := {}
	for n in city.find_children("*", "MeshInstance3D", true, false):
		var m: BaseMaterial3D = n.mesh.surface_get_material(0)
		var key := str(m.get_instance_id())
		if seen.has(key): continue
		seen[key] = true
		print(n.name, " | mat=", m.resource_name, " color=", m.albedo_color, " tex=", m.albedo_texture != null, " emis=", m.emission_enabled, " ", m.emission, " e_en=", m.emission_energy_multiplier, " transp=", m.transparency, " cull=", m.cull_mode, " shade=", m.shading_mode, " rough=", m.roughness, " metal=", m.metallic, " vcol=", m.vertex_color_use_as_albedo)
	var body: StaticBody3D = city.find_children("*", "StaticBody3D", true, false)[0]
	print("col shape: ", body.get_child(0).shape.get_class(), " layer=", body.collision_layer)
	quit(0)
