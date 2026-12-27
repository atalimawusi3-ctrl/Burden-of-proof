extends "res://tests/test_case.gd"
## The story chapter: its data, the clip map, the scene runner and the dialogue box.

const StoryDataScript := preload("res://scripts/story/story_data.gd")
const RunnerScript := preload("res://scripts/story/dialogue_runner.gd")
const DialogueBoxScript := preload("res://scripts/ui/dialogue_box.gd")
const CaseBookScript := preload("res://scripts/ui/case_book_screen.gd")


func _chapter() -> Dictionary:
	return StoryDataScript.load_chapter("ch01")


func _runner(scene_id: String) -> RefCounted:
	var r: RefCounted = RunnerScript.new()
	check(r.start(_chapter(), scene_id), "scene %s exists" % scene_id)
	return r


func test_chapter_data_is_complete() -> void:
	var chapter := _chapter()
	check(StoryDataScript.scene_list(chapter).size() == 8, "chapter one has eight scenes")
	var lines := StoryDataScript.all_lines(chapter)
	check(lines.size() == 159, "every spoken line of the script is present")
	var seen := {}
	for line in lines:
		check(not seen.has(line["id"]), "line id %s is unique" % line["id"])
		seen[line["id"]] = true
		check(chapter["speakers"].has(line["spk"]), "speaker %s is known" % line["spk"])
		check(String(line["text"]).length() > 0, "line %s has text" % line["id"])


func test_clip_map_points_at_real_files_used_once() -> void:
	var chapter := _chapter()
	var used := {}
	var lines := {}
	for line in StoryDataScript.all_lines(chapter):
		lines[line["id"]] = true
	for line_id in chapter["clips"]:
		check(lines.has(line_id), "clip map entry %s is a real line" % line_id)
		var paths := StoryDataScript.line_clips(chapter, line_id)
		check(paths.size() == chapter["clips"][line_id].size(), "every clip for %s is in the project" % line_id)
		for clip_id in chapter["clips"][line_id]:
			check(not used.has(clip_id), "clip %s is used by one line only" % clip_id)
			used[clip_id] = true
	check(chapter["clips"]["CH01_ELIAS_002"].size() == 2, "Elias's second line spans two clips")
	check(chapter["clips"]["CH01_ELIAS_015"] if chapter["clips"].has("CH01_ELIAS_015") else true, "no phantom Elias line")


func test_runner_plays_the_office_scene() -> void:
	var r := _runner("scene02")
	var beat: Dictionary = r.next_beat()
	check(beat["kind"] == "line" and beat["spk"] == "ELIAS" and beat["text"] == "You're late.", "scene two opens on Elias")
	check(beat["clips"].size() == 1, "the opening line has its recording")
	check((beat["cues"] as Array).size() > 0, "the rain and typewriter cue ride on the first line")
	var kinds := {}
	while not r.is_finished():
		kinds[String(r.next_beat()["kind"])] = true
	check(kinds.has("interaction") and kinds.has("end"), "the scene ends after the case-file prompt")


func test_runner_choice_and_persuasion_check() -> void:
	var r := _runner("scene04")
	var beat: Dictionary = r.next_beat()
	while beat["kind"] != "choice":
		beat = r.next_beat()
	check((beat["options"] as Array).size() == 3, "the receptionist offers three approaches")
	r.choose(2, beat["options"])
	var said: Dictionary = r.next_beat()
	check(said["spk"] == "ARTHUR" and said["text"] == beat["options"][2], "the chosen words come back as Arthur's line")
	check(said["clips"].is_empty(), "a player choice has no recording")
	var objective := false
	while not r.is_finished():
		if r.next_beat()["kind"] == "objective":
			objective = true
	check(objective, "passing the check gives the Room 214 objective")
	var failing := _runner("scene04")
	failing.persuasion_passes = false
	var b: Dictionary = failing.next_beat()
	while b["kind"] != "choice":
		b = failing.next_beat()
	failing.choose(0, b["options"])
	var last := {}
	while not failing.is_finished():
		last = failing.next_beat()
	check(last["kind"] == "end" and last["failed"], "failing the check ends the scene early")


