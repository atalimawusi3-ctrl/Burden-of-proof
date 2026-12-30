extends SceneTree
## Minimap with a carried errand: /tmp/errand_a.png (compact) and /tmp/errand_b.png (full map)
const StoryData := preload("res://scripts/story/story_data.gd")


func _init() -> void:
	StoryData.mark_seen("scene01")
	StoryData.mark_seen("scene02")
	root.size = Vector2i(1280, 720)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	var cases: Node = main.get_node("Cases")
	cases.transitions_enabled = false
	cases.autosave_enabled = false
	cases.errand = "errand_ticket_01"
	cases._announce_errand()
	for i in 12: await process_frame
	root.get_texture().get_image().save_png("/tmp/errand_a.png")
	var mm = null
	for n in root.find_children("*", "Control", true, false):
		if n.has_method("set_errand"):
			mm = n
	mm.expanded = true
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/errand_b.png")
	quit()
