extends "res://tests/test_case.gd"
## The Chapter One missions: which one is current, what the minimap shows, and when scenes start.

const MissionsScript := preload("res://scripts/story/story_missions.gd")
const MinimapScript := preload("res://scripts/ui/minimap.gd")
const ManagerScript := preload("res://scripts/cases/case_manager.gd")

const OPENING := ["scene01", "scene02"]


class FakeCases:
	extends Node
	signal story_scene_finished(result: Dictionary)
	signal case_finished(verdict: Dictionary)
	signal overlay_closed
	var active_site := ""
	var can_play := true
	var played: Array = []  ## every list of scene ids that play_story was given

	func can_play_story() -> bool:
		return can_play

	func play_story(ids: Array) -> void:
		played.append(ids)


func _make(seen: Array, case_file_read := true) -> Dictionary:
	var cases := FakeCases.new()
	var map: Control = MinimapScript.new()
	var missions: Node = MissionsScript.new()
	missions.cases = cases
	missions.minimap = map
	missions.read_progress = false
	missions.seen = seen
	missions.case_file_read = case_file_read
	tree.root.add_child(cases)
	tree.root.add_child(missions)
	return {"cases": cases, "map": map, "missions": missions}


func _free(env: Dictionary) -> void:
	env["missions"].free()
	env["cases"].free()
	env["map"].free()


func test_nothing_until_the_opening_is_over() -> void:
	var env := _make(["scene01"])
	var missions: Node = env["missions"]
	check(missions.current_step() == -1, "no mission before scene 2 is seen")
	check(env["map"].target_site == "" and env["map"].objective_text == "", "nothing on the map during the opening")
	env["cases"].active_site = "Detention"
	check(not missions.try_trigger(), "nothing triggers during the opening")
	_free(env)


func test_the_first_mission_waits_for_the_case_file() -> void:
	var env := _make(OPENING, false)
	var missions: Node = env["missions"]
	check(missions.current_step() == -1, "no mission until the case file is read")
	check(env["map"].objective_text == MissionsScript.READ_CASE_FILE_TEXT, "the map says to read the case file")
	check(env["map"].target_site == "", "no place is highlighted yet")
	env["cases"].active_site = "Detention"
	check(not missions.try_trigger(), "walking to the Detention Office first does nothing")
	missions.case_file_read = true
	missions.refresh()
	check(missions.current_step() == 0, "reading the case file starts the first mission")
	check(env["map"].target_site == "Detention", "the Detention Office is highlighted")
	_free(env)


func test_the_chapter_runs_in_order_from_the_seen_scenes() -> void:
	var env := _make(OPENING)
	var missions: Node = env["missions"]
	var order := {}
	for seen in [
			OPENING,
			OPENING + ["scene03"],
			OPENING + ["scene03", "scene04", "scene05"],
			OPENING + ["scene03", "scene04", "scene05", "scene06", "scene07"],
			OPENING + ["scene03", "scene04", "scene05", "scene06", "scene07", "scene08"]]:
		missions.seen = seen
		order[seen.size()] = missions.current_step()
	check(order[2] == 0 and order[3] == 1 and order[5] == 2 and order[7] == 3 and order[8] == 4, "steps advance 0,1,2,3, then done")
	missions.seen = OPENING + ["scene03", "scene04"]
	check(missions.current_step() == 1, "a half-seen mission stays current")
	_free(env)


func test_the_minimap_points_at_the_current_place() -> void:
	var env := _make(OPENING)
	var missions: Node = env["missions"]
	var map: Control = env["map"]
	check(map.target_site == "Detention", "the first highlight is the Detention Office")
	check(map.objective_text.contains("client"), "the mission line names the client")
	missions.seen = OPENING + ["scene03"]
	missions.refresh()
	check(map.target_site == "ArgentHotel", "then the Argent Hotel")
	missions.seen = OPENING + ["scene03", "scene04", "scene05", "scene06", "scene07", "scene08"]
	missions.refresh()
	check(map.target_site == "" and map.objective_text == "", "the map is clear when the chapter is done")
	_free(env)


