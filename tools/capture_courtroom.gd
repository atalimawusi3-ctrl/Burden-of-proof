extends SceneTree
## xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/capture_courtroom.gd
func _initialize() -> void:
	await process_frame
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#101015")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#5a4636")
	e.ambient_light_energy = 1.0
	env.environment = e
	root.add_child(env)
	var room: Node3D = load("res://scripts/world/courtroom.gd").new()
	root.add_child(room)
	room.make_camera_current()
	for shot in room.shot_names():
		room.cut_to(shot, 0.0)
		for i in 6: await process_frame
		root.get_texture().get_image().save_png("/tmp/court_%s.png" % shot)
		print("saved ", shot)
	quit(0)
