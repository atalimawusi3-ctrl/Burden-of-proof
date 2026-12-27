extends SceneTree
const BoxScript := preload("res://scripts/ui/dialogue_box.gd")
const StoryData := preload("res://scripts/story/story_data.gd")
func _init() -> void:
	root.size = Vector2i(1280, 720)
	var box: Control = BoxScript.new()
	root.add_child(box)
	box.setup(StoryData.load_chapter("ch01"), "scene04")
	var guard := 0
	while String(box.current.get("kind", "")) != "choice" and guard < 60:
		guard += 1
		box.advance(); box.advance()
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/dlg_choice.png")
	box.choose(0)
	for i in 3: await process_frame
	box.advance()
	for i in 90: await process_frame
	root.get_texture().get_image().save_png("/tmp/dlg_line.png")
	quit()
