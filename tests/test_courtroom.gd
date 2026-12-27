extends "res://tests/test_case.gd"
## The 3D courtroom, the trial screen over it, and the hand-over of the camera.

const CourtroomScript := preload("res://scripts/world/courtroom.gd")
const ScreenScript := preload("res://scripts/ui/courtroom_screen.gd")
const GameDataScript := preload("res://scripts/cases/game_data.gd")
const CaseGeneratorScript := preload("res://scripts/cases/case_generator.gd")
const ManagerScript := preload("res://scripts/cases/case_manager.gd")
const GameInputScript := preload("res://scripts/input/game_input.gd")
const FakeCityScript := preload("res://tests/fake_city.gd")
const PlayerScript := preload("res://scripts/player/player.gd")


func _room() -> Node3D:
	var room: Node3D = CourtroomScript.new()
	room.position = Vector3(0, 0, 800)
	tree.root.add_child(room)
	return room


func _meshes(node: Node) -> Array:
	var out: Array = []
	for child in node.get_children():
		if child is MeshInstance3D:
			out.append(child)
		out.append_array(_meshes(child))
	return out


func test_the_room_has_its_people() -> void:
	var room := _room()
	check(room.jurors.size() == 12, "twelve jurors")
	for n in ["Judge", "Clerk", "Reporter", "Witness", "Prosecutor", "Bailiff", "DefenseLawyer"]:
		check(room.get_node_or_null(n) != null, "%s is in the room" % n)
	check(room.get_node("Spectator1") != null, "there is a gallery")
	var seats := {}
	for i in 12:
		seats[room.juror_seat_position(i)] = true
	check(seats.size() == 12, "every juror has their own seat")
	room.free()


func test_the_room_is_cheap_enough_for_a_phone() -> void:
	var room := _room()
	var meshes := _meshes(room)
	check(meshes.size() <= 60, "few meshes (%d)" % meshes.size())
	var triangles := 0
	for m in meshes:
		if m.mesh != null:
			for s in m.mesh.get_surface_count():
				var arrays: Array = m.mesh.surface_get_arrays(s)
				var idx = arrays[Mesh.ARRAY_INDEX]
				triangles += (idx.size() if idx != null else arrays[Mesh.ARRAY_VERTEX].size()) / 3
	check(triangles < 60000, "triangle budget (%d)" % triangles)
	var lights := 0
	for c in room.get_children():
		if c is OmniLight3D:
			lights += 1
			check(not c.shadow_enabled, "no shadows")
	check(lights <= 8, "few lights (%d)" % lights)
	room.free()


func test_every_shot_looks_into_the_room() -> void:
	var room := _room()
	check(room.shot_names().size() == 7, "six camera shots and the clerk close-up for the story")
	for shot in room.shot_names():
		room.cut_to(shot, 0.0)
		var p: Vector3 = room.camera.position
		check(absf(p.x) < 7.0 and absf(p.z) < 9.0 and p.y > 0.5 and p.y < 5.6, "%s camera is inside the walls" % shot)
	room.cut_to("judge", 0.0)
	var forward: Vector3 = -room.camera.transform.basis.z
	check(forward.z < -0.8, "the judge shot looks north at the bench")
	room.free()


func test_stage_events_do_not_crash_and_cut_cameras() -> void:
	var room := _room()
	for kind in ["open", "present", "objection", "admitted", "sustained", "won", "lost"]:
		room.stage_event(kind, {"witness": true})
	check(room.witness.visible, "a witness appears for testimony")
	room.stage_event("objection")
	check(room.current_shot == "prosecutor", "objections cut to the prosecutor")
	room.stage_event("sustained")
	check(room.current_shot == "judge", "rulings cut to the judge")
	room.free()


func _case() -> Dictionary:
	return CaseGeneratorScript.generate(7)


func test_the_screen_keeps_its_meters_outside_the_scroll_area() -> void:
	var screen: Control = ScreenScript.new()
	tree.root.add_child(screen)
	var data := _case()
	var ids: Array = []
	for c in data["clues"]:
		ids.append(c["id"])
	screen.setup(data, ids)
	check(not (screen is ScrollContainer), "the screen itself does not scroll")
	var header: Node = screen.get_node("Header")
	check(header.find_children("*", "ScrollContainer", true, false).is_empty(), "meters are not inside a scroll area")
	check(screen._choices.get_parent() is ScrollContainer, "only the choices scroll")
	check(screen.get_node("Panel").anchor_top > 0.3, "the panel leaves room for the 3D view")
	screen.free()


func test_the_screen_reports_what_happens_on_stage() -> void:
	var screen: Control = ScreenScript.new()
	tree.root.add_child(screen)
	var events: Array = []
	screen.staged.connect(func(kind, _d): events.append(kind))
	var data := _case()
	var ids: Array = []
	for c in data["clues"]:
		ids.append(c["id"])
	screen.setup(data, ids)
	check(events == ["open"], "the trial opens on stage")
	var flawed := ""
	for c in data["clues"]:
		if String(c["flaw"]) != "":
			flawed = c["id"]
	check(flawed != "", "the case has a flawed exhibit")
	screen._on_present(flawed)
	check(events.has("present") and events.has("objection"), "a flawed exhibit draws an objection")
	screen._on_counter(GameDataScript.correct_counter_id(screen._state.pending["objection_id"]))
	check(events.has("admitted") or events.has("sustained"), "the judge rules")
	screen.free()


