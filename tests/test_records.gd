extends "res://tests/test_case.gd"
## Records research sidequests: the job data, opening hours, pay, the screen, and the case manager flow.

const RecordsJobs := preload("res://scripts/cases/records_jobs.gd")
const RecordsScreenScript := preload("res://scripts/ui/records_screen.gd")
const ManagerScript := preload("res://scripts/cases/case_manager.gd")
const GameInputScript := preload("res://scripts/input/game_input.gd")
const FakeCityScript := preload("res://tests/fake_city.gd")
const WorldClockScript := preload("res://scripts/world/world_clock.gd")
const SaveGameScript := preload("res://scripts/cases/save_game.gd")


func _make_env(hour := 10.0) -> Dictionary:
	var game_input: Node = GameInputScript.new()
	game_input.register_actions()
	var city: Node = FakeCityScript.new()
	var layer := CanvasLayer.new()
	var clock: Node = WorldClockScript.new()
	clock.hour = hour
	var manager: Node = ManagerScript.new()
	manager.input = game_input
	manager.city = city
	manager.layer = layer
	manager.clock = clock
	manager.autosave_enabled = false
	manager.load_autosave_on_ready = false
	manager.transitions_enabled = false
	var env := {"input": game_input, "city": city, "layer": layer, "clock": clock, "manager": manager}
	for key in ["input", "city", "layer", "clock", "manager"]:
		tree.root.add_child(env[key])
	clock.set_process(false)
	return env


func _free_env(env: Dictionary) -> void:
	for key in env:
		env[key].free()


## Solves the job on the open screen with the right answers and hands it in.
func _solve(screen: Control) -> void:
	for i in screen.step_count():
		screen.pick(int(screen.current_step()["answer"]))
	screen.finish()


func test_the_job_data_is_well_formed() -> void:
	check(RecordsJobs.validate(RecordsJobs.data()) == "", "records.json validates: %s" % RecordsJobs.validate(RecordsJobs.data()))
	check(RecordsJobs.jobs_for("Records").size() >= 5, "the Annex has several quick lookups")
	check(RecordsJobs.jobs_for("HallRecords").size() >= 3, "the Hall has several research jobs")
	for job in RecordsJobs.jobs_for("Records"):
		check((job["steps"] as Array).size() == 1, "%s is a one-pick lookup" % job["id"])
	for job in RecordsJobs.jobs_for("HallRecords"):
		check((job["steps"] as Array).size() >= 3, "%s is a multi-step research job" % job["id"])
		check(int(job["reward"]["money"]) > int(RecordsJobs.jobs_for("Records")[0]["reward"]["money"]), "%s pays more than a lookup" % job["id"])


func test_validation_catches_broken_jobs() -> void:
	var bad := {"sites": {"A": {"opens": 9.0, "closes": 17.0}}, "jobs": [{"id": "x", "site": "A", "title": "t", "brief": "b", "reward": {"money": 1, "reputation": 0},
			"steps": [{"question": "q", "options": ["a", "b"], "answer": 2, "found": "f"}]}]}
	check(RecordsJobs.validate(bad) != "", "an answer outside the options is rejected")
	bad["jobs"][0]["steps"][0]["answer"] = 1
	check(RecordsJobs.validate(bad) == "", "fixed, it passes")
	bad["sites"]["A"]["closes"] = 8.0
	check(RecordsJobs.validate(bad) != "", "closing before opening is rejected")


func test_opening_hours() -> void:
	check(RecordsJobs.is_open("Records", 9.0), "the Annex is open mid-morning")
	check(not RecordsJobs.is_open("Records", 7.0), "and shut before it opens")
	check(not RecordsJobs.is_open("Records", 17.0), "and shut at closing time")
	check(not RecordsJobs.is_open("HallRecords", 22.0), "the Hall is shut at night")
	check(not RecordsJobs.is_open("Nowhere", 10.0), "an unknown office is never open")
	check(RecordsJobs.hour_text(8.5) == "8:30 AM", "8:30 AM")
	check(RecordsJobs.hour_text(13.25) == "1:15 PM", "1:15 PM")
	check(RecordsJobs.hour_text(0.0) == "12:00 AM", "midnight")
	check(RecordsJobs.closed_text("Records").begins_with("Closed. Open 8:30 AM"), "the closed notice says when it opens")


func test_wrong_picks_cost_money_and_reputation() -> void:
	var job: Dictionary = RecordsJobs.jobs_for("HallRecords")[0]
	var clean := RecordsJobs.reward_for(job, 0)
	check(clean["money"] == job["reward"]["money"] and clean["reputation"] == job["reward"]["reputation"], "a clean run pays in full")
	var one := RecordsJobs.reward_for(job, 1)
	check(one["money"] == int(round(float(job["reward"]["money"]) * 0.75)), "one wrong pick takes a quarter off")
	check(one["reputation"] == 0, "and the reputation is lost")
	check(RecordsJobs.reward_for(job, 10)["money"] == int(round(float(job["reward"]["money"]) * 0.25)), "the cut stops at a quarter of the pay")
	check(RecordsJobs.minutes_for("HallRecords", 3) == 120, "three Hall picks take two hours")


