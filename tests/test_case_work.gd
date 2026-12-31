extends "res://tests/test_case.gd"
## Guilty clients, trial dates, lying clients, questioning and scene spots.

const Generator := preload("res://scripts/cases/case_generator.gd")
const Validator := preload("res://scripts/cases/case_validator.gd")
const Interview := preload("res://scripts/cases/interview.gd")
const ManagerScript := preload("res://scripts/cases/case_manager.gd")
const GameInputScript := preload("res://scripts/input/game_input.gd")
const FakeCityScript := preload("res://tests/fake_city.gd")
const WorldClockScript := preload("res://scripts/world/world_clock.gd")
const SaveGameScript := preload("res://scripts/cases/save_game.gd")
const CityScript := preload("res://scripts/world/city.gd")


func _env() -> Dictionary:
	var game_input: Node = GameInputScript.new()
	game_input.register_actions()
	var city: Node = FakeCityScript.new()
	var layer := CanvasLayer.new()
	var clock: Node = WorldClockScript.new()
	var m: Node = ManagerScript.new()
	m.input = game_input
	m.city = city
	m.layer = layer
	m.clock = clock
	m.autosave_enabled = false
	m.load_autosave_on_ready = false
	m.transitions_enabled = false
	var env := {"input": game_input, "city": city, "layer": layer, "clock": clock, "manager": m}
	for key in ["input", "city", "layer", "clock", "manager"]:
		tree.root.add_child(env[key])
	clock.set_process(false)
	return env


func _free(env: Dictionary) -> void:
	for key in env:
		env[key].free()


func _seed_where(guilty: bool, weak := false) -> int:
	for s in range(1, 400):
		var c: Dictionary = Generator.generate(s)
		if bool(c["client_guilty"]) == guilty and (not guilty or bool(c["state_weak"]) == weak):
			return s
	return -1


func test_every_case_is_valid_and_a_quarter_have_guilty_clients() -> void:
	var guilty := 0
	var lies := 0
	for s in range(1, 161):
		var c: Dictionary = Generator.generate(s)
		check(not c.is_empty(), "seed %d builds" % s)
		if c.is_empty():
			continue
		if c["client_guilty"]:
			guilty += 1
			check(c["culprit"]["name"] == c["client"]["name"], "a guilty client is the culprit")
			check(not c["client_lies"], "a guilty client is not the lying innocent kind")
		if c["client_lies"]:
			lies += 1
		check(int(c["trial_days"]) >= 3 and int(c["trial_days"]) <= 5, "trial is 3 to 5 days away")
		for scene in c["scenes"]:
			check(CityScript.SITE_NAMES.has(scene["site"]), "scene %s is a real place" % scene["name"])
	check(guilty >= 20 and guilty <= 60, "about one case in four has a guilty client (%d of 160)" % guilty)
	check(lies >= 15, "some innocent clients lie (%d)" % lies)


func test_the_same_seed_gives_the_same_case() -> void:
	check(JSON.stringify(Generator.generate(31)) == JSON.stringify(Generator.generate(31)), "deterministic")


func test_the_right_tone_changes_a_witness_story() -> void:
	var c: Dictionary = Generator.generate(7)
	var w: Dictionary = {}
	for x in c["witnesses"]:
		if not x["clue_ids"].is_empty():
			w = x
	var log := {}
	var hedge := ""
	for tone in Interview.TONES:
		if tone != w["tone_best"] and tone != w["tone_worst"]:
			hedge = tone
	check(Interview.ask(c, w["id"], hedge, log, 0)["event"] == "hedge", "the middle tone gets nothing")
	var seen := 0
	for i in w["clue_ids"].size():
		var r: Dictionary = Interview.ask(c, w["id"], w["tone_best"], log, 0)
		check(r["event"] == "story" and r["clue_id"] != "", "the right tone gives a clue")
		seen += 1
	check(Interview.ask(c, w["id"], w["tone_best"], log, 0)["event"] == "nothing_more", "then there is nothing more")
	var r2: Dictionary = Interview.ask(c, w["id"], w["tone_worst"], log, 0)
	check(r2["event"] == "clam", "the wrong tone shuts them down")
	check(Interview.ask(c, w["id"], w["tone_best"], log, 0)["event"] == "closed", "no more answers that day")
	check(Interview.ask(c, w["id"], w["tone_best"], log, 1)["event"] == "nothing_more", "they talk again the next day")


