extends SceneTree
## Plays scene 2 in the real game and saves a picture at each staging beat: /tmp/st_NN.png
func _director(main: Node) -> Node:
	for n in main.find_children("*", "Node", true, false):
		if n.has_method("on_beat") and n.has_method("prepare"):
			return n
	return null


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("/tmp/st_%s.png" % name)
	print("saved ", name)


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _init() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://story_progress.json"))
	root.size = Vector2i(960, 540)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var m: Node = main.get_node("Cases")
	m.transitions_enabled = false
	for i in 150: await process_frame
	var d := _director(main)
	var guard := 0
	while d._scene != "scene02" and guard < 60:
		var box = m.current_screen()
		if box != null and box.has_method("advance"):
			box.advance(); box.advance()
		for i in 12: await process_frame
		guard += 1
	print("scene ", d._scene, " after ", guard)
	await _wait(1.0)
	_shot("00_start")
	var plan := {"CH01_ELIAS_001": 3.0, "CH01_ELIAS_002": 6.0, "CH01_ARTHUR_002": 7.0, "CH01_ELIAS_003": 1.5,
			"CH01_ELIAS_012": 6.0, "CH01_ELIAS_013": 2.0, "CH01_ARTHUR_009": 5.0}
	var n := 1
	var seen := 0
	guard = 0
	while guard < 80:
		var box = m.current_screen()
		if box == null or not box.has_method("advance"):
			break
		var id := ""
		if box.get("_beat") != null:
			id = String((box.get("_beat") as Dictionary).get("id", ""))
		box.advance(); box.advance()
		for i in 6: await process_frame
		var runner_id := String(d.get("_last_line")) if d.get("_last_line") != null else ""
		if runner_id != "" and plan.has(runner_id):
			await _wait(float(plan[runner_id]))
			_shot("%02d_%s" % [n, runner_id])
			n += 1
			if runner_id == "CH01_ELIAS_003":
				var old: Dictionary = d._shot
				d._shot = {}
				var o: Node3D = d.office
				d.camera.fov = 55.0
				d.camera.look_at_from_position(o.to_global(Vector3(3.4, 1.0, -1.3)), o.to_global(Vector3(0.0, 0.7, -1.3)))
				await _wait(0.6)
				_shot("side_seated")
				d.camera.look_at_from_position(o.to_global(Vector3(3.2, 1.2, 1.4)), o.to_global(Vector3(0.0, 0.7, -1.3)))
				await _wait(0.6)
				_shot("front_seated")
				d._shot = old
		guard += 1
		if d._scene != "scene02":
			break
	quit()
