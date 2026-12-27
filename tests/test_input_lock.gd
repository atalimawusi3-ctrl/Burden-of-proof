extends "res://tests/test_case.gd"

const GameInputScript := preload("res://scripts/input/game_input.gd")


func _make_input() -> Node:
	var game_input: Node = GameInputScript.new()
	game_input.register_actions()
	return game_input


func test_locked_input_gives_no_movement() -> void:
	var game_input := _make_input()
	game_input.touch_move = Vector2(1.0, 0.0)
	game_input.locked = true
	check(game_input.get_move_vector() == Vector2.ZERO, "no movement while locked")
	game_input.locked = false
	check_near(game_input.get_move_vector().x, 1.0, "movement returns when unlocked")
	game_input.free()


func test_locked_input_gives_no_look() -> void:
	var game_input := _make_input()
	game_input.add_touch_look(Vector2(100.0, 0.0))
	game_input.locked = true
	check(game_input.get_look_delta(0.016) == Vector2.ZERO, "no look while locked")
	game_input.locked = false
	check(game_input.get_look_delta(0.016) == Vector2.ZERO, "drag made while locked is discarded, not replayed")
	game_input.free()


func test_locked_input_blocks_interact() -> void:
	var game_input := _make_input()
	var state := {"count": 0}
	game_input.interact_requested.connect(func(): state["count"] += 1)
	game_input.locked = true
	game_input.request_interact()
	check(state["count"] == 0, "interact ignored while locked")
	game_input.locked = false
	game_input.request_interact()
	check(state["count"] == 1, "interact works again once unlocked")
	game_input.free()
