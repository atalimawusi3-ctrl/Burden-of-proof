extends Node3D
## Small interiors built for story scenes (no assets, a handful of lights, no shadows):
##   "unknown_office"  Sloane's office at night (scene 8)
##   "hotel_lobby"     the hotel lobby and front desk (scene 4)
## Each set is built far from the street, hidden until its scene plays, and gives the director
## the marks for its people and its camera shots (in global coordinates).
## Room layout: floor at y 0, the camera side is the south wall (+Z), the far wall is north (-Z).

const RoomFill := preload("res://scripts/world/room_fill.gd")
const ColorBatch := preload("res://scripts/world/color_batch.gd")

## The hotel lobby is the user's model; the code-built lobby below is only the fallback if it is missing.
const LOBBY_MODEL := "res://assets/story/argent_hotel_lobby.glb"
const LOBBY_LIGHT_SCALE := 1.0   ## the model's own lights are used as they are, times this

const KINDS := ["unknown_office", "hotel_lobby", "detention_office", "hotel_corridor"]

var kind := ""
var half_x := 3.0
var half_z := 2.6
var height := 3.2
## Sloane's office is the user's model too; the code-built office is the fallback.
const OFFICE_MODEL := "res://assets/story/sloane_office.glb"

## Sloane's telephone handset (the office set only) and where it rests and sits at his ear.
var handset: Node3D
var handset_rest := Vector3(-0.7, 0.93, -0.9)
var handset_ear := Vector3(-0.83, 1.52, -1.78)
var handset_rest_tilt := PI / 2.0
var handset_ear_tilt := 0.2
var _model_office := false
var _model_lobby := false   ## true when the lobby is the user's model


func setup(set_kind: String) -> void:
	kind = set_kind
	name = set_kind.capitalize().replace(" ", "")
	match kind:
		"unknown_office":
			if not _build_office_model():
				half_x = 3.0
				half_z = 2.6
				_build_unknown_office()
		"hotel_lobby":
			if not _build_lobby_model():
				half_x = 4.0
				half_z = 3.2
				_build_hotel_lobby()
		"detention_office":
			half_x = 5.0
			half_z = 4.0
			_build_detention_office()
		"hotel_corridor":
			half_x = 2.6
			half_z = 6.5
			_build_hotel_corridor()
	visible = false


# ---- marks and shots ------------------------------------------------------------

## Where a person stands: local position and the yaw they face (Godot yaw: 0 faces -Z).
func mark(mark_name: String) -> Dictionary:
	match kind + ":" + mark_name:
		"unknown_office:sloane":   # at the window with his back to the room
			return {"pos": Vector3(1.7, 0.0, -5.0), "yaw": 0.0} if _model_office else {"pos": Vector3(0.35, 0.0, -2.1), "yaw": 0.0}
		"unknown_office:phone":    # behind the desk, at the telephone
			return {"pos": Vector3(1.5, 0.0, -3.1), "yaw": PI} if _model_office else {"pos": Vector3(-0.7, 0.0, -1.85), "yaw": PI}
		"unknown_office:voice":    # in front of the desk, in shadow
			return {"pos": Vector3(-0.2, 0.0, 0.7), "yaw": -0.3} if _model_office else {"pos": Vector3(-2.15, 0.0, 1.35), "yaw": -0.6}
		"hotel_lobby:clerk":
			return {"pos": Vector3(0.0, 0.0, -8.6), "yaw": PI} if _model_lobby else {"pos": Vector3(0.4, 0.0, -2.25), "yaw": PI}
		"hotel_lobby:arthur":
			return {"pos": Vector3(0.0, 0.0, -5.0), "yaw": 0.0} if _model_lobby else {"pos": Vector3(0.1, 0.0, 0.3), "yaw": 0.0}
		"detention_office:client":
			return {"pos": Vector3(-0.8, 0.0, -2.0), "yaw": PI}
		"detention_office:arthur":
			return {"pos": Vector3(0.8, 0.0, 0.2), "yaw": 0.0}
		"hotel_corridor:detective":
			return {"pos": Vector3(0.0, 0.0, -3.0), "yaw": PI}
		"hotel_corridor:arthur":
			return {"pos": Vector3(0.0, 0.0, 2.2), "yaw": 0.0}
	return {"pos": Vector3.ZERO, "yaw": 0.0}