func test_number_keys_pick_choices() -> void:
	var screen: Control = ScreenScript.new()
	tree.root.add_child(screen)
	var data := _case()
	var ids: Array = []
	for c in data["clues"]:
		ids.append(c["id"])
	screen.setup(data, ids)
	check(screen._buttons.size() > 0, "there are choices")
	var before: int = screen._state.presented.size()
	var key := InputEventKey.new()
	key.keycode = KEY_1
	key.pressed = true
	screen._unhandled_key_input(key)
	check(screen._state.presented.size() == before + 1, "key 1 presents the first exhibit")
	screen.free()


func test_the_manager_hands_the_camera_over_and_back() -> void:
	var game_input: Node = GameInputScript.new()
	game_input.register_actions()
	var city: Node = FakeCityScript.new()
	var layer := CanvasLayer.new()
	var room := _room()
	var player: CharacterBody3D = PlayerScript.new()
	player.input = game_input
	player.show_model = false
	var manager: Node = ManagerScript.new()
	manager.input = game_input
	manager.city = city
	manager.layer = layer
	manager.player = player
	manager.courtroom = room
	manager.autosave_enabled = false
	manager.load_autosave_on_ready = false
	manager.transitions_enabled = false
	for n in [game_input, city, layer, player, manager]:
		tree.root.add_child(n)
	manager.take_case(7)
	manager.collect_all_evidence()
	manager.enter_court()
	check(manager.has_overlay(), "the trial opens")
	check(room.current_shot != "", "the courtroom has a shot")
	check(manager._in_court, "the manager knows the trial is in the courtroom")
	check(manager.current_screen().get_parent().name == "BookOverlay", "no grey dimmer behind the trial")
	manager.close_overlay()
	check(not manager._in_court and not manager.has_overlay(), "leaving court restores the street view")
	for n in [manager, player, layer, city, game_input, room]:
		n.free()


func test_the_game_starts_looking_at_the_street_not_the_courtroom() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	var player: Node = main.get_node("Player")
	check(tree.root.get_camera_3d() == player.camera, "the player's camera is the active one at start")
	check(main.get_node("Courtroom").camera != tree.root.get_camera_3d(), "the courtroom camera is not")
	main.free()


func test_the_interact_prompt_shows_what_a_tap_would_do() -> void:
	var prompt: PanelContainer = load("res://scripts/ui/interact_prompt.gd").new()
	tree.root.add_child(prompt)
	check(not prompt.visible, "hidden until needed")
	prompt.show_prompt("Enter court", "Defend your client")
	check(prompt.visible and prompt.verb_label.text == "Enter court" and prompt.detail_label.visible, "shows verb and detail")
	prompt.show_prompt("Leave the office")
	check(not prompt.detail_label.visible, "no empty detail line")
	check(prompt.mouse_filter == Control.MOUSE_FILTER_IGNORE, "it never steals touches")
	prompt.clear()
	check(not prompt.visible, "clears")
	prompt.free()


func _alibi_state() -> Array:
	for seed_value in range(1, 60):
		var data: Dictionary = CaseGeneratorScript.generate(seed_value)
		for c in data["clues"]:
			if c["role"] == "alibi" and String(c["flaw"]) == "":
				return [load("res://scripts/cases/courtroom_state.gd").new(data), c["id"]]
	return []


func test_an_alibi_must_be_explained() -> void:
	var found: Array = _alibi_state()
	check(found.size() == 2, "some case has a clean alibi")
	var state = found[0]
	var r: Dictionary = state.present(found[1])
	check(r["event"] == "alibi_link" and state.phase == "await_link", "presenting an alibi asks what it proves")
	var before: float = state.jury
	check(state.jury == before and state.turns_left == 8, "nothing is scored until you answer")
	check(state.present("anything")["event"] == "invalid", "you cannot move on without answering")
	var done: Dictionary = state.answer_link(GameDataScript.correct_link_id())
	check(done["event"] == "admitted" and not done["link_wrong"] and state.jury > before, "the right link scores in full")


func test_a_wrong_alibi_link_is_challenged() -> void:
	var good: Array = _alibi_state()
	var state_good = good[0]
	state_good.present(good[1])
	state_good.answer_link(GameDataScript.correct_link_id())
	var bad: Array = _alibi_state()
	var state_bad = bad[0]
	state_bad.present(bad[1])
	var wrong := ""
	for o in state_bad.pending["options"]:
		if not o["correct"]:
			wrong = o["id"]
	var r: Dictionary = state_bad.answer_link(wrong)
	check(r["link_wrong"] and r["text"].contains("does not follow"), "the prosecutor explains why it fails")
	check(state_bad.jury < state_good.jury, "a wrong link earns less than the right one")
	check(state_bad.patience < state_good.patience, "and it costs the judge's patience")


func test_exhibits_say_whether_their_flaw_can_be_fixed() -> void:
	var curable := {"flaw": "foundation", "curable": true, "reason": ""}
	var stuck := {"flaw": "hearsay", "curable": false, "reason": "The cabbie cannot be found."}
	check(GameDataScript.flaw_note(curable).contains("Can be fixed"), "curable flaw")
	check(GameDataScript.flaw_note(stuck).contains("Cannot be fixed") and GameDataScript.flaw_note(stuck).contains("cabbie"), "incurable flaw with its reason")
	check(GameDataScript.flaw_note({"flaw": "", "curable": true}) == "", "no flaw, no note")
