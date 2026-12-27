extends SceneTree
## Top-down map of part of the city: godot ... --script res://tools/capture_topdown.gd -- cx cz size out.png
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var cx := float(a[0]); var cz := float(a[1]); var size := float(a[2]); var out: String = a[3]
	var city: Node = load("res://scripts/world/city.gd").new()
	root.add_child(city)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#000000")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 1.0
	we.environment = e
	root.add_child(we)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.far = 500
	cam.position = Vector3(cx, 200, cz)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	root.add_child(cam)
	cam.make_current()
	for i in 8: await process_frame
	root.get_texture().get_image().save_png(out)
	quit(0)
