extends Node3D
## Sky (a gradient with noise-texture clouds), sunlight and moonlight, ambient light and fog, driven by the WorldClock.
## Clouds and rain dim and grey the whole scene and pull the fog in.
## No real-time shadows, to keep it light enough for low-end phones.

const MOON_POSITION := Vector3(-60.0, 100.0, -70.0)
const FOG_BEGIN := 60.0
const FOG_END_CLEAR := 330.0
const FOG_END_STORM := 150.0
const OVERCAST_LIGHT_LOSS := 0.65  ## how much direct light a full cloud cover takes away
const STORM_DARKENING := 0.25  ## extra dimming of colours in heavy rain

const SKY_SHADER := "res://assets/shaders/sky_clouds.gdshader"
const NOISE_SIZE := 256     ## one small tiling noise texture makes every cloud
const CLEAR_COVERAGE := 0.18   ## a few clouds even on a clear day
const WIND_SPEED := Vector2(0.004, 0.0015)

var clock: Node  ## the WorldClock; without one the scene stays at a fixed midday
var city: Node  ## gets the night amount so lamps and windows can light up

## Indoors: no sun or moon, no fog, and a dim warm ambient instead of the sky's light.
const INTERIOR_AMBIENT_COLOR := Color("5a4636")
const INTERIOR_AMBIENT_ENERGY := 0.8

var indoors := false
var environment: Environment
var sky_material: ShaderMaterial
var light: DirectionalLight3D


func _ready() -> void:
	sky_material = ShaderMaterial.new()
	sky_material.shader = load(SKY_SHADER)
	sky_material.set_shader_parameter("noise", _make_noise())
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_depth_begin = FOG_BEGIN
	environment.fog_depth_end = FOG_END_CLEAR
	environment.fog_sky_affect = 0.0   # fog would paint the whole sky one flat colour, clouds included
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	light = DirectionalLight3D.new()
	light.shadow_enabled = false
	add_child(light)
	_apply()


func _process(_delta: float) -> void:
	_apply()


## Switches between the street (sky, weather, time of day) and a lit room (the law office).
func set_interior(inside: bool) -> void:
	indoors = inside
	if environment != null:
		_apply()


func _apply() -> void:
	if indoors:
		environment.fog_enabled = false
		environment.ambient_light_color = INTERIOR_AMBIENT_COLOR
		environment.ambient_light_energy = INTERIOR_AMBIENT_ENERGY
		light.visible = false
		return
	environment.fog_enabled = true
	light.visible = true
	var look: Dictionary = clock.sample() if clock != null else _midday()
	var cloud: float = clock.cloud if clock != null else 0.0
	var rain: float = clock.rain if clock != null else 0.0
	var hour: float = clock.hour if clock != null else 12.0

	# Clouds turn the colours grey and flat, rain makes them darker still.
	var grey := cloud * 0.75
	var dim := 1.0 - rain * STORM_DARKENING
	var top := _overcast(look.top, grey, dim)
	var horizon := _overcast(look.horizon, grey, dim)
	var fog := _overcast(look.fog, grey, dim)

	sky_material.set_shader_parameter("top_color", top)
	sky_material.set_shader_parameter("horizon_color", horizon)
	sky_material.set_shader_parameter("ground_color", horizon.darkened(0.5))
	# Clouds catch the sun's colour on top and the sky's colour underneath; both dim with night and storm.
	var daylight: float = 1.0 - float(look.night) * 0.7
	sky_material.set_shader_parameter("cloud_lit", _overcast(horizon.lerp(look.light, 0.45).lightened(0.2), grey * 0.5, dim) * daylight)
	sky_material.set_shader_parameter("cloud_dark", _overcast(top.lerp(horizon, 0.45).darkened(0.25), grey * 0.5, dim))
	sky_material.set_shader_parameter("sun_color", look.light)
	sky_material.set_shader_parameter("sun_dir", _light_position(hour, look.moon).normalized())
	sky_material.set_shader_parameter("sun_glow", 1.0 - rain)
	sky_material.set_shader_parameter("coverage", lerpf(CLEAR_COVERAGE, 1.0, cloud))
	sky_material.set_shader_parameter("wind", WIND_SPEED * (1.0 + rain * 2.0))
	environment.fog_light_color = fog
	environment.fog_depth_end = lerpf(FOG_END_CLEAR, FOG_END_STORM, maxf(cloud * 0.5, rain))
	environment.ambient_light_color = _overcast(look.ambient, grey * 0.5, dim)
	environment.ambient_light_energy = look.ambient_energy * (1.0 + cloud * 0.15)

	light.light_color = look.light
	light.light_energy = look.energy * (1.0 - OVERCAST_LIGHT_LOSS * cloud)
	light.global_position = _light_position(hour, look.moon)
	light.look_at(Vector3.ZERO)

	if city != null:
		city.set_night_amount(look.night)


## A seamless 256x256 greyscale noise, made once at start (a few milliseconds).
func _make_noise() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	noise.seed = 1947
	var image := noise.get_seamless_image(NOISE_SIZE, NOISE_SIZE, false, false, 0.2)
	image.convert(Image.FORMAT_L8)
	# Simplex noise sits around the middle grey; stretch it so the clouds have real gaps and real mass.
	var low := 1.0
	var high := 0.0
	for y in NOISE_SIZE:
		for x in NOISE_SIZE:
			var v := image.get_pixel(x, y).r
			low = minf(low, v)
			high = maxf(high, v)
	for y in NOISE_SIZE:
		for x in NOISE_SIZE:
			var v := (image.get_pixel(x, y).r - low) / maxf(high - low, 0.001)
			image.set_pixel(x, y, Color(v, v, v))
	return ImageTexture.create_from_image(image)


func _overcast(color: Color, grey_amount: float, dim: float) -> Color:
	var grey_color := Color.from_hsv(0.6, 0.06, color.get_luminance() * 0.9 + 0.08)
	return color.lerp(grey_color, grey_amount) * Color(dim, dim, dim, 1.0)


## The sun crosses the sky from 06:00 to 18:00; the moon sits in a fixed spot, and the light
## slides from one to the other around dusk and dawn while its energy is low.
func _light_position(hour: float, moon_weight: float) -> Vector3:
	var angle := clampf((hour - 6.0) / 12.0, 0.0, 1.0) * PI
	var sun := Vector3(-cos(angle) * 80.0, maxf(sin(angle), 0.15) * 100.0, -40.0)
	return sun.lerp(MOON_POSITION, moon_weight)


func _midday() -> Dictionary:
	return {
		top = Color("4f8fe0"), horizon = Color("bcd9ee"), light = Color("fffaf0"), energy = 1.35,
		ambient = Color("a8bdd6"), ambient_energy = 1.05, fog = Color("bed3e6"), night = 0.0, moon = 0.0,
	}
