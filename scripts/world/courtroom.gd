extends Node3D
## A 1940s county courtroom, built from simple shapes in code and packed into a few meshes
## (one for the room, one for the glowing parts, one per animated figure part).
##
## Local layout, in metres: x -7..7 (west to east), z -9..9 (north to south), ceiling 5.6.
## The judge's bench is against the north wall, the public doors are in the south wall.
## The player's side (the defence) is on the west, the prosecution on the east next to the
## jury box. The trial plays out here: the screen reports what happens and the stage reacts with
## camera cuts and figures that nod, shake their heads, argue and bang the gavel.

const ColorBatch := preload("res://scripts/world/color_batch.gd")
const RoomFill := preload("res://scripts/world/room_fill.gd")
const FigureScript := preload("res://scripts/world/court_figure.gd")
const CharacterLibrary := preload("res://scripts/world/character_library.gd")

const HALF_X := 7.0
const HALF_Z := 9.0
const HEIGHT := 5.6

const PLASTER := Color("#7a6f58")
const PANEL := Color("#3b2616")
const PANEL_LIGHT := Color("#4c321e")
const TRIM := Color("#241509")
const FLOOR := Color("#4a3018")
const CARPET := Color("#2f4a38")
const RUG := Color("#5a2320")
const BRASS := Color("#b08d3c")
const CEILING := Color("#8a7f66")
const LEATHER := Color("#3a1f17")
const PAPER := Color("#e6dcc0")

const JUROR_SEATS := 12
## How far (as a share of the field of view) the camera tips down to centre the shot above the panel.
const FRAME_DROP := 0.13
const SHOTS := ["wide", "judge", "jury", "witness", "prosecutor", "defense"]

var camera: Camera3D
var judge: Node3D
var prosecutor: Node3D
var witness: Node3D
var jurors: Array[Node3D] = []
var current_shot := ""

var _room := ColorBatch.new()
var _glow := ColorBatch.new()
var _shots := {}
var _sequence: Tween
var _defense_model: Node3D


func _ready() -> void:
	_build_shell()
	_build_windows()
	_build_bench()
	_build_witness_stand()
	_build_court_staff_desks()
	_build_jury_box()
	_build_counsel_tables()
	_build_bar_and_gallery()
	_build_doors()
	_build_ceiling()
	var room_mesh: MeshInstance3D = _room.build_node("Room")
	room_mesh.material_override = RoomFill.material()
	add_child(room_mesh)
	add_child(_glow.build_node("Glow", true))
	_build_lights()
	_build_figures()
	_build_camera()


# ---- the room ------------------------------------------------------------