func test_a_scene_starts_only_at_its_place() -> void:
	var env := _make(OPENING)
	var missions: Node = env["missions"]
	var cases: FakeCases = env["cases"]
	cases.active_site = "Diner"
	check(not missions.try_trigger(), "the wrong place starts nothing")
	cases.active_site = ""
	check(not missions.try_trigger(), "the open street starts nothing")
	cases.active_site = "Detention"
	cases.can_play = false
	check(not missions.try_trigger(), "nothing starts while a screen is open")
	cases.can_play = true
	check(missions.try_trigger(), "the right place starts the mission")
	check(cases.played == [["scene03"]], "it plays scene 3")
	_free(env)


func test_only_the_unseen_scenes_of_a_mission_play() -> void:
	var env := _make(OPENING + ["scene03", "scene04"])
	var cases: FakeCases = env["cases"]
	cases.active_site = "ArgentHotel"
	check(env["missions"].try_trigger(), "the hotel mission starts")
	check(cases.played == [["scene05"]], "only scene 5 is left to play")
	_free(env)


func test_the_courthouse_plays_the_two_trial_scenes() -> void:
	var env := _make(OPENING + ["scene03", "scene04", "scene05"])
	var cases: FakeCases = env["cases"]
	cases.active_site = "Courthouse"
	check(env["missions"].try_trigger(), "the courthouse mission starts")
	check(cases.played == [["scene06", "scene07"]], "scenes 6 and 7 play, scene 8 waits")
	_free(env)


func test_the_last_scene_waits_for_a_verdict() -> void:
	var env := _make(OPENING + ["scene03", "scene04", "scene05", "scene06", "scene07"])
	var missions: Node = env["missions"]
	var cases: FakeCases = env["cases"]
	cases.active_site = "Office"
	check(not missions.try_trigger(), "standing at the office is not enough")
	cases.case_finished.emit({"result": "won"})
	check(missions.try_trigger(), "the verdict starts scene 8")
	check(cases.played == [["scene08"]], "scene 8 plays")
	_free(env)


func test_a_verdict_before_the_last_mission_does_not_count() -> void:
	var env := _make(OPENING + ["scene03"])
	var missions: Node = env["missions"]
	var cases: FakeCases = env["cases"]
	cases.case_finished.emit({"result": "won"})
	missions.seen = OPENING + ["scene03", "scene04", "scene05", "scene06", "scene07"]
	check(not missions.try_trigger(), "an early verdict does not skip ahead to scene 8")
	_free(env)


func test_disabled_missions_do_nothing() -> void:
	var env := _make(OPENING)
	var missions: Node = env["missions"]
	missions.enabled = false
	missions.refresh()
	check(env["map"].target_site == "" and env["map"].objective_text == "", "nothing on the map when disabled")
	_free(env)


func test_the_case_manager_knows_when_a_story_can_start() -> void:
	var manager: Node = ManagerScript.new()
	check(manager.can_play_story(), "a story can start on an idle manager")
	manager._story_gap = true
	check(not manager.can_play_story(), "not in the pause between two chained scenes")
	manager._story_gap = false
	manager._queued_scene_id = "scene03"
	check(not manager.can_play_story(), "not while a scene is queued or playing")
	manager._queued_scene_id = ""
	manager._busy = true
	check(not manager.can_play_story(), "not during a fade")
	manager._busy = false
	manager.free()


func test_the_minimap_shows_the_mission_line() -> void:
	var map: Control = MinimapScript.new()
	tree.root.add_child(map)
	map.set_objective("Courthouse", "Go to the County Courthouse")
	check(map.target_site == "Courthouse" and map.objective_text == "Go to the County Courthouse", "site and line are set together")
	map._draw_objective_line()  # must not fail outside a draw call's tree
	map.expanded = true
	map.set_objective("", "")
	check(map.target_site == "" and map.objective_text == "", "and cleared together")
	map.queue_free()
