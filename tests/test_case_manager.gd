extends "res://tests/test_case.gd"
## The case manager in a small world: a stand-in city, the real office interior, a player,
## rain and atmosphere. Fades are switched off except in the one test that checks them.

const ManagerScript := preload("res://scripts/cases/case_manager.gd")
const GameInputScript := preload("res://scripts/input/game_input.gd")
const FakeCityScript := preload("res://tests/fake_city.gd")
const OfficeScript := preload("res://scripts/world/law_office.gd")
const PlayerScript := preload("res://scripts/player/player.gd")
const AtmosphereScript := preload("res://scripts/world/atmosphere.gd")
const GameDataScript := preload("res://scripts/cases/game_data.gd")

const STREET_EXIT := Vector3(5.0, 0.5, -20.0)


func _make_env(with_office := true) -> Dictionary:
	var game_input: Node = GameInputScript.new()
	game_input.register_actions()
	var city: Node = FakeCityScript.new()
	var layer := CanvasLayer.new()
	var manager: Node = ManagerScript.new()
	manager.input = game_input
	manager.city = city
	manager.layer = layer
	manager.autosave_enabled = false
	manager.load_autosave_on_ready = false
	manager.transitions_enabled = false
	manager.street_exit = STREET_EXIT
	var env := {"input": game_input, "city": city, "layer": layer, "manager": manager}
	if with_office:
		var office: Node3D = OfficeScript.new()
		office.position = Vector3(400, 0, 400)
		var player: CharacterBody3D = PlayerScript.new()
		player.input = game_input
		player.show_model = false
		player.position = Vector3(0, 0.5, 0)
		var rain := GPUParticles3D.new()
		var atmosphere: Node = AtmosphereScript.new()
		manager.office = office
		manager.player = player
		manager.rain = rain
		manager.atmosphere = atmosphere
		env["office"] = office
		env["player"] = player
		env["rain"] = rain
		env["atmosphere"] = atmosphere
	for key in ["input", "city", "layer", "office", "player", "rain", "atmosphere", "manager"]:
		if env.has(key):
			tree.root.add_child(env[key])
	return env


func _free_env(env: Dictionary) -> void:
	for key in env:
		env[key].free()


func _esc_event() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	return event


func _skip_cooldown(manager: Node) -> void:
	manager._closed_at_msec = -10000


func _go_inside(env: Dictionary) -> void:
	env["city"].site_entered.emit("Office")
	env["input"].request_interact()
	_skip_cooldown(env["manager"])


func _at(env: Dictionary, hotspot_id: String) -> void:
	env["office"].hotspot_entered.emit(hotspot_id)


# ---- walking in and out --------------------------------------------------

func test_the_office_door_takes_you_inside_and_back_out() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	env["city"].site_entered.emit("Office")
	check(m.hint_text().contains("enter the law office"), "street hint")
	env["input"].request_interact()
	check(m.inside_office, "walked in")
	check(env["player"].position.distance_to(env["office"].position) < 8.0, "player is now in the room")
	check(not env["rain"].emitting, "no rain indoors")
	check(not env["atmosphere"].environment.fog_enabled and not env["atmosphere"].light.visible, "indoor lighting: no fog, no moon")
	_skip_cooldown(m)
	_at(env, "door")
	check(m.hint_text().contains("leave the office"), "door hint")
	env["input"].request_interact()
	check(not m.inside_office, "walked out")
	check(env["player"].position.is_equal_approx(STREET_EXIT), "back on the street at the exit point")
	check(env["rain"].emitting and env["atmosphere"].environment.fog_enabled and env["atmosphere"].light.visible, "weather is back")
	_free_env(env)


func test_interacting_inside_the_office_away_from_everything_does_nothing() -> void:
	var env := _make_env()
	_go_inside(env)
	env["input"].request_interact()
	check(env["manager"].inside_office and not env["manager"].has_overlay(), "nothing happens in the middle of the room")
	_free_env(env)


func test_interact_at_other_sites_does_nothing() -> void:
	var env := _make_env()
	env["city"].site_entered.emit("CrimeScene")
	env["input"].request_interact()
	check(not env["manager"].inside_office and not env["manager"].has_overlay(), "the crime scene has no case features")
	_free_env(env)


