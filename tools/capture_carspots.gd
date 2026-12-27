extends SceneTree
## Looks at every parked-vehicle spot: /tmp/spot_NN.png
const StoryData := preload("res://scripts/story/story_data.gd")
const Veh := preload("res://scripts/world/city_vehicles.gd")

func _init() -> void:
	StoryData.mark_seen("scene01")
	StoryData.mark_seen("scene02")
	root.size = Vector2i(960, 600)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	var player: CharacterBody3D = main.get_node("Player")
	main.get_node("WorldClock").set_hour(14.0)
	var n := 0
	for spot in Veh.OLD_CARS.slice(0, 5):
		# stand 11 m down the street from the car and look along it (yaw 0 faces -Z)
		player.global_position = Vector3(spot.x - 2.5 * signf(spot.x - float(int(round(spot.x / 40.0)) * 40)), 0.2, spot.y + 6.0)
		player.yaw = 0.0
		player.pitch = -0.1
		for i in 10: await process_frame
		root.get_texture().get_image().save_png("/tmp/spot_%02d.png" % n)
		n += 1
	quit()
