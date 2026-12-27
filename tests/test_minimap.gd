extends "res://tests/test_case.gd"

const MinimapScript := preload("res://scripts/ui/minimap.gd")
const CityScript := preload("res://scripts/world/city.gd")

func test_minimap_has_all_eight_story_sites_in_legend() -> void:
	check(MinimapScript.SITE_ORDER.size() == 8, "legend lists all eight story locations")
	check(MinimapScript.SITE_LABELS.size() == 8, "every map marker has a readable legend label")
	check(MinimapScript.SITE_COLORS.size() == 8, "every location has its own marker colour")

func test_minimap_tracks_player_and_city() -> void:
	var city := CityScript.new()
	var player := Node3D.new()
	var minimap := MinimapScript.new()
	tree.root.add_child(city)
	tree.root.add_child(player)
	tree.root.add_child(minimap)
	minimap.connect_to(city, player)
	check(minimap.city == city, "minimap receives the city site positions")
	check(minimap.player == player, "minimap receives the player position")
	minimap.set_target_site("Office")
	check(minimap.target_site == "Office", "minimap can highlight the active destination")
	minimap.free()
	player.free()
	city.free()

func test_minimap_starts_compact_and_supports_expanded_map_toggle() -> void:
	var minimap := MinimapScript.new()
	check(not minimap.expanded, "minimap starts in compact GTA-style mode")
	var open_event := InputEventKey.new()
	open_event.keycode = KEY_M
	open_event.pressed = true
	minimap._unhandled_input(open_event)
	check(minimap.expanded, "M opens the expanded city map")
	var close_event := InputEventKey.new()
	close_event.keycode = KEY_ESCAPE
	close_event.pressed = true
	minimap._unhandled_input(close_event)
	check(not minimap.expanded, "Escape closes the expanded city map")
	minimap.free()

func test_m_opens_and_escape_closes_expanded_map() -> void:
	var minimap := MinimapScript.new()
	tree.root.add_child(minimap)
	var open_event := InputEventKey.new()
	open_event.keycode = KEY_M
	open_event.pressed = true
	minimap._unhandled_input(open_event)
	check(minimap.expanded, "M opens the full-screen map")
	var close_event := InputEventKey.new()
	close_event.keycode = KEY_ESCAPE
	close_event.pressed = true
	minimap._unhandled_input(close_event)
	check(not minimap.expanded, "Escape closes the full-screen map")
	minimap.queue_free()