func _build_shell() -> void:
	var r := _room
	r.add_box(Vector3(0, -0.1, 0), Vector3(14.6, 0.2, 18.6), FLOOR)
	# Plank lines.
	for i in range(-6, 7):
		r.add_box(Vector3(i + 0.5 - 0.5, 0.003, 0), Vector3(0.025, 0.004, 18.0), FLOOR.darkened(0.25))
	r.add_box(Vector3(0, 0.006, -2.6), Vector3(9.0, 0.012, 5.6), RUG)
	r.add_box(Vector3(0, 0.009, -2.6), Vector3(8.5, 0.012, 5.1), RUG.lightened(0.08))
	r.add_box(Vector3(0, 0.006, 6.0), Vector3(2.0, 0.012, 6.4), CARPET)
	r.add_box(Vector3(0, HEIGHT + 0.1, 0), Vector3(14.6, 0.2, 18.6), CEILING)
	var walls := [
		[Vector3(14.6, HEIGHT, 0.3), Vector3(0, HEIGHT / 2.0, -HALF_Z - 0.15)],
		[Vector3(14.6, HEIGHT, 0.3), Vector3(0, HEIGHT / 2.0, HALF_Z + 0.15)],
		[Vector3(0.3, HEIGHT, 18.0), Vector3(-HALF_X - 0.15, HEIGHT / 2.0, 0)],
		[Vector3(0.3, HEIGHT, 18.0), Vector3(HALF_X + 0.15, HEIGHT / 2.0, 0)],
	]
	for w in walls:
		r.add_box(w[1], w[0], PLASTER)
	# Dark wood panelling to shoulder height, a rail on top and a crown moulding under the ceiling.
	var t := 0.08
	var ph := 2.3
	r.add_box(Vector3(0, ph / 2.0, -HALF_Z + t / 2.0), Vector3(14.0, ph, t), PANEL)
	r.add_box(Vector3(0, ph / 2.0, HALF_Z - t / 2.0), Vector3(14.0, ph, t), PANEL)
	r.add_box(Vector3(-HALF_X + t / 2.0, ph / 2.0, 0), Vector3(t, ph, 18.0), PANEL)
	r.add_box(Vector3(HALF_X - t / 2.0, ph / 2.0, 0), Vector3(t, ph, 18.0), PANEL)
	for i in range(-6, 7):  # raised panels on the long walls
		r.add_box(Vector3(-HALF_X + t + 0.01, 1.1, i * 1.3), Vector3(0.02, 1.4, 1.0), PANEL_LIGHT)
		r.add_box(Vector3(HALF_X - t - 0.01, 1.1, i * 1.3), Vector3(0.02, 1.4, 1.0), PANEL_LIGHT)
	for rail in [[Vector3(14.0, 0.08, 0.1), Vector3(0, ph, -HALF_Z + 0.05)], [Vector3(14.0, 0.08, 0.1), Vector3(0, ph, HALF_Z - 0.05)],
			[Vector3(0.1, 0.08, 18.0), Vector3(-HALF_X + 0.05, ph, 0)], [Vector3(0.1, 0.08, 18.0), Vector3(HALF_X - 0.05, ph, 0)]]:
		r.add_box(rail[1], rail[0], TRIM)
	for crown in [[Vector3(14.0, 0.2, 0.2), Vector3(0, HEIGHT - 0.1, -HALF_Z + 0.1)], [Vector3(14.0, 0.2, 0.2), Vector3(0, HEIGHT - 0.1, HALF_Z - 0.1)],
			[Vector3(0.2, 0.2, 18.0), Vector3(-HALF_X + 0.1, HEIGHT - 0.1, 0)], [Vector3(0.2, 0.2, 18.0), Vector3(HALF_X - 0.1, HEIGHT - 0.1, 0)]]:
		r.add_box(crown[1], crown[0], TRIM)
	# Tall wood behind the bench.
	r.add_box(Vector3(0, 1.75, -HALF_Z + 0.1), Vector3(7.0, 3.5, 0.12), PANEL)
	for x in [-3.5, -1.75, 0.0, 1.75, 3.5]:
		r.add_box(Vector3(x, 1.75, -HALF_Z + 0.18), Vector3(0.12, 3.5, 0.1), TRIM)
	r.add_box(Vector3(0, 3.56, -HALF_Z + 0.17), Vector3(7.2, 0.14, 0.2), TRIM)


func _build_windows() -> void:
	var r := _room
	var x := -HALF_X + 0.1
	for z in [-5.4, -1.2, 3.0, 7.0]:
		r.add_box(Vector3(x, 3.5, z), Vector3(0.16, 3.0, 1.7), TRIM)
		r.add_box(Vector3(x - 0.02, 3.5, z), Vector3(0.04, 0.08, 1.5), TRIM)
		r.add_box(Vector3(x - 0.02, 3.5, z), Vector3(0.04, 2.8, 0.06), TRIM)
		_glow.add_box(Vector3(x + 0.05, 3.5, z), Vector3(0.03, 2.8, 1.5), Color("#34517f"))
		_glow.add_cylinder(Vector3(x + 0.05, 4.9, z), 0.75, 0.75, 0.03, Color("#34517f"), 10, Basis(Vector3.BACK, PI / 2.0))
		r.add_box(Vector3(x + 0.02, 2.0, z), Vector3(0.28, 0.1, 1.9), TRIM)  # sill
		# Muntins over the glass.
		r.add_box(Vector3(x + 0.07, 3.5, z), Vector3(0.02, 2.8, 0.05), TRIM)
		r.add_box(Vector3(x + 0.07, 3.0, z), Vector3(0.02, 0.05, 1.5), TRIM)
		r.add_box(Vector3(x + 0.07, 4.0, z), Vector3(0.02, 0.05, 1.5), TRIM)
	# Radiators under the windows.
	for z in [-5.4, -1.2, 3.0, 7.0]:
		r.add_box(Vector3(-HALF_X + 0.28, 0.45, z), Vector3(0.22, 0.7, 1.3), Color("#2a2a2e"))


const GAVEL_FILE := "res://assets/props/gavel.glb"
const GAVEL_SIZE := 0.34  ## longest side of the gavel and its block, in metres

var gavel: Node3D


