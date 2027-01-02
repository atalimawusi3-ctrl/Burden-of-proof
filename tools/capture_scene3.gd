extends SceneTree
## Stages scene 3 (the detention office) and saves /tmp/s3_<name>.png at the staging beats.
func _director(main: Node) -> Node:
	for n in main.find_children("*", "Node", true, false):
		if n.has_method("on_beat") and n.has_method("prepare"):
			return n
	return null


func _line(d: Node, id: String, spk: String, wait: float, name: String) -> void:
	d.on_beat({"kind": "line", "id": id, "spk": spk, "text": "x"})
	await create_timer(wait).timeout
	root.get_texture().get_image().save_png("/tmp/s3_%s.png" % name)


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
	d.prepare("scene03")
	await create_timer(1.0).timeout
	await _line(d, "CH01_WHIT_001", "WHIT", 1.0, "a_walkin")
	await _line(d, "CH01_ARTHUR_010", "ARTHUR", 2.0, "b_stand")
	await _line(d, "CH01_ARTHUR_011", "ARTHUR", 4.5, "c_seated")
	await _line(d, "CH01_WHIT_004", "WHIT", 1.0, "d_talk")
	await _line(d, "CH01_OFFICER_001", "OFFICER", 4.0, "e_officer")
	await _line(d, "CH01_WHIT_019", "WHIT", 3.5, "f_standing")
	await _line(d, "CH01_ARTHUR_025", "ARTHUR", 3.0, "g_arthur_up")
	await _line(d, "CH01_WHIT_020", "WHIT", 3.0, "h_leaving")
	d._cut(d._detention_shot("wide"))
	await create_timer(5.0).timeout
	root.get_texture().get_image().save_png("/tmp/s3_i_gone.png")
	quit()
