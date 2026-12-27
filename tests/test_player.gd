extends "res://tests/test_case.gd"

const PlayerScript := preload("res://scripts/player/player.gd")
const GameInputScript := preload("res://scripts/input/game_input.gd")


func _make_input() -> Node:
	var game_input: Node = GameInputScript.new()
	game_input.register_actions()
	return game_input


func _make_player(game_input: Node) -> CharacterBody3D:
	var player: CharacterBody3D = PlayerScript.new()
	player.input = game_input
	player.show_model = false  # the character model is tested in test_player_model.gd
	tree.root.add_child(player)
	return player


func _step(player: CharacterBody3D, frames: int) -> void:
	for i in frames:
		player._physics_process(0.1)


func test_forward_moves_along_negative_z() -> void:
	var game_input := _make_input()
	var player := _make_player(game_input)
	game_input.touch_move = Vector2(0.0, -1.0)
	_step(player, 10)
	# move_and_slide advances by the physics frame time, so distances stay small here.
	check(player.global_position.z < -0.2, "player moved forward")
	check_near(player.global_position.x, 0.0, "no sideways drift")
	player.free()
	game_input.free()


func test_movement_follows_camera_yaw() -> void:
	var game_input := _make_input()
	var player := _make_player(game_input)
	player.yaw = -PI / 2.0  # camera turned right, so forward is +x
	game_input.touch_move = Vector2(0.0, -1.0)
	_step(player, 10)
	check(player.global_position.x > 0.2, "forward follows the camera direction")
	player.free()
	game_input.free()


func test_drag_right_turns_camera_right() -> void:
	var game_input := _make_input()
	var player := _make_player(game_input)
	game_input.add_touch_look(Vector2(100.0, 0.0))
	_step(player, 1)
	check(player.yaw < 0.0, "yaw decreases when dragging right")
	player.free()
	game_input.free()


func test_pitch_is_clamped() -> void:
	var game_input := _make_input()
	var player := _make_player(game_input)
	game_input.add_touch_look(Vector2(0.0, 100000.0))
	_step(player, 1)
	check(player.pitch >= PlayerScript.PITCH_MIN, "pitch not below minimum")
	game_input.add_touch_look(Vector2(0.0, -100000.0))
	_step(player, 1)
	check(player.pitch <= PlayerScript.PITCH_MAX, "pitch not above maximum")
	player.free()
	game_input.free()


func test_player_has_camera() -> void:
	var game_input := _make_input()
	var player := _make_player(game_input)
	var cameras := player.find_children("*", "Camera3D", true, false)
	check(cameras.size() == 1, "player builds exactly one camera")
	player.free()
	game_input.free()


func test_camera_spring_arm_uses_a_collision_probe() -> void:
	var game_input := _make_input()
	var player := _make_player(game_input)
	var arms := player.find_children("*", "SpringArm3D", true, false)
	check(arms.size() == 1, "player builds one spring arm")
	if arms.size() == 1:
		var arm := arms[0] as SpringArm3D
		check(arm.shape is SphereShape3D, "camera uses a sphere probe instead of a thin ray")
		check(arm.collision_mask == 1, "camera detects world collision layer 1")
		check(arm.margin >= 0.1, "camera keeps a visible gap from walls")
	player.free()
	game_input.free()


func test_holding_run_is_faster_and_a_long_run_sprints() -> void:
	var game_input := _make_input()
	var player := _make_player(game_input)
	check_near(player._ground_speed(true, 0.1), PlayerScript.SPEED, "walking speed by default")
	game_input.touch_sprint = true
	check_near(player._ground_speed(true, 0.1), PlayerScript.RUN_SPEED, "running while run is held")
	for i in 30:
		player._ground_speed(true, 0.1)
	check_near(player._ground_speed(true, 0.1), PlayerScript.SPRINT_SPEED, "sprinting after a long run")
	check_near(player._ground_speed(false, 0.1), PlayerScript.SPEED, "stopping resets to a walk")
	check_near(player._ground_speed(true, 0.1), PlayerScript.RUN_SPEED, "and the run starts over")
	player.free()
	game_input.free()


func test_jump_leaves_the_ground_only_when_requested() -> void:
	var game_input := _make_input()
	var player := _make_player(game_input)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(50.0, 1.0, 50.0)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	tree.root.add_child(floor_body)
	player.global_position = Vector3(0.0, 0.05, 0.0)
	for i in 5:
		await tree.physics_frame
	var ground_y := player.global_position.y
	await tree.physics_frame
	check_near(player.global_position.y, ground_y, "standing stays on the ground")
	game_input.request_jump()
	var peak := ground_y
	for i in 40:
		await tree.physics_frame
		peak = maxf(peak, player.global_position.y)
	check(peak > ground_y + 0.3, "a jump lifts the player (peak %.2f above %.2f)" % [peak, ground_y])
	check(player.global_position.y < ground_y + 0.1, "and the player lands again")
	player.free()
	floor_body.free()
	game_input.free()
