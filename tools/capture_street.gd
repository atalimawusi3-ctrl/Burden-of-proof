extends SceneTree
## Street-level stills of the city in daylight and at night: /tmp/street_*.png
const StoryData := preload("res://scripts/story/story_data.gd")


var HOURS := [14.0]


func _init() -> void:
	StoryData.mark_seen("scene01")
	StoryData.mark_seen("scene02")
	root.size = Vector2i(1280, 800)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	var city: Node = main.get_node("City")
	var player: CharacterBody3D = main.get_node("Player")
	var clock: Node = main.get_node("WorldClock")
	if OS.get_environment("DBG_GLOW") != "":
		city.shop_glow.material_override.albedo_color = Color(1, 0, 1)
		city.shop_glow.material_override.no_depth_test = true
	var spots := {
		"avenue": [Vector3(20, 0, -5), 0.0],
		"shop": [Vector3(22, 0, -12), -PI / 2.0],
		"cross": [Vector3(-60, 0, 10), -PI / 2.0],
		"corner": [Vector3(60, 0, 60), 0.6],
		"walk": [Vector3(20, 0, 5), 0.0],
		"cars": [Vector3(20, 0, 62), -0.34],
		"taxi": [main.get_node("StoryTaxi").position + Vector3(4, 0, 6), 0.588],
	}
	for hour in HOURS:
		clock.set_hour(hour)
		for key in spots:
			player.global_position = spots[key][0]
			player.yaw = spots[key][1]
			player.pitch = -0.45 if key == "walk" else -0.12
			for i in 14: await process_frame
			root.get_texture().get_image().save_png("/tmp/street_%s_%d.png" % [key, int(hour)])
	quit()
