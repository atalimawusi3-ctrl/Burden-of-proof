extends Node3D
## Rooms to Let: the lawyer's rented room. One bedsit with an iron bed, a wardrobe, a table with a lamp and a
## window onto the street. Built from simple shapes like the law office, with two omni lights and no shadows.
##
## Three things in the room matter to the game:
##   "door"      leave the room
##   "bed"       rest until morning, or save the game
##   "wardrobe"  change outfit
##
## Layout (local coordinates): x -3..3 (west to east), z -2.5..2.5 (north to south), height 3.0.
## The door is in the south wall, the bed is on the west wall, the wardrobe on the north wall.

signal hotspot_entered(hotspot_id: String)
signal hotspot_exited(hotspot_id: String)

const HALF_X := 3.0
const HALF_Z := 2.5
const HEIGHT := 3.0
const HOTSPOT_RADIUS := 1.1

const WALL := Color("#6b5f4a")
const WAINSCOT := Color("#40312a")
const FLOOR := Color("#4a3321")
const CEILING := Color("#a39a82")
const WALNUT := Color("#4a2e1c")
const IRON := Color("#25272b")
const QUILT := Color("#6a2f2b")
const LINEN := Color("#d6cdb4")

const HOTSPOTS := {
	"door": Vector3(1.8, 1.0, 1.9),
	"bed": Vector3(-1.9, 1.0, 0.0),
	"wardrobe": Vector3(0.9, 1.0, -1.7),
}

var _materials := {}


func _ready() -> void:
	_build_shell()
	_build_door()
	_build_bed()
	_build_wardrobe()
	_build_table_and_window()
	_build_lights()
	_build_hotspots()


func spawn_position() -> Vector3:
	return to_global(Vector3(1.2, 0.05, 1.2))


func spawn_yaw() -> float:
	return 0.0


func hotspot_ids() -> Array:
	return HOTSPOTS.keys()


func _mat(color: Color, glow := 0.0) -> StandardMaterial3D:
	var key := "%s|%s" % [color.to_html(), glow]
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.85
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = glow
		_materials[key] = m
	return _materials[key]


func _box(size: Vector3, pos: Vector3, color: Color, node_name := "", glow := 0.0) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = _mat(color, glow)
	mesh.position = pos
	if node_name != "":
		mesh.name = node_name
	add_child(mesh)
	return mesh


func _solid(size: Vector3, pos: Vector3, solid_name := "Solid") -> void:
	var body := StaticBody3D.new()
	body.name = solid_name
	body.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)


func _build_shell() -> void:
	var w := HALF_X * 2.0 + 0.6
	var d := HALF_Z * 2.0 + 0.6
	_box(Vector3(w, 0.3, d), Vector3(0, -0.15, 0), FLOOR, "Floor")
	_solid(Vector3(w, 0.3, d), Vector3(0, -0.15, 0), "SolidFloor")
	_box(Vector3(w, 0.3, d), Vector3(0, HEIGHT + 0.15, 0), CEILING, "Ceiling")
	_solid(Vector3(w, 0.3, d), Vector3(0, HEIGHT + 0.15, 0), "SolidCeiling")
	var walls := {
		"WallNorth": [Vector3(w, HEIGHT, 0.3), Vector3(0, HEIGHT / 2.0, -HALF_Z - 0.15)],
		"WallSouth": [Vector3(w, HEIGHT, 0.3), Vector3(0, HEIGHT / 2.0, HALF_Z + 0.15)],
		"WallWest": [Vector3(0.3, HEIGHT, HALF_Z * 2.0), Vector3(-HALF_X - 0.15, HEIGHT / 2.0, 0)],
		"WallEast": [Vector3(0.3, HEIGHT, HALF_Z * 2.0), Vector3(HALF_X + 0.15, HEIGHT / 2.0, 0)],
	}
	for wall_name in walls:
		_box(walls[wall_name][0], walls[wall_name][1], WALL, wall_name)
		_solid(walls[wall_name][0], walls[wall_name][1], "Solid" + wall_name)
	var t := 0.05
	_box(Vector3(HALF_X * 2.0, 0.9, t), Vector3(0, 0.45, -HALF_Z + t / 2.0), WAINSCOT, "PanelNorth")
	_box(Vector3(HALF_X * 2.0, 0.9, t), Vector3(0, 0.45, HALF_Z - t / 2.0), WAINSCOT, "PanelSouth")
	_box(Vector3(t, 0.9, HALF_Z * 2.0), Vector3(-HALF_X + t / 2.0, 0.45, 0), WAINSCOT, "PanelWest")
	_box(Vector3(t, 0.9, HALF_Z * 2.0), Vector3(HALF_X - t / 2.0, 0.45, 0), WAINSCOT, "PanelEast")
	_box(Vector3(2.6, 0.012, 2.0), Vector3(0.2, 0.006, 0.2), Color("#3d5a52"), "Rug")