## Puts the real gavel model on the bench. Returns false (and the code-built gavel is used) if the file is missing.
func _place_gavel(pos: Vector3) -> bool:
	if not ResourceLoader.exists(GAVEL_FILE):
		return false
	var scene := load(GAVEL_FILE) as PackedScene
	if scene == null:
		return false
	gavel = Node3D.new()
	gavel.name = "Gavel"
	gavel.position = pos
	add_child(gavel)
	# The model carries its own nested scales, so measure it in place and then scale a holder.
	var holder := Node3D.new()
	gavel.add_child(holder)
	var model: Node3D = scene.instantiate()
	holder.add_child(model)
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	var to_gavel := gavel.global_transform.affine_inverse()
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var box: AABB = to_gavel * mi.global_transform * mi.get_aabb()
		low = low.min(box.position)
		high = high.max(box.end)
	var size := high - low
	var factor := GAVEL_SIZE / maxf(size.x, maxf(size.y, size.z))
	holder.scale = Vector3.ONE * factor
	# Sit it on the bench top, centred on the spot.
	holder.position = -Vector3((low.x + high.x) * 0.5, low.y, (low.z + high.z) * 0.5) * factor
	return true


## The judge's arm comes down and the gavel taps the block.
func _judge_bangs() -> void:
	judge.bang()
	if gavel != null and is_inside_tree():
		var t := create_tween()
		t.tween_interval(0.2)
		t.tween_property(gavel, "rotation:z", 0.18, 0.05)
		t.tween_property(gavel, "rotation:z", 0.0, 0.07)
		t.tween_property(gavel, "rotation:z", 0.18, 0.05)
		t.tween_property(gavel, "rotation:z", 0.0, 0.1)


func _build_bench() -> void:
	var r := _room
	# Raised platform for the judge.
	r.add_box(Vector3(0, 0.45, -8.0), Vector3(7.2, 0.9, 2.0), PANEL)
	r.add_box(Vector3(0, 0.92, -8.0), Vector3(7.2, 0.04, 2.0), FLOOR.lightened(0.05))
	for step_x in [-0.8, 0.8]:
		r.add_box(Vector3(step_x * 4.0, 0.2, -6.8), Vector3(1.4, 0.4, 0.5), PANEL_LIGHT)
	# The bench itself: a front with wings and a top slab, low enough that the judge shows above it.
	r.add_box(Vector3(0, 1.35, -7.35), Vector3(4.6, 0.85, 0.35), PANEL_LIGHT)
	r.add_box(Vector3(0, 1.35, -7.17), Vector3(4.0, 0.65, 0.04), PANEL)
	r.add_box(Vector3(-2.15, 1.4, -8.05), Vector3(0.35, 0.95, 1.5), PANEL_LIGHT)
	r.add_box(Vector3(2.15, 1.4, -8.05), Vector3(0.35, 0.95, 1.5), PANEL_LIGHT)
	r.add_box(Vector3(0, 1.8, -7.7), Vector3(4.9, 0.07, 1.1), TRIM)
	# The judge's chair: leather, with a tall back.
	r.add_box(Vector3(0, 1.0, -8.0), Vector3(0.7, 0.1, 0.7), LEATHER)
	r.add_box(Vector3(0, 1.9, -8.5), Vector3(0.78, 1.7, 0.12), LEATHER)
	r.add_box(Vector3(0, 2.8, -8.5), Vector3(0.9, 0.16, 0.16), TRIM)
	# Gavel on its sound block, nameplate, water pitcher and a few papers.
	if not _place_gavel(Vector3(0.9, 1.835, -7.6)):
		r.add_cylinder(Vector3(0.9, 1.87, -7.6), 0.1, 0.1, 0.05, Color("#2a1a0f"), 8)
		r.add_cylinder(Vector3(0.9, 1.97, -7.6), 0.05, 0.05, 0.14, Color("#6a4528"), 6, Basis(Vector3.BACK, PI / 2.0))
		r.add_box(Vector3(0.9, 1.97, -7.6), Vector3(0.03, 0.03, 0.2), Color("#6a4528"))
	r.add_box(Vector3(-0.3, 1.86, -7.35), Vector3(0.5, 0.05, 0.04), BRASS)
	r.add_cylinder(Vector3(-1.5, 1.95, -7.8), 0.07, 0.09, 0.22, Color("#9fb2b8"), 8)
	r.add_box(Vector3(-0.8, 1.84, -7.7), Vector3(0.3, 0.012, 0.4), PAPER, Basis(Vector3.UP, 0.2))
	# The seal and a clock on the wall.
	r.add_cylinder(Vector3(0, 3.95, -HALF_Z + 0.28), 0.6, 0.6, 0.06, Color("#8a6d2e"), 14, Basis(Vector3.RIGHT, PI / 2.0))
	r.add_cylinder(Vector3(0, 3.95, -HALF_Z + 0.31), 0.46, 0.46, 0.04, Color("#b08d3c"), 14, Basis(Vector3.RIGHT, PI / 2.0))
	r.add_cylinder(Vector3(0, 3.95, -HALF_Z + 0.36), 0.2, 0.2, 0.04, Color("#6b5120"), 8, Basis(Vector3.RIGHT, PI / 2.0))
	r.add_cylinder(Vector3(0, 4.9, -HALF_Z + 0.3), 0.35, 0.35, 0.05, TRIM, 14, Basis(Vector3.RIGHT, PI / 2.0))
	r.add_cylinder(Vector3(0, 4.9, -HALF_Z + 0.33), 0.3, 0.3, 0.04, PAPER, 14, Basis(Vector3.RIGHT, PI / 2.0))
	r.add_box(Vector3(0, 4.95, -HALF_Z + 0.36), Vector3(0.02, 0.2, 0.01), TRIM)
	r.add_box(Vector3(0.07, 4.9, -HALF_Z + 0.36), Vector3(0.14, 0.02, 0.01), TRIM)
	# Flags: the US flag to the left of the judge, the New York flag to the right.
	_flag(Vector3(-3.4, 0, -8.7), true)
	_flag(Vector3(3.4, 0, -8.7), false)


