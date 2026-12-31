extends "res://tests/test_case.gd"
## The sky: a shader with noise-texture clouds, driven by the world clock.

const AtmosphereScript := preload("res://scripts/world/atmosphere.gd")
const WorldClockScript := preload("res://scripts/world/world_clock.gd")


func _make(hour: float) -> Dictionary:
	var clock: Node = WorldClockScript.new()
	clock.hour = hour
	var atmosphere: Node = AtmosphereScript.new()
	atmosphere.clock = clock
	tree.root.add_child(clock)
	tree.root.add_child(atmosphere)
	clock.set_process(false)
	atmosphere.set_process(false)
	return {"clock": clock, "atmosphere": atmosphere}


func _free(env: Dictionary) -> void:
	env["atmosphere"].free()
	env["clock"].free()


func test_the_sky_shader_loads_with_a_tiling_noise() -> void:
	var env := _make(12.0)
	var a: Node = env["atmosphere"]
	check(a.sky_material.shader != null, "the sky shader compiled and loaded")
	var noise: Texture2D = a.sky_material.get_shader_parameter("noise")
	check(noise != null and noise.get_width() == 256, "a 256 px noise texture is bound")
	var image := noise.get_image()
	var low := 1.0
	var high := 0.0
	for i in 40:
		var v := image.get_pixel(i * 6, i * 5).r
		low = minf(low, v)
		high = maxf(high, v)
	check(high - low > 0.3, "the noise has real contrast (%f .. %f)" % [low, high])
	_free(env)


func test_the_noise_tiles_without_a_seam() -> void:
	var env := _make(12.0)
	var image: Image = env["atmosphere"].sky_material.get_shader_parameter("noise").get_image()
	var worst := 0.0
	for i in 256:
		worst = maxf(worst, absf(image.get_pixel(0, i).r - image.get_pixel(255, i).r))
		worst = maxf(worst, absf(image.get_pixel(i, 0).r - image.get_pixel(i, 255).r))
	check(worst < 0.2, "opposite edges match, so the clouds repeat cleanly (worst step %f)" % worst)
	_free(env)


func test_weather_sets_the_cloud_cover() -> void:
	var env := _make(12.0)
	var a: Node = env["atmosphere"]
	var clock: Node = env["clock"]
	clock.set_weather(clock.Weather.CLEAR, true)
	a._apply()
	var clear: float = a.sky_material.get_shader_parameter("coverage")
	clock.set_weather(clock.Weather.RAIN, true)
	a._apply()
	var storm: float = a.sky_material.get_shader_parameter("coverage")
	check(clear > 0.0 and clear < 0.4, "a clear day still has a few clouds (%f)" % clear)
	check(storm > 0.9, "rain closes the sky (%f)" % storm)
	check(a.sky_material.get_shader_parameter("sun_glow") < 0.6, "the sun disc fades in rain")
	_free(env)


func test_the_sun_direction_follows_the_clock() -> void:
	var env := _make(8.0)
	var a: Node = env["atmosphere"]
	a._apply()
	var morning: Vector3 = a.sky_material.get_shader_parameter("sun_dir")
	env["clock"].set_hour(16.0)
	a._apply()
	var afternoon: Vector3 = a.sky_material.get_shader_parameter("sun_dir")
	check(absf(morning.length() - 1.0) < 0.01, "sun_dir is a unit vector")
	check(morning.x < 0.0 and afternoon.x > 0.0, "the sun moves from one side of the sky to the other")
	_free(env)


func test_interiors_skip_the_sky_work() -> void:
	var env := _make(12.0)
	var a: Node = env["atmosphere"]
	a.set_interior(true)
	check(not a.environment.fog_enabled, "indoors has no fog")
	a.set_interior(false)
	check(a.environment.fog_enabled, "and the street gets it back")
	_free(env)
