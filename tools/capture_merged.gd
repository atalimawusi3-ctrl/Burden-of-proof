extends SceneTree
## Street by day and rain, then inside the office: xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/capture_merged.gd
func _initialize() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var clock: Node = main.get_node("WorldClock")
	for i in 40: await process_frame
	_save("/tmp/m_1_start_day.png")
	clock.set_hour(18.8); clock.set_weather(2, true)
	for i in 40: await process_frame
	_save("/tmp/m_2_dusk_rain.png")
	var cases: Node = main.get_node("Cases")
	cases._set_interior(true)
	var player: Node3D = main.get_node("Player")
	player.position = main.get_node("LawOffice").global_position + Vector3(0, 0.5, 2.0)
	for i in 40: await process_frame
	_save("/tmp/m_3_office.png")
	quit(0)
func _save(p: String) -> void:
	root.get_texture().get_image().save_png(p); print("saved ", p)