func _flag(base: Vector3, american: bool) -> void:
	var r := _room
	r.add_cylinder(base + Vector3(0, 1.8, 0), 0.03, 0.04, 3.6, Color("#4a3320"), 6)
	r.add_cylinder(base + Vector3(0, 3.65, 0), 0.06, 0.06, 0.1, BRASS, 6)
	r.add_box(base + Vector3(0, 0.1, 0), Vector3(0.4, 0.2, 0.4), Color("#2a1a0f"))
	var cloth := base + Vector3(0.0, 2.9, 0.1)
	if american:
		for i in range(7):
			var stripe := Color("#a5322b") if i % 2 == 0 else Color("#e8e4d6")
			r.add_box(cloth + Vector3(0, 0.27 - i * 0.09, 0), Vector3(0.9, 0.09, 0.04), stripe)
		r.add_box(cloth + Vector3(-0.2, 0.18, 0.005), Vector3(0.5, 0.36, 0.045), Color("#223461"))
	else:
		r.add_box(cloth, Vector3(0.9, 0.62, 0.04), Color("#223461"))
		r.add_cylinder(cloth + Vector3(0, 0, 0.03), 0.17, 0.17, 0.02, Color("#c9a64a"), 8, Basis(Vector3.RIGHT, PI / 2.0))
		r.add_box(cloth + Vector3(0, -0.2, 0.025), Vector3(0.6, 0.07, 0.02), Color("#e8e4d6"))


func _build_witness_stand() -> void:
	var r := _room
	var c := Vector3(3.9, 0, -6.6)
	r.add_box(c + Vector3(0, 0.25, 0), Vector3(1.7, 0.5, 1.7), PANEL)
	r.add_box(c + Vector3(0, 0.51, 0), Vector3(1.7, 0.03, 1.7), FLOOR.lightened(0.05))
	# A chest-high panelled box around the witness, open on the side facing the room.
	r.add_box(c + Vector3(0, 1.05, -0.8), Vector3(1.7, 1.1, 0.1), PANEL_LIGHT)
	r.add_box(c + Vector3(0.8, 1.05, 0), Vector3(0.1, 1.1, 1.5), PANEL_LIGHT)
	r.add_box(c + Vector3(-0.8, 0.9, 0.35), Vector3(0.1, 0.8, 0.9), PANEL_LIGHT)
	r.add_box(c + Vector3(-0.8, 1.31, 0.35), Vector3(0.14, 0.04, 0.96), TRIM)
	r.add_box(c + Vector3(-0.15, 0.9, 0.78), Vector3(1.3, 0.8, 0.1), PANEL_LIGHT)
	r.add_box(c + Vector3(-0.15, 1.31, 0.78), Vector3(1.34, 0.04, 0.14), TRIM)
	r.add_box(c + Vector3(0, 0.76, -0.1), Vector3(0.5, 0.06, 0.5), LEATHER)
	r.add_box(c + Vector3(0, 1.1, -0.38), Vector3(0.5, 0.65, 0.07), LEATHER)
	r.add_box(c + Vector3(-1.3, 0.12, 0.3), Vector3(0.7, 0.25, 0.8), PANEL_LIGHT)  # the step


