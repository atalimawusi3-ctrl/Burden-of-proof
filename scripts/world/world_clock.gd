extends Node
## The world's time of day and weather. Nothing here draws anything: the atmosphere, the rain
## and the city read these values every frame.
##
## Time: one full day lasts DAY_LENGTH_SECONDS of real time, the game starts at START_HOUR.
## Weather moves like real weather: clear -> overcast -> rain -> overcast -> clear. It never
## jumps from clear straight to rain, and the clouds and rain fade in and out gradually.

signal period_changed(period: String)
signal weather_changed(weather: int)

enum Weather { CLEAR, OVERCAST, RAIN }

const DAY_LENGTH_SECONDS := 1200.0  ## 20 real minutes for 24 game hours
const START_HOUR := 10.0
const FADE_SECONDS := 45.0  ## how long clouds and rain take to fade in or out

## How long each weather lasts (min, max real seconds).
const DURATIONS := {
	Weather.CLEAR: Vector2(180.0, 420.0),
	Weather.OVERCAST: Vector2(60.0, 150.0),
	Weather.RAIN: Vector2(120.0, 300.0),
}
const FIRST_CLEAR_SECONDS := 240.0  ## the game always opens with a calm spell
const CLOUD_FOR := {Weather.CLEAR: 0.05, Weather.OVERCAST: 0.65, Weather.RAIN: 1.0}
const OVERCAST_TO_RAIN_CHANCE := 0.45

## Hour keyframes the sky is interpolated between. night: 0 in full daylight, 1 in the dark.
## moon: 0 when the sun lights the world, 1 when the moon does.
const KEYFRAMES := [
	{hour = 0.0, top = "070b14", horizon = "151d2a", light = "a9bfe8", energy = 0.9, ambient = "5b6b8c", ambient_energy = 1.0, fog = "151d2a", night = 1.0, moon = 1.0},
	{hour = 4.5, top = "070b14", horizon = "151d2a", light = "a9bfe8", energy = 0.9, ambient = "5b6b8c", ambient_energy = 1.0, fog = "151d2a", night = 1.0, moon = 1.0},
	{hour = 5.5, top = "2f3d66", horizon = "8a6f7d", light = "b9b3d6", energy = 0.55, ambient = "6f7599", ambient_energy = 0.95, fog = "6a6478", night = 0.75, moon = 0.6},
	{hour = 6.75, top = "6f86b0", horizon = "f0b98a", light = "ffcf9a", energy = 1.2, ambient = "8a8fa8", ambient_energy = 1.3, fog = "c9a98e", night = 0.35, moon = 0.0},
	{hour = 8.5, top = "5d8fd0", horizon = "b9d3e6", light = "fff1d6", energy = 1.7, ambient = "9fb4cf", ambient_energy = 1.5, fog = "b9cde0", night = 0.0, moon = 0.0},
	{hour = 12.0, top = "4f8fe0", horizon = "bcd9ee", light = "fffaf0", energy = 1.9, ambient = "a8bdd6", ambient_energy = 1.6, fog = "bed3e6", night = 0.0, moon = 0.0},
	{hour = 16.5, top = "5a8cc8", horizon = "d5dfe6", light = "ffe9bf", energy = 1.75, ambient = "a4b2c8", ambient_energy = 1.5, fog = "cfd9e2", night = 0.0, moon = 0.0},
	{hour = 18.5, top = "3d4a78", horizon = "e48a5a", light = "ff9a55", energy = 1.4, ambient = "7f7390", ambient_energy = 1.35, fog = "b0806c", night = 0.35, moon = 0.0},
	{hour = 20.0, top = "1c2442", horizon = "7a5a6e", light = "b09ab8", energy = 0.8, ambient = "5f6a8e", ambient_energy = 1.15, fog = "4a4560", night = 0.8, moon = 0.6},
	{hour = 21.5, top = "070b14", horizon = "151d2a", light = "a9bfe8", energy = 0.9, ambient = "5b6b8c", ambient_energy = 1.0, fog = "151d2a", night = 1.0, moon = 1.0},
	{hour = 24.0, top = "070b14", horizon = "151d2a", light = "a9bfe8", energy = 0.9, ambient = "5b6b8c", ambient_energy = 1.0, fog = "151d2a", night = 1.0, moon = 1.0},
]

var hour := START_HOUR
var day := 0   ## whole days that have passed since the game began (cases and trial dates count them)
var weather: int = Weather.CLEAR
var cloud := CLOUD_FOR[Weather.CLEAR]  ## 0..1, fades toward the weather's cloud level
var rain := 0.0  ## 0..1, fades toward the rain level of this rain spell
var rng := RandomNumberGenerator.new()

