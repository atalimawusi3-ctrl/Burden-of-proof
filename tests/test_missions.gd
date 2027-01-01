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
	var spots_searched: Array = []
	var case_data: Dictionary = {}
	var closed := false
	var granted: Array = []

	func has_story_case(_id: String) -> bool:
		return not case_data.is_empty()

	func story_case_closed(_id: String) -> bool:
		return closed

	func take_story_case(_id: String) -> bool:
		case_data = {"seed": 1947001}
		return true

	func grant_clue(id: String) -> void:
		granted.append(id)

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


func _step_id(missions: Node) -> String:
	return String(missions.step_data().get("id", "done"))


func test_the_chapter_runs_in_order_from_the_seen_scenes() -> void:
	var env := _make(OPENING)
	var missions: Node = env["missions"]
	var cases: FakeCases = env["cases"]
	check(_step_id(missions) == "client", "the client comes first")
	missions.seen = OPENING + ["scene03"]
	check(_step_id(missions) == "hotel", "then the hotel")
	missions.seen = OPENING + ["scene03", "scene04"]
	check(_step_id(missions) == "search", "the hotel must be searched before Mercer")
	cases.spots_searched = ["s1p1"]
	check(_step_id(missions) == "search", "one spot is not enough")
	cases.spots_searched = ["s1p1", "s1p2"]
	check(_step_id(missions) == "mercer", "two spots open the Mercer scene")
	missions.seen = OPENING + ["scene03", "scene04", "scene05"]
	check(_step_id(missions) == "prepare", "then the building is searched")
	cases.spots_searched = ["s1p1", "s1p2", "s2p3"]
	check(_step_id(missions) == "trial", "then the courthouse")
	missions.seen = OPENING + ["scene03", "scene04", "scene05", "scene06", "scene07"]
	check(_step_id(missions) == "defend", "the real trial is played, not skipped")
	cases.closed = true
	check(_step_id(missions) == "verdict", "a verdict opens the last scene")
	missions.seen = OPENING + ["scene03", "scene04", "scene05", "scene06", "scene07", "scene08"]
	check(missions.current_step() == MissionsScript.STEPS.size(), "then the chapter is done")
	_free(env)


func test_the_story_case_is_filed_and_clues_granted() -> void:
	var env := _make(OPENING + ["scene03"])
	var missions: Node = env["missions"]
	var cases: FakeCases = env["cases"]
	missions.refresh()
	check(not cases.case_data.is_empty(), "the story case is filed once the client is met")
	check(cases.granted.is_empty(), "no clue before the hotel scene")
	missions.seen = OPENING + ["scene03", "scene04"]
	missions.refresh()
	check(cases.granted == ["c1"], "the envelope is granted after the hotel scene")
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
	env["cases"].closed = true
	env["cases"].spots_searched = ["s1p1", "s1p2", "s2p3"]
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
	check(not env["missions"].try_trigger(), "Mercer waits until the hotel is searched")
	cases.spots_searched = ["s1p1", "s1p2"]
	check(env["missions"].try_trigger(), "the Mercer scene starts")
	check(cases.played == [["scene05"]], "only scene 5 is left to play")
	_free(env)


func test_the_courthouse_plays_the_two_trial_scenes() -> void:
	var env := _make(OPENING + ["scene03", "scene04", "scene05"])
	var cases: FakeCases = env["cases"]
	cases.spots_searched = ["s1p1", "s1p2", "s2p3"]
	cases.active_site = "Courthouse"
	check(env["missions"].try_trigger(), "the courthouse mission starts")
	check(cases.played == [["scene06", "scene07"]], "scenes 6 and 7 play, scene 8 waits")
	_free(env)


func test_the_last_scene_waits_for_a_verdict() -> void:
	var env := _make(OPENING + ["scene03", "scene04", "scene05", "scene06", "scene07"])
	var missions: Node = env["missions"]
	var cases: FakeCases = env["cases"]
	cases.spots_searched = ["s1p1", "s1p2", "s2p3"]
	cases.active_site = "Office"
	check(not missions.try_trigger(), "standing at the office is not enough")
	cases.active_site = "Courthouse"
	check(not missions.try_trigger(), "the trial itself is not a cutscene")
	cases.closed = true
	cases.active_site = "Office"
	check(missions.try_trigger(), "the verdict starts scene 8")
	check(cases.played == [["scene08"]], "scene 8 plays")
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
