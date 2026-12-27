extends "res://tests/test_case.gd"
## Save files and the case manager's save/load, using a throwaway folder.

const SaveGameScript := preload("res://scripts/cases/save_game.gd")
const ManagerScript := preload("res://scripts/cases/case_manager.gd")
const GameInputScript := preload("res://scripts/input/game_input.gd")
const FakeCityScript := preload("res://tests/fake_city.gd")
const PlayerScript := preload("res://scripts/player/player.gd")
const OfficeScript := preload("res://scripts/world/law_office.gd")

const TEST_DIR := "user://test_saves"


func _fresh_dir() -> void:
	SaveGameScript.base_dir = TEST_DIR
	_wipe()


func _wipe() -> void:
	var dir := DirAccess.open(TEST_DIR)
	if dir != null:
		for f in dir.get_files():
			dir.remove(f)


func _good_snapshot() -> Dictionary:
	return {"version": 1, "saved_at": 1000, "reputation": 3, "money": 40, "case": null}


func _make_env(autosave: bool = false, load_on_ready: bool = false, with_player: bool = false, with_office: bool = false) -> Dictionary:
	var game_input: Node = GameInputScript.new()
	game_input.register_actions()
	var city: Node = FakeCityScript.new()
	var layer := CanvasLayer.new()
	var manager: Node = ManagerScript.new()
	manager.input = game_input
	manager.city = city
	manager.layer = layer
	manager.autosave_enabled = autosave
	manager.load_autosave_on_ready = load_on_ready
	manager.transitions_enabled = false
	manager.street_exit = Vector3(5.0, 0.5, -20.0)
	var env := {"input": game_input, "city": city, "layer": layer, "manager": manager}
	if with_office:
		var office: Node3D = OfficeScript.new()
		office.position = Vector3(400, 0, 400)
		var rain := GPUParticles3D.new()
		manager.office = office
		manager.rain = rain
		env["office"] = office
		env["rain"] = rain
		with_player = true
	if with_player:
		var player: CharacterBody3D = PlayerScript.new()
		player.input = game_input
		player.show_model = false
		env["player"] = player
		manager.player = player
	for key in ["input", "city", "layer", "office", "player", "rain", "manager"]:
		if env.has(key):
			tree.root.add_child(env[key])
	return env


func _free_env(env: Dictionary) -> void:
	for key in env:
		env[key].free()
	_wipe()


# ---- file layer ----------------------------------------------------------

func test_write_then_read_round_trips() -> void:
	_fresh_dir()
	check(SaveGameScript.write_slot("slot1", _good_snapshot()) == OK, "write succeeds")
	var r: Dictionary = SaveGameScript.read_slot("slot1")
	check(r["status"] == "ok", "read back as ok")
	check(int(r["data"]["money"]) == 40, "values survive the round trip")
	check(not FileAccess.file_exists(SaveGameScript.path_for("slot1") + ".tmp"), "no temp file left behind")
	_wipe()


func test_overwriting_a_slot_replaces_it() -> void:
	_fresh_dir()
	SaveGameScript.write_slot("slot1", _good_snapshot())
	var second := _good_snapshot()
	second["money"] = 99
	check(SaveGameScript.write_slot("slot1", second) == OK, "second write succeeds")
	check(int(SaveGameScript.read_slot("slot1")["data"]["money"]) == 99, "newer data wins")
	_wipe()


func test_bad_slot_names_are_refused() -> void:
	_fresh_dir()
	check(SaveGameScript.write_slot("../escape", _good_snapshot()) != OK, "path tricks refused")
	check(SaveGameScript.write_slot("a b", _good_snapshot()) != OK, "spaces refused")
	check(not SaveGameScript.slot_exists("../escape"), "bad name never exists")
	_wipe()


func test_missing_file_reads_as_empty() -> void:
	_fresh_dir()
	check(SaveGameScript.read_slot("slot2")["status"] == "empty", "no file means empty")
	_wipe()