var _rain_target := 0.0
var _weather_left := FIRST_CLEAR_SECONDS
var _period := ""


func _ready() -> void:
	if rng.seed == 0:
		rng.randomize()
	_period = period()


func _process(delta: float) -> void:
	advance(delta)


## Moves the clock and the weather forward. Called every frame; tests call it with big steps.
func advance(delta: float) -> void:
	pass_hours(delta * 24.0 / DAY_LENGTH_SECONDS)
	_weather_left -= delta
	if _weather_left <= 0.0:
		_start_next_weather()
	var fade := delta / FADE_SECONDS
	cloud = move_toward(cloud, CLOUD_FOR[weather], fade)
	rain = move_toward(rain, _rain_target, fade)
	var now := period()
	if now != _period:
		_period = now
		period_changed.emit(now)


## Moves the time forward and counts the midnights it passes. This is how time passes in play.
func pass_hours(amount: float) -> void:
	var total := hour + maxf(0.0, amount)
	day += int(floorf(total / 24.0))
	hour = fposmod(total, 24.0)


## Sleeps until the given hour: the same morning if it is still early, otherwise the next day.
func sleep_until(target_hour: float) -> void:
	if hour >= target_hour:
		day += 1
	hour = fposmod(target_hour, 24.0)
	_period = period()


func set_hour(value: float) -> void:
	hour = fposmod(value, 24.0)
	_period = period()


## Switches the weather. With instant the clouds and rain jump to their level at once.
func set_weather(value: int, instant := false) -> void:
	weather = value
	_rain_target = rng.randf_range(0.45, 1.0) if value == Weather.RAIN else 0.0
	var span: Vector2 = DURATIONS[value]
	_weather_left = rng.randf_range(span.x, span.y)
	if instant:
		cloud = CLOUD_FOR[value]
		rain = _rain_target
	weather_changed.emit(value)


func period() -> String:
	if hour >= 21.5 or hour < 5.0:
		return "Night"
	if hour < 7.0:
		return "Dawn"
	if hour < 18.0:
		return "Day"
	return "Dusk"


func weather_name() -> String:
	match weather:
		Weather.OVERCAST:
			return "Overcast"
		Weather.RAIN:
			return "Rain"
	return "Clear"


func hour_text() -> String:
	var whole := int(hour)
	return "%02d:%02d" % [whole, int((hour - whole) * 60.0)]


## 0 in full daylight, 1 in the dark. Drives the street lamps and lit windows.
func night_amount() -> float:
	return clampf(float(sample().night), 0.0, 1.0)


## Interpolated sky and light values for the current hour (colours, energy, night, moon).
func sample() -> Dictionary:
	var next := 1
	while next < KEYFRAMES.size() - 1 and hour > KEYFRAMES[next].hour:
		next += 1
	var a: Dictionary = KEYFRAMES[next - 1]
	var b: Dictionary = KEYFRAMES[next]
	var t := smoothstep(0.0, 1.0, inverse_lerp(a.hour, b.hour, hour))
	return {
		top = Color(a.top).lerp(Color(b.top), t),
		horizon = Color(a.horizon).lerp(Color(b.horizon), t),
		light = Color(a.light).lerp(Color(b.light), t),
		energy = lerpf(a.energy, b.energy, t),
		ambient = Color(a.ambient).lerp(Color(b.ambient), t),
		ambient_energy = lerpf(a.ambient_energy, b.ambient_energy, t),
		fog = Color(a.fog).lerp(Color(b.fog), t),
		night = lerpf(a.night, b.night, t),
		moon = lerpf(a.moon, b.moon, t),
	}


## What a save file needs to bring the world back as it was.
func get_state() -> Dictionary:
	return {hour = hour, day = day, weather = weather, cloud = cloud, rain = rain, rain_target = _rain_target, weather_left = _weather_left}


func set_state(state: Dictionary) -> void:
	hour = float(state.get("hour", START_HOUR))
	day = maxi(0, int(state.get("day", 0)))
	weather = int(state.get("weather", Weather.CLEAR))
	cloud = float(state.get("cloud", CLOUD_FOR[weather]))
	rain = float(state.get("rain", 0.0))
	_rain_target = float(state.get("rain_target", 0.0))
	_weather_left = float(state.get("weather_left", FIRST_CLEAR_SECONDS))
	_period = period()


func _start_next_weather() -> void:
	var next: int
	match weather:
		Weather.CLEAR:
			next = Weather.OVERCAST
		Weather.OVERCAST:
			next = Weather.RAIN if rng.randf() < OVERCAST_TO_RAIN_CHANCE else Weather.CLEAR
		_:
			next = Weather.OVERCAST
	set_weather(next)
