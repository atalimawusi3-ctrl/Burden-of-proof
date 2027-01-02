extends SceneTree
## Looks at the Argent lobby model from a few places and saves /tmp/lm_<name>.png.
func _init() -> void:
	root.size = Vector2i(960, 540)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.05, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.45, 0.4)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var m := (load("res://assets/story/argent_hotel_lobby.glb") as PackedScene).instantiate()
	root.add_child(m)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var views := {
		"a_door_to_desk": [Vector3(0, 1.6, 8.0), Vector3(0, 1.4, -8.0), 70.0],
		"b_top": [Vector3(0, 19, 0.1), Vector3(0, 0, 0), 60.0],
		"c_from_west": [Vector3(-11, 1.7, 0), Vector3(8, 1.2, -1), 70.0],
		"d_from_back": [Vector3(0, 2.0, -9.0), Vector3(0, 1.4, 8.0), 70.0],
		"e_corner": [Vector3(10, 3.5, 8.5), Vector3(-4, 1.0, -5), 70.0],
		"f_desk_left": [Vector3(-5, 1.6, 4), Vector3(-5, 1.2, -8), 70.0],
		"g_desk_right": [Vector3(5, 1.6, 4), Vector3(5, 1.2, -8), 70.0],
	}
	for k in views:
		var v: Array = views[k]
		cam.fov = v[2]
		cam.look_at_from_position(v[0], v[1], Vector3.UP if k != "b_top" else Vector3(0, 0, -1))
		for i in 6: await process_frame
		root.get_texture().get_image().save_png("/tmp/lm_%s.png" % k)
	quit()