func test_a_guilty_client_confesses_to_the_right_tone() -> void:
	var s := _seed_where(true)
	var c: Dictionary = Generator.generate(s)
	var log := {}
	check(not Interview.knows_guilt(c, log, []), "guilt is not known at first")
	var r: Dictionary = Interview.ask(c, "client", c["client_profile"]["tone_best"], log, 0)
	check(r["event"] == "confession" and Interview.knows_guilt(c, log, []), "the right tone gets the truth")


func test_a_lying_client_is_caught_by_the_right_tone() -> void:
	var s := -1
	for i in range(1, 300):
		if bool(Generator.generate(i)["client_lies"]):
			s = i
			break
	var c: Dictionary = Generator.generate(s)
	var log := {}
	check(not Interview.lie_caught(log), "not caught at first")
	check(Interview.ask(c, "client", c["client_profile"]["tone_best"], log, 0)["event"] == "lie", "the lie comes out")
	check(Interview.lie_caught(log), "and it is on record")


func test_the_clock_counts_days() -> void:
	var clock: Node = WorldClockScript.new()
	clock.hour = 20.0
	clock.pass_hours(6.0)
	check(clock.day == 1 and absf(clock.hour - 2.0) < 0.01, "passing midnight adds a day")
	clock.sleep_until(7.0)
	check(clock.day == 1 and absf(clock.hour - 7.0) < 0.01, "sleeping from the small hours stays the same day")
	clock.sleep_until(7.0)
	check(clock.day == 2, "sleeping late in the morning goes to the next day")
	var other: Node = WorldClockScript.new()
	other.set_state(clock.get_state())
	check(other.day == 2, "the day is saved")
	clock.free()
	other.free()


func test_searching_spots_finds_exhibits_and_costs_time() -> void:
	var env := _env()
	var m: Node = env["manager"]
	m.take_case(7)
	var found := 0
	var slow_hours := 0.0
	for scene in m.case_data["scenes"]:
		for spot in scene["spots"]:
			var before: float = env["clock"].hour
			var r: Dictionary = m.search_spot(scene["id"], spot["id"])
			if r["found"]:
				found += 1
			if float(spot["cost"]) > 0.0:
				slow_hours += float(spot["cost"])
			check(m.search_spot(scene["id"], spot["id"])["found"] == false, "a spot gives up its find only once")
	var expected := 0
	for clue in m.case_data["clues"]:
		if String(clue["found_at"]).begins_with("s"):
			expected += 1
	check(found == expected, "every exhibit at the scenes is found (%d of %d)" % [found, expected])
	check(env["clock"].day * 24.0 + env["clock"].hour >= 8.0 + slow_hours - 0.01, "slow spots cost hours")
	_free(env)


func test_the_prompt_offers_the_scene_at_its_place() -> void:
	var env := _env()
	var m: Node = env["manager"]
	m.take_case(7)
	var site: String = m.case_data["scenes"][0]["site"]
	m.active_site = site
	check(m.prompt_info().get("verb", "") == "Search the scene", "the scene can be searched where it is")
	m.open_scene_search(m.case_data["scenes"][0]["id"])
	check(m.has_overlay(), "the search screen opens")
	m.close_overlay()
	_free(env)


func test_a_late_trial_starts_with_a_weaker_jury() -> void:
	var env := _env()
	var m: Node = env["manager"]
	m.take_case(7)
	m.collect_all_evidence()
	m.interviews["client"] = {"revealed": [], "clam_day": -1, "tells": false, "confessed": false, "lie_caught": true}
	var on_time: float = m.trial_setup("innocent")["case"]["trial"]["start_jury"]
	env["clock"].day = m.trial_day + 2
	var late: float = m.trial_setup("innocent")["case"]["trial"]["start_jury"]
	check(late == on_time - 12.0, "two days late costs 12 points")
	check(m.trial_text().contains("overdue by 2 days"), "the docket says so")
	env["clock"].day = m.trial_day + 9
	check(m.trial_setup("innocent")["case"]["trial"]["start_jury"] == on_time - 18.0, "the penalty has a cap")
	_free(env)


