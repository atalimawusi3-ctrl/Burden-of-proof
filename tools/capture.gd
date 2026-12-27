extends SceneTree
## Renders the main scene from several spots and saves screenshots to /tmp. Needs a display:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/capture.gd


func _initialize() -> void:
	await process_frame
	var game_input := root.get_node_or_null("GameInput")
	if game_input == null:
		game_input = load("res://scripts/input/game_input.gd").new()
		game_input.name = "GameInput"
		root.add_child(game_input)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var player: CharacterBody3D = main.get_node("Player")
	await _frames(60)
	_save("/tmp/shot_1_start.png")

	_teleport(player, Vector3(-40.0, 0.5, -12.0), PI)
	await _frames(60)
	_save("/tmp/shot_2_crime_scene_alley.png")

	_teleport(player, Vector3(0.0, 0.5, 86.0), PI)
	await _frames(60)
	_save("/tmp/shot_3_courthouse.png")

	_teleport(player, Vector3(20.0, 0.5, -20.0), 0.0)
	await _frames(60)
	_save("/tmp/shot_4_main_street.png")

	var overview := Camera3D.new()
	overview.far = 700.0
	main.add_child(overview)
	overview.look_at_from_position(Vector3(95, 85, -135), Vector3(0, 5, 30))
	overview.current = true
	await _frames(10)
	_save("/tmp/shot_5_overview.png")
	quit(0)


func _teleport(player: CharacterBody3D, position: Vector3, yaw: float) -> void:
	player.position = position
	player.velocity = Vector3.ZERO
	player.yaw = yaw
	player.rotation.y = yaw


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _save(path: String) -> void:
	var image := root.get_texture().get_image()
	image.save_png(path)
	print("saved ", path, " ", image.get_size())