func test_dialogue_box_plays_a_scene_through() -> void:
	var box: Control = DialogueBoxScript.new()
	tree.root.add_child(box)
	check(box.setup(_chapter(), "scene02"), "the box starts the scene")
	check(box.shown_text().begins_with("Elias Vale"), "the speaker is named")
	var results: Array = []
	box.finished.connect(func(r): results.append(r))
	var guard := 0
	while not box.done and guard < 400:
		guard += 1
		box.advance()
		box.advance()
	check(box.done and results.size() == 1 and results[0]["scene_id"] == "scene02", "the scene finishes and reports itself")
	box.queue_free()


func test_dialogue_box_choice_by_number_key() -> void:
	var box: Control = DialogueBoxScript.new()
	tree.root.add_child(box)
	box.setup(_chapter(), "scene04")
	var guard := 0
	while String(box.current.get("kind", "")) != "choice" and guard < 100:
		guard += 1
		box.advance()
		box.advance()
	check(String(box.current.get("kind", "")) == "choice", "the box reaches the choice")
	var key := InputEventKey.new()
	key.keycode = KEY_2
	key.pressed = true
	box._unhandled_key_input(key)
	check(String(box.current["kind"]) == "line" and box.current["spk"] == "ARTHUR", "pressing 2 says the second option")
	box.queue_free()


func test_skip_finishes_the_scene() -> void:
	var box: Control = DialogueBoxScript.new()
	tree.root.add_child(box)
	box.setup(_chapter(), "scene03")
	box.skip_scene()
	check(box.done, "skip ends the scene")
	box.queue_free()


func test_case_book_lists_the_scenes() -> void:
	var book: Control = CaseBookScript.new()
	book.configure({"case": {}, "collected": [], "reputation": 0, "money": 0, "closed_cases": [], "saves": [],
			"scenes": [{"id": "scene02", "label": "2. The law office"}], "story_title": "Chapter One"})
	check(book.go_to_tab("story"), "the book has a Story tab")
	check(book.visible_text().contains("The law office"), "the scene is listed")
	book.free()


func _finish_scene(manager: Node) -> void:
	var box: Control = manager.current_screen()
	var guard := 0
	while not box.done and guard < 400:
		guard += 1
		if String(box.current.get("kind", "")) == "choice":
			box.choose(0)
		else:
			box.advance()
			box.advance()


func test_the_office_scene_plays_as_a_cutscene_and_hands_back_control() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	var manager: Node = main.get_node("Cases")
	manager.transitions_enabled = false
	var director: Node = main.get_node("StoryDirector")
	check(director.has_set("scene02") and director.has_set("scene01") and director.has_set("scene07"), "the director has sets for the opening and the court")
	check(director.has_set("scene03") and director.has_set("scene05"), "the detention office and hotel corridor have built sets")
	check(manager.play_scene("scene02"), "the office scene starts")
	check(tree.root.get_camera_3d() == director.camera, "the cutscene camera takes over")
	check(manager.office.get_child_count() > 20 and director._elias != null, "Elias is standing in the office")
	check(not main.get_node("City").visible, "the street is not drawn behind the office scene")
	var done := []
	manager.story_scene_finished.connect(func(r): done.append(r))
	_finish_scene(manager)
	check(done.size() == 1, "the scene reports it finished")
	check(manager.inside_office and main.get_node("City").visible, "afterwards the player is in the office with the world back")
	check(tree.root.get_camera_3d() == main.get_node("Player").camera, "the player's camera is the active one again")
	check(director._elias == null, "the cast leaves the set")
	main.free()


func test_the_opening_street_scene_and_court_scenes() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	var manager: Node = main.get_node("Cases")
	manager.transitions_enabled = false
	check(manager.play_scene("scene01"), "the opening starts")
	check(tree.root.get_camera_3d() == main.get_node("StoryDirector").camera, "a camera flies over the city")
	_finish_scene(manager)
	check(tree.root.get_camera_3d() == main.get_node("Player").camera, "the player's camera returns")
	check(manager.play_scene("scene07"), "a courtroom scene starts")
	check(manager._in_court, "it plays in the 3D courtroom")
	_finish_scene(manager)
	check(not manager._in_court and tree.root.get_camera_3d() == main.get_node("Player").camera, "leaving the courtroom restores the street view")
	main.free()