func shot(shot_name: String) -> Dictionary:
	if kind == "unknown_office" and shot_name == "push" and _model_office:
		return _shot(Vector3(6.2, 2.9, 3.8), Vector3(4.7, 2.5, -1.0), Vector3(-0.4, 1.2, -2.0), Vector3(1.4, 1.4, -3.6), 60.0, 52.0)
	if kind == "unknown_office" and shot_name == "push":
		# One slow drift for the whole scene: from the glass on the desk toward Sloane.
		return _shot(Vector3(2.4, 1.5, 2.4), Vector3(1.1, 1.6, 0.8), Vector3(-0.6, 1.2, -0.2), Vector3(-0.3, 1.5, -2.0), 60.0, 58.0)
	if _model_lobby and kind == "hotel_lobby":
		match shot_name:
			"clerk":   # from the front-left, so Arthur at the desk is out of frame
				return _shot(Vector3(-1.7, 2.0, -5.2), Vector3(-1.4, 2.0, -5.5), Vector3(0.0, 1.5, -8.6), Vector3(0.0, 1.5, -8.6), 10.0, 36.0)
			"arthur":  # from behind the desk on her right, looking at Arthur's face
				return _shot(Vector3(2.5, 1.7, -8.6), Vector3(2.1, 1.7, -8.3), Vector3(0.0, 1.6, -5.0), Vector3(0.0, 1.6, -5.0), 10.0, 42.0)
			_:
				return _shot(Vector3(4.2, 2.7, 7.8), Vector3(3.9, 2.6, 7.4), Vector3(0.0, 1.2, -5.5), Vector3(0.0, 1.2, -5.5), 14.0, 58.0)
	match kind + ":" + shot_name:
		"unknown_office:sloane":
			return _shot(Vector3(0.9, 1.6, 1.4), Vector3(0.6, 1.6, 1.0), Vector3(0.1, 1.3, -1.85), Vector3(0.1, 1.3, -1.85), 10.0, 40.0)
		"unknown_office:voice":
			return _shot(Vector3(0.7, 1.55, -1.1), Vector3(0.5, 1.55, -0.9), Vector3(-1.1, 1.5, 0.9), Vector3(-1.1, 1.5, 0.9), 10.0, 45.0)
		"unknown_office:wide":
			return _shot(Vector3(2.5, 2.1, 2.2), Vector3(2.2, 1.9, 1.9), Vector3(-0.2, 1.1, -0.6), Vector3(-0.2, 1.1, -0.6), 14.0, 62.0)
		"hotel_lobby:clerk":
			# From the side, so Arthur is out of frame and the receptionist and her desk are clear.
			return _shot(Vector3(-2.8, 1.7, 0.2), Vector3(-2.4, 1.7, -0.1), Vector3(0.4, 1.0, -2.25), Vector3(0.4, 1.0, -2.25), 10.0, 48.0)
		"hotel_lobby:arthur":
			return _shot(Vector3(2.5, 1.6, -0.6), Vector3(2.1, 1.6, -0.3), Vector3(-0.1, 1.2, 0.3), Vector3(-0.1, 1.2, 0.3), 10.0, 44.0)
		"hotel_lobby:wide":
			return _shot(Vector3(3.5, 2.2, 2.8), Vector3(3.1, 2.0, 2.4), Vector3(0.0, 1.1, -0.9), Vector3(0.0, 1.1, -0.9), 14.0, 64.0)
		"detention_office:client":
			return _shot(Vector3(-3.6, 1.6, 0.4), Vector3(-3.2, 1.6, 0.1), Vector3(-0.8, 1.25, -2.0), Vector3(-0.8, 1.25, -2.0), 10.0, 40.0)
		"detention_office:arthur":
			return _shot(Vector3(3.6, 1.6, -1.9), Vector3(3.2, 1.6, -1.5), Vector3(0.8, 1.25, 0.2), Vector3(0.8, 1.25, 0.2), 10.0, 40.0)
		"detention_office:wide":
			return _shot(Vector3(4.0, 2.2, 3.6), Vector3(3.5, 2.0, 3.0), Vector3(0.0, 1.2, -1.0), Vector3(0.0, 1.2, -1.0), 14.0, 62.0)
		"hotel_corridor:detective":
			# Close: Mercer fills the frame, Arthur stands behind the camera.
			return _shot(Vector3(0.5, 1.6, -0.1), Vector3(0.3, 1.6, -0.5), Vector3(0.0, 1.3, -3.0), Vector3(0.0, 1.3, -3.0), 10.0, 38.0)
		"hotel_corridor:arthur":
			return _shot(Vector3(-0.5, 1.6, -0.7), Vector3(-0.3, 1.6, -0.3), Vector3(0.0, 1.3, 2.2), Vector3(0.0, 1.3, 2.2), 10.0, 38.0)
		"hotel_corridor:wide":
			return _shot(Vector3(2.2, 2.1, 4.5), Vector3(1.8, 1.9, 3.8), Vector3(0.0, 1.1, -1.0), Vector3(0.0, 1.1, -1.0), 14.0, 62.0)
	return {}


