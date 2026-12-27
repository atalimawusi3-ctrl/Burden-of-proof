extends "res://tests/test_case.gd"
## Day cycle, weather and what the atmosphere, rain and city do with them.

const ClockScript := preload("res://scripts/world/world_clock.gd")
const AtmosphereScript := preload("res://scripts/world/atmosphere.gd")
const RainScript := preload("res://scripts/world/rain.gd")
const CityScript := preload("res://scripts/world/city.gd")


func _clock(seed_value := 12345) -> Node:
	var clock: Node = ClockScript.new()
	clock.rng.seed = seed_value
	tree.root.add_child(clock)
	return clock


func test_game_starts_in_daytime_without_rain() -> void:
	var clock := _clock()
	check_near(clock.hour, 10.0, "starts at ten in the morning")
	check(clock.period() == "Day", "starts in the day period")
	check(clock.weather == ClockScript.Weather.CLEAR, "starts clear")
	check_near(clock.rain, 0.0, "no rain at the start")
	check(clock.night_amount() < 0.01, "it is not night at the start")
	clock.free()


func test_the_calm_opening_spell_has_no_rain() -> void:
	var clock := _clock()
	for i in 200:  # 200 s of game time
		clock.advance(1.0)
	check(clock.weather == ClockScript.Weather.CLEAR, "still clear after 200 s")
	check_near(clock.rain, 0.0, "still dry after 200 s")
	clock.free()


func test_a_day_lasts_the_set_length_and_wraps() -> void:
	var clock := _clock()
	clock.set_hour(0.0)
	clock.advance(ClockScript.DAY_LENGTH_SECONDS / 4.0)
	check_near(clock.hour, 6.0, "a quarter day is six hours", 0.01)
	clock.advance(ClockScript.DAY_LENGTH_SECONDS * 0.8)
	check(clock.hour >= 0.0 and clock.hour < 24.0, "the hour wraps around 24")
	clock.free()


func test_periods_cycle_through_the_day() -> void:
	var clock := _clock()
	var expected := {2.0: "Night", 6.0: "Dawn", 10.0: "Day", 17.0: "Day", 19.0: "Dusk", 21.0: "Dusk", 22.0: "Night"}
	for hour in expected:
		clock.set_hour(hour)
		check(clock.period() == expected[hour], "hour %s is %s, got %s" % [hour, expected[hour], clock.period()])
	clock.free()


func test_period_changed_signal_fires() -> void:
	var clock := _clock()
	clock.set_hour(17.9)
	var seen: Array = []
	clock.period_changed.connect(func(p): seen.append(p))
	clock.advance(10.0)  # 0.2 game hours
	check(seen == ["Dusk"], "signalled the change to Dusk, got %s" % [seen])
	clock.free()


func test_hour_text() -> void:
	var clock := _clock()
	clock.set_hour(7.5)
	check(clock.hour_text() == "07:30", "07:30, got %s" % clock.hour_text())
	clock.free()


func test_weather_never_jumps_from_clear_to_rain() -> void:
	var clock := _clock(777)
	var last: int = clock.weather
	var seen_rain := false
	var seen_clear_again := false
	for i in 40000:  # about 11 game hours of seconds, many weather changes
		clock.advance(0.5)
		if clock.weather != last:
			if last == ClockScript.Weather.CLEAR:
				check(clock.weather == ClockScript.Weather.OVERCAST, "clear is followed by overcast")
			if last == ClockScript.Weather.RAIN:
				check(clock.weather == ClockScript.Weather.OVERCAST, "rain ends through overcast")
			if clock.weather == ClockScript.Weather.RAIN:
				seen_rain = true
			if clock.weather == ClockScript.Weather.CLEAR:
				seen_clear_again = true
			last = clock.weather
	check(seen_rain, "it rains at some point")
	check(seen_clear_again, "it clears up again")
	clock.free()


func test_rain_fades_in_and_out_gradually() -> void:
	var clock := _clock()
	clock.set_weather(ClockScript.Weather.RAIN)
	clock.advance(1.0)
	check(clock.rain > 0.0 and clock.rain < 0.1, "one second in, the rain has barely started (%s)" % clock.rain)
	clock.advance(ClockScript.FADE_SECONDS)
	check(clock.rain > 0.4 and clock.rain <= 1.0, "after the fade the rain is full (%s)" % clock.rain)
	clock.set_weather(ClockScript.Weather.OVERCAST)
	clock.advance(1.0)
	check(clock.rain > 0.3, "rain does not stop at once")
	clock.advance(ClockScript.FADE_SECONDS * 2.0)
	check_near(clock.rain, 0.0, "rain has stopped after the fade")
	clock.free()