func _build_court_staff_desks() -> void:
	var r := _room
	for desk in [[Vector3(-2.3, 0, -5.8), "clerk"], [Vector3(1.6, 0, -5.8), "reporter"]]:
		var p: Vector3 = desk[0]
		r.add_box(p + Vector3(0, 0.4, 0), Vector3(1.6, 0.8, 0.85), PANEL_LIGHT)
		r.add_box(p + Vector3(0, 0.82, 0), Vector3(1.7, 0.05, 0.95), TRIM)
		r.add_box(p + Vector3(0.2, 0.86, 0.1), Vector3(0.4, 0.04, 0.3), PAPER, Basis(Vector3.UP, 0.15))
		r.add_box(p + Vector3(0, 0.45, -0.75), Vector3(0.45, 0.06, 0.45), LEATHER)
		r.add_box(p + Vector3(0, 0.75, -0.97), Vector3(0.45, 0.6, 0.06), LEATHER)
		r.add_box(p + Vector3(0, 0.22, -0.75), Vector3(0.06, 0.44, 0.06), TRIM)
	# The stenotype on the reporter's desk.
	r.add_box(Vector3(1.6, 0.97, -5.75), Vector3(0.3, 0.2, 0.25), Color("#202024"))
	r.add_box(Vector3(1.6, 1.08, -5.72), Vector3(0.2, 0.04, 0.16), Color("#d8d2bd"))
	# The exhibit table, where the evidence is laid out.
	r.add_box(Vector3(-0.35, 0.75, -3.9), Vector3(1.3, 0.06, 0.8), PANEL_LIGHT)
	for lx in [-0.9, 0.2]:
		for lz in [-4.2, -3.6]:
			r.add_box(Vector3(lx, 0.36, lz), Vector3(0.06, 0.72, 0.06), TRIM)
	r.add_box(Vector3(-0.5, 0.79, -3.9), Vector3(0.3, 0.025, 0.4), PAPER, Basis(Vector3.UP, 0.3))
	r.add_box(Vector3(0.0, 0.83, -3.85), Vector3(0.25, 0.1, 0.18), Color("#5a4630"))


func _build_jury_box() -> void:
	var r := _room
	for row in range(2):
		var x := 5.6 + row * 0.8
		var level := 0.3 + row * 0.3
		r.add_box(Vector3(x, level / 2.0, -2.4), Vector3(0.9, level, 5.2), PANEL)
		r.add_box(Vector3(x, level + 0.01, -2.4), Vector3(0.9, 0.02, 5.2), FLOOR.lightened(0.06))
	r.add_box(Vector3(6.85, 1.3, -2.4), Vector3(0.1, 2.0, 5.2), PANEL)  # back wall panelling
	# The front rail, with a gate at the south end.
	r.add_box(Vector3(5.0, 0.55, -2.4), Vector3(0.08, 0.55, 5.2), PANEL_LIGHT)
	r.add_box(Vector3(4.98, 0.86, -2.4), Vector3(0.14, 0.05, 5.3), TRIM)
	for i in range(7):
		r.add_box(Vector3(4.98, 0.5, -4.9 + i * 0.83), Vector3(0.06, 0.04, 0.06), TRIM)
	for i in range(JUROR_SEATS):
		var seat := juror_seat_position(i)
		r.add_box(seat + Vector3(0, 0.46 - 0.5 + 0.02, 0), Vector3(0.55, 0.06, 0.55), LEATHER)
		r.add_box(seat + Vector3(0.28, 0.8 - 0.5, 0), Vector3(0.07, 0.6, 0.55), LEATHER)


## Where juror 0..11 sits: two rows of six on the east side, facing west.
func juror_seat_position(index: int) -> Vector3:
	var row := index / 6
	var column := index % 6
	var level := 0.3 + row * 0.3
	return Vector3(5.6 + row * 0.8, level + 0.5, -4.4 + column * 0.8)


func _build_counsel_tables() -> void:
	var r := _room
	for table in [Vector3(-2.6, 0, -1.9), Vector3(1.7, 0, -1.9)]:
		r.add_box(table + Vector3(0, 0.76, 0), Vector3(2.6, 0.07, 0.95), PANEL_LIGHT)
		r.add_box(table + Vector3(0, 0.38, 0.4), Vector3(2.5, 0.72, 0.06), PANEL)
		for sx in [-1.2, 1.2]:
			r.add_box(table + Vector3(sx, 0.38, 0), Vector3(0.07, 0.72, 0.85), PANEL)
		r.add_box(table + Vector3(-0.7, 0.8, 0.05), Vector3(0.4, 0.04, 0.3), PAPER, Basis(Vector3.UP, 0.2))
		r.add_box(table + Vector3(0.5, 0.82, -0.05), Vector3(0.32, 0.07, 0.24), Color("#4a3a28"))
		r.add_cylinder(table + Vector3(0.95, 0.87, 0.1), 0.035, 0.03, 0.1, Color("#aebfc6"), 6)
		# Two chairs behind each table.
		for cx in [-0.7, 0.7]:
			var chair: Vector3 = table + Vector3(cx, 0, 0.95)
			r.add_box(chair + Vector3(0, 0.46, 0), Vector3(0.5, 0.06, 0.5), LEATHER)
			r.add_box(chair + Vector3(0, 0.78, 0.25), Vector3(0.5, 0.6, 0.06), LEATHER)
			r.add_box(chair + Vector3(0, 0.22, 0), Vector3(0.06, 0.44, 0.06), TRIM)