func test_hint_follows_where_you_are() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	check(m.hint_text() == "", "no hint on an empty street")
	env["city"].site_entered.emit("Courthouse")
	check(m.hint_text().contains("court"), "courthouse hint")
	env["city"].site_exited.emit("Courthouse")
	_go_inside(env)
	check(m.hint_text() == "", "no hint in the middle of the room")
	_at(env, "desk")
	check(m.hint_text().contains("case book"), "desk hint")
	_at(env, "shelf")
	check(m.hint_text().contains("law book"), "shelf hint")
	env["office"].hotspot_exited.emit("shelf")
	check(m.hint_text() == "", "hint clears when you step away")
	_free_env(env)


func test_without_an_interior_the_office_site_opens_the_case_book_directly() -> void:
	var env := _make_env(false)
	env["city"].site_entered.emit("Office")
	env["input"].request_interact()
	check(env["manager"].has_overlay() and env["manager"].current_screen().has_method("configure"), "fallback opens the case book")
	_free_env(env)


func test_the_fade_blocks_input_then_finishes_the_walk() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	m.transitions_enabled = true
	env["city"].site_entered.emit("Office")
	env["input"].request_interact()
	check(env["input"].locked and not m.inside_office, "during the fade the player is held and still outside")
	check(m.hint_text() == "", "no hint during the fade")
	await tree.create_timer(0.8).timeout
	check(m.inside_office, "inside once the fade has run")
	check(not env["input"].locked, "player is released")
	_free_env(env)


# ---- the two books -------------------------------------------------------

func test_the_desk_opens_the_case_book_and_it_leaves_the_desk() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	_go_inside(env)
	_at(env, "desk")
	env["input"].request_interact()
	check(m.has_overlay() and env["input"].locked, "case book is open and the player is held")
	check(m.current_screen().visible_text().contains("DOCKET"), "it opens at the docket")
	check(not (env["office"].get_node("CaseBook") as Node3D).visible, "the book is in your hands, not on the desk")
	m._unhandled_key_input(_esc_event())
	check(not m.has_overlay() and not env["input"].locked, "Esc closes it")
	check((env["office"].get_node("CaseBook") as Node3D).visible, "book is back on the desk")
	_free_env(env)


func test_the_shelf_gives_you_the_law_book() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	_go_inside(env)
	_at(env, "shelf")
	env["input"].request_interact()
	check(m.has_overlay() and m.current_screen().visible_text().contains("THE LAW BOOK"), "law book opens")
	check(not (env["office"].get_node("LawBook") as Node3D).visible, "it is off the shelf while you read")
	check((env["office"].get_node("CaseBook") as Node3D).visible, "the case book stays on the desk")
	m.close_overlay()
	check((env["office"].get_node("LawBook") as Node3D).visible, "put back on the shelf")
	_free_env(env)


func test_taking_a_case_from_the_docket_keeps_the_book_open_on_the_docket() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	_go_inside(env)
	_at(env, "desk")
	env["input"].request_interact()
	m.current_screen().take_case_requested.emit(7)
	check(m.has_case() and m.case_data["seed"] == 7, "case taken")
	check(m.has_overlay() and m.current_screen().current_tab() == "docket", "book is still open at the docket")
	check(m.current_screen().visible_text().contains("Case number 7"), "docket now shows the case")
	check(not (env["office"].get_node("CaseBook") as Node3D).visible, "the book stays in your hands across the refresh")
	_free_env(env)


func test_questioning_from_the_book_adds_exhibits() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	m.take_case(7)
	m.open_case_book("witnesses")
	var witness: Dictionary = {}
	for w in m.case_data["witnesses"]:
		if not w["clue_ids"].is_empty():
			witness = w
	m.current_screen().question_requested.emit(witness["id"])
	check(m.has_overlay(), "the interview opens")
	var r: Dictionary = m.ask_person(witness["id"], witness["tone_best"])
	check(r["event"] == "story" and m.collected.has(witness["clue_ids"][0]), "the right tone changes the story and adds the exhibit")
	_free_env(env)


func test_dropping_a_case_from_the_book() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	m.take_case(7)
	m.open_case_book()
	m.current_screen().drop_case_requested.emit()
	check(not m.has_case(), "case dropped")
	check(m.current_screen().visible_text().contains("No case is open"), "docket reflects it")
	_free_env(env)


func test_same_seed_gives_the_same_case_again() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	m.take_case(123)
	var first := JSON.stringify(m.case_data)
	m.drop_case()
	m.take_case(123)
	check(JSON.stringify(m.case_data) == first, "replayable")
	check(m.collected.is_empty(), "evidence starts empty")
	_free_env(env)


