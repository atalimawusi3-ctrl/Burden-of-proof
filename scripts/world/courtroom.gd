extends Node3D
## A 1940s county courtroom: the courtroom of the uploaded courthouse model, with the people, lights and cameras.
##
## The model is mirrored and shifted so that the room keeps the layout the staging was written for, in metres:
## x -7.8..7.8 (west to east), z -8.85..8.85 (north to south), ceiling 6.2. The judge's bench is against
## the north wall, the public doors are in the south wall, the jury box is on the east wall and the witness
## stand is west of the bench. The player's side (the defence) is on the west, the prosecution on the east next
## to the jury box. The trial plays out here: the screen reports what happens and the stage reacts with
## camera cuts and figures that nod, shake their heads, argue and bang the gavel.

const CharacterLibrary := preload("res://scripts/world/character_library.gd")

const ROOM_FILE := "res://assets/city/courthouse_1940s.glb"
## The lobby and the judge's chambers are not needed for a trial. The shell (outer walls and roof) stays: the
## courtroom's north and east walls and its ceiling are part of it.
const ROOM_DROP := ["lobby", "chambers"]
## The model's courtroom runs west to east the other way round and is centred at (-3, -1.95): mirror it
## and move its centre to the origin.
const ROOM_OFFSET := Vector3(-3.0, 0.0, 1.95)
const HALF_X := 7.8
const HALF_Z := 8.85
const HEIGHT := 6.2

const JUROR_SEATS := 12
## How far (as a share of the field of view) the camera tips down to centre the shot above the panel.
const FRAME_DROP := 0.13
const SHOTS := ["wide", "judge", "jury", "witness", "prosecutor", "defense"]

const JUDGE_SEAT := Vector3(0.0, 0.45, -8.05)
const CLERK_SEAT := Vector3(0.0, 0.0, -6.15)
const WITNESS_SEAT := Vector3(-4.3, 0.0, -6.85)
const DEFENSE_STAND := Vector3(-2.55, 0.0, -0.4)
const PROSECUTOR_STAND := Vector3(2.55, 0.0, -0.4)
const BAILIFF_STAND := Vector3(5.0, 0.0, 0.3)
## Gallery benches: rows run along z, blocks along x (centres of the four bench blocks).
const GALLERY_ROWS := [2.5, 3.8, 5.0, 6.3, 7.5]
const GALLERY_BLOCKS := [5.65, 2.85, -2.95, -5.75]

var camera: Camera3D
var judge: Node3D
var prosecutor: Node3D
var witness: Node3D
var jurors: Array[Node3D] = []
var current_shot := ""
var room: Node3D

var _shots := {}
var _sequence: Tween
var _defense_model: Node3D


func _ready() -> void:
	_load_room()
	_build_lights()
	_build_figures()
	_build_camera()


# ---- the room ------------------------------------------------------------

## Loads the courthouse model, drops the rooms a trial does not use and puts it in the staging layout.
## Returns false when the model is missing (the trial still plays, in an empty room).
func _load_room() -> bool:
	var scene := load(ROOM_FILE) as PackedScene
	if scene == null:
		push_error("Courthouse model missing: " + ROOM_FILE)
		return false
	room = Node3D.new()
	room.name = "Room"
	room.position = ROOM_OFFSET
	room.scale = Vector3(-1.0, 1.0, 1.0)
	add_child(room)
	var model: Node3D = scene.instantiate()
	room.add_child(model)
	for group in ROOM_DROP:
		var node := model.find_child(group, true, false)
		if node != null:
			node.get_parent().remove_child(node)
			node.free()
	_place_gavel(Vector3(1.0, 1.6, -6.95))
	return true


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


## Where juror 0..11 sits: two rows of six on the east side, facing west (y is the seat height).
func juror_seat_position(index: int) -> Vector3:
	var row := index / 6
	var column := index % 6
	return Vector3(7.2 - row * 1.2, 0.5, -5.6 + column * 0.93)


