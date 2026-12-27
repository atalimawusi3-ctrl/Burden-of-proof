extends SceneTree
## Stills of the hotel lobby (scene04) and Sloane's office (scene08): /tmp/set_*.png
func _init() -> void:
	const StoryData := preload("res://scripts/story/story_data.gd")
	StoryData.mark_seen("scene01")
	StoryData.mark_seen("scene02")
	root.size = Vector2i(1280, 720)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var m: Node = main.get_node("Cases")
	m.transitions_enabled = false
	for scene in ["scene04", "scene03", "scene05"]:
		m.play_scene(scene)
		for i in 60: await process_frame
		root.get_texture().get_image().save_png("/tmp/set_%s_a.png" % scene)
		var box = m.current_screen()
		for k in 3:
			box.advance(); box.advance()
			for i in 30: await process_frame
		root.get_texture().get_image().save_png("/tmp/set_%s_b.png" % scene)
		for k in 3:
			box.advance(); box.advance()
			for i in 30: await process_frame
		root.get_texture().get_image().save_png("/tmp/set_%s_c.png" % scene)
		box.skip_scene()
		for i in 30: await process_frame
	quit()
