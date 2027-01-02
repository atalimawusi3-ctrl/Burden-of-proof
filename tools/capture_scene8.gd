extends SceneTree
## Plays scene 4 in the real city world and saves /tmp/s8_<name>.png.
func _director(main: Node) -> Node:
	for n in main.find_children("*", "Node", true, false):
		if n.has_method("on_beat") and n.has_method("prepare"):
			return n
	return null


func _line(d: Node, id: String, spk: String, wait: float, name: String) -> void:
	d.on_beat({"kind": "line", "id": id, "spk": spk, "text": "x"})
	await create_timer(wait).timeout
	root.get_texture().get_image().save_png("/tmp/s8_%s.png" % name)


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
	d.prepare("scene08")
	await create_timer(1.0).timeout
	await _line(d, "CH01_SLOANE_001", "SLOANE", 1.0, "a")
	await _line(d, "CH01_VOICE2_001", "VOICE2", 0.5, "a2")
	await _line(d, "CH01_VOICE2_001", "VOICE2", 8.0, "b")
	await _line(d, "CH01_SLOANE_006", "SLOANE", 8.0, "c")
	await _line(d, "CH01_SLOANE_007", "SLOANE", 1.0, "d")
	await _line(d, "CH01_SLOANE_008", "SLOANE", 3.0, "e")
	await _line(d, "CH01_SLOANE_010", "SLOANE", 2.0, "f")
	await _line(d, "CH01_SLOANE_010", "SLOANE", 5.0, "g")
	quit()

