extends SceneTree
## Renders a vehicle model from three angles: godot ... --script res://tools/capture_vehicle.gd -- res://assets/vehicles/taxi.glb
func _initialize():
	var path: String = OS.get_cmdline_user_args()[0]
	var m := (load(path) as PackedScene).instantiate()
	root.add_child(m)
	var light := DirectionalLight3D.new(); light.rotation = Vector3(-0.8, 0.6, 0); root.add_child(light)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.7, 0.8, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	root.add_child(env)
	var cam := Camera3D.new(); root.add_child(cam)
	await process_frame
	var aabb := AABB(); var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		aabb = b if first else aabb.merge(b); first = false
	print("AABB ", aabb)
	var c := aabb.get_center(); var r := aabb.size.length()
	var views := {"front": Vector3(0.5, 0.3, -1.0), "side": Vector3(1.0, 0.2, 0.0), "back": Vector3(-0.5, 0.3, 1.0)}
	for k in views:
		cam.global_position = c + views[k].normalized() * r * 1.1
		cam.look_at(c)
		for i in 6: await process_frame
		root.get_texture().get_image().save_png("/tmp/veh_%s.png" % k)
	quit()