func _build_bar_and_gallery() -> void:
	var r := _room
	var z := 2.6
	# The bar: a low wooden railing across the room, with a gate left half open in the middle.
	for side in [-1.0, 1.0]:
		var x0: float = 0.8 * side
		var width := HALF_X - 0.8
		r.add_box(Vector3(x0 + side * width / 2.0, 0.5, z), Vector3(width, 0.9, 0.1), PANEL_LIGHT)
		r.add_box(Vector3(x0 + side * width / 2.0, 0.97, z), Vector3(width, 0.06, 0.18), TRIM)
		r.add_box(Vector3(x0, 0.52, z), Vector3(0.14, 1.05, 0.14), TRIM)
	r.add_box(Vector3(-0.55, 0.5, z + 0.35), Vector3(0.1, 0.85, 0.75), PANEL_LIGHT, Basis(Vector3.UP, 0.5))  # the gate leaf
	# Gallery benches in two blocks with a carpeted aisle between them.
	for block in [-1.0, 1.0]:
		var cx: float = block * 3.75
		for row in range(5):
			var bz := 4.2 + row * 1.1
			r.add_box(Vector3(cx, 0.45, bz), Vector3(4.8, 0.07, 0.48), PANEL_LIGHT)
			r.add_box(Vector3(cx, 0.85, bz + 0.26), Vector3(4.8, 0.7, 0.07), PANEL)
			r.add_box(Vector3(cx - 2.35, 0.22, bz), Vector3(0.07, 0.44, 0.45), TRIM)
			r.add_box(Vector3(cx + 2.35, 0.22, bz), Vector3(0.07, 0.44, 0.45), TRIM)
			r.add_box(Vector3(cx, 0.22, bz), Vector3(0.07, 0.44, 0.45), TRIM)
	# A coat rack by the doors, and a wall clock above them.
	r.add_box(Vector3(-5.8, 0.85, 8.6), Vector3(0.06, 1.7, 0.06), TRIM)
	for i in range(4):
		r.add_box(Vector3(-5.8 + (i - 1.5) * 0.18, 1.62, 8.6), Vector3(0.1, 0.04, 0.04), BRASS)
	r.add_cylinder(Vector3(0, 4.3, HALF_Z - 0.2), 0.35, 0.35, 0.05, TRIM, 14, Basis(Vector3.RIGHT, PI / 2.0))
	r.add_cylinder(Vector3(0, 4.3, HALF_Z - 0.23), 0.3, 0.3, 0.04, PAPER, 14, Basis(Vector3.RIGHT, PI / 2.0))
	r.add_box(Vector3(0, 4.35, HALF_Z - 0.26), Vector3(0.02, 0.2, 0.01), TRIM)


func _build_doors() -> void:
	var r := _room
	var z := HALF_Z - 0.1
	r.add_box(Vector3(0, 1.4, z), Vector3(3.0, 2.8, 0.14), TRIM)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.68
		r.add_box(Vector3(x, 1.3, z - 0.04), Vector3(1.3, 2.6, 0.08), Color("#2f1c10"))
		r.add_box(Vector3(x, 1.7, z - 0.09), Vector3(0.9, 1.1, 0.03), PANEL_LIGHT)
		r.add_box(Vector3(x, 0.7, z - 0.09), Vector3(0.9, 0.8, 0.03), PANEL_LIGHT)
		r.add_box(Vector3(side * 0.12, 1.2, z - 0.1), Vector3(0.05, 0.3, 0.04), BRASS)


func _build_ceiling() -> void:
	var r := _room
	for z in [-6.0, -2.0, 2.0, 6.0]:
		r.add_box(Vector3(0, HEIGHT - 0.16, z), Vector3(14.0, 0.28, 0.34), TRIM)
	for x in [-3.5, 3.5]:
		r.add_box(Vector3(x, HEIGHT - 0.14, 0), Vector3(0.28, 0.24, 18.0), TRIM)
	# Pendant lamps hang from chains over the well and the gallery.
	for lamp in pendant_positions():
		r.add_cylinder(lamp + Vector3(0, 1.1, 0), 0.015, 0.015, 2.0, TRIM, 4)
		r.add_cylinder(lamp, 0.12, 0.45, 0.4, Color("#2a3a30"), 10)
		_glow.add_cylinder(lamp + Vector3(0, -0.2, 0), 0.38, 0.38, 0.03, Color("#ffd89a"), 10)


