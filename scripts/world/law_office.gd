extends Node3D
## The law office interior: a small noir room with a desk, a bookcase, filing cabinets
## and the rest. Built from simple shapes in code (no assets), kept light for low-end phones:
## four omni lights, no shadows, and all the filler books drawn in one MultiMesh.
##
## Three things in the room matter to the game:
##   "door"  leave the office
##   "desk"  the case book lies on the desk
##   "shelf" the law book stands on the bookcase
##
## The room sits far from the street so nothing outside can be seen or heard from it.
## Layout (local coordinates): x -4..4 (west to east), z -3..3 (north to south), height 3.1.
## The door is in the south wall, the desk faces south, the bookcase is on the west wall.

signal hotspot_entered(hotspot_id: String)
signal hotspot_exited(hotspot_id: String)

const ROOM_HALF_X := 4.0
const ROOM_HALF_Z := 3.0
const ROOM_HEIGHT := 3.1
const HOTSPOT_RADIUS := 1.2

const WALL := Color("#665843")
const WAINSCOT := Color("#3d2b1d")
const TRIM := Color("#2a1d13")
const FLOOR := Color("#3a2616")
const CEILING := Color("#a89d84")
const WALNUT := Color("#4a2e1c")
const BRASS := Color("#b08d3c")
const PAPER := Color("#e6dcc0")

## Where each hotspot is, in local coordinates.
const HOTSPOTS := {
	"door": Vector3(2.5, 1.0, 2.3),
	"desk": Vector3(0.0, 1.0, -0.3),
	"shelf": Vector3(-2.85, 1.0, -0.5),
}

var _materials := {}


func _ready() -> void:
	_build_shell()
	_build_window()
	_build_door()
	_build_desk()
	_build_chairs()
	_build_bookcase()
	_build_decor()
	_build_lights()
	_build_hotspots()


## Where the player appears when walking in (global), facing north into the room.
func spawn_position() -> Vector3:
	return to_global(Vector3(0.6, 0.05, 1.5))


func spawn_yaw() -> float:
	return 0.0


## "case" is the case book on the desk, "law" is the law book on the shelf.
func set_book_visible(book_id: String, shown: bool) -> void:
	var node := get_node_or_null("CaseBook" if book_id == "case" else "LawBook")
	if node != null:
		(node as Node3D).visible = shown


func hotspot_ids() -> Array:
	return HOTSPOTS.keys()


# ---- building blocks -----------------------------------------------------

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


func _box(parent: Node, size: Vector3, pos: Vector3, color: Color, node_name := "", glow := 0.0) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = _mat(color, glow)
	mesh.position = pos
	if node_name != "":
		mesh.name = node_name
	parent.add_child(mesh)
	return mesh


