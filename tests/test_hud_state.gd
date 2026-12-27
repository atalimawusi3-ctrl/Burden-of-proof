extends "res://tests/test_case.gd"
## The exploration HUD hides while input is locked (dialogue, cutscenes, books).

const HudStateScript := preload("res://scripts/ui/hud_state.gd")
const GameInputScript := preload("res://scripts/input/game_input.gd")
const MinimapScript := preload("res://scripts/ui/minimap.gd")


func test_hud_fades_out_when_locked_and_back_in() -> void:
	var game_input: Node = GameInputScript.new()
	var map: Control = MinimapScript.new()
	var state: Node = HudStateScript.new()
	state.input = game_input
	state.items = [map]
	tree.root.add_child(map)
	tree.root.add_child(state)
	check(state.hud_shown(), "the HUD shows while exploring")
	game_input.locked = true
	check(not state.hud_shown(), "the HUD hides while locked")
	for i in 30:
		state._process(0.1)
	check_near(map.modulate.a, 0.0, "the minimap has faded out during dialogue")
	map.expanded = true
	state._process(0.5)
	check(map.modulate.a > 0.0, "the expanded map stays available")
	map.expanded = false
	game_input.locked = false
	for i in 30:
		state._process(0.1)
	check_near(map.modulate.a, 1.0, "the minimap is back after the scene")
	state.free()
	map.free()
	game_input.free()
