extends SceneTree
## Plays scene 4 in the real city world and saves /tmp/lb_<name>.png.
func _director(main: Node) -> Node:
	for n in main.find_children("*", "Node", true, false):
		if n.has_method("on_beat") and n.has_method("prepare"):
			return n
	return null


func _line(d: Node, id: String, spk: String, wait: float, name: String) -> void:
	d.on_beat({"kind": "line", "id": id, "spk": spk, "text": "x"})
	await create_timer(wait).timeout
	root.get_texture().get_image().save_png("/tmp/lb_%s.png" % name)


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
	d.prepare("scene04")
	await create_timer(1.0).timeout
	await _line(d, "CH01_NARR_012", "NARR", 0.8, "a_door")
	await _line(d, "CH01_NARR_013", "NARR", 4.0, "b_crossing")
	await _line(d, "CH01_NARR_014", "NARR", 5.0, "c_arrived")
	await _line(d, "CH01_HOTEL_001", "HOTEL", 3.0, "d_clerk")
	await _line(d, "CH01_ARTHUR_026", "ARTHUR", 3.0, "e_arthur")
	await _line(d, "CH01_HOTEL_005", "HOTEL", 3.0, "f_clerk2")
	d._cut(d._active_set.shot("wide"))
	await create_timer(3.0).timeout
	root.get_texture().get_image().save_png("/tmp/lb_g_wide.png")
	quit()