func _shot(from: Vector3, to: Vector3, look_from: Vector3, look_to: Vector3, seconds: float, fov: float) -> Dictionary:
	return {"from": to_global(from), "to": to_global(to), "look_from": to_global(look_from),
			"look_to": to_global(look_to), "seconds": seconds, "fov": fov}


## Global yaw for something standing here to face the way it faces locally.
func global_yaw(local_yaw: float) -> float:
	return rotation.y + local_yaw


# ---- sloane's office ---------------------------------------------------------------

## Loads the office model (floor at y 0, the window in the north wall behind the desk). The handset of
## the telephone in the model is moved by the director, so it gets a pivot of its own. Returns false if
## the file is missing, and the box-built office is made instead.
func _build_office_model() -> bool:
	var packed := load(OFFICE_MODEL) as PackedScene
	if packed == null:
		return false
	var room := packed.instantiate()
	add_child(room)
	half_x = 10.0
	half_z = 9.0
	height = 6.0
	for light in room.find_children("*", "Light3D", true, false):
		(light as Light3D).shadow_enabled = false
	_model_office = true
	var bar := room.find_child("Mesh51", true, false) as MeshInstance3D
	if bar != null:
		var centre: Vector3 = (bar.global_transform * bar.get_aabb()).get_center()
		var pivot := Node3D.new()
		pivot.name = "Handset"
		room.add_child(pivot)
		pivot.position = centre
		bar.reparent(pivot, false)
		bar.position = -centre
		handset = pivot
		handset_rest = centre
		handset_rest_tilt = 0.0
		var phone: Vector3 = mark("phone")["pos"]
		handset_ear = phone + Vector3(-0.13, 1.52, 0.07)
		handset_ear_tilt = PI / 2.0 - 0.15
	else:
		handset = Node3D.new()
		add_child(handset)
	return true


