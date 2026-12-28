extends SceneTree
## Renders a moving traffic car by day and at night, and a parked car with its lights on: /tmp/traffic_*.png
const StoryData := preload("res://scripts/story/story_data.gd")

func _init() -> void:
	StoryData.mark_seen("scene01")
	StoryData.mark_seen("scene02")
	root.size = Vector2i(960, 600)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	var traffic: Node3D = main.get_node("Traffic")
	traffic.enabled = false
	var player: CharacterBody3D = main.get_node("Player")
	var clock = main.get_node("WorldClock")
	for i in 120: traffic.step(0.1)
	var c: Dictionary = traffic.cars[0]
	var f: Vector2 = c["f"]
	var behind: Vector2 = (c["pos"] as Vector2) - f * 11.0
	player.global_position = Vector3(behind.x, 0.2, behind.y)
	player.yaw = atan2(-f.x, -f.y)
	player.pitch = -0.08
	clock.set_hour(14.0)
	traffic.step(0.0)   # refresh which cars are in range now that the player has moved
	for i in 4: await physics_frame
	for i in 6: await process_frame
	print("DBG car ", c["pos"], " f ", c["f"], " player ", player.global_position, " visible ", (c["node"] as Node3D).visible, " node ", (c["node"] as Node3D).global_position, " kids ", c["node"].get_child_count(), " holder kids ", c["node"].get_node("Holder").get_child_count())
	root.get_texture().get_image().save_png("/tmp/traffic_0_day.png")
	clock.set_hour(22.0)
	for i in 4: await physics_frame
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/traffic_1_night.png")
	var spot: Dictionary = main.get_node("City").vehicle_layout[0]
	var p: Vector3 = spot["position"]
	var nose := Vector2(sin(float(spot["yaw"])), cos(float(spot["yaw"])))
	var back := Vector2(p.x, p.z) - nose * 9.0
	player.global_position = Vector3(back.x, 0.2, back.y)
	player.yaw = atan2(-nose.x, -nose.y)
	for i in 4: await physics_frame
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/traffic_2_parked.png")
	quit()
