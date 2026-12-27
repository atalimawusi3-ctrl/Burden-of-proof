extends "res://tests/test_case.gd"

const GameInputScript := preload("res://scripts/input/game_input.gd")


func _make_input() -> Node:
	var game_input: Node = GameInputScript.new()
	game_input.register_actions()
	return game_input


func test_keyboard_forward_is_negative_y() -> void:
	var game_input := _make_input()
	Input.action_press("move_forward")
	var move: Vector2 = game_input.get_move_vector()
	Input.action_release("move_forward")
	check_near(move.x, 0.0, "no sideways movement")
	check_near(move.y, -1.0, "forward is -y")
	game_input.free()


func test_touch_overrides_keyboard() -> void:
	var game_input := _make_input()
	Input.action_press("move_forward")
	game_input.touch_move = Vector2(1.0, 0.0)
	var move: Vector2 = game_input.get_move_vector()
	Input.action_release("move_forward")
	check_near(move.x, 1.0, "touch right wins")
	check_near(move.y, 0.0, "keyboard ignored while touching")
	game_input.free()


func test_small_touch_is_ignored() -> void:
	var game_input := _make_input()
	game_input.touch_move = Vector2(0.05, 0.0)
	var move: Vector2 = game_input.get_move_vector()
	check(move == Vector2.ZERO, "touch inside the deadzone gives no movement")
	game_input.free()


func test_move_vector_never_exceeds_one() -> void:
	var game_input := _make_input()
	game_input.touch_move = Vector2(3.0, 4.0)
	var move: Vector2 = game_input.get_move_vector()
	check_near(move.length(), 1.0, "length clamped to 1")
	game_input.free()


func test_touch_look_is_consumed_once() -> void:
	var game_input := _make_input()
	game_input.add_touch_look(Vector2(100.0, 0.0))
	var first: Vector2 = game_input.get_look_delta(0.016)
	var second: Vector2 = game_input.get_look_delta(0.016)
	check_near(first.x, 100.0 * GameInputScript.TOUCH_LOOK_SENSITIVITY, "drag converted to radians")
	check(second == Vector2.ZERO, "drag not applied twice")
	game_input.free()


func test_arrow_keys_look() -> void:
	var game_input := _make_input()
	Input.action_press("look_right")
	var look: Vector2 = game_input.get_look_delta(0.5)
	Input.action_release("look_right")
	check_near(look.x, GameInputScript.KEY_LOOK_SPEED * 0.5, "arrow key look scales with time")
	game_input.free()


func test_interact_signal() -> void:
	var game_input := _make_input()
	var state := {"count": 0}
	game_input.interact_requested.connect(func(): state["count"] += 1)
	game_input.request_interact()
	check(state["count"] == 1, "request_interact emits the signal once")
	game_input.free()