func _build_unknown_office() -> void:
	var shell := ColorBatch.new()
	_room_shell(shell, Color("#4a5452"), Color("#2c1f17"), Color("#7d7766"), Color("#17110c"))
	var glow := ColorBatch.new()
	# The window behind the desk: dark panes with slits of light through the blinds.
	shell.add_box(Vector3(0, 1.9, -half_z + 0.02), Vector3(1.9, 1.5, 0.04), Color("#0e1519"))
	for i in 7:
		glow.add_box(Vector3(0, 1.3 + i * 0.2, -half_z + 0.045), Vector3(1.8, 0.05, 0.01), Color("#6d86a3"))
	shell.add_box(Vector3(0, 1.9, -half_z + 0.05), Vector3(2.0, 0.06, 0.05), Color("#120d09"))
	# The desk, a big leather chair behind it, and a smaller chair in front.
	var walnut := Color("#4a2e1c")
	shell.add_box(Vector3(0, 0.76, -1.0), Vector3(2.4, 0.07, 1.0), walnut)
	shell.add_box(Vector3(0, 0.38, -0.85), Vector3(2.2, 0.72, 0.6), walnut.darkened(0.25))
	# The leather chair is pushed back to the left, so Sloane can stand at the window.
	shell.add_box(Vector3(-1.5, 0.55, -2.2), Vector3(0.8, 0.12, 0.7), Color("#2a1410"))
	shell.add_box(Vector3(-1.5, 1.15, -2.47), Vector3(0.84, 1.1, 0.12), Color("#2a1410"))
	shell.add_box(Vector3(-0.2, 0.45, 0.2), Vector3(0.5, 0.08, 0.5), Color("#3a2216"))
	shell.add_box(Vector3(-0.2, 0.8, 0.43), Vector3(0.5, 0.7, 0.07), Color("#3a2216"))
	# On the desk: whiskey glass and decanter, telephone, blotter, lamp, an ashtray.
	shell.add_box(Vector3(0, 0.8, -0.95), Vector3(0.9, 0.012, 0.5), Color("#1f2a22"))
	shell.add_cylinder(Vector3(0.55, 0.85, -1.05), 0.032, 0.03, 0.09, Color("#c88a3a"), 8)
	shell.add_cylinder(Vector3(0.78, 0.9, -1.2), 0.06, 0.07, 0.2, Color("#8c5a28"), 8)
	shell.add_box(Vector3(-0.7, 0.83, -0.9), Vector3(0.26, 0.08, 0.2), Color("#0f0f10"))
	shell.add_cylinder(Vector3(-0.7, 0.89, -0.9), 0.03, 0.03, 0.04, Color("#0f0f10"), 6)
	shell.add_cylinder(Vector3(0.95, 1.0, -0.7), 0.012, 0.012, 0.3, Color("#b08d3c"), 5)
	shell.add_cylinder(Vector3(0.95, 1.17, -0.7), 0.12, 0.05, 0.1, Color("#2b4a3a"), 8)
	shell.add_cylinder(Vector3(-0.35, 0.8, -1.25), 0.07, 0.06, 0.03, Color("#4a4a4a"), 8)
	# A safe in the corner, a coat stand, a clock on the wall, a rug.
	shell.add_box(Vector3(-2.35, 0.5, -2.0), Vector3(0.8, 1.0, 0.7), Color("#26292b"))
	shell.add_cylinder(Vector3(-2.35, 0.5, -1.64), 0.1, 0.1, 0.02, Color("#b08d3c"), 8, Basis(Vector3.RIGHT, PI / 2.0))
	shell.add_cylinder(Vector3(2.5, 0.9, -1.6), 0.025, 0.025, 1.8, Color("#1a120c"), 5)
	shell.add_cylinder(Vector3(2.5, 1.85, -1.6), 0.1, 0.1, 0.03, Color("#1a120c"), 6)
	shell.add_cylinder(Vector3(half_x - 0.04, 2.3, 0.0), 0.28, 0.28, 0.05, Color("#c9bda2"), 14, Basis(Vector3.BACK, PI / 2.0))
	shell.add_box(Vector3(half_x - 0.075, 2.32, 0.0), Vector3(0.02, 0.02, 0.2), Color("#15100c"))
	shell.add_box(Vector3(0.0, 0.015, -0.2), Vector3(3.4, 0.03, 2.8), Color("#3b1f1c"))
	# The door in the west wall, where the second man waits.
	shell.add_box(Vector3(-half_x + 0.04, 1.1, 1.5), Vector3(0.08, 2.2, 1.0), Color("#2a1a10"))
	shell.add_box(Vector3(-half_x + 0.07, 1.05, 1.15), Vector3(0.05, 0.05, 0.12), Color("#b08d3c"))
	_finish(shell, glow)
	# The telephone handset is a prop of its own, so the director can lift it to Sloane's ear.
	handset = MeshInstance3D.new()
	handset.name = "Handset"
	var bar := CapsuleMesh.new()
	bar.radius = 0.028
	bar.height = 0.22
	handset.mesh = bar
	var black := StandardMaterial3D.new()
	black.albedo_color = Color("#222226")
	handset.material_override = black
	handset.position = handset_rest
	handset.rotation.z = handset_rest_tilt
	add_child(handset)
	_omni("DeskLamp", Vector3(0.95, 1.4, -0.7), Color(1.0, 0.72, 0.42), 1.8, 6.0)
	_omni("WindowGlow", Vector3(0, 2.0, -half_z + 0.6), Color(0.45, 0.55, 0.75), 0.55, 4.5)
	_omni("Fill", Vector3(0, 2.7, 1.0), Color(0.9, 0.75, 0.55), 1.1, 8.0)
	_omni("VoiceLight", Vector3(-0.4, 2.0, 0.2), Color(1.0, 0.8, 0.6), 0.3, 3.0)


