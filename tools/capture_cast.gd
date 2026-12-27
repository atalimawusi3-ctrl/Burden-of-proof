extends SceneTree
## Renders the real character models (as the game poses them) side by side, with one arm raised
## and a nod. Output: /tmp/cast.png   godot --path . --script res://tools/capture_cast.gd
const Library := preload("res://scripts/world/character_library.gd")


func _initialize() -> void:
	root.size = Vector2i(1100, 600)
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
	var x := -2.0
	for spec in [["officer", 0.0, -0.4], ["officer", 0.5, 0.0], ["officer", 1.0, 0.0], ["officer", 0.0, 0.0]]:
		var fig: Node3D = Library.new_figure(spec[0])
		root.add_child(fig)
		fig.position.x = x
		fig.setup("x", 1, false, false)
		fig._set_raise(spec[1])
		fig._set_pitch(spec[2])
		x += 1.4
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0.0, 1.1, -5.2)
	cam.rotation.y = PI
	cam.fov = 40
	cam.current = true
	await process_frame
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/cast.png")
	quit()