func test_damaged_files_are_detected_not_crashed_on() -> void:
	_fresh_dir()
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var f := FileAccess.open(SaveGameScript.path_for("slot1"), FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	check(SaveGameScript.read_slot("slot1")["status"] == "damaged", "garbage is damaged")
	var wrong_version := _good_snapshot()
	wrong_version["version"] = 99
	check(SaveGameScript.validate(wrong_version) != "", "future version refused")
	var no_money := _good_snapshot()
	no_money.erase("money")
	check(SaveGameScript.validate(no_money) != "", "missing field refused")
	var bad_case := _good_snapshot()
	bad_case["case"] = {"seed": "abc", "collected": [], "fingerprint": "x"}
	check(SaveGameScript.validate(bad_case) != "", "non-numeric seed refused")
	var bad_pos := _good_snapshot()
	bad_pos["player"] = {"x": 1.0, "y": 0.0, "z": 1e30, "yaw": 0.0}
	check(SaveGameScript.validate(bad_pos) != "", "absurd position refused")
	check(SaveGameScript.validate(_good_snapshot()) == "", "a good snapshot passes")
	_wipe()


# ---- manager -------------------------------------------------------------

func test_manual_save_and_load_restores_case_progress_and_totals() -> void:
	_fresh_dir()
	var env := _make_env()
	var m: Node = env["manager"]
	m.take_case(7)
	m.collect_all_evidence()
	m.collected = m.collected.slice(0, 3)
	m.reputation = 10
	m.money = 150
	var original := JSON.stringify(m.case_data)
	var kept: Array = m.collected.duplicate()
	check(m.save_slot("slot1"), "saved")
	m.drop_case()
	m.reputation = 0
	m.money = 0
	check(m.load_slot("slot1"), "loaded")
	check(JSON.stringify(m.case_data) == original, "case rebuilt exactly from its seed")
	check(m.collected == kept, "same evidence collected")
	check(m.reputation == 10 and m.money == 150, "totals restored")
	_free_env(env)


func test_saving_with_no_case_loads_back_with_no_case() -> void:
	_fresh_dir()
	var env := _make_env()
	var m: Node = env["manager"]
	m.take_case(3)
	m.save_slot("slot2")
	m.drop_case()
	m.save_slot("slot2")
	m.take_case(4)
	m.load_slot("slot2")
	check(not m.has_case(), "slot held a no-case state")
	_free_env(env)


func test_player_position_and_facing_are_restored() -> void:
	_fresh_dir()
	var env := _make_env(false, false, true)
	var m: Node = env["manager"]
	var player: CharacterBody3D = env["player"]
	player.position = Vector3(12.5, 0.0, -30.0)
	player.yaw = 1.25
	m.save_slot("slot1")
	player.position = Vector3.ZERO
	player.yaw = 0.0
	m.load_slot("slot1")
	check(player.position.is_equal_approx(Vector3(12.5, 0.0, -30.0)), "position restored")
	check_near(player.yaw, 1.25, "facing restored")
	_free_env(env)


func test_loading_closes_open_screens_and_frees_the_player() -> void:
	_fresh_dir()
	var env := _make_env()
	var m: Node = env["manager"]
	m.save_slot("slot1")
	m.open_case_book("save")
	check(env["input"].locked, "the book locks input")
	m.load_slot("slot1")
	check(not m.has_overlay() and not env["input"].locked, "load closes the screen and unlocks input")
	_free_env(env)


func test_damaged_slot_changes_nothing() -> void:
	_fresh_dir()
	var env := _make_env()
	var m: Node = env["manager"]
	m.take_case(5)
	m.reputation = 7
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var f := FileAccess.open(SaveGameScript.path_for("slot3"), FileAccess.WRITE)
	f.store_string("garbage")
	f.close()
	check(not m.load_slot("slot3"), "load refused")
	check(m.has_case() and m.reputation == 7, "current game untouched")
	check(m.last_toast.contains("damaged"), "player is told the save is damaged")
	check(not m.load_slot("slot2"), "empty slot refused")
	check(m.last_toast.contains("empty"), "player is told the slot is empty")
	_free_env(env)


func test_changed_game_data_is_noticed_and_stale_evidence_dropped() -> void:
	_fresh_dir()
	var env := _make_env()
	var m: Node = env["manager"]
	m.take_case(7)
	m.collect_all_evidence()
	m.save_slot("slot1")
	var data: Dictionary = SaveGameScript.read_slot("slot1")["data"]
	data["case"]["fingerprint"] = "0000000000000000"
	data["case"]["collected"].append("c99")
	SaveGameScript.write_slot("slot1", data)
	m.drop_case()
	check(m.load_slot("slot1"), "still loads")
	check(not m.collected.has("c99"), "evidence that no longer exists is dropped")
	check(m.last_toast.contains("updated"), "player is told the case file changed")
	_free_env(env)


func test_autosave_happens_on_case_changes_and_not_while_loading() -> void:
	_fresh_dir()
	var env := _make_env(true)
	var m: Node = env["manager"]
	m.take_case(11)
	check(SaveGameScript.slot_exists("auto"), "taking a case autosaves")
	check(SaveGameScript.read_slot("auto")["data"]["case"]["seed"] == "11", "autosave holds the case seed")
	var before: int = m.autosave_count
	m.save_slot("slot1")
	m.load_slot("slot1")
	check(m.autosave_count == before, "loading does not trigger an autosave")
	m.collect_all_evidence()
	check(m.autosave_count == before + 1, "collecting evidence autosaves")
	_free_env(env)


func test_autosave_when_the_app_is_backgrounded() -> void:
	_fresh_dir()
	var env := _make_env(true)
	var m: Node = env["manager"]
	var before: int = m.autosave_count
	m._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(m.autosave_count == before + 1, "pausing the app autosaves")
	_free_env(env)


func test_game_continues_from_the_autosave_on_start() -> void:
	_fresh_dir()
	var first := _make_env(true)
	first["manager"].take_case(21)
	first["manager"].collect_all_evidence()
	first["manager"].reputation = 4
	first["manager"].autosave()
	var seed_before: int = first["manager"].case_data["seed"]
	for key in first:   # end the session but keep the files on disk
		first[key].free()
	var second := _make_env(true, true)   # a new session that loads the autosave when it starts
	var m: Node = second["manager"]
	check(m.has_case() and m.case_data["seed"] == seed_before, "new session resumes the saved case")
	check(m.reputation == 4 and not m.collected.is_empty(), "and its progress")
	_free_env(second)


func test_saving_and_loading_through_the_case_book() -> void:
	_fresh_dir()
	var env := _make_env()
	var m: Node = env["manager"]
	m.take_case(9)
	m.open_case_book("save")
	check(m.current_screen().current_tab() == "save", "book opens on the save pages")
	m.current_screen().save_requested.emit("slot2")
	check(SaveGameScript.slot_exists("slot2"), "Save here writes the slot")
	check(m.has_overlay() and m.current_screen().current_tab() == "save", "book stays open on the save pages")
	check(m.current_screen().visible_text().contains("Case no. 9"), "the slot now describes the saved case")
	m.drop_case()
	m.current_screen().load_requested.emit("slot2")
	check(m.has_case() and m.case_data["seed"] == 9, "Load restores the saved case")
	check(not m.has_overlay(), "loading closes the book")
	_free_env(env)


func test_the_ledger_survives_saving_and_loading() -> void:
	_fresh_dir()
	var env := _make_env()
	var m: Node = env["manager"]
	m.closed_cases = [{"seed": "5", "crime": "assault", "result": "lost"}, {"seed": "6", "crime": "burglary", "result": "won"}]
	m.save_slot("slot1")
	m.closed_cases = []
	m.load_slot("slot1")
	check(m.closed_cases.size() == 2 and m.closed_cases[1]["seed"] == "6", "ledger restored")
	_free_env(env)


func test_a_damaged_ledger_makes_the_save_unusable_not_dangerous() -> void:
	var bad := _good_snapshot()
	bad["ledger"] = [{"seed": "x", "crime": "y", "result": "won"}]
	check(SaveGameScript.validate(bad) != "", "non-numeric ledger seed refused")
	bad["ledger"] = [{"seed": "1", "crime": "y", "result": "maybe"}]
	check(SaveGameScript.validate(bad) != "", "unknown result refused")
	bad["ledger"] = "nope"
	check(SaveGameScript.validate(bad) != "", "non-list ledger refused")
	var ok := _good_snapshot()
	ok["ledger"] = [{"seed": "1", "crime": "burglary", "result": "won"}]
	check(SaveGameScript.validate(ok) == "", "a good ledger passes")
	check(SaveGameScript.validate(_good_snapshot()) == "", "saves from before the ledger still load")


func test_a_save_made_inside_the_office_brings_you_back_inside() -> void:
	_fresh_dir()
	var env := _make_env(false, false, true, true)
	var m: Node = env["manager"]
	env["city"].site_entered.emit("Office")
	env["input"].request_interact()
	check(m.inside_office, "walked in")
	m.save_slot("slot1")
	m.exit_office()
	check(not m.inside_office, "walked out")
	m.load_slot("slot1")
	check(m.inside_office, "loading puts you back in the room")
	check(not env["rain"].emitting, "and the rain is off again")
	_free_env(env)