# ---- the hotel lobby -----------------------------------------------------------------

## Loads the lobby model (floor at y 0, door on the south side, desk on the north wall). Returns false
## when it is missing, and the box-built lobby is made instead.
func _build_lobby_model() -> bool:
	var packed := load(LOBBY_MODEL) as PackedScene
	if packed == null:
		return false
	var room := packed.instantiate()
	add_child(room)
	half_x = 12.0
	half_z = 10.0
	height = 8.0
	for light in room.find_children("*", "Light3D", true, false):
		(light as Light3D).shadow_enabled = false
		(light as Light3D).light_energy *= LOBBY_LIGHT_SCALE
	_model_lobby = true
	return true


func _build_hotel_lobby() -> void:
	var shell := ColorBatch.new()
	_room_shell(shell, Color("#6a5a3e"), Color("#2c2118"), Color("#b3a584"), Color("#3a2c1c"))
	var glow := ColorBatch.new()
	# A checked marble floor in front of the desk.
	for ix in range(-4, 4):
		for iz in range(-3, 3):
			if (ix + iz) % 2 == 0:
				shell.add_box(Vector3(ix + 0.5, 0.012, iz + 0.5), Vector3(1.0, 0.024, 1.0), Color("#cfc7b2"))
	# The front desk with a brass bell and a ledger, and the key rack behind it.
	var oak := Color("#4d3320")
	shell.add_box(Vector3(0.0, 0.52, -1.55), Vector3(3.6, 1.04, 0.7), oak)
	shell.add_box(Vector3(0.0, 1.06, -1.55), Vector3(3.8, 0.06, 0.85), Color("#2a1b10"))
	shell.add_cylinder(Vector3(-0.6, 1.12, -1.4), 0.05, 0.06, 0.04, Color("#b08d3c"), 8)
	shell.add_box(Vector3(0.9, 1.1, -1.45), Vector3(0.4, 0.03, 0.3), Color("#2a2a1e"))
	shell.add_box(Vector3(0.0, 1.5, -half_z + 0.12), Vector3(2.4, 1.2, 0.18), Color("#2b1d12"))
	for row in 4:
		for col in 8:
			shell.add_box(Vector3(-1.05 + col * 0.3, 1.1 + row * 0.27, -half_z + 0.24), Vector3(0.22, 0.2, 0.03), Color("#150f0a"))
			shell.add_box(Vector3(-1.05 + col * 0.3, 1.06 + row * 0.27, -half_z + 0.26), Vector3(0.03, 0.06, 0.02), Color("#b08d3c"))
	# A sofa and a side table with a lamp, a potted plant, the front door, a ceiling fan.
	shell.add_box(Vector3(-3.0, 0.3, 1.2), Vector3(0.9, 0.6, 2.0), Color("#5a2a2a"))
	shell.add_box(Vector3(-3.4, 0.7, 1.2), Vector3(0.12, 0.8, 2.0), Color("#5a2a2a"))
	shell.add_box(Vector3(-2.2, 0.28, 1.2), Vector3(0.5, 0.56, 0.5), oak)
	shell.add_cylinder(Vector3(-2.2, 0.8, 1.2), 0.1, 0.16, 0.26, Color("#d9c590"), 8)
	shell.add_cylinder(Vector3(3.2, 0.3, -1.5), 0.25, 0.2, 0.6, Color("#6b3a22"), 8)
	shell.add_sphere(Vector3(3.2, 0.95, -1.5), 0.42, Color("#2e5a34"), 8, 5)
	shell.add_box(Vector3(1.2, 1.1, half_z - 0.04), Vector3(1.3, 2.2, 0.08), Color("#1c130c"))
	glow.add_box(Vector3(1.2, 1.5, half_z - 0.09), Vector3(0.9, 1.2, 0.02), Color("#b8a46a"))
	shell.add_cylinder(Vector3(0, height - 0.1, 0.4), 0.5, 0.5, 0.05, Color("#b08d3c"), 12)
	_finish(shell, glow)
	var sign := Label3D.new()
	sign.text = "ARGENT HOTEL"
	sign.font_size = 64
	sign.pixel_size = 0.0035
	sign.modulate = Color("#e8d28a")
	sign.shaded = false
	sign.position = Vector3(0, 2.75, -half_z + 0.06)
	add_child(sign)
	_omni("CeilingLamp", Vector3(0, height - 0.5, 0.4), Color(1.0, 0.85, 0.6), 2.2, 10.0)
	_omni("DeskLight", Vector3(0.4, 1.9, -1.0), Color(1.0, 0.8, 0.55), 1.3, 5.0)
	_omni("LobbyFill", Vector3(0.0, 1.8, 2.0), Color(1.0, 0.88, 0.7), 0.9, 7.0)
	_omni("DoorLight", Vector3(1.2, 2.0, half_z - 0.8), Color(0.9, 0.8, 0.6), 0.4, 4.0)


