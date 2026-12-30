extends Node3D
## The playable district: world clock (day, dusk, night and weather), city, atmosphere, rain,
## the law office interior, player and on-screen controls.

const CityScript := preload("res://scripts/world/city.gd")
const WorldClockScript := preload("res://scripts/world/world_clock.gd")
const ClockHudScript := preload("res://scripts/ui/clock_hud.gd")
const AtmosphereScript := preload("res://scripts/world/atmosphere.gd")
const RainScript := preload("res://scripts/world/rain.gd")
const PlayerScript := preload("res://scripts/player/player.gd")
const TouchControlsScript := preload("res://scripts/ui/touch_controls.gd")
const HudStateScript := preload("res://scripts/ui/hud_state.gd")
const SiteHudScript := preload("res://scripts/ui/site_hud.gd")
const MinimapScript := preload("res://scripts/ui/minimap.gd")
const CaseManagerScript := preload("res://scripts/cases/case_manager.gd")
const LawOfficeScript := preload("res://scripts/world/law_office.gd")
const HomeRoomScript := preload("res://scripts/world/home_room.gd")
const CourtroomScript := preload("res://scripts/world/courtroom.gd")
const StoryDirectorScript := preload("res://scripts/story/story_director.gd")
const StoryMissionsScript := preload("res://scripts/story/story_missions.gd")
const DrivingScript := preload("res://scripts/world/driving.gd")
const TrafficScript := preload("res://scripts/world/traffic.gd")

const START_SITE := "Office"
## Start on the street in front of the law office, facing it.
const START_OFFSET := Vector3(0.0, 0.5, -6.0)
## The courtroom is built far from the street and the office, like the office is.
const COURTROOM_ORIGIN := Vector3(0, 0, 800)
## Rooms to Let is built far from everything, like the office.
const HOME_ORIGIN := Vector3(-400.0, 0.0, 400.0)

## The office interior sits far outside the district so nothing from the street shows in it.
const OFFICE_ORIGIN := Vector3(400.0, 0.0, 400.0)
## Where you stand after walking out of the office: on the street, facing away from the door.
const OFFICE_EXIT_OFFSET := Vector3(0.0, 0.5, -2.6)


func _ready() -> void:
	var clock := WorldClockScript.new()
	clock.name = "WorldClock"
	add_child(clock)

	var city := CityScript.new()
	city.name = "City"
	add_child(city)

	var atmosphere := AtmosphereScript.new()
	atmosphere.name = "Atmosphere"
	atmosphere.clock = clock
	atmosphere.city = city
	add_child(atmosphere)

	var office := LawOfficeScript.new()
	office.name = "LawOffice"
	office.position = OFFICE_ORIGIN
	add_child(office)

	var home := HomeRoomScript.new()
	home.name = "HomeRoom"
	home.position = HOME_ORIGIN
	add_child(home)

	var player := PlayerScript.new()
	player.name = "Player"
	player.yaw = PI
	player.rotation.y = PI
	player.position = city.get_site_position(START_SITE) + START_OFFSET
	add_child(player)

	var courtroom := CourtroomScript.new()
	courtroom.name = "Courtroom"
	courtroom.position = COURTROOM_ORIGIN
	add_child(courtroom)

	var rain := RainScript.new()
	rain.name = "Rain"
	rain.target = player
	rain.clock = clock
	add_child(rain)

	var layer := CanvasLayer.new()
	layer.add_child(TouchControlsScript.new())
	var hud := SiteHudScript.new()
	layer.add_child(hud)
	var minimap := MinimapScript.new()
	minimap.connect_to(city, player)
	layer.add_child(minimap)
	var clock_hud := ClockHudScript.new()
	clock_hud.clock = clock
	layer.add_child(clock_hud)
	hud.connect_to(city)
	var touch := layer.get_child(0)
	var hud_state := HudStateScript.new()
	hud_state.name = "HudState"
	hud_state.items = [minimap, clock_hud, hud, touch]
	layer.add_child(hud_state)
	add_child(layer)

	# Cases: the law office interior and the Courthouse use the same input layer and HUD layer.
	var cases := CaseManagerScript.new()
	cases.name = "Cases"
	cases.city = city
	cases.layer = layer
	cases.player = player
	cases.office = office
	cases.home = home
	cases.home_exit = city.get_site_position("WitnessHome") + Vector3(0.0, 0.5, 0.0)
	cases.courtroom = courtroom
	cases.rain = rain
	cases.atmosphere = atmosphere
	cases.clock = clock
	cases.street_exit = city.get_site_position(START_SITE) + OFFICE_EXIT_OFFSET
	cases.street_exit_yaw = 0.0
	var director := StoryDirectorScript.new()
	director.name = "StoryDirector"
	director.cases = cases
	director.city = city
	director.office = office
	director.courtroom = courtroom
	director.player = player
	director.clock = clock
	add_child(director)
	cases.director = director
	var driving := DrivingScript.new()
	driving.name = "Driving"
	driving.configure(player, city, cases.input)
	cases.vehicles = driving
	add_child(driving)
	var traffic := TrafficScript.new()
	traffic.name = "Traffic"
	traffic.player = player
	traffic.enabled = DisplayServer.get_name() != "headless"  # like the opening, off in tests
	add_child(traffic)
	add_child(cases)
	cases.errand_changed.connect(minimap.set_errand)
	# The story is walked, not driven: each mission points the map at a place and plays its scenes there.
	var missions := StoryMissionsScript.new()
	missions.name = "StoryMissions"
	missions.cases = cases
	missions.minimap = minimap
	missions.enabled = DisplayServer.get_name() != "headless"  # like the opening, off in tests
	add_child(missions)
	# The game opens with its first cutscenes. Headless runs (tests) skip them.
	if DisplayServer.get_name() != "headless":
		cases.play_opening_if_new.call_deferred()
