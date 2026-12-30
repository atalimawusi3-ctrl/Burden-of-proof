extends Control
## GTA-style circular street minimap with an M-key expanded district map.

const SITE_ORDER := ["Office", "Courthouse", "CrimeScene", "SyndicateFront", "WitnessHome", "Diner", "Records", "PawnShop", "Detention", "ArgentHotel", "HallRecords"]
const SITE_COLORS := [
	Color("#e9c46a"), Color("#f4a261"), Color("#e76f51"), Color("#c77dff"),
	Color("#90be6d"), Color("#48cae4"), Color("#f28482"), Color("#adb5bd"), Color("#ff9f1c"), Color("#2ec4b6"), Color("#ffd166")
]
const SITE_LABELS := ["Law Office", "Courthouse", "Crime Scene", "Harbor Import Co.", "Rooms to Let", "All-Nite Diner", "City Clerk's Annex", "Pawn & Loan", "Detention Office", "Argent Hotel", "Hall of Records"]
const WorldLayout := preload("res://scripts/world/world_layout.gd")
const RoutePlanner := preload("res://scripts/world/route_planner.gd")
const WORLD_MIN := WorldLayout.BOUNDS_MIN
const WORLD_MAX := WorldLayout.BOUNDS_MAX
const MINI_CENTER := Vector2(112.0, 112.0)
const MINI_RADIUS := 94.0
const ROADS_X := WorldLayout.ROADS_X
const ROADS_Z := WorldLayout.ROADS_Z
const ROAD_WIDTH := WorldLayout.ROAD_WIDTH
const VIEW_RADIUS_M := 80.0   ## how far the compact map sees around the player
const MINI_SCALE := 0.68  ## the compact map is drawn this much smaller so it stays out of the way

var city: Node
var player: Node3D
var target_site := ""
var objective_text := ""  ## the current mission line, drawn under the compact map and on the full map
var errand_site := ""      ## where the carried errand goes (marked in white), and the line that says so
var errand_text := ""
var expanded := false
var _font: Font

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_process(true)

func connect_to(world_city: Node, world_player: Node3D) -> void:
	city = world_city
	player = world_player
	queue_redraw()

func set_target_site(site_id: String) -> void:
	target_site = site_id
	queue_redraw()


## Sets the mission shown on the map: a site to highlight (may be empty) and one line of text.
func set_objective(site_id: String, text: String) -> void:
	target_site = site_id
	objective_text = text
	queue_redraw()

## The errand being carried: a second marker and a line under the mission line. Empty strings clear it.
func set_errand(site_id: String, text: String) -> void:
	errand_site = site_id
	errand_text = text
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


## The street route from the player to a site, as world (x, z) points; empty when there is nothing to
## route to or the player is not on the street map (inside an interior).
func route_to(site_id: String) -> PackedVector2Array:
	if city == null or player == null or site_id.is_empty() or not city.sites.has(site_id):
		return PackedVector2Array()
	var here := Vector2(player.global_position.x, player.global_position.z)
	if here.x < WORLD_MIN.x - 20.0 or here.x > WORLD_MAX.x + 20.0 or here.y < WORLD_MIN.y - 20.0 or here.y > WORLD_MAX.y + 20.0:
		return PackedVector2Array()
	var site: Vector3 = city.get_site_position(site_id)
	return RoutePlanner.route(here, Vector2(site.x, site.z))


func _draw_route(points: PackedVector2Array, map_rect: Rect2, circular: bool, color: Color) -> void:
	var width := (4.0 if circular else 5.0)
	for i in range(1, points.size()):
		_draw_map_line(_to_map(points[i - 1], map_rect, circular), _to_map(points[i], map_rect, circular), map_rect, circular, color, width)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		expanded = not expanded
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()
		queue_redraw()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and expanded:
		expanded = false
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()
		queue_redraw()

func _draw() -> void:
	if expanded:
		_draw_expanded()
	else:
		_draw_minimap()