# ---- Chapter One destination sets ------------------------------------------------------

func _build_detention_office() -> void:
	var shell := ColorBatch.new()
	_room_shell(shell, Color("#59605d"), Color("#4a4034"), Color("#77766d"), Color("#292b2b"))
	# Institutional reception desk, bolted bench and barred interview window.
	shell.add_box(Vector3(0.0, 0.62, -2.0), Vector3(3.2, 1.24, 0.8), Color("#493323"))
	shell.add_box(Vector3(0.0, 1.28, -2.0), Vector3(3.35, 0.08, 0.9), Color("#241b15"))
	shell.add_box(Vector3(-2.6, 0.28, 0.8), Vector3(1.1, 0.56, 2.2), Color("#3a3d3c"))
	shell.add_box(Vector3(-2.6, 0.62, 0.8), Vector3(1.2, 0.12, 2.3), Color("#202526"))
	# Interview-room bars in a recessed opening.
	shell.add_box(Vector3(0.0, 2.0, -half_z + 0.08), Vector3(2.0, 1.25, 0.08), Color("#1c2425"))
	for i in 9:
		shell.add_box(Vector3(-0.9 + i * 0.225, 2.0, -half_z + 0.14), Vector3(0.035, 1.25, 0.05), Color("#9a9a8c"))
	# The steel door in the east wall, with its frame and handle.
	shell.add_box(Vector3(half_x - 0.04, 1.15, 0.0), Vector3(0.08, 2.3, 1.1), Color("#3b3026"))
	shell.add_box(Vector3(half_x - 0.08, 1.15, 0.0), Vector3(0.04, 2.4, 1.24), Color("#1d1813"))
	shell.add_box(Vector3(half_x - 0.1, 1.05, 0.38), Vector3(0.06, 0.05, 0.16), Color("#b08d3c"))
	# The interview table with a chair each side: Whitmore to the north, Arthur to the south.
	shell.add_box(Vector3(0.0, 0.74, 0.0), Vector3(1.3, 0.06, 0.75), Color("#5a4631"))
	for dx in [-0.58, 0.58]:
		for dz in [-0.3, 0.3]:
			shell.add_box(Vector3(dx, 0.36, dz), Vector3(0.06, 0.72, 0.06), Color("#2a2119"))
	_interview_chair(shell, Vector3(0.0, 0.0, -1.05), -1.0)
	_interview_chair(shell, Vector3(0.0, 0.0, 1.05), 1.0)
	_finish(shell, ColorBatch.new())
	_omni("DetentionFluorescent", Vector3(0, 2.9, 0), Color(0.78, 0.82, 0.78), 1.3, 9.0)

