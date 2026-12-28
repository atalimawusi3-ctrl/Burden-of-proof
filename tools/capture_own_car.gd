extends SceneTree
## Gets into the lawyer's own car outside the office and drives: /tmp/own_*.png
const StoryData := preload("res://scripts/story/story_data.gd")

func _init() -> void:
	StoryData.mark_seen("scene01")
	StoryData.mark_seen("scene02")
	root.size = Vector2i(960, 600)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	main.get_node("WorldClock").set_hour(14.0)
	var player: CharacterBody3D = main.get_node("Player")
	var driving: Node = main.get_node("Driving")
	var gi: Node = root.get_node("GameInput")
	player.global_position = Vector3(-33.0, 0.2, -53.2)
	player.yaw = 0.0
	for i in 8: await process_frame
	print("prompt: ", driving.prompt_info())
	root.get_texture().get_image().save_png("/tmp/own_0_before.png")
	print("interact used: ", driving.interact())
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/own_1_in.png")
	gi.touch_move = Vector2(0.0, -1.0)
	for i in 70: await process_frame
	gi.touch_move = Vector2(0.6, -1.0)
	for i in 40: await process_frame
	root.get_texture().get_image().save_png("/tmp/own_2_moving.png")
	print("speed ", driving.car.speed, " pos ", driving.car.global_position)
	gi.touch_move = Vector2.ZERO
	driving.car.speed = 0.0
	driving.interact()
	for i in 8: await process_frame
	root.get_texture().get_image().save_png("/tmp/own_3_out.png")
	# and the empty parking spot where the car stood
	player.global_position = Vector3(-27.0, 0.2, -53.0)
	player.yaw = 0.0
	for i in 8: await process_frame
	root.get_texture().get_image().save_png("/tmp/own_4_spot.png")
	quit()
