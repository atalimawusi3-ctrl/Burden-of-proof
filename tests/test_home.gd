extends "res://tests/test_case.gd"
## Rooms to Let: the room itself, the wardrobe, and the case manager flow (enter, rest, change suit, leave).

const HomeScript := preload("res://scripts/world/home_room.gd")
const HomeScreenScript := preload("res://scripts/ui/home_screen.gd")
const Outfits := preload("res://scripts/cases/outfits.gd")
const ManagerScript := preload("res://scripts/cases/case_manager.gd")
const GameInputScript := preload("res://scripts/input/game_input.gd")
const FakeCityScript := preload("res://tests/fake_city.gd")
const PlayerScript := preload("res://scripts/player/player.gd")
const AtmosphereScript := preload("res://scripts/world/atmosphere.gd")
const WorldClockScript := preload("res://scripts/world/world_clock.gd")
const SaveGameScript := preload("res://scripts/cases/save_game.gd")

const ORIGIN := Vector3(-400.0, 0.0, 400.0)
const STREET_SPOT := Vector3(30.0, 0.5, -50.0)


func _make_env() -> Dictionary:
	var game_input: Node = GameInputScript.new()
	game_input.register_actions()
	var city: Node = FakeCityScript.new()
	var layer := CanvasLayer.new()
	var home: Node3D = HomeScript.new()
	home.position = ORIGIN
	var player: CharacterBody3D = PlayerScript.new()
	player.input = game_input
	player.show_model = false
	player.position = Vector3(0, 0.5, 0)
	var rain := GPUParticles3D.new()
	var atmosphere: Node = AtmosphereScript.new()
	var clock: Node = WorldClockScript.new()
	clock.hour = 22.0
	var manager: Node = ManagerScript.new()
	manager.input = game_input
	manager.city = city
	manager.layer = layer
	manager.home = home
	manager.home_exit = STREET_SPOT
	manager.player = player
	manager.rain = rain
	manager.atmosphere = atmosphere
	manager.clock = clock
	manager.autosave_enabled = false
	manager.load_autosave_on_ready = false
	manager.transitions_enabled = false
	var env := {"input": game_input, "city": city, "layer": layer, "home": home, "player": player, "rain": rain,
			"atmosphere": atmosphere, "clock": clock, "manager": manager}
	for key in ["input", "city", "layer", "home", "player", "rain", "atmosphere", "clock", "manager"]:
		tree.root.add_child(env[key])
	clock.set_process(false)
	return env


func _free_env(env: Dictionary) -> void:
	for key in env:
		env[key].free()


func _skip_cooldown(m: Node) -> void:
	m._closed_at_msec = -10000


func test_the_room_has_a_bed_a_wardrobe_and_a_door() -> void:
	var home: Node3D = HomeScript.new()
	home.position = ORIGIN
	tree.root.add_child(home)
	for node_name in ["BedFrame", "Mattress", "Wardrobe", "Mirror", "Door", "Table", "LampShade", "Rug"]:
		check(home.find_child(node_name, true, false) != null, "room has %s" % node_name)
	check(home.hotspot_ids().size() == 3 and "bed" in home.hotspot_ids() and "wardrobe" in home.hotspot_ids() and "door" in home.hotspot_ids(), "three hotspots")
	for hotspot_id in home.hotspot_ids():
		check(home.find_child("Hotspot_" + hotspot_id, true, false) != null, "hotspot %s exists" % hotspot_id)
	var lights := home.find_children("*", "Light3D", true, false)
	check(lights.size() <= 3, "few lights for low-end phones (%d)" % lights.size())
	for light in lights:
		check(not (light as Light3D).shadow_enabled, "no shadows")
	check(home.spawn_position().distance_to(ORIGIN) < 4.0, "you appear inside the room")
	home.free()


func test_the_outfits() -> void:
	check(Outfits.find(Outfits.DEFAULT_ID)["price"] == 0, "the first suit is free")
	check(Outfits.OUTFITS.size() >= 4, "several suits")
	check(Outfits.tint_for("nonsense") == Color.WHITE, "an unknown suit leaves the colour alone")
	var ids := {}
	for outfit in Outfits.OUTFITS:
		check(not ids.has(outfit["id"]), "ids are unique")
		ids[outfit["id"]] = true