## A plain wooden chair. `back_side` is -1 when the backrest is to the north, 1 when it is to the south.
func _interview_chair(shell, pos: Vector3, back_side: float) -> void:
	var wood := Color("#3e2f22")
	shell.add_box(pos + Vector3(0, 0.48, 0), Vector3(0.5, 0.08, 0.5), wood)
	shell.add_box(pos + Vector3(0, 0.78, back_side * 0.22), Vector3(0.5, 0.55, 0.06), wood.darkened(0.1))
	for dx in [-0.2, 0.2]:
		for dz in [-0.2, 0.2]:
			shell.add_box(pos + Vector3(dx, 0.22, dz), Vector3(0.05, 0.44, 0.05), Color("#241810"))


func _build_hotel_corridor() -> void:
	var shell := ColorBatch.new()
	_room_shell(shell, Color("#655342"), Color("#30231c"), Color("#766b5c"), Color("#b08d59"))
	shell.add_box(Vector3(0, 0.025, 0), Vector3(2.0, 0.04, 12.0), Color("#6b2525"))
	for z in [-4.8, -1.8, 1.8, 4.8]:
		for side in [-1.0, 1.0]:
			shell.add_box(Vector3(side * 2.48, 1.2, z), Vector3(0.08, 2.35, 1.15), Color("#3a2418"))
			shell.add_box(Vector3(side * 2.42, 1.2, z), Vector3(0.035, 2.2, 0.04), Color("#b08d59"))
			shell.add_box(Vector3(side * 2.40, 1.8, z - 0.32), Vector3(0.04, 0.08, 0.08), Color("#c3a35e"))
	# Room 214 plaque at the far door.
	shell.add_box(Vector3(2.39, 1.75, -4.8), Vector3(0.04, 0.3, 0.42), Color("#b08d3c"))
	_finish(shell, ColorBatch.new())
	for z in [-4.2, 0.0, 4.2]:
		_omni("CorridorSconce", Vector3(0, 2.25, z), Color(1.0, 0.78, 0.48), 0.8, 4.5)

# ---- shared building blocks -----------------------------------------------------------

func _room_shell(b, wall: Color, floor_color: Color, ceiling: Color, trim: Color) -> void:
	var t := 0.1
	b.add_box(Vector3(0, -t / 2.0, 0), Vector3(half_x * 2.0 + 0.4, t, half_z * 2.0 + 0.4), floor_color)
	b.add_box(Vector3(0, height + t / 2.0, 0), Vector3(half_x * 2.0 + 0.4, t, half_z * 2.0 + 0.4), ceiling)
	b.add_box(Vector3(0, height / 2.0, -half_z - t / 2.0), Vector3(half_x * 2.0 + 0.4, height, t), wall)
	b.add_box(Vector3(0, height / 2.0, half_z + t / 2.0), Vector3(half_x * 2.0 + 0.4, height, t), wall)
	b.add_box(Vector3(-half_x - t / 2.0, height / 2.0, 0), Vector3(t, height, half_z * 2.0), wall)
	b.add_box(Vector3(half_x + t / 2.0, height / 2.0, 0), Vector3(t, height, half_z * 2.0), wall)
	# Skirting board and a picture rail all round.
	for z_edge in [-half_z, half_z]:
		b.add_box(Vector3(0, 0.12, z_edge), Vector3(half_x * 2.0, 0.24, 0.05), trim)
	for x_edge in [-half_x, half_x]:
		b.add_box(Vector3(x_edge, 0.12, 0), Vector3(0.05, 0.24, half_z * 2.0), trim)


func _finish(shell, glow) -> void:
	var shell_mesh: MeshInstance3D = shell.build_node("Shell")
	shell_mesh.material_override = RoomFill.material(RoomFill.STORY_FILL)
	add_child(shell_mesh)
	if not glow.is_empty():
		add_child(glow.build_node("Glow", true))


func _omni(light_name: String, pos: Vector3, color: Color, energy: float, light_range: float) -> void:
	var light := OmniLight3D.new()
	light.name = light_name
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = false
	add_child(light)