func pendant_positions() -> Array:
	var out: Array = []
	for z in [-4.0, 1.0, 6.0]:
		for x in [-3.0, 3.0]:
			out.append(Vector3(x, 3.6, z))
	return out


func _build_lights() -> void:
	# Five lights, no shadows: every light makes each nearby object draw again on a phone.
	# QA pass: the room was too dark to read faces, so every light is stronger, and two soft wide fills
	# (a cool one from the windows' side, a warm one on the faces) lift the shadows without flattening
	# the mood. Still no shadows.
	_omni("BenchLight", Vector3(0, 3.6, -6.0), Color(1.0, 0.82, 0.58), 4.6, 12.0)
	_omni("WellLight", Vector3(0.0, 3.8, -1.5), Color(1.0, 0.84, 0.62), 5.2, 14.0)
	_omni("GalleryLight", Vector3(0, 3.8, 6.0), Color(1.0, 0.82, 0.6), 3.8, 13.0)
	_omni("WindowLight", Vector3(-5.6, 3.5, -1.0), Color(0.55, 0.68, 0.95), 2.6, 11.0)
	_omni("JudgeLight", Vector3(0.0, 3.0, -6.6), Color(1.0, 0.88, 0.68), 4.2, 7.0)
	_omni("FaceFill", Vector3(0.0, 2.2, 2.2), Color(1.0, 0.9, 0.78), 3.0, 12.0)
	_omni("JuryFill", Vector3(3.4, 2.6, -2.4), Color(0.95, 0.88, 0.78), 2.2, 8.0)


func _omni(light_name: String, pos: Vector3, color: Color, energy: float, light_range: float) -> void:
	var light := OmniLight3D.new()
	light.name = light_name
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = false
	add_child(light)


# ---- the people ----------------------------------------------------------

func _figure(figure_name: String, kind: String, seed_value: int, pos: Vector3, yaw: float, seated: bool, animated := false) -> Node3D:
	var figure: Node3D = CharacterLibrary.new_figure_for_kind(kind)
	figure.name = figure_name
	figure.position = pos
	figure.rotation.y = yaw
	add_child(figure)
	figure.setup(kind, seed_value, seated, animated)
	return figure


func _build_figures() -> void:
	judge = _figure("Judge", "judge", 11, Vector3(0, 1.0, -8.05), PI, true, true)
	_figure("Clerk", "clerk", 12, Vector3(-2.3, 0.0, -6.55), PI, true)
	_figure("Reporter", "reporter", 13, Vector3(1.6, 0.0, -6.55), PI, true)
	witness = _figure("Witness", "witness", 14, Vector3(3.9, 0.5, -6.65), PI / 2.0 + 0.4, true, true)
	witness.visible = false
	prosecutor = _figure("Prosecutor", "prosecutor", 15, prosecutor_stand(), 0.0, false, true)
	_figure("Bailiff", "bailiff", 16, Vector3(4.2, 0.0, 1.5), PI / 2.0, false)
	for i in range(JUROR_SEATS):
		var seat := juror_seat_position(i)
		var juror := _figure("Juror%d" % (i + 1), "juror", 100 + i * 7, seat + Vector3(0, -0.5 + 0.02, 0), PI / 2.0, true)
		jurors.append(juror)
	# A scattering of spectators in the gallery.
	var spectators := [[-1, 0, 1.2], [-1, 0, 3.0], [-1, 2, 0.4], [1, 1, 2.0], [1, 3, 1.1], [1, 3, 3.4], [-1, 4, 2.4]]
	for i in range(spectators.size()):
		var s: Array = spectators[i]
		var x: float = s[0] * 3.75 + (float(s[2]) - 2.0) * 0.95
		var z: float = 4.2 + s[1] * 1.1
		_figure("Spectator%d" % (i + 1), "spectator", 300 + i * 5, Vector3(x, 0.0, z + 0.03), 0.0, true)
	# The player's lawyer stands at the defence table (a light stand-in figure: the street model is far heavier).
	_defense_model = _figure("DefenseLawyer", "defense", 17, defense_stand(), 0.0, false)


func defense_stand() -> Vector3:
	return Vector3(-2.6, 0.0, -0.75)


func prosecutor_stand() -> Vector3:
	return Vector3(1.7, 0.0, -0.75)