func _draw_minimap() -> void:
	draw_set_transform(Vector2(6.0, 6.0), 0.0, Vector2(MINI_SCALE, MINI_SCALE))
	_draw_minimap_shapes()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_objective_line()


## The mission line sits under the compact map, wrapped to a readable width.
func _draw_objective_line() -> void:
	var origin := Vector2(8.0, 6.0 + (MINI_CENTER.y + MINI_RADIUS + 7.0) * MINI_SCALE + 40.0)
	if not objective_text.is_empty():
		draw_multiline_string_outline(_font, origin, objective_text, HORIZONTAL_ALIGNMENT_LEFT, 300.0, 17, -1, 6, Color(0.035, 0.045, 0.05, 0.95))
		draw_multiline_string(_font, origin, objective_text, HORIZONTAL_ALIGNMENT_LEFT, 300.0, 17, -1, Color("#ffd23f"))
		origin.y += _font.get_multiline_string_size(objective_text, HORIZONTAL_ALIGNMENT_LEFT, 300.0, 17).y + 6.0
	if not errand_text.is_empty():
		draw_multiline_string_outline(_font, origin, errand_text, HORIZONTAL_ALIGNMENT_LEFT, 300.0, 16, -1, 6, Color(0.035, 0.045, 0.05, 0.95))
		draw_multiline_string(_font, origin, errand_text, HORIZONTAL_ALIGNMENT_LEFT, 300.0, 16, -1, Color("#f3f1ea"))


func _draw_minimap_shapes() -> void:
	# Heavy dark rim and muted street-map palette, matching the classic GTA circular HUD.
	draw_circle(MINI_CENTER, MINI_RADIUS + 7.0, Color(0.035, 0.045, 0.05, 0.94))
	draw_circle(MINI_CENTER, MINI_RADIUS, Color("#d9a64e"))
	_draw_map_contents(Rect2(MINI_CENTER - Vector2(MINI_RADIUS, MINI_RADIUS), Vector2(MINI_RADIUS * 2.0, MINI_RADIUS * 2.0)), true)
	draw_arc(MINI_CENTER, MINI_RADIUS + 2.0, 0.0, TAU, 96, Color("#202326"), 6.0, true)
	draw_string(_font, Vector2(18, 224), "M  MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f3e9d2"))