func _build_door() -> void:
	var z := HALF_Z - 0.04
	var x := 1.8
	_box(Vector3(1.1, 2.2, 0.04), Vector3(x, 1.1, z - 0.01), Color("#1f140c"), "DoorFrame")
	_box(Vector3(0.95, 2.05, 0.06), Vector3(x, 1.03, z - 0.03), Color("#33261a"), "Door")
	_box(Vector3(0.1, 0.1, 0.05), Vector3(x - 0.36, 1.0, z - 0.09), Color("#b08d3c"), "DoorKnob")


func _build_bed() -> void:
	# Iron bedstead along the west wall, head to the north.
	var x := -2.15
	_box(Vector3(1.4, 0.35, 2.0), Vector3(x, 0.45, 0.0), IRON, "BedFrame")
	_box(Vector3(1.3, 0.22, 1.9), Vector3(x, 0.72, 0.0), LINEN, "Mattress")
	_box(Vector3(1.3, 0.1, 1.3), Vector3(x, 0.88, 0.3), QUILT, "Quilt")
	_box(Vector3(0.9, 0.14, 0.4), Vector3(x, 0.9, -0.75), Color("#e8e2d0"), "Pillow")
	_box(Vector3(1.4, 0.9, 0.06), Vector3(x, 0.9, -1.0 - 0.0), IRON, "Headboard")
	_solid(Vector3(1.4, 0.9, 2.0), Vector3(x, 0.45, 0.0), "SolidBed")


func _build_wardrobe() -> void:
	var x := 0.9
	var z := -HALF_Z + 0.35
	_box(Vector3(1.3, 2.2, 0.6), Vector3(x, 1.1, z), WALNUT, "Wardrobe")
	_box(Vector3(0.55, 1.7, 0.02), Vector3(x - 0.32, 1.15, z + 0.31), Color("#7d94a1"), "Mirror", 0.15)
	_box(Vector3(0.55, 1.7, 0.02), Vector3(x + 0.32, 1.15, z + 0.31), Color("#33261a"), "WardrobeDoor")
	_box(Vector3(0.05, 0.12, 0.04), Vector3(x + 0.03, 1.1, z + 0.33), Color("#b08d3c"), "Handle")
	_solid(Vector3(1.3, 2.2, 0.6), Vector3(x, 1.1, z), "SolidWardrobe")


func _build_table_and_window() -> void:
	# A small table with a lamp against the east wall, and the window above the radiator.
	_box(Vector3(0.6, 0.06, 1.0), Vector3(2.5, 0.75, 1.0), WALNUT, "Table")
	for leg in [Vector3(2.25, 0.37, 0.6), Vector3(2.75, 0.37, 0.6), Vector3(2.25, 0.37, 1.4), Vector3(2.75, 0.37, 1.4)]:
		_box(Vector3(0.05, 0.74, 0.05), leg, WALNUT)
	_solid(Vector3(0.6, 0.8, 1.0), Vector3(2.5, 0.4, 1.0), "SolidTable")
	_box(Vector3(0.08, 0.26, 0.08), Vector3(2.5, 0.91, 1.0), IRON, "LampStem")
	_box(Vector3(0.28, 0.2, 0.28), Vector3(2.5, 1.1, 1.0), Color("#e8c98a"), "LampShade", 0.9)
	var x := HALF_X - 0.03
	_box(Vector3(0.03, 1.3, 1.1), Vector3(x + 0.01, 1.8, -0.7), Color("#35507a"), "WindowPane", 0.7)
	_box(Vector3(0.08, 0.08, 1.3), Vector3(x - 0.01, 2.47, -0.7), WAINSCOT)
	_box(Vector3(0.08, 0.08, 1.3), Vector3(x - 0.01, 1.13, -0.7), WAINSCOT)


func _build_lights() -> void:
	_omni("CeilingLight", Vector3(0, 2.5, 0), Color(1.0, 0.84, 0.62), 1.0, 7.0)
	_omni("TableLamp", Vector3(2.3, 1.2, 1.0), Color(1.0, 0.78, 0.5), 0.7, 3.0)


func _omni(light_name: String, pos: Vector3, color: Color, energy: float, light_range: float) -> void:
	var light := OmniLight3D.new()
	light.name = light_name
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = false
	add_child(light)


func _build_hotspots() -> void:
	for hotspot_id in HOTSPOTS:
		var area := Area3D.new()
		area.name = "Hotspot_" + hotspot_id
		area.position = HOTSPOTS[hotspot_id]
		area.collision_layer = 0
		area.collision_mask = 1
		var shape := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = HOTSPOT_RADIUS
		shape.shape = sphere
		area.add_child(shape)
		add_child(area)
		area.body_entered.connect(_on_body_entered.bind(hotspot_id))
		area.body_exited.connect(_on_body_exited.bind(hotspot_id))


func _on_body_entered(body: Node, hotspot_id: String) -> void:
	if body.is_in_group("player"):
		hotspot_entered.emit(hotspot_id)


func _on_body_exited(body: Node, hotspot_id: String) -> void:
	if body.is_in_group("player"):
		hotspot_exited.emit(hotspot_id)
