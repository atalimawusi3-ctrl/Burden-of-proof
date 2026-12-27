extends "res://tests/test_case.gd"
## The world clock together with the office, the rain and the saves.

const ManagerScript := preload("res://scripts/cases/case_manager.gd")
const GameInputScript := preload("res://scripts/input/game_input.gd")
const FakeCityScript := preload("res://tests/fake_city.gd")
const OfficeScript := preload("res://scripts/world/law_office.gd")
const PlayerScript := preload("res://scripts/player/player.gd")
const AtmosphereScript := preload("res://scripts/world/atmosphere.gd")
const RainScript := preload("res://scripts/world/rain.gd")
const ClockScript := preload("res://scripts/world/world_clock.gd")


func _make_env() -> Dictionary:
	var game_input: Node = GameInputScript.new()
	game_input.register_actions()
	var clock: Node = ClockScript.new()
	clock.rng.seed = 5
	var atmosphere: Node = AtmosphereScript.new()
	atmosphere.clock = clock
	var rain: GPUParticles3D = RainScript.new()
	rain.clock = clock
	var player: CharacterBody3D = PlayerScript.new()
	player.input = game_input
	player.show_model = false
	var office: Node3D = OfficeScript.new()
	office.position = Vector3(400, 0, 400)
	var manager: Node = ManagerScript.new()
	manager.input = game_input
	manager.city = FakeCityScript.new()
	manager.layer = CanvasLayer.new()
	manager.autosave_enabled = false
	manager.load_autosave_on_ready = false
	manager.transitions_enabled = false
	manager.street_exit = Vector3(5.0, 0.5, -20.0)
	manager.office = office
	manager.player = player
	manager.rain = rain
	manager.atmosphere = atmosphere
	manager.clock = clock
	var env := {"input": game_input, "clock": clock, "atmosphere": atmosphere, "rain": rain,
			"player": player, "office": office, "city": manager.city, "layer": manager.layer, "manager": manager}
	for key in env:
		tree.root.add_child(env[key])
	return env


func _free_env(env: Dictionary) -> void:
	for key in env:
		env[key].free()


func test_no_rain_particles_indoors_even_in_a_storm() -> void:
	var env := _make_env()
	env["clock"].set_weather(ClockScript.Weather.RAIN, true)
	env["rain"]._process(0.0)
	check(env["rain"].emitting, "raining on the street")
	env["manager"]._set_interior(true)
	env["rain"]._process(0.0)
	check(not env["rain"].emitting, "no rain particles in the office")
	env["manager"]._set_interior(false)
	env["rain"]._process(0.0)
	check(env["rain"].emitting, "rain is back on the street")
	_free_env(env)


func test_office_lighting_ignores_the_time_of_day() -> void:
	var env := _make_env()
	env["manager"]._set_interior(true)
	env["clock"].set_hour(3.0)
	env["atmosphere"]._apply()
	check(not env["atmosphere"].environment.fog_enabled, "no fog indoors at night")
	check(not env["atmosphere"].light.visible, "no sun or moon indoors")
	check_near(env["atmosphere"].environment.ambient_light_energy, AtmosphereScript.INTERIOR_AMBIENT_ENERGY, "warm indoor ambient light")
	env["manager"]._set_interior(false)
	check(env["atmosphere"].environment.fog_enabled and env["atmosphere"].light.visible, "street lighting is back outside")
	_free_env(env)


func test_saves_keep_the_time_and_weather() -> void:
	var env := _make_env()
	env["clock"].set_hour(19.25)
	env["clock"].set_weather(ClockScript.Weather.RAIN, true)
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(env["manager"].make_snapshot()))
	check(snapshot.has("world"), "the save has a world section")
	env["clock"].set_hour(6.0)
	env["clock"].set_weather(ClockScript.Weather.CLEAR, true)
	env["manager"]._apply_snapshot(snapshot)
	check_near(env["clock"].hour, 19.25, "time restored from the save", 0.01)
	check(env["clock"].weather == ClockScript.Weather.RAIN, "weather restored from the save")
	check(env["clock"].rain > 0.3, "rain level restored from the save")
	_free_env(env)


func test_old_saves_without_a_world_section_still_load() -> void:
	var env := _make_env()
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(env["manager"].make_snapshot()))
	snapshot.erase("world")
	env["clock"].set_hour(14.0)
	env["manager"]._apply_snapshot(snapshot)
	check_near(env["clock"].hour, 14.0, "the clock is left alone", 0.01)
	_free_env(env)
