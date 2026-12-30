extends "res://tests/test_case.gd"

const MinimapScript := preload("res://scripts/ui/minimap.gd")
const CityScript := preload("res://scripts/world/city.gd")

func test_minimap_has_every_story_site_in_legend() -> void:
	check(MinimapScript.SITE_ORDER.size() == 11, "legend lists all eleven story locations")
	check(MinimapScript.SITE_LABELS.size() == MinimapScript.SITE_ORDER.size(), "every map marker has a readable legend label")
	check(MinimapScript.SITE_COLORS.size() == MinimapScript.SITE_ORDER.size(), "every location has its own marker colour")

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


func test_what_is_ahead_is_up_on_the_compact_map() -> void:
	var map_script := MinimapScript
	var here := Vector2(10.0, 20.0)
	# Facing -Z (yaw 0): a point 5 m ahead is straight up, a point to the right is to the right.
	var ahead: Vector2 = map_script.project_heading_up(here + Vector2(0, -5), here, 0.0, 2.0)
	check(absf(ahead.x) < 0.001 and absf(ahead.y + 10.0) < 0.001, "5 m ahead is 10 px up at 2 px/m: %s" % ahead)
	var right: Vector2 = map_script.project_heading_up(here + Vector2(5, 0), here, 0.0, 2.0)
	check(absf(right.x - 10.0) < 0.001 and absf(right.y) < 0.001, "5 m to the right is 10 px right: %s" % right)
	# After turning left by 90 degrees the camera looks along -X, so a point west of the player is ahead.
	var west: Vector2 = map_script.project_heading_up(here + Vector2(-5, 0), here, PI / 2.0, 2.0)
	check(absf(west.x) < 0.001 and absf(west.y + 10.0) < 0.001, "after turning left, west is up: %s" % west)
	# Behind is down.
	var behind: Vector2 = map_script.project_heading_up(here + Vector2(0, 5), here, 0.0, 2.0)
	check(behind.y > 9.9, "behind is down: %s" % behind)


func test_the_big_map_keeps_the_real_shape_and_north_is_up() -> void:
	var minimap: Control = MinimapScript.new()
	var rect := Rect2(Vector2(100, 50), Vector2(400, 400))
	var origin: Vector2 = minimap._world_to_map(0.0, 0.0, rect)
	var east: Vector2 = minimap._world_to_map(40.0, 0.0, rect) - origin
	var north: Vector2 = minimap._world_to_map(0.0, 40.0, rect) - origin
	check(absf(absf(east.x) - absf(north.y)) < 0.01, "40 m is the same number of pixels east as north (%s, %s)" % [east, north])
	check(north.y < 0.0, "larger Z is further up the map")
	check(east.x < 0.0, "with north up, larger X (east of north) is to the left, so the map is not a mirror image")
	# Turning left (yaw up) must turn the arrow counter-clockwise on the map, as seen from above.
	var facing_a: Vector2 = minimap._world_to_map(0.0 - sin(0.0), 0.0 - cos(0.0), rect) - origin
	var facing_b: Vector2 = minimap._world_to_map(0.0 - sin(0.3), 0.0 - cos(0.3), rect) - origin
	check(facing_a.cross(facing_b) < 0.0, "a left turn rotates the arrow counter-clockwise on screen")
	var corner_a: Vector2 = minimap._world_to_map(MinimapScript.WORLD_MIN.x, MinimapScript.WORLD_MIN.y, rect)
	var corner_b: Vector2 = minimap._world_to_map(MinimapScript.WORLD_MAX.x, MinimapScript.WORLD_MAX.y, rect)
	check(rect.grow(0.01).has_point(corner_a) and rect.grow(0.01).has_point(corner_b), "the whole district fits inside the map")
	minimap.free()


func test_the_map_streets_are_the_citys_streets() -> void:
	check(MinimapScript.ROADS_X == load("res://scripts/world/city_markings.gd").ROADS_X and MinimapScript.ROADS_Z == load("res://scripts/world/city_markings.gd").ROADS_Z, "the map draws the same street grid the city's markings use")