func test_an_undiscovered_client_secret_costs_the_jury() -> void:
	var s := -1
	for i in range(1, 300):
		if bool(Generator.generate(i)["client_lies"]):
			s = i
			break
	var env := _env()
	var m: Node = env["manager"]
	m.take_case(s)
	m.collect_all_evidence()
	var hidden: float = m.trial_setup("innocent")["case"]["trial"]["start_jury"]
	m.ask_person("client", m.case_data["client_profile"]["tone_best"])
	var known: float = m.trial_setup("innocent")["case"]["trial"]["start_jury"]
	check(known == hidden + 10.0, "catching the lie first avoids the ambush")
	_free(env)


func test_pleading_down_closes_the_case_honestly() -> void:
	var env := _env()
	var m: Node = env["manager"]
	m.take_case(_seed_where(true))
	for clue in m.case_data["clues"]:
		if clue["role"] == "herring":
			m.collected = [clue["id"]]
	m.enter_court()
	check(not m.has_overlay(), "walking into court before knowing the truth is refused")
	m.ask_person("client", m.case_data["client_profile"]["tone_best"])
	m.enter_court()
	check(m.has_overlay() and m.current_screen().has_signal("chosen"), "the four options appear")
	m.resolve_guilty("plead")
	check(not m.has_case() and m.closed_cases[-1]["result"] == "plea", "the plea is in the ledger")
	check(m.integrity == 1 and m.money == 70 and m.reputation == 3, "an honest outcome pays a little")
	_free(env)


func test_withdrawing_costs_the_fee_but_not_the_conscience() -> void:
	var env := _env()
	var m: Node = env["manager"]
	m.take_case(_seed_where(true))
	m.collect_all_evidence()
	m.ask_person("client", m.case_data["client_profile"]["tone_best"])
	m.resolve_guilty("withdraw")
	check(m.closed_cases[-1]["result"] == "withdrawn" and m.integrity == 1 and m.money == 0, "withdrawn")
	_free(env)


func test_defending_the_facts_wins_only_against_a_weak_state_case() -> void:
	for weak in [true, false]:
		var c: Dictionary = Generator.generate(_seed_where(true, weak))
		var r: Dictionary = Validator.perfect_play(c, "facts")
		check(bool(r["won"]) == weak, "facts defence wins exactly when the state is weak (%s)" % weak)


func test_tricks_win_the_trial_but_cost_integrity() -> void:
	var c: Dictionary = Generator.generate(_seed_where(true, false))
	var r: Dictionary = Validator.perfect_play(c, "tricks")
	check(r["won"], "the gamble can win")
	var env := _env()
	var m: Node = env["manager"]
	m.take_case(_seed_where(true, false))
	m.collect_all_evidence()
	m.ask_person("client", m.case_data["client_profile"]["tone_best"])
	m.resolve_guilty("tricks")
	check(m.has_overlay(), "the trial opens")
	var court: Control = m.current_screen()
	check(court._state.mode == "tricks", "in tricks mode")
	for clue in m.case_data["clues"]:
		if clue["role"] == "key" and clue["flaw"] == "":
			check(court._state.present(clue["id"])["event"] == "invalid", "the state's clean evidence is not yours to use")
	_free(env)


func test_the_new_state_survives_a_save() -> void:
	var env := _env()
	var m: Node = env["manager"]
	m.take_case(7)
	var scene: Dictionary = m.case_data["scenes"][0]
	m.search_spot(scene["id"], scene["spots"][0]["id"])
	var witness: Dictionary = m.case_data["witnesses"][0]
	m.ask_person(witness["id"], witness["tone_worst"])
	m.integrity = 3
	var snap: Dictionary = m.make_snapshot()
	check(SaveGameScript.validate(JSON.parse_string(JSON.stringify(snap))) == "", "the snapshot validates")
	var day: int = m.trial_day
	m.drop_case()
	m.integrity = 0
	m._apply_snapshot(JSON.parse_string(JSON.stringify(snap)))
	check(m.trial_day == day and m.spots_searched.size() == 1 and m.integrity == 3, "trial day, spots and integrity restored")
	check(Interview.is_clammed(m.interviews, witness["id"], 0), "the witness is still angry")
	_free(env)