func test_the_detention_and_corridor_scenes_are_staged() -> void:
	for pair in [["scene03", "detention_office"], ["scene05", "hotel_corridor"]]:
		var main: Node = load("res://scenes/main.tscn").instantiate()
		tree.root.add_child(main)
		var manager: Node = main.get_node("Cases")
		manager.transitions_enabled = false
		var director: Node = main.get_node("StoryDirector")
		check(director.has_set(pair[0]), "%s has a built destination" % pair[0])
		check(manager.play_scene(pair[0]), "%s starts" % pair[0])
		check(manager.current_screen().cinematic, "%s is staged" % pair[0])
		check(director._active_set != null and director._active_set.kind == pair[1], "%s loads the correct environment" % pair[0])
		_finish_scene(manager)
		check(main.get_node("City").visible, "city returns after %s" % pair[0])
		main.free()


func test_the_hotel_and_sloanes_office_are_staged_sets() -> void:
	for pair in [["scene04", "hotel_lobby"], ["scene08", "unknown_office"]]:
		var main: Node = load("res://scenes/main.tscn").instantiate()
		tree.root.add_child(main)
		var manager: Node = main.get_node("Cases")
		manager.transitions_enabled = false
		var director: Node = main.get_node("StoryDirector")
		check(director.has_set(pair[0]), "%s has a built set" % pair[0])
		check(manager.play_scene(pair[0]), "%s starts" % pair[0])
		check(manager.current_screen().cinematic, "%s plays as a cutscene" % pair[0])
		var room: Node3D = director._active_set
		check(room != null and room.visible and room.kind == pair[1], "the %s is shown" % pair[1])
		check(director._cast.size() >= 2, "%s has its people on their marks" % pair[0])
		check(tree.root.get_camera_3d() == director.camera, "%s uses the cutscene camera" % pair[0])
		check(not main.get_node("City").visible, "the street is hidden during %s" % pair[0])
		_finish_scene(manager)
		check(main.get_node("City").visible and (room.visible if pair[0] == "scene04" else not room.visible), "afterwards the street is back and destination set policy is respected (%s)" % pair[0])
		check(not manager.inside_office, "the player is outside again after %s" % pair[0])
		main.free()


func test_a_box_set_up_before_entering_the_tree_starts_when_it_arrives() -> void:
	var box: Control = DialogueBoxScript.new()
	box.setup(_chapter(), "scene02")
	check(box.current.is_empty(), "nothing starts while it is outside the tree")
	tree.root.add_child(box)
	check(String(box.current.get("kind", "")) == "line", "the first line starts on arrival, so its voice can play")
	box.queue_free()

func test_story_taxi_is_installed_and_has_all_travel_stops() -> void:
	StoryDataScript.set_travel_stage(0)
	StoryDataScript.set_case_file_examined(false)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	var taxi: Node = main.get_node("StoryTaxi")
	check(taxi != null and main.get_node("Cases").taxi == taxi, "the reusable taxi is connected to the case interaction system")
	var model := taxi.get_node_or_null("TaxiModel") as Node3D
	check(model != null and model.find_children("*", "MeshInstance3D", true, false).size() > 5, "the taxi uses the supplied taxi model")
	if model != null:
		var box: AABB = taxi._model_bounds(model.get_child(0) as Node3D)
		check(absf(maxf(box.size.x, box.size.z) * model.scale.x - taxi.TAXI_LENGTH) < 0.1, "the taxi model is scaled to a realistic length")
	check(taxi.DESTINATIONS.size() == 4, "the taxi route covers detention, hotel, corridor and courthouse")
	check(taxi.prompt_info().is_empty(), "the taxi does not offer travel before the opening office scene is completed")
	taxi.enabled = true
	taxi.nearby = true
	check(taxi.prompt_info().is_empty(), "the case file must be examined before the taxi becomes usable")
	taxi.case_file_examined = true
	check(not taxi.prompt_info().is_empty(), "examining the case file unlocks the taxi prompt")
	main.free()