func test_next_job_skips_finished_ones() -> void:
	var first: Dictionary = RecordsJobs.next_job("Records", [])
	var second: Dictionary = RecordsJobs.next_job("Records", [first["id"]])
	check(first["id"] != second["id"], "a finished job is not offered again")
	var all_ids: Array = []
	for job in RecordsJobs.jobs_for("Records"):
		all_ids.append(job["id"])
	check(RecordsJobs.next_job("Records", all_ids).is_empty(), "no jobs left means nothing is offered")


func test_the_screen_walks_through_the_steps() -> void:
	var job: Dictionary = RecordsJobs.jobs_for("HallRecords")[0]
	var screen: Control = RecordsScreenScript.new()
	screen.configure("HallRecords", job)
	tree.root.add_child(screen)
	var wrong_option := (int(screen.current_step()["answer"]) + 1) % (screen.current_step()["options"] as Array).size()
	check(not screen.pick(wrong_option), "a wrong pick is refused")
	check(not screen.pick(wrong_option), "and it is ruled out, so it cannot be picked again for free")
	_solve(screen)
	var result: Dictionary = screen.result()
	check(result["completed"] and result["wrong"] == 1 and result["picks"] == 1 + screen.step_count(), "one wrong pick, then every step right")
	check(result["money"] == RecordsJobs.reward_for(job, 1)["money"], "paid with the wrong pick counted")
	screen.free()


func test_leaving_early_earns_nothing_but_costs_time() -> void:
	var job: Dictionary = RecordsJobs.jobs_for("HallRecords")[0]
	var screen: Control = RecordsScreenScript.new()
	screen.configure("HallRecords", job)
	tree.root.add_child(screen)
	screen.pick(int(screen.current_step()["answer"]))
	var got := []
	screen.finished.connect(func(r: Dictionary): got.append(r))
	screen.finish()
	screen.finish()
	check(got.size() == 1, "the result is sent once")
	check(not got[0]["completed"] and got[0]["money"] == 0 and got[0]["minutes"] == 40, "no pay, but the pick took 40 minutes")
	screen.free()


func test_the_manager_offers_jobs_only_while_the_office_is_open() -> void:
	var env := _make_env(10.0)
	var m: Node = env["manager"]
	env["city"].site_entered.emit("Records")
	check(m.prompt_info()["verb"] == "Take a records request" and m.prompt_info()["available"], "open: a request is offered")
	env["clock"].set_hour(20.0)
	var closed: Dictionary = m.prompt_info()
	check(not closed["available"] and String(closed["detail"]).begins_with("Closed"), "at night the office is shut")
	m.open_records("Records")
	check(not m.has_overlay(), "a shut office opens no screen")
	_free_env(env)


func test_finishing_a_job_pays_advances_the_clock_and_is_saved() -> void:
	var env := _make_env(10.0)
	var m: Node = env["manager"]
	env["city"].site_entered.emit("HallRecords")
	var job: Dictionary = RecordsJobs.next_job("HallRecords", [])
	m.open_records("HallRecords")
	check(m.has_overlay(), "the records screen opens")
	_solve(m.current_screen())
	check(not m.has_overlay(), "handing it in closes the screen")
	check(m.money == int(job["reward"]["money"]) and m.reputation == int(job["reward"]["reputation"]), "the pay arrives")
	check(m.records_done == [job["id"]], "the job is marked done")
	check(is_equal_approx(env["clock"].hour, 12.0), "three picks took two hours (10:00 to 12:00)")
	check(RecordsJobs.next_job("HallRecords", m.records_done)["id"] != job["id"], "the next job is a different one")
	var snap: Dictionary = m.make_snapshot()
	check(SaveGameScript.validate(snap) == "", "the snapshot is valid")
	m.records_done = []
	m.money = 0
	m._apply_snapshot(snap)
	check(m.records_done == [job["id"]] and m.money == int(job["reward"]["money"]), "loading restores the done list")
	_free_env(env)


func test_a_save_with_bad_records_is_refused() -> void:
	var snap := {"version": 1, "saved_at": 1000, "reputation": 0, "money": 0, "case": null}
	snap["records_done"] = "annex_deed_01"
	check(SaveGameScript.validate(snap) != "", "a string instead of a list is refused")
	snap["records_done"] = [1, 2]
	check(SaveGameScript.validate(snap) != "", "non-string ids are refused")
	snap["records_done"] = ["annex_deed_01"]
	check(SaveGameScript.validate(snap) == "", "a proper list passes")
