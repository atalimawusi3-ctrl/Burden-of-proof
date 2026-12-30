extends "res://tests/test_case.gd"
## City errands: data, opening hours, pickup and delivery through the case manager, saving.

const Errands := preload("res://scripts/cases/errands.gd")
const ManagerScript := preload("res://scripts/cases/case_manager.gd")
const GameInputScript := preload("res://scripts/input/game_input.gd")
const FakeCityScript := preload("res://tests/fake_city.gd")
const WorldClockScript := preload("res://scripts/world/world_clock.gd")
const SaveGameScript := preload("res://scripts/cases/save_game.gd")


func _make_env(hour := 12.0) -> Dictionary:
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


func test_the_errand_data_is_well_formed() -> void:
	check(Errands.validate(Errands.data()) == "", "errands.json validates: %s" % Errands.validate(Errands.data()))
	check((Errands.data()["jobs"] as Array).size() >= 6, "there are several errands")
	for site in Errands.data()["sites"]:
		check(not Errands.next_job(site, []).is_empty(), "%s hands out an errand" % site)


func test_validation_catches_broken_errands() -> void:
	var bad := {"sites": {"A": {"opens": 0.0, "closes": 24.0}, "B": {"opens": 9.0, "closes": 17.0}},
			"jobs": [{"id": "x", "from": "A", "to": "A", "title": "t", "item": "i", "brief": "b", "delivery": "d", "reward": {"money": 1, "reputation": 0}}]}
	check(Errands.validate(bad) != "", "a round trip to the same place is rejected")
	bad["jobs"][0]["to"] = "B"
	check(Errands.validate(bad) == "", "fixed, it passes")
	bad["jobs"][0]["to"] = "Z"
	check(Errands.validate(bad) != "", "an unknown place is rejected")


func test_opening_hours() -> void:
	check(Errands.is_open("Diner", 3.0), "the diner never shuts")
	check(Errands.is_open("PawnShop", 10.0) and not Errands.is_open("PawnShop", 20.0), "the pawn shop shuts in the evening")
	check(Errands.closed_text("PawnShop").contains("9:00 AM"), "the closed notice says when it opens")


func test_pickup_carry_and_delivery() -> void:
	var env := _make_env(12.0)
	var m: Node = env["manager"]
	var first: Dictionary = Errands.next_job("PawnShop", [])
	env["city"].site_entered.emit("PawnShop")
	check(m.prompt_info()["verb"] == "Take an errand" and m.prompt_info()["available"], "the pawn shop offers an errand")
	m._on_interact()
	check(m.has_overlay(), "interacting opens the errand page")
	m._screen.finish(false)
	check(m.errand == "" and not m.has_overlay(), "'not now' takes nothing")
	m.open_errand("PawnShop")   ## (the tap cooldown after closing a screen would swallow a second tap)
	m._screen.finish(true)
	check(m.errand == first["id"], "taking it starts the errand")
	check(m.errand_summary().contains(String(first["item"])), "the summary names the item")
	check(m.prompt_info().is_empty() or m.prompt_info()["verb"] != "Take an errand", "no second errand while carrying one")
	env["city"].site_exited.emit("PawnShop")
	env["city"].site_entered.emit(first["to"])
	check(m.prompt_info()["verb"] == "Deliver the package", "the destination takes the delivery")
	var money_before: int = m.money
	m.open_errand(String(first["to"]))
	m._screen.finish(true)
	check(m.money == money_before + int(first["reward"]["money"]), "delivery pays")
	check(m.errand == "" and m.errands_done.has(first["id"]), "the errand is done and logged")
	env["city"].site_exited.emit(first["to"])
	env["city"].site_entered.emit("PawnShop")
	check(Errands.next_job("PawnShop", m.errands_done)["id"] != first["id"], "a delivered errand is not offered again")
	_free_env(env)


func test_a_shut_place_will_not_take_the_delivery() -> void:
	var env := _make_env(12.0)
	var m: Node = env["manager"]
	m.errand = "errand_papers_01"   ## Detention to PawnShop
	env["city"].site_entered.emit("PawnShop")
	check(m.prompt_info()["available"], "open at noon")
	env["clock"].set_hour(21.0)
	check(not m.prompt_info()["available"], "shut at night")
	m._on_interact()
	check(not m.has_overlay() and m.errand == "errand_papers_01", "nothing happens and the errand is kept")
	_free_env(env)


func test_errands_are_saved_and_restored() -> void:
	var env := _make_env(12.0)
	var m: Node = env["manager"]
	m.errand = "errand_note_01"
	m.errands_done = ["errand_ticket_01"]
	var snap: Dictionary = m.make_snapshot()
	check(SaveGameScript.validate(snap) == "", "the snapshot validates: %s" % SaveGameScript.validate(snap))
	m.errand = ""
	m.errands_done = []
	m._apply_snapshot(snap)
	check(m.errand == "errand_note_01" and m.errands_done == ["errand_ticket_01"], "both come back")
	snap["errand"] = "no_such_errand"
	m._apply_snapshot(snap)
	check(m.errand == "", "an unknown errand in a save is dropped")
	snap["errands_done"] = "oops"
	check(SaveGameScript.validate(snap) != "", "a bad errand list is refused")
	_free_env(env)


func test_the_map_is_told_about_the_errand() -> void:
	const MinimapScript := preload("res://scripts/ui/minimap.gd")
	var env := _make_env(12.0)
	var m: Node = env["manager"]
	var minimap := MinimapScript.new()
	tree.root.add_child(minimap)
	m.errand_changed.connect(minimap.set_errand)
	var first: Dictionary = Errands.next_job("PawnShop", [])
	env["city"].site_entered.emit("PawnShop")
	m.open_errand("PawnShop")
	m._screen.finish(true)
	check(minimap.errand_site == first["to"] and minimap.errand_text.contains(String(first["item"])), "taking an errand marks its destination")
	m.open_errand(String(first["to"]))
	m._screen.finish(true)
	check(minimap.errand_site == "" and minimap.errand_text == "", "delivering clears the marker")
	m.errand = "errand_note_01"
	var snap: Dictionary = m.make_snapshot()
	m.errand = ""
	m._apply_snapshot(snap)
	check(minimap.errand_site == "Detention", "loading a save with an errand marks it again")
	minimap.free()
	_free_env(env)


func test_the_minimap_routes_to_a_site_only_on_the_street_map() -> void:
	const MinimapScript := preload("res://scripts/ui/minimap.gd")
	const CityScript := preload("res://scripts/world/city.gd")
	var city := CityScript.new()
	var player := Node3D.new()
	var minimap := MinimapScript.new()
	for n in [city, player, minimap]:
		tree.root.add_child(n)
	minimap.connect_to(city, player)
	check(minimap.route_to("").is_empty(), "no target, no route")
	check(minimap.route_to("Nowhere").is_empty(), "an unknown site, no route")
	player.global_position = Vector3(0, 0, 0)
	if city.sites.has("Diner"):
		check(minimap.route_to("Diner").size() >= 2, "a route to a known site")
	player.global_position = Vector3(400, 0, 400)
	check(minimap.route_to("Diner").is_empty(), "inside an interior there is no street route")
	for n in [minimap, player, city]:
		n.free()
