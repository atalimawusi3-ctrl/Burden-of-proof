extends SceneTree
func _init() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://story_progress.json"))
	root.size = Vector2i(1280, 720)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var m: Node = main.get_node("Cases")
	m.transitions_enabled = false
	for i in 150: await process_frame
	root.get_texture().get_image().save_png("/tmp/cs_01.png")
	var box = m.current_screen()
	for k in 6:
		box.advance(); box.advance()
	for i in 40: await process_frame
	root.get_texture().get_image().save_png("/tmp/cs_01b.png")
	for k in 4:
		box.advance(); box.advance()
	for i in 40: await process_frame
	root.get_texture().get_image().save_png("/tmp/cs_01c.png")
	box = m.current_screen()
	box.advance(); box.advance()
	for i in 40: await process_frame
	root.get_texture().get_image().save_png("/tmp/cs_02a.png")
	box.advance(); box.advance()
	for i in 40: await process_frame
	root.get_texture().get_image().save_png("/tmp/cs_02b.png")
	quit()