## The marker positions the rest of the game and the tests can rely on.
func marker(marker_name: String) -> Vector3:
	match marker_name:
		"SEAT_Judge":
			return judge.position
		"SEAT_Witness":
			return Vector3(3.9, 0.5, -6.65)
		"STAND_Defense":
			return defense_stand()
		"STAND_Prosecutor":
			return prosecutor_stand()
		"SPAWN_Entry":
			return Vector3(0, 0.0, 7.8)
	return Vector3.ZERO


# ---- camera and staging --------------------------------------------------

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "TrialCamera"
	camera.far = 60.0
	add_child(camera)
	_shots = {
		"wide": [Vector3(0.0, 3.9, 8.3), Vector3(0.0, 1.5, -4.5), 62.0],
		"judge": [Vector3(0.7, 2.25, -3.2), Vector3(0.0, 2.45, -8.0), 38.0],
		"clerk": [Vector3(-0.6, 1.9, -3.6), Vector3(-2.3, 1.35, -6.55), 38.0],
		"jury": [Vector3(-1.6, 2.0, -1.6), Vector3(5.9, 1.45, -2.4), 50.0],
		"witness": [Vector3(-0.6, 1.9, -2.6), Vector3(3.9, 1.5, -6.6), 40.0],
		"prosecutor": [Vector3(-1.2, 1.75, 0.6), Vector3(1.9, 1.35, -1.6), 46.0],
		"defense": [Vector3(-3.6, 1.95, 1.0), Vector3(-0.2, 2.1, -8.0), 54.0],
	}
	cut_to("wide", 0.0)


func shot_names() -> Array:
	return _shots.keys()


## Moves the camera to a named shot (a smooth glide, or an instant cut with duration 0).
func cut_to(shot: String, duration := 0.6) -> void:
	if not _shots.has(shot):
		return
	current_shot = shot
	var data: Array = _shots[shot]
	var target := Transform3D().looking_at(data[1] - data[0], Vector3.UP)
	# The trial screen covers the top and bottom of the view, so tip the camera down a little to
	# put the subject in the middle of the part that stays visible.
	target.basis = target.basis * Basis(Vector3.RIGHT, -deg_to_rad(float(data[2]) * FRAME_DROP))
	target.origin = data[0]
	if duration <= 0.0 or not is_inside_tree():
		camera.transform = target
		camera.fov = data[2]
		return
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(camera, "transform", target, duration)
	tween.tween_property(camera, "fov", float(data[2]), duration)


func make_camera_current() -> void:
	camera.make_current()


## Reacts to what happened in the trial. kind is one of:
##   open, present, objection, admitted, sustained, won, lost
## data may hold "witness" (true when the evidence is a witness's testimony).
func stage_event(kind: String, data := {}) -> void:
	if _sequence != null and _sequence.is_valid():
		_sequence.kill()
	_sequence = create_tween() if is_inside_tree() else null
	match kind:
		"open":
			cut_to("wide", 0.0)
			_then(1.4, func(): cut_to("judge"))
			_then(1.0, func(): judge.nod())
			_then(1.4, func(): cut_to("defense"))
		"present":
			witness.visible = bool(data.get("witness", false))
			cut_to("witness" if witness.visible else "defense")
		"objection":
			cut_to("prosecutor")
			prosecutor.gesture()
			_then(1.2, func(): cut_to("judge"))
		"admitted":
			cut_to("judge")
			judge.nod()
			_then(0.8, func(): cut_to("jury"))
			_then(0.1, func(): _react_jury(true))
			_then(1.6, func(): cut_to("defense"))
		"sustained":
			cut_to("judge")
			_judge_bangs()
			_then(0.9, func(): cut_to("jury"))
			_then(0.1, func(): _react_jury(false))
			_then(1.6, func(): cut_to("prosecutor"))
			_then(0.1, func(): prosecutor.nod())
		"won":
			cut_to("jury")
			_react_jury(true)
			_then(2.0, func(): cut_to("judge"))
			_then(0.1, func(): _judge_bangs())
		"lost":
			cut_to("jury")
			_react_jury(false)
			_then(2.0, func(): cut_to("judge"))
			_then(0.1, func(): _judge_bangs())
			_then(1.0, func(): cut_to("prosecutor"))


## A queued action that runs `delay` seconds after the previous one finished.
func _then(delay: float, action: Callable) -> void:
	if _sequence == null:
		return
	_sequence.tween_interval(delay)
	_sequence.tween_callback(action)


func _react_jury(approve: bool) -> void:
	for i in range(jurors.size()):
		# Most jurors react; a few stay still, so it does not look like a drill.
		if i % 4 != 3:
			if approve:
				jurors[i].nod()
			else:
				jurors[i].shake()