func test_a_tap_that_closes_a_book_does_not_reopen_it() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	_go_inside(env)
	_at(env, "desk")
	env["input"].request_interact()
	m.close_overlay()
	env["input"].request_interact()
	check(not m.has_overlay(), "immediate second tap is ignored")
	_skip_cooldown(m)
	env["input"].request_interact()
	check(m.has_overlay(), "a later tap opens it again")
	_free_env(env)


func test_interact_is_ignored_while_a_book_is_open() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	_go_inside(env)
	_at(env, "desk")
	env["input"].request_interact()
	var first: Control = m.current_screen()
	m._on_interact()
	check(m.current_screen() == first, "second interact does not replace the open book")
	_free_env(env)


# ---- the courthouse ------------------------------------------------------

func test_courthouse_explains_when_there_is_no_case_or_no_evidence() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	env["city"].site_entered.emit("Courthouse")
	env["input"].request_interact()
	check(not m.has_overlay() and m.last_toast.contains("No case"), "no case: told why")
	m.take_case(5)
	env["input"].request_interact()
	check(not m.has_overlay() and m.last_toast.contains("evidence"), "no evidence: told why")
	_free_env(env)


func _play_trial(env: Dictionary, win: bool) -> void:
	var m: Node = env["manager"]
	m.take_case(7)
	m.collect_all_evidence()
	env["city"].site_entered.emit("Courthouse")
	env["input"].request_interact()
	var court: Control = m.current_screen()
	check(m.has_overlay() and court != null, "courtroom opens at the Courthouse")
	var state = court._state
	if win:
		var usable: Array = []
		for clue in m.case_data["clues"]:
			var clean: bool = String(clue["flaw"]) == "" or bool(clue["curable"])
			if clean and clue["relevance"] == "strong" and (clue["role"] == "key" or clue["role"] == "alibi"):
				usable.append(clue)
		usable.sort_custom(func(a, b): return a["weight"] > b["weight"])
		for clue in usable:
			if state.over:
				break
			court._on_present(clue["id"])
			if state.phase == "await_counter":
				court._on_counter(GameDataScript.correct_counter_id(state.pending["objection_id"]))
			if state.phase == "await_link":
				court._on_link(GameDataScript.correct_link_id())
	else:
		state.turns_left = 1
		for clue in m.case_data["clues"]:
			if clue["role"] == "trap":
				court._on_present(clue["id"])
				if state.phase == "await_counter":
					court._on_counter(state.pending["options"][0]["id"])
				break
	check(state.over, "trial reached a verdict")
	court._buttons[0].pressed.emit()   # the Continue button


func test_winning_a_trial_pays_and_writes_the_ledger() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	_play_trial(env, true)
	check(m.reputation == 10 and m.money == 150, "win pays (got %d / %d)" % [m.reputation, m.money])
	check(not m.has_case() and not m.has_overlay() and not env["input"].locked, "case closes and the player is free")
	check(m.closed_cases.size() == 1 and m.closed_cases[0]["result"] == "won" and m.closed_cases[0]["seed"] == "7", "ledger records the win")
	m.open_case_book()
	m.current_screen().next_spread()
	check(m.current_screen().visible_text().contains("No. 7") and m.current_screen().visible_text().contains("ACQUITTED"), "and the book shows it")
	_free_env(env)


func test_losing_a_trial_costs_but_does_not_end_play() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	_play_trial(env, false)
	check(m.reputation == -5 and m.money == -50, "loss costs (got %d / %d)" % [m.reputation, m.money])
	check(m.closed_cases.size() == 1 and m.closed_cases[0]["result"] == "lost", "ledger records the loss")
	check(m.take_case(8), "a new case can be taken after a loss")
	_free_env(env)


func test_the_ledger_keeps_only_the_most_recent_cases() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	for i in range(ManagerScript.LEDGER_LIMIT + 5):
		m.take_case(i)
		m._on_verdict({"result": "won", "text": "x", "reputation_delta": 0, "money_delta": 0})
	check(m.closed_cases.size() == ManagerScript.LEDGER_LIMIT, "ledger is capped")
	check(m.closed_cases[-1]["seed"] == str(ManagerScript.LEDGER_LIMIT + 4), "newest entry is kept")
	_free_env(env)
