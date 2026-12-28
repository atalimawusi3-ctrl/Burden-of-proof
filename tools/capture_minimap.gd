extends SceneTree
## Renders the compact and the expanded map: /tmp/map_*.png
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
	var map: Control = main.find_child("*Minimap*", true, false)
	if map == null:
		for n in main.find_children("*", "Control", true, false):
			if n.get_script() != null and String(n.get_script().resource_path).ends_with("minimap.gd"):
				map = n
	# At the office door looking along +Z (towards the Courthouse and the north of the map).
	player.global_position = Vector3(-40.0, 0.2, -50.0)
	player.yaw = PI
	player.rotation.y = PI
	for i in 8: await process_frame
	root.get_texture().get_image().get_region(Rect2i(0, 0, 360, 300)).save_png("/tmp/map_0_north.png")
	# Turned to look west (-X).
	player.yaw = PI / 2.0
	player.rotation.y = PI / 2.0
	for i in 8: await process_frame
	root.get_texture().get_image().get_region(Rect2i(0, 0, 360, 300)).save_png("/tmp/map_1_west.png")
	map.expanded = true
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/map_2_big.png")
	quit()
