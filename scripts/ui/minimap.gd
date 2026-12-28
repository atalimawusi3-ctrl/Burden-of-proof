extends Control
## GTA-style circular street minimap with an M-key expanded district map.

const SITE_ORDER := ["Office", "Courthouse", "CrimeScene", "SyndicateFront", "WitnessHome", "Diner", "Records", "PawnShop"]
const SITE_COLORS := [
	Color("#e9c46a"), Color("#f4a261"), Color("#e76f51"), Color("#c77dff"),
	Color("#90be6d"), Color("#48cae4"), Color("#f28482"), Color("#adb5bd")
]
const SITE_LABELS := ["Law Office", "Courthouse", "Crime Scene", "Harbor Import Co.", "Rooms to Let", "All-Nite Diner", "Hall of Records", "Pawn & Loan"]
const WORLD_MIN := Vector2(-122.0, -122.0)
const WORLD_MAX := Vector2(122.0, 162.0)
const MINI_CENTER := Vector2(112.0, 112.0)
const MINI_RADIUS := 94.0
const MINI_SCALE := 0.68  ## the compact map is drawn this much smaller so it stays out of the way

var city: Node
var player: Node3D
var target_site := ""
var objective_text := ""  ## the current mission line, drawn under the compact map and on the full map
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

func _process(_delta: float) -> void:
	queue_redraw()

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
	if objective_text.is_empty():
		return
	var origin := Vector2(8.0, 6.0 + (MINI_CENTER.y + MINI_RADIUS + 7.0) * MINI_SCALE + 40.0)
	draw_multiline_string_outline(_font, origin, objective_text, HORIZONTAL_ALIGNMENT_LEFT, 300.0, 17, -1, 6, Color(0.035, 0.045, 0.05, 0.95))
	draw_multiline_string(_font, origin, objective_text, HORIZONTAL_ALIGNMENT_LEFT, 300.0, 17, -1, Color("#ffd23f"))


func _draw_minimap_shapes() -> void:
	# Heavy dark rim and muted street-map palette, matching the classic GTA circular HUD.
	draw_circle(MINI_CENTER, MINI_RADIUS + 7.0, Color(0.035, 0.045, 0.05, 0.94))
	draw_circle(MINI_CENTER, MINI_RADIUS, Color("#d9a64e"))
	_draw_map_contents(Rect2(MINI_CENTER - Vector2(MINI_RADIUS, MINI_RADIUS), Vector2(MINI_RADIUS * 2.0, MINI_RADIUS * 2.0)), true)
	draw_arc(MINI_CENTER, MINI_RADIUS + 2.0, 0.0, TAU, 96, Color("#202326"), 6.0, true)
	draw_circle(MINI_CENTER, 5.0, Color("#202326"))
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
	# Draw a readable street grid. In circular mode each segment is clipped to the circular edge.
	for x in [-100.0, -60.0, -20.0, 20.0, 60.0, 100.0]:
		var px := _world_to_map(x, 0.0, map_rect).x
		_draw_map_line(Vector2(px, map_rect.position.y), Vector2(px, map_rect.end.y), map_rect, circular, Color("#8b9695"), 4.0 if not circular else 2.0)
	for z in [-100.0, -60.0, -20.0, 20.0, 60.0, 100.0, 140.0]:
		var py := _world_to_map(0.0, z, map_rect).y
		_draw_map_line(Vector2(map_rect.position.x, py), Vector2(map_rect.end.x, py), map_rect, circular, Color("#8b9695"), 4.0 if not circular else 2.0)
	# A few diagonal connectors make the blocks feel like a navigable street plan.
	for pair in [Vector4(-122, 72, -35, 12), Vector4(-20, -122, 75, -45), Vector4(32, 162, 122, 78)]:
		var a := _world_to_map(pair.x, pair.y, map_rect)
		var b := _world_to_map(pair.z, pair.w, map_rect)
		_draw_map_line(a, b, map_rect, circular, Color("#9ca5a0"), 3.0 if not circular else 1.7)
	_draw_sites(map_rect, circular)
	_draw_player(map_rect)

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

func _world_to_map(world_x: float, world_z: float, map_rect: Rect2) -> Vector2:
	var nx := inverse_lerp(WORLD_MIN.x, WORLD_MAX.x, world_x)
	var nz := inverse_lerp(WORLD_MIN.y, WORLD_MAX.y, world_z)
	return Vector2(map_rect.position.x + nx * map_rect.size.x, map_rect.position.y + (1.0 - nz) * map_rect.size.y)

func _draw_sites(map_rect: Rect2, circular: bool) -> void:
	if city == null:
		return
	for i in SITE_ORDER.size():
		var id: String = SITE_ORDER[i]
		if not city.sites.has(id):
			continue
		var site_pos: Vector3 = city.get_site_position(id)
		var marker := _world_to_map(site_pos.x, site_pos.z, map_rect)
		if circular and marker.distance_to(map_rect.get_center()) > MINI_RADIUS - 9.0:
			continue
		var color: Color = SITE_COLORS[i]
		if id == target_site:
			draw_circle(marker, 11.0 if not circular else 6.0, Color(color, 0.24))
		draw_circle(marker, 6.0 if not circular else 3.5, color)
		draw_arc(marker, 7.0 if not circular else 4.5, 0.0, TAU, 24, Color("#172027"), 1.5)

func _draw_player(map_rect: Rect2) -> void:
	if player == null:
		return
	var p := _world_to_map(player.global_position.x, player.global_position.z, map_rect)
	if not expanded and p.distance_to(map_rect.get_center()) > MINI_RADIUS - 8.0:
		return
	var direction := Vector2(-sin(player.rotation.y), -cos(player.rotation.y)).normalized()
	var side := Vector2(-direction.y, direction.x)
	var scale := 1.0 if expanded else 0.72
	var points := PackedVector2Array([p + direction * 11.0 * scale, p - direction * 7.0 * scale + side * 7.0 * scale, p - direction * 7.0 * scale - side * 7.0 * scale])
	draw_colored_polygon(points, Color("#ffffff"))
	draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[0]]), Color("#18232a"), 1.5)