func _cylinder(parent: Node, radius_top: float, radius_bottom: float, height: float, pos: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius_top
	cyl.bottom_radius = radius_bottom
	cyl.height = height
	cyl.radial_segments = 12
	cyl.rings = 1
	mesh.mesh = cyl
	mesh.material_override = _mat(color, glow)
	mesh.position = pos
	parent.add_child(mesh)
	return mesh


## An invisible solid block the player (and the camera arm) cannot pass through.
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


func _label(text: String, pos: Vector3, pixel_size: float, color: Color, facing_y := 0.0, size := 48) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.rotation.y = facing_y
	label.pixel_size = pixel_size
	label.font_size = size
	label.modulate = color
	label.shaded = false
	add_child(label)
	return label


# ---- the room ------------------------------------------------------------

func _build_shell() -> void:
	_box(self, Vector3(8.6, 0.3, 6.6), Vector3(0, -0.15, 0), FLOOR, "Floor")
	_solid(Vector3(8.6, 0.3, 6.6), Vector3(0, -0.15, 0), "SolidFloor")
	_box(self, Vector3(8.6, 0.3, 6.6), Vector3(0, ROOM_HEIGHT + 0.15, 0), CEILING, "Ceiling")
	_solid(Vector3(8.6, 0.3, 6.6), Vector3(0, ROOM_HEIGHT + 0.15, 0), "SolidCeiling")

	var h := ROOM_HEIGHT
	var walls := {
		"WallNorth": [Vector3(8.6, h, 0.3), Vector3(0, h / 2.0, -ROOM_HALF_Z - 0.15)],
		"WallSouth": [Vector3(8.6, h, 0.3), Vector3(0, h / 2.0, ROOM_HALF_Z + 0.15)],
		"WallWest": [Vector3(0.3, h, 6.0), Vector3(-ROOM_HALF_X - 0.15, h / 2.0, 0)],
		"WallEast": [Vector3(0.3, h, 6.0), Vector3(ROOM_HALF_X + 0.15, h / 2.0, 0)],
	}
	for wall_name in walls:
		_box(self, walls[wall_name][0], walls[wall_name][1], WALL, wall_name)
		_solid(walls[wall_name][0], walls[wall_name][1], "Solid" + wall_name)

	# Dark wood panelling up to hip height, with a rail on top and crown moulding above.
	var t := 0.05
	_box(self, Vector3(8.0, 1.0, t), Vector3(0, 0.5, -ROOM_HALF_Z + t / 2.0), WAINSCOT, "PanelNorth")
	_box(self, Vector3(8.0, 1.0, t), Vector3(0, 0.5, ROOM_HALF_Z - t / 2.0), WAINSCOT, "PanelSouth")
	_box(self, Vector3(t, 1.0, 6.0), Vector3(-ROOM_HALF_X + t / 2.0, 0.5, 0), WAINSCOT, "PanelWest")
	_box(self, Vector3(t, 1.0, 6.0), Vector3(ROOM_HALF_X - t / 2.0, 0.5, 0), WAINSCOT, "PanelEast")
	for rail in [[Vector3(8.0, 0.05, 0.08), Vector3(0, 1.02, -ROOM_HALF_Z + 0.04)],
			[Vector3(8.0, 0.05, 0.08), Vector3(0, 1.02, ROOM_HALF_Z - 0.04)],
			[Vector3(0.08, 0.05, 6.0), Vector3(-ROOM_HALF_X + 0.04, 1.02, 0)],
			[Vector3(0.08, 0.05, 6.0), Vector3(ROOM_HALF_X - 0.04, 1.02, 0)]]:
		_box(self, rail[0], rail[1], TRIM)
	for crown in [[Vector3(8.0, 0.1, 0.1), Vector3(0, 3.05, -ROOM_HALF_Z + 0.05)],
			[Vector3(8.0, 0.1, 0.1), Vector3(0, 3.05, ROOM_HALF_Z - 0.05)],
			[Vector3(0.1, 0.1, 6.0), Vector3(-ROOM_HALF_X + 0.05, 3.05, 0)],
			[Vector3(0.1, 0.1, 6.0), Vector3(ROOM_HALF_X - 0.05, 3.05, 0)]]:
		_box(self, crown[0], crown[1], TRIM)

	# Rug under the desk and client chairs.
	_box(self, Vector3(3.8, 0.012, 3.0), Vector3(0, 0.006, -0.35), Color("#7a6a3a"), "RugBorder")
	_box(self, Vector3(3.5, 0.016, 2.7), Vector3(0, 0.008, -0.35), Color("#5a2420"), "Rug")


func _build_window() -> void:
	var x := ROOM_HALF_X - 0.03
	var z := -0.8
	_box(self, Vector3(0.03, 1.5, 1.3), Vector3(x + 0.01, 1.7, z), Color("#35507a"), "WindowPane", 0.7)
	for bar in [[Vector3(0.08, 0.08, 1.5), Vector3(x - 0.01, 2.49, z)], [Vector3(0.08, 0.08, 1.5), Vector3(x - 0.01, 0.91, z)],
			[Vector3(0.08, 1.66, 0.08), Vector3(x - 0.01, 1.7, z - 0.71)], [Vector3(0.08, 1.66, 0.08), Vector3(x - 0.01, 1.7, z + 0.71)],
			[Vector3(0.06, 1.5, 0.05), Vector3(x - 0.01, 1.7, z)]]:
		_box(self, bar[0], bar[1], TRIM)
	# Half-drawn venetian blind.
	for i in range(7):
		_box(self, Vector3(0.03, 0.05, 1.3), Vector3(x - 0.05, 2.38 - i * 0.09, z), Color("#cfc6a8"))
	_box(self, Vector3(0.22, 0.6, 1.3), Vector3(ROOM_HALF_X - 0.14, 0.4, z), Color("#2d2d30"), "Radiator")


func _build_door() -> void:
	var z := ROOM_HALF_Z - 0.04
	var x := 2.5
	_box(self, Vector3(1.2, 2.25, 0.04), Vector3(x, 1.125, z - 0.01), Color("#1f140c"), "DoorFrame")
	_box(self, Vector3(1.0, 2.1, 0.06), Vector3(x, 1.05, z - 0.03), Color("#2f1d11"), "Door")
	_box(self, Vector3(0.58, 0.8, 0.02), Vector3(x, 1.5, z - 0.07), Color("#c9a45a"), "DoorGlass", 0.4)
	_label("ATTORNEY AT LAW", Vector3(x, 1.52, z - 0.09), 0.0034, Color("#2a1a0c"), PI, 44)
	var knob := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.04
	sphere.height = 0.08
	knob.mesh = sphere
	knob.material_override = _mat(BRASS)
	knob.position = Vector3(x - 0.38, 1.0, z - 0.1)
	add_child(knob)


func _build_desk() -> void:
	var desk := Node3D.new()
	desk.name = "Desk"
	add_child(desk)
	var z := -1.3
	_box(desk, Vector3(1.9, 0.07, 0.95), Vector3(0, 0.765, z), WALNUT, "DeskTop")
	for side in [-1.0, 1.0]:
		_box(desk, Vector3(0.5, 0.73, 0.85), Vector3(side * 0.7, 0.365, z), WALNUT.darkened(0.15))
		for i in range(3):
			var y := 0.62 - i * 0.22
			_box(desk, Vector3(0.42, 0.18, 0.01), Vector3(side * 0.7, y, z + 0.43), WALNUT.lightened(0.12))
			_box(desk, Vector3(0.1, 0.02, 0.02), Vector3(side * 0.7, y, z + 0.44), BRASS)
	_box(desk, Vector3(0.9, 0.5, 0.03), Vector3(0, 0.5, z - 0.4), WALNUT.darkened(0.2))
	_solid(Vector3(1.9, 0.8, 0.95), Vector3(0, 0.4, z), "SolidDesk")
	_box(desk, Vector3(0.75, 0.012, 0.5), Vector3(0, 0.806, z + 0.1), Color("#1f3a2a"), "Blotter")

	# The case book: a leather ledger lying on the blotter.
	var book := Node3D.new()
	book.name = "CaseBook"
	book.position = Vector3(0, 0.812, z + 0.1)
	add_child(book)
	var cover := Color("#24412f")
	_box(book, Vector3(0.44, 0.012, 0.32), Vector3(0, 0.006, 0), cover)
	_box(book, Vector3(0.44, 0.012, 0.32), Vector3(0, 0.044, 0), cover)
	_box(book, Vector3(0.42, 0.034, 0.30), Vector3(0.01, 0.025, 0), PAPER)
	_box(book, Vector3(0.025, 0.05, 0.32), Vector3(-0.2175, 0.025, 0), cover.darkened(0.3))
	_box(book, Vector3(0.22, 0.002, 0.07), Vector3(0.0, 0.051, 0), BRASS)
	var title := Label3D.new()
	title.text = "CASE BOOK"
	title.pixel_size = 0.0016
	title.font_size = 40
	title.modulate = Color("#3a2a08")
	title.shaded = false
	title.rotation_degrees = Vector3(-90, 0, 0)
	title.position = Vector3(0.0, 0.0535, 0.0)
	book.add_child(title)
	_box(book, Vector3(0.015, 0.003, 0.16), Vector3(0.1, 0.0, 0.2), Color("#8c2b22"))

	# Lamp, telephone, typewriter, papers, ink.
	_cylinder(desk, 0.1, 0.1, 0.03, Vector3(0.75, 0.83, z - 0.2), Color("#2d2820"))
	_cylinder(desk, 0.015, 0.015, 0.34, Vector3(0.75, 1.0, z - 0.2), BRASS)
	_cylinder(desk, 0.06, 0.15, 0.15, Vector3(0.75, 1.2, z - 0.2), Color("#d8a24a"), 0.9)
	_cylinder(desk, 0.08, 0.1, 0.05, Vector3(-0.75, 0.83, z - 0.15), Color("#141414"))
	_cylinder(desk, 0.015, 0.015, 0.2, Vector3(-0.75, 0.96, z - 0.15), Color("#141414"))
	_cylinder(desk, 0.04, 0.04, 0.02, Vector3(-0.75, 1.07, z - 0.15), Color("#141414"))
	_box(desk, Vector3(0.06, 0.03, 0.14), Vector3(-0.62, 0.95, z - 0.15), Color("#141414"))
	_box(desk, Vector3(0.34, 0.12, 0.26), Vector3(-0.5, 0.86, z + 0.25), Color("#2b2d2f"), "Typewriter")
	_box(desk, Vector3(0.2, 0.15, 0.006), Vector3(-0.5, 1.0, z + 0.13), PAPER)
	_box(desk, Vector3(0.3, 0.03, 0.22), Vector3(0.5, 0.83, z + 0.25), PAPER)
	_box(desk, Vector3(0.28, 0.02, 0.2), Vector3(0.52, 0.855, z + 0.27), PAPER.darkened(0.08))
	_cylinder(desk, 0.035, 0.04, 0.05, Vector3(0.28, 0.83, z - 0.25), Color("#101012"))
	_box(desk, Vector3(0.36, 0.05, 0.05), Vector3(0.0, 0.84, z + 0.4), BRASS, "Nameplate")


func _build_chairs() -> void:
	# The desk chair faces the desk (south); the main client chair sits square in front of it.
	_chair(Vector3(0.0, 0.0, -2.45), PI, Color("#5a2a22"), true)
	_chair(Vector3(-1.45, 0.0, 0.5), -0.3, Color("#3a3f2c"), false)
	_chair(Vector3(0.0, 0.0, -0.1), 0.0, Color("#3a3f2c"), false)


## A chair that faces north (toward -z) when rotation is zero.
func _chair(pos: Vector3, rot_y: float, color: Color, big: bool) -> void:
	var chair := Node3D.new()
	chair.position = pos
	chair.rotation.y = rot_y
	add_child(chair)
	var s := 0.6 if big else 0.5
	_box(chair, Vector3(s, 0.08, s), Vector3(0, 0.48, 0), color)
	_box(chair, Vector3(s, 0.7 if big else 0.55, 0.07), Vector3(0, 0.85 if big else 0.8, s / 2.0), color.darkened(0.1))
	for dx in [-1.0, 1.0]:
		for dz in [-1.0, 1.0]:
			_cylinder(chair, 0.025, 0.025, 0.46, Vector3(dx * (s / 2.0 - 0.05), 0.23, dz * (s / 2.0 - 0.05)), Color("#241810"))
	_solid(Vector3(s, 1.0, s), pos + Vector3(0, 0.5, 0), "SolidChair")


func _build_bookcase() -> void:
	var x := -3.775
	var z := -0.5
	var case_root := Node3D.new()
	case_root.name = "Bookcase"
	add_child(case_root)
	_box(case_root, Vector3(0.45, 2.5, 0.05), Vector3(x, 1.25, z - 1.3), WALNUT)
	_box(case_root, Vector3(0.45, 2.5, 0.05), Vector3(x, 1.25, z + 1.3), WALNUT)
	_box(case_root, Vector3(0.03, 2.5, 2.6), Vector3(-3.985, 1.25, z), WALNUT.darkened(0.25))
	_box(case_root, Vector3(0.5, 0.05, 2.65), Vector3(x + 0.02, 2.525, z), WALNUT.lightened(0.05))
	for y in [0.12, 0.62, 1.12, 1.62, 2.12]:
		_box(case_root, Vector3(0.42, 0.04, 2.55), Vector3(x, y, z), WALNUT.lightened(0.08))
	_solid(Vector3(0.45, 2.5, 2.6), Vector3(x, 1.25, z), "SolidBookcase")

	# Filler books: one draw call. Colours and sizes come from a fixed seed so the shelf is always the same.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1940
	var palette := [Color("#6b2e2a"), Color("#2e4a3a"), Color("#2d3b57"), Color("#5a4630"), Color("#74683f"),
			Color("#3b2a3f"), Color("#4a4a4a"), Color("#7a5a3a")]
	var transforms: Array = []
	var colors: Array = []
	var gap_level := 2   # the law book's shelf keeps a gap for it
	for level in range(5):
		var y_top: float = [0.14, 0.64, 1.14, 1.64, 2.14][level]
		var zc: float = z - 1.22
		while zc < z + 1.18:
			var w := rng.randf_range(0.035, 0.07)
			var h := rng.randf_range(0.26, 0.4)
			if level == gap_level and zc > z - 0.2 and zc < z + 0.2:
				zc = z + 0.2
				continue
			var depth := rng.randf_range(0.2, 0.27)
			transforms.append(Transform3D(Basis.from_scale(Vector3(depth, h, w)), Vector3(x - 0.02, y_top + h / 2.0, zc + w / 2.0)))
			colors.append(palette[rng.randi_range(0, palette.size() - 1)])
			zc += w + rng.randf_range(0.0, 0.012)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	multi.mesh = unit
	multi.instance_count = transforms.size()
	for i in transforms.size():
		multi.set_instance_transform(i, transforms[i])
		multi.set_instance_color(i, colors[i])
	var books := MultiMeshInstance3D.new()
	books.name = "ShelfBooks"
	books.multimesh = multi
	var book_mat := StandardMaterial3D.new()
	book_mat.vertex_color_use_as_albedo = true
	book_mat.roughness = 0.9
	books.material_override = book_mat
	case_root.add_child(books)

	# The law book: taller than its neighbours, burgundy with gold bands, pulled out a little.
	var law := Node3D.new()
	law.name = "LawBook"
	law.position = Vector3(x + 0.07, 1.14, z)
	add_child(law)
	var burgundy := Color("#5a1f26")
	_box(law, Vector3(0.27, 0.44, 0.12), Vector3(0, 0.22, 0), burgundy)
	_box(law, Vector3(0.275, 0.03, 0.125), Vector3(0, 0.06, 0), BRASS)
	_box(law, Vector3(0.275, 0.03, 0.125), Vector3(0, 0.38, 0), BRASS)
	_box(law, Vector3(0.28, 0.1, 0.07), Vector3(0, 0.22, 0), BRASS.darkened(0.1))


func _build_decor() -> void:
	# Filing cabinets against the north wall.
	for cx in [-2.95, -2.35]:
		_box(self, Vector3(0.55, 1.35, 0.6), Vector3(cx, 0.675, -2.68), Color("#4a5248"), "Cabinet")
		for i in range(3):
			var y := 0.3 + i * 0.38
			_box(self, Vector3(0.48, 0.02, 0.01), Vector3(cx, y + 0.17, -2.375), Color("#2a2f29"))
			_box(self, Vector3(0.12, 0.025, 0.025), Vector3(cx, y, -2.37), BRASS)
		_solid(Vector3(0.55, 1.35, 0.6), Vector3(cx, 0.675, -2.68), "SolidCabinet")

	# Coat rack with a trench coat and a hat.
	_cylinder(self, 0.22, 0.24, 0.04, Vector3(3.4, 0.02, -2.4), Color("#241810"))
	_cylinder(self, 0.025, 0.025, 1.8, Vector3(3.4, 0.9, -2.4), Color("#241810"))
	_box(self, Vector3(0.5, 0.85, 0.14), Vector3(3.4, 1.3, -2.4), Color("#3a3328"), "Coat")
	_cylinder(self, 0.21, 0.21, 0.015, Vector3(3.4, 1.8, -2.4), Color("#2b2722"))
	_cylinder(self, 0.11, 0.11, 0.12, Vector3(3.4, 1.87, -2.4), Color("#2b2722"))
	_solid(Vector3(0.5, 1.8, 0.3), Vector3(3.4, 0.9, -2.4), "SolidCoatRack")

	# Potted plant by the door, waste bin by the desk.
	_cylinder(self, 0.2, 0.15, 0.35, Vector3(-3.4, 0.175, 2.3), Color("#8a4a2e"))
	for i in range(5):
		var leaf := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.16
		sphere.height = 0.5
		leaf.mesh = sphere
		leaf.material_override = _mat(Color("#2f5a33"))
		leaf.position = Vector3(-3.4 + cos(i * 1.26) * 0.12, 0.65 + (i % 2) * 0.18, 2.3 + sin(i * 1.26) * 0.12)
		leaf.rotation = Vector3(0.3 * cos(i), 0, 0.4 * sin(i))
		add_child(leaf)
	_solid(Vector3(0.45, 0.9, 0.45), Vector3(-3.4, 0.45, 2.3), "SolidPlant")
	_cylinder(self, 0.14, 0.12, 0.3, Vector3(1.5, 0.15, -1.45), Color("#2b2d2f"))

	# Wall clock and framed certificates on the north wall.
	var clock := Node3D.new()
	clock.position = Vector3(0, 2.4, -ROOM_HALF_Z + 0.04)
	clock.rotation.x = PI / 2.0
	add_child(clock)
	_cylinder(clock, 0.27, 0.27, 0.04, Vector3.ZERO, Color("#2a1d13"))
	_cylinder(clock, 0.23, 0.23, 0.05, Vector3.ZERO, Color("#ede6d3"))
	var hand_h := _box(clock, Vector3(0.02, 0.01, 0.14), Vector3(0.0, -0.03, -0.07), Color("#1a1a1a"))
	hand_h.rotation.y = 0.5
	var hand_m := _box(clock, Vector3(0.015, 0.01, 0.19), Vector3(0.0, -0.032, 0.095), Color("#1a1a1a"))
	hand_m.rotation.y = -0.4
	for fx in [-1.7, 1.7]:
		_box(self, Vector3(0.75, 0.55, 0.03), Vector3(fx, 1.95, -ROOM_HALF_Z + 0.03), TRIM, "Frame")
		_box(self, Vector3(0.65, 0.45, 0.01), Vector3(fx, 1.95, -ROOM_HALF_Z + 0.05), PAPER, "Certificate")
	_label("ADMITTED TO THE BAR", Vector3(-1.7, 1.95, -ROOM_HALF_Z + 0.06), 0.0016, Color("#3a2a18"), 0.0, 36)
	_label("DOCTOR OF LAWS", Vector3(1.7, 1.95, -ROOM_HALF_Z + 0.06), 0.0016, Color("#3a2a18"), 0.0, 36)

	# Ceiling light.
	_cylinder(self, 0.02, 0.02, 0.35, Vector3(0, ROOM_HEIGHT - 0.175, 0), TRIM)
	_cylinder(self, 0.1, 0.32, 0.2, Vector3(0, ROOM_HEIGHT - 0.45, 0), Color("#e8c98a"), 0.8)


func _build_lights() -> void:
	_omni("CeilingLight", Vector3(0, 2.55, 0), Color(1.0, 0.84, 0.6), 1.2, 8.0)
	_omni("DeskLamp", Vector3(0.75, 1.15, -1.5), Color(1.0, 0.78, 0.5), 0.8, 3.2)
	_omni("ShelfLight", Vector3(-3.0, 1.9, -0.5), Color(1.0, 0.8, 0.55), 0.5, 2.6)
	_omni("WindowLight", Vector3(3.4, 1.7, -0.8), Color(0.55, 0.65, 0.9), 0.35, 3.2)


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
