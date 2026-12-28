extends SceneTree
## Shopfront close-ups: /tmp/shop_N.png
const StoryData := preload("res://scripts/story/story_data.gd")
const VIEWS := [
	[Vector3(-8.0, 0.2, 14.0), PI / 2.0], [Vector3(-8.0, 0.2, -14.0), PI / 2.0],
	[Vector3(8.0, 0.2, 30.0), -PI / 2.0], [Vector3(-30.0, 0.2, 8.0), PI],
]

func _init() -> void:
	StoryData.mark_seen("scene01")
	StoryData.mark_seen("scene02")
	root.size = Vector2i(960, 600)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	main.get_node("WorldClock").set_hour(Engine.get_main_loop().root.get_meta("hour", 14.0))
	var player: CharacterBody3D = main.get_node("Player")
	var n := 0
	for v in VIEWS:
		player.global_position = v[0]
		player.yaw = v[1]
		player.pitch = -0.05
		for i in 8: await process_frame
		root.get_texture().get_image().save_png("/tmp/shop_%d.png" % n)
		n += 1
	quit()
