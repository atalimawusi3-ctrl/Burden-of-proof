extends SceneTree
## Screenshots of the same spot at different times and weather:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/capture_weather.gd
func _initialize() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var clock: Node = main.get_node("WorldClock")
	var shots := [
		["1_morning_clear", 8.5, 0],
		["2_noon_clear", 12.5, 0],
		["3_noon_overcast", 12.5, 1],
		["4_afternoon_rain", 15.0, 2],
		["5_dusk", 18.8, 0],
		["6_night_clear", 23.0, 0],
		["7_night_rain", 23.0, 2],
	]
	for s in shots:
		clock.set_hour(s[1])
		clock.set_weather(s[2], true)
		clock._weather_left = 9999.0
		for i in 50: await process_frame
		root.get_texture().get_image().save_png("/tmp/wx_%s.png" % s[0])
		print("saved ", s[0])
	quit(0)