func _draw_expanded() -> void:
	var viewport := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, viewport), Color(0.012, 0.018, 0.024, 0.94), true)
	draw_string(_font, Vector2(34, 48), "GREYHAVEN  /  CITY MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color("#f1dfb7"))
	draw_string(_font, Vector2(34, 76), "STORY LOCATIONS", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#d6bd83"))
	var legend_x := 34.0
	var legend_y := 112.0
	for i in SITE_ORDER.size():
		var y := legend_y + i * 42.0
		draw_circle(Vector2(legend_x + 8, y - 5), 7.0, SITE_COLORS[i])
		draw_arc(Vector2(legend_x + 8, y - 5), 8.0, 0.0, TAU, 24, Color("#111820"), 1.5)
		draw_string(_font, Vector2(legend_x + 26, y), SITE_LABELS[i], HORIZONTAL_ALIGNMENT_LEFT, 230, 15, Color("#eee8da"))
	if not objective_text.is_empty():
		draw_string(_font, Vector2(34, viewport.y - 82), objective_text, HORIZONTAL_ALIGNMENT_LEFT, 420, 16, Color("#ffd23f"))
	if not errand_text.is_empty():
		draw_string(_font, Vector2(34, viewport.y - 106), "ERRAND: " + errand_text, HORIZONTAL_ALIGNMENT_LEFT, 600, 14, Color("#f3f1ea"))
	if not target_site.is_empty():
		var idx := SITE_ORDER.find(target_site)
		if idx >= 0:
			draw_string(_font, Vector2(34, viewport.y - 54), "NEXT: " + SITE_LABELS[idx], HORIZONTAL_ALIGNMENT_LEFT, 260, 15, SITE_COLORS[idx])
	draw_string(_font, Vector2(34, viewport.y - 24), "M or ESC  —  CLOSE MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#b7b2a7"))
	var map_size := minf(viewport.y - 150.0, viewport.x - 360.0)
	map_size = maxf(300.0, map_size)
	var map_rect := Rect2(Vector2(viewport.x - map_size - 36.0, (viewport.y - map_size) * 0.5), Vector2(map_size, map_size))
	draw_rect(map_rect.grow(8.0), Color("#080d11"), true)
	draw_rect(map_rect.grow(3.0), Color("#b79a68"), false, 2.0)
	draw_rect(map_rect, Color("#d9a64e"), true)
	_draw_map_contents(map_rect, false)
	draw_rect(map_rect, Color("#d8c39b"), false, 2.0)

func _draw_map_contents(map_rect: Rect2, circular: bool) -> void:
	# The streets are the city's real grid, drawn at their real width. The compact map is centred on the
	# player and turns with the camera, so "up" on it is always "ahead". The big map is north-up (north is +Z).
	var width_px := ROAD_WIDTH * _pixels_per_metre(map_rect, circular)
	for r in ROADS_X:
		_draw_map_line(_to_map(Vector2(r, WORLD_MIN.y), map_rect, circular), _to_map(Vector2(r, WORLD_MAX.y), map_rect, circular), map_rect, circular, Color("#8b9695"), width_px)
	for r in ROADS_Z:
		_draw_map_line(_to_map(Vector2(WORLD_MIN.x, r), map_rect, circular), _to_map(Vector2(WORLD_MAX.x, r), map_rect, circular), map_rect, circular, Color("#8b9695"), width_px)
	# Routes sit on the streets: the errand's in white, the story objective's in yellow on top of it.
	_draw_route(route_to(errand_site), map_rect, circular, Color("#f3f1ea"))
	_draw_route(route_to(target_site), map_rect, circular, Color("#ffd23f"))
	if circular:
		_draw_north_marker(map_rect)
	_draw_sites(map_rect, circular)
	_draw_player(map_rect, circular)


func _draw_map_line(a: Vector2, b: Vector2, map_rect: Rect2, circular: bool, color: Color, width: float) -> void:
	if not circular:
		draw_line(a, b, color, width)
		return
	var center := map_rect.get_center()
	var radius := MINI_RADIUS - 2.0
	var d := b - a
	var aa := d.dot(d)
	if aa <= 0.001:
		return
	var f := a - center
	var bb := 2.0 * f.dot(d)
	var cc := f.dot(f) - radius * radius
	var disc := bb * bb - 4.0 * aa * cc
	if disc < 0.0:
		return
	var root := sqrt(disc)
	var t0 := maxf(0.0, (-bb - root) / (2.0 * aa))
	var t1 := minf(1.0, (-bb + root) / (2.0 * aa))
	if t0 <= t1:
		draw_line(a + d * t0, a + d * t1, color, width)


## Pixels per metre: the same on both axes, so streets keep their real shape.
func _pixels_per_metre(map_rect: Rect2, circular: bool) -> float:
	if circular:
		return MINI_RADIUS / VIEW_RADIUS_M
	return minf(map_rect.size.x / (WORLD_MAX.x - WORLD_MIN.x), map_rect.size.y / (WORLD_MAX.y - WORLD_MIN.y))


## Where a world point (x, z) lands on the map.
func _to_map(world: Vector2, map_rect: Rect2, circular: bool) -> Vector2:
	if circular:
		var origin := Vector2(player.global_position.x, player.global_position.z) if player != null else Vector2.ZERO
		return project_heading_up(world, origin, _camera_yaw(), _pixels_per_metre(map_rect, true)) + map_rect.get_center()
	return _world_to_map(world.x, world.y, map_rect)


func _camera_yaw() -> float:
	if player == null:
		return 0.0
	var camera_yaw = player.get("yaw")
	return float(camera_yaw) if camera_yaw != null else player.rotation.y


## Heading-up projection. A yaw of 0 looks along -Z; the result is in map pixels from the map centre
## (x to the right, y down), so something straight ahead has a negative y.
static func project_heading_up(world: Vector2, origin: Vector2, yaw: float, pixels_per_metre: float) -> Vector2:
	var rel := world - origin
	var forward := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	return Vector2(rel.dot(right), -rel.dot(forward)) * pixels_per_metre


## North-up projection of the whole district into a rectangle, the same scale on both axes, centred.
## North is +Z (up the map), so east is to the LEFT: with +Z up and +X to the right the map would be a
## mirror image and a left turn would spin the arrow the wrong way.
func _world_to_map(world_x: float, world_z: float, map_rect: Rect2) -> Vector2:
	var scale := _pixels_per_metre(map_rect, false)
	var middle := (WORLD_MIN + WORLD_MAX) / 2.0
	return map_rect.get_center() + Vector2(-(world_x - middle.x) * scale, -(world_z - middle.y) * scale)


func _draw_north_marker(map_rect: Rect2) -> void:
	var north := _to_map(Vector2(0.0, 1.0), map_rect, true) - _to_map(Vector2.ZERO, map_rect, true)
	var direction := north.normalized() if north.length() > 0.001 else Vector2.UP
	var at := map_rect.get_center() + direction * (MINI_RADIUS - 11.0)
	draw_circle(at, 8.0, Color("#202326"))
	draw_string(_font, at + Vector2(-4.5, 5.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#f3e9d2"))


func _draw_sites(map_rect: Rect2, circular: bool) -> void:
	if city == null:
		return
	for i in SITE_ORDER.size():
		var id: String = SITE_ORDER[i]
		if not city.sites.has(id):
			continue
		var site_pos: Vector3 = city.get_site_position(id)
		var marker := _to_map(Vector2(site_pos.x, site_pos.z), map_rect, circular)
		var center := map_rect.get_center()
		var on_rim := false
		if circular and marker.distance_to(center) > MINI_RADIUS - 9.0:
			if id != target_site and id != errand_site:
				continue
			# The current objective stays on the rim, pointing the way to it.
			marker = center + (marker - center).normalized() * (MINI_RADIUS - 9.0)
			on_rim = true
		var color: Color = SITE_COLORS[i]
		if id == target_site:
			draw_circle(marker, 11.0 if not circular else 6.0, Color(color, 0.24))
		if id == errand_site:
			# A white ring, so the errand reads apart from the story objective's yellow rim.
			draw_arc(marker, 10.0 if not circular else 7.0, 0.0, TAU, 24, Color("#f3f1ea"), 2.0)
		draw_circle(marker, 6.0 if not circular else 3.5, color)
		draw_arc(marker, 7.0 if not circular else 4.5, 0.0, TAU, 24, Color("#172027") if not on_rim else Color("#ffd23f"), 1.5)


func _draw_player(map_rect: Rect2, circular: bool) -> void:
	if player == null:
		return
	var here := Vector2(player.global_position.x, player.global_position.z)
	var p := map_rect.get_center() if circular else _world_to_map(here.x, here.y, map_rect)
	# The arrow points the way the player's body faces, as the map is drawn.
	var ahead := here + Vector2(-sin(player.rotation.y), -cos(player.rotation.y))
	var direction := (_to_map(ahead, map_rect, circular) - _to_map(here, map_rect, circular)).normalized()
	var side := Vector2(-direction.y, direction.x)
	var scale := 1.0 if not circular else 0.72
	var points := PackedVector2Array([p + direction * 11.0 * scale, p - direction * 7.0 * scale + side * 7.0 * scale, p - direction * 7.0 * scale - side * 7.0 * scale])
	draw_colored_polygon(points, Color("#ffffff"))
	draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[0]]), Color("#18232a"), 1.5)
