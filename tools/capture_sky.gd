extends SceneTree
## Sky stills: /tmp/sky_<n>.png for several hours and weathers.
const AtmosphereScript := preload("res://scripts/world/atmosphere.gd")
const WorldClockScript := preload("res://scripts/world/world_clock.gd")


func _init() -> void:
	root.size = Vector2i(1280, 720)
	var clock: Node = WorldClockScript.new()
	root.add_child(clock)
	clock.set_process(false)
	var atmosphere: Node = AtmosphereScript.new()
	atmosphere.clock = clock
	root.add_child(atmosphere)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.fov = 75
	cam.rotation_degrees = Vector3(28, 20, 0)
	await process_frame
	await process_frame
	var n := 0
	for spec in [[10.0, 0], [10.0, 1], [17.5, 0], [10.0, 2], [22.0, 0], [14.0, 0]]:
		clock.hour = spec[0]
		clock.set_weather(spec[1], true)
		atmosphere._apply()
		for i in 6: await process_frame
		root.get_texture().get_image().save_png("/tmp/sky_%d.png" % n)
		n += 1
	quit()
