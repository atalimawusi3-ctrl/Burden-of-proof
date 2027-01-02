extends SceneTree
## Renders a model from above (with a coordinate grid added afterwards) and from a few angles.
## Usage: godot --script res://tools/capture_model_top.gd -- res://path/model.glb /tmp/prefix
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var path: String = args[0]
	var prefix: String = args[1]
	root.size = Vector2i(1280, 720)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.05, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.45, 0.4)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	root.add_child((load(path) as PackedScene).instantiate())
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 22.0
	cam.look_at_from_position(Vector3(0, 19, 0.01), Vector3.ZERO, Vector3(0, 0, -1))
	for i in 8: await process_frame
	root.get_texture().get_image().save_png(prefix + "_top.png")
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 70.0
	var views := {"s": [Vector3(0, 1.7, 8.0), Vector3(0, 1.3, -6.0)], "n": [Vector3(0, 1.7, -8.0), Vector3(0, 1.3, 6.0)],
		"e": [Vector3(9.0, 1.7, 0), Vector3(-6.0, 1.3, 0)], "w": [Vector3(-9.0, 1.7, 0), Vector3(6.0, 1.3, 0)]}
	for k in views:
		cam.look_at_from_position(views[k][0], views[k][1])
		for i in 6: await process_frame
		root.get_texture().get_image().save_png("%s_%s.png" % [prefix, k])
	quit()