func test_same_seed_gives_the_same_weather() -> void:
	var a := _clock(99)
	var b := _clock(99)
	for i in 5000:
		a.advance(1.0)
		b.advance(1.0)
	check(a.weather == b.weather and is_equal_approx(a.rain, b.rain), "same seed, same weather")
	a.free()
	b.free()


func test_state_round_trips_for_saving() -> void:
	var a := _clock()
	a.set_hour(15.0)
	a.set_weather(ClockScript.Weather.RAIN, true)
	var b := _clock()
	b.set_state(a.get_state())
	check_near(b.hour, 15.0, "hour restored")
	check(b.weather == ClockScript.Weather.RAIN, "weather restored")
	check_near(b.rain, a.rain, "rain restored")
	a.free()
	b.free()


func test_night_is_dark_and_day_is_bright() -> void:
	var clock := _clock()
	clock.set_hour(12.0)
	var noon: Dictionary = clock.sample()
	clock.set_hour(0.0)
	var midnight: Dictionary = clock.sample()
	check(noon.top.get_luminance() > midnight.top.get_luminance() * 3.0, "noon sky is much brighter")
	check(noon.energy > midnight.energy, "sunlight is stronger than moonlight")
	check_near(noon.night, 0.0, "no night at noon")
	check_near(midnight.night, 1.0, "full night at midnight")
	clock.set_hour(19.0)
	check(clock.night_amount() > 0.3 and clock.night_amount() < 0.9, "dusk is part way to night")
	clock.free()


func test_atmosphere_follows_the_clock() -> void:
	var clock := _clock()
	var atmosphere: Node3D = AtmosphereScript.new()
	atmosphere.clock = clock
	tree.root.add_child(atmosphere)
	clock.set_hour(12.0)
	atmosphere._apply()
	var day_fog: Color = atmosphere.environment.fog_light_color
	var day_energy: float = atmosphere.light.light_energy
	clock.set_hour(0.0)
	atmosphere._apply()
	check(atmosphere.environment.fog_light_color.get_luminance() < day_fog.get_luminance() * 0.4, "night fog is darker than day fog")
	check(atmosphere.light.light_energy < day_energy, "moonlight is weaker than sunlight")
	atmosphere.free()
	clock.free()


func test_rain_and_clouds_dim_the_day() -> void:
	var clock := _clock()
	var atmosphere: Node3D = AtmosphereScript.new()
	atmosphere.clock = clock
	tree.root.add_child(atmosphere)
	clock.set_hour(12.0)
	atmosphere._apply()
	var clear_energy: float = atmosphere.light.light_energy
	var clear_end: float = atmosphere.environment.fog_depth_end
	clock.set_weather(ClockScript.Weather.RAIN, true)
	atmosphere._apply()
	check(atmosphere.light.light_energy < clear_energy * 0.6, "sunlight is much weaker in the rain")
	check(atmosphere.environment.fog_depth_end < clear_end, "fog closes in during the rain")
	atmosphere.free()
	clock.free()


func test_rain_particles_follow_the_rain_level() -> void:
	var clock := _clock()
	var rain: GPUParticles3D = RainScript.new()
	rain.clock = clock
	tree.root.add_child(rain)
	rain._process(0.0)
	check(not rain.emitting, "no rain particles when it is dry")
	clock.set_weather(ClockScript.Weather.RAIN, true)
	rain._process(0.0)
	check(rain.emitting, "rain particles when it rains")
	check(rain.amount_ratio > 0.4, "rain density follows the rain level")
	rain.free()
	clock.free()


func test_city_lights_up_at_night() -> void:
	var city: Node3D = CityScript.new()
	tree.root.add_child(city)
	city.set_night_amount(0.0)
	var pools: MultiMeshInstance3D = city.get_node("LampPools")
	check(not pools.visible, "lamp pools are off in daylight")
	city.set_night_amount(1.0)
	check(pools.visible, "lamp pools are on at night")
	check(city._glow_materials.size() > 0, "found the model's glow materials")
	var glow: Color = city._glow_materials[0].albedo_color
	city.set_night_amount(0.0)
	check(city._glow_materials[0].albedo_color.r < glow.r * 0.5, "windows are dimmer by day")
	city.free()
