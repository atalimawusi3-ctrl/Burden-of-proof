extends SceneTree
## Whitaker, Reed, Mercer and the receptionist as the game places them: /tmp/newcast_a.png (all four, idle)
## and /tmp/newcast_b.png (faces close up).   godot --path . --script res://tools/capture_new_cast.gd
const Library := preload("res://scripts/world/character_library.gd")


func _initialize() -> void:
	await process_frame
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.33, 0.35, 0.38)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.8)
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, -25, 0)
	root.add_child(sun)
	var x := -2.1
	for role in ["whitaker", "reed", "mercer", "receptionist"]:
		var fig: Node3D = Library.new_figure(role)
		root.add_child(fig)
		fig.position.x = x
		fig.setup("x", 1, false, true)
		x += 1.4
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0.0, 1.0, -4.8)
	cam.rotation.y = PI
	cam.fov = 40
	cam.current = true
	for i in 30: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/newcast_a.png")
	cam.position = Vector3(0.0, 1.65, -2.4)
	cam.fov = 30
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/newcast_b.png")
	quit()