func test_you_can_walk_in_rest_and_walk_out() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	env["city"].site_entered.emit("WitnessHome")
	check(m.prompt_info()["verb"] == "Enter your room", "the street prompt")
	m._on_interact()
	check(m.inside_home and not m.inside_office, "inside your room")
	check(env["player"].position.distance_to(ORIGIN) < 6.0, "the player is in the room")
	check(not env["rain"].emitting and not env["atmosphere"].light.visible, "indoor look")
	_skip_cooldown(m)
	env["home"].hotspot_entered.emit("bed")
	check(m.prompt_info()["verb"] == "Use the bed", "bed prompt")
	m._on_interact()
	check(m.has_overlay(), "the bed screen opens")
	m.rest_until_morning()
	check(is_equal_approx(env["clock"].hour, 7.0) and not m.has_overlay(), "you wake at seven")
	_skip_cooldown(m)
	env["home"].hotspot_entered.emit("door")
	check(m.prompt_info()["verb"] == "Leave your room", "door prompt")
	m._on_interact()
	check(not m.inside_home and env["player"].position.is_equal_approx(STREET_SPOT), "back out on the street")
	check(env["rain"].emitting and env["atmosphere"].light.visible, "weather is back")
	_free_env(env)


func test_no_room_means_no_prompt() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	m.home = null
	env["city"].site_entered.emit("WitnessHome")
	check(m.prompt_info().is_empty(), "without an interior the site offers nothing")
	_free_env(env)


func test_saving_from_the_bed() -> void:
	SaveGameScript.base_dir = "user://test_saves_home"
	var env := _make_env()
	var m: Node = env["manager"]
	m._set_home_interior(true)
	m.open_bed()
	var screen: Control = m.current_screen()
	var wrote := []
	screen.save_requested.connect(func(slot: String): wrote.append(slot))
	screen.save_requested.emit("slot2")
	check(wrote == ["slot2"], "the screen asks to save to the slot")
	check(SaveGameScript.slot_exists("slot2"), "and the manager wrote it")
	SaveGameScript.delete_slot("slot2")
	SaveGameScript.base_dir = "user://saves"
	_free_env(env)


func test_buying_and_wearing_suits() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	check(not m.choose_outfit("brown_tweed") and m.outfit == "charcoal", "without money the suit is not bought")
	check(m.money == 0 and m.outfits_owned.is_empty(), "nothing is spent")
	m.money = 50
	check(m.choose_outfit("brown_tweed"), "with money it is bought and worn")
	check(m.money == 10 and m.outfit == "brown_tweed" and m.outfits_owned == ["brown_tweed"], "$40 spent, suit owned")
	check(m.choose_outfit("charcoal") and m.money == 10, "the free suit costs nothing to put back on")
	check(m.choose_outfit("brown_tweed") and m.money == 10, "an owned suit is not bought twice")
	check(not m.choose_outfit("no_such_suit"), "an unknown suit is refused")
	_free_env(env)


func test_the_suit_is_saved_and_restored() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	m.money = 100
	m.choose_outfit("blue_serge")
	var snap: Dictionary = m.make_snapshot()
	check(SaveGameScript.validate(snap) == "", "the snapshot is valid")
	check(snap["outfit"] == "blue_serge" and snap["outfits_owned"] == ["blue_serge"], "the suit is in the snapshot")
	m.outfit = "charcoal"
	m.outfits_owned = []
	m._apply_snapshot(snap)
	check(m.outfit == "blue_serge" and m.outfits_owned == ["blue_serge"], "loading restores it")
	snap["outfit"] = "made_up"
	m._apply_snapshot(snap)
	check(m.outfit == "charcoal", "an unknown saved suit falls back to the default")
	_free_env(env)


func test_loading_a_save_made_in_the_room_puts_you_back_in_it() -> void:
	var env := _make_env()
	var m: Node = env["manager"]
	env["player"].position = ORIGIN + Vector3(1.0, 0.5, 1.0)
	var snap: Dictionary = m.make_snapshot()
	m.inside_home = false
	m._apply_snapshot(snap)
	check(m.inside_home and not env["rain"].emitting, "the room is restored with its indoor look")
	env["player"].position = STREET_SPOT
	snap = m.make_snapshot()
	m._apply_snapshot(snap)
	check(not m.inside_home and env["rain"].emitting, "a street save leaves the room")
	_free_env(env)


func test_a_save_with_a_bad_suit_is_refused() -> void:
	var snap := {"version": 1, "saved_at": 1000, "reputation": 0, "money": 0, "case": null}
	snap["outfit"] = 5
	check(SaveGameScript.validate(snap) != "", "a number as the suit is refused")
	snap["outfit"] = "charcoal"
	snap["outfits_owned"] = "charcoal"
	check(SaveGameScript.validate(snap) != "", "a string as the list is refused")
	snap["outfits_owned"] = ["charcoal"]
	check(SaveGameScript.validate(snap) == "", "a proper save passes")
