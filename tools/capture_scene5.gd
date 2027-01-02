extends SceneTree
## Stages scene 3 (the detention office) and saves /tmp/s5_<name>.png at the staging beats.
func _director(main: Node) -> Node:
	for n in main.find_children("*", "Node", true, false):
		if n.has_method("on_beat") and n.has_method("prepare"):
			return n
	return null


func _line(d: Node, id: String, spk: String, wait: float, name: String) -> void:
	d.on_beat({"kind": "line", "id": id, "spk": spk, "text": "x"})
	await create_timer(wait).timeout
	root.get_texture().get_image().save_png("/tmp/s5_%s.png" % name)


func _init() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://story_progress.json"))
	root.size = Vector2i(960, 540)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var m: Node = main.get_node("Cases")
	m.transitions_enabled = false
	for i in 60: await process_frame
	var box = m.current_screen()
	if box != null:
		box.visible = false
	var d := _director(main)
	d.prepare("scene05")
	await create_timer(1.0).timeout
	await _line(d, "CH01_MERCER_001", "MERCER", 1.5, "a")
	await _line(d, "CH01_MERCER_002", "MERCER", 2.5, "b")
	await _line(d, "CH01_MERCER_003", "MERCER", 3.0, "c")
	await _line(d, "CH01_MERCER_005", "MERCER", 2.0, "d")
	await _line(d, "CH01_ARTHUR_034", "ARTHUR", 2.5, "e")
	await _line(d, "CH01_MERCER_007", "MERCER", 2.5, "f")
	await _line(d, "CH01_MERCER_010", "MERCER", 0.6, "g")
	await _line(d, "CH01_NARR_016", "NARR", 1.0, "h")
	await _line(d, "CH01_NARR_016", "NARR", 2.5, "i")
	d._cut(d._active_set.shot("wide"))
	await create_timer(4.0).timeout
	root.get_texture().get_image().save_png("/tmp/s5_i_gone.png")
	quit()