func _build_lights() -> void:
	# Seven lights, no shadows: every light makes each nearby object draw again on a phone.
	# Two soft wide fills (a cool one from the windows' side, a warm one on the faces) lift the shadows
	# without flattening the mood.
	_omni("BenchLight", Vector3(0, 3.6, -6.0), Color(1.0, 0.82, 0.58), 4.6, 12.0)
	_omni("WellLight", Vector3(0.0, 4.0, -1.5), Color(1.0, 0.84, 0.62), 5.2, 14.0)
	_omni("GalleryLight", Vector3(0, 4.0, 6.0), Color(1.0, 0.82, 0.6), 3.8, 13.0)
	_omni("WindowLight", Vector3(6.0, 3.5, -1.0), Color(0.55, 0.68, 0.95), 2.6, 11.0)
	_omni("JudgeLight", Vector3(0.0, 3.2, -6.4), Color(1.0, 0.88, 0.68), 4.2, 7.0)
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
	judge = _figure("Judge", "judge", 11, JUDGE_SEAT, PI, true, true)
	_figure("Clerk", "clerk", 12, CLERK_SEAT, PI, true)
	witness = _figure("Witness", "witness", 14, WITNESS_SEAT, PI + 0.63, true, true)
	witness.visible = false
	prosecutor = _figure("Prosecutor", "prosecutor", 15, prosecutor_stand(), 0.0, false, true)
	_figure("Bailiff", "bailiff", 16, BAILIFF_STAND, PI / 2.0, false)
	for i in range(JUROR_SEATS):
		var seat := juror_seat_position(i)
		var juror := _figure("Juror%d" % (i + 1), "juror", 100 + i * 7, Vector3(seat.x, 0.02, seat.z), PI / 2.0, true)
		jurors.append(juror)
	# A scattering of spectators on the gallery benches (block, row, offset along the bench).
	var spectators := [[1, 1, -0.7], [2, 0, 0.6], [3, 2, 0.9], [0, 3, -0.5], [1, 4, 0.5], [2, 3, -0.8], [3, 1, -0.4]]
	for i in range(spectators.size()):
		var s: Array = spectators[i]
		var x: float = float(GALLERY_BLOCKS[s[0]]) + float(s[2])
		var z: float = float(GALLERY_ROWS[s[1]])
		_figure("Spectator%d" % (i + 1), "spectator", 300 + i * 5, Vector3(x, 0.0, z + 0.03), 0.0, true)
	# The player's lawyer stands at the defence table (a light stand-in figure: the street model is far heavier).
	_defense_model = _figure("DefenseLawyer", "defense", 17, defense_stand(), 0.0, false)


func defense_stand() -> Vector3:
	return DEFENSE_STAND


func prosecutor_stand() -> Vector3:
	return PROSECUTOR_STAND


## The marker positions the rest of the game and the tests can rely on.
func marker(marker_name: String) -> Vector3:
	match marker_name:
		"SEAT_Judge":
			return judge.position
		"SEAT_Witness":
			return WITNESS_SEAT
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
		"wide": [Vector3(0.0, 4.2, 8.0), Vector3(0.0, 1.5, -4.5), 62.0],
		"judge": [Vector3(0.7, 2.1, -2.8), Vector3(0.0, 2.0, -8.05), 38.0],
		"clerk": [Vector3(0.6, 1.9, -2.6), Vector3(0.0, 1.35, -6.15), 38.0],
		"jury": [Vector3(-1.0, 1.9, -1.0), Vector3(6.6, 1.25, -3.2), 50.0],
		"witness": [Vector3(0.6, 1.9, -2.2), Vector3(-4.3, 1.4, -6.85), 40.0],
		"prosecutor": [Vector3(-0.4, 1.75, 1.6), Vector3(2.55, 1.4, -0.9), 46.0],
		"defense": [Vector3(-5.4, 2.0, 1.9), Vector3(0.0, 2.0, -8.0), 54.0],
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
