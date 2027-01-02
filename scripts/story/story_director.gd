extends Node
## Stages story scenes in the live world: puts the characters on their marks, runs the camera,
## and cuts to whoever is speaking, while the dialogue box shows subtitles over the top.
## Scenes without a built set return false from has_set() and fall back to a plain subtitle card.

const PlayerModelScript := preload("res://scripts/player/player_model.gd")
const WorldClockScript := preload("res://scripts/world/world_clock.gd")
const CharacterLibrary := preload("res://scripts/world/character_library.gd")
const StorySetScript := preload("res://scripts/world/story_set.gd")
const StageActorScript := preload("res://scripts/story/stage_actor.gd")

## Where people stand in the law office (room space). The window is in the east wall, the door
## in the south wall, the desk faces south and Elias's chair is behind it.
const OFFICE_WINDOW := Vector3(3.15, 0.0, -1.0)
const OFFICE_DOOR := Vector3(2.45, 0.0, 2.45)
const OFFICE_WAIT := Vector3(0.8, 0.0, 0.7)
const ELIAS_STAND := Vector3(0.0, 0.0, -1.98)    ## in front of his chair, back to it
const ARTHUR_STAND := Vector3(0.0, 0.0, -0.57)   ## in front of the client chair, back to it
## The detention office (set space): the interview table is in the middle, the door in the east wall.
const DETENTION_DOOR := Vector3(4.5, 0.0, 0.0)
const WHIT_STAND := Vector3(0.0, 0.0, -0.58)     ## in front of his chair, back to it
const BELL_STAND := Vector3(0.0, 0.0, 0.58)
const ELIAS_SEAT_DROP := 0.0
const ARTHUR_SEAT_DROP := 0.0

const STAGED := ["scene01", "scene02", "scene03", "scene04", "scene05", "scene06", "scene07", "scene08"]
## Scenes played in a small built set, far from the street: which set, and where it stands.
const SET_FOR := {"scene03": "detention_office", "scene04": "hotel_lobby", "scene05": "hotel_corridor", "scene08": "unknown_office"}
const SET_ORIGINS := {"detention_office": Vector3(-400, 0, 1200), "hotel_lobby": Vector3(-400, 0, 800), "hotel_corridor": Vector3(-400, 0, 1600), "unknown_office": Vector3(-400, 0, 2000)}
## Which courtroom shot covers each speaker.
const COURT_SHOTS := {"JUDGE": "judge", "REED": "prosecutor", "MERCER": "witness", "WHIT": "witness",
		"ARTHUR": "defense", "FINCH": "clerk", "OFFICER": "wide", "NARR": "wide"}

var cases: Node
var city: Node3D
var office: Node3D
var courtroom: Node3D
var player: Node3D
var clock: Node

var camera: Camera3D
var _scene := ""
var _last_line := ""  ## id of the line being shown (used by the render tools)
var _shot: Dictionary = {}
var _shot_time := 0.0
var _cast: Array = []
var _elias: Node3D
var _arthur: Node3D
var _elias_actor: Node
var _whit: Node3D
var _officer: Node3D
var _whit_actor: Node
var _officer_actor: Node
var _mercer_actor: Node
const GLIDE_SECONDS := 1.2
var _glide := GLIDE_SECONDS
var _glide_from := Transform3D.IDENTITY
var _glide_fov := 60.0
var _held_shot := ""
var _arthur_actor: Node
var _gestures := 0
var _sets := {}
var _active_set: Node3D
var _actor: Node3D  ## the speaking character of a built set (nods and gestures)


func has_set(scene_id: String) -> bool:
	if scene_id in ["scene06", "scene07"]:
		return courtroom != null
	if scene_id == "scene02":
		return office != null
	if SET_FOR.has(scene_id):
		return cases != null and city != null
	return scene_id in STAGED and city != null


# ---- before the scene (runs while the screen is black) -----------------------

func prepare(scene_id: String) -> void:
	_scene = scene_id
	_cast = []
	if camera == null:
		camera = Camera3D.new()
		camera.far = 400.0
		add_child(camera)
	match scene_id:
		"scene01":
			_set_world(23.8, true)
			_street_view(true)
			_cut(_city_shot("high"))
		"scene02":
			_set_world(20.0, true)
			_enter_office_set()
			_cut(_office_shot("wide"))
		"scene03", "scene04", "scene05", "scene08":
			_set_world(22.0 if scene_id == "scene08" else 21.0, scene_id == "scene04")
			_enter_set(String(SET_FOR[scene_id]))
		"scene06", "scene07":
			cases.enter_stage_courtroom()
			courtroom.cut_to("wide", 0.0)
	if scene_id in ["scene01", "scene02", "scene03", "scene04", "scene05", "scene08"]:
		camera.make_current()


# ---- as the scene plays ------------------------------------------------------

func on_beat(beat: Dictionary) -> void:
	if String(beat.get("kind", "")) != "line":
		return
	_last_line = String(beat.get("id", ""))
	var spk := String(beat["spk"])
	match _scene:
		"scene01":
			var table := {"CH01_NARR_005": "courthouse", "CH01_NARR_009": "street", "CH01_NARR_011": "pull"}
			if table.has(String(beat["id"])):
				_cut(_city_shot(table[String(beat["id"])]))
		"scene02":
			_cut(_office_shot("elias" if spk == "ELIAS" else ("arthur" if spk == "ARTHUR" else "wide")))
			_stage_office(String(beat["id"]), spk)
		"scene03":
			# One camera for the whole scene: it stays on this side of the table and never cuts to a speaker.
			if _held_shot != "scene03":
				_held_shot = "scene03"
				_cut(_detention_shot("client"))
			if _whit_actor != null:
				_stage_detention(String(beat["id"]), spk)
			else:
				_act(spk == "WHIT")
		"scene04":
			var lobby_shot: Dictionary = _active_set.shot("clerk" if spk == "HOTEL" else ("arthur" if spk == "ARTHUR" else "wide"))
			if spk != "HOTEL" and spk != "ARTHUR" and _active_set._model_lobby and _arthur != null:
				lobby_shot["follow"] = _arthur   # the camera keeps Arthur in view as he crosses the lobby
			_cut(lobby_shot)
			if String(beat["id"]) == "CH01_NARR_012" and _arthur_actor != null:
				var desk: Dictionary = _active_set.mark("arthur")   # in from the street to the desk
				_arthur_actor.walk([desk["pos"]], 0.0)
			_act(spk == "HOTEL")
		"scene05":
			if _mercer_actor != null:
				_cut(_corridor_shot("detective" if spk == "MERCER" else ("arthur" if spk == "ARTHUR" else "wide")))
			else:
				_cut(_active_set.shot("detective" if spk == "MERCER" else ("arthur" if spk == "ARTHUR" else "wide")))
			if _mercer_actor != null:
				_stage_corridor(String(beat["id"]), spk)
			else:
				_act(spk == "MERCER")
		"scene08":
			# One slow push-in for the whole scene; the camera never cuts between the two men.
			if _held_shot != "scene08":
				_held_shot = "scene08"
				_cut(_active_set.shot("push"))
			_stage_sloane(String(beat["id"]))
			_act(spk == "SLOANE")
		"scene06", "scene07":
			courtroom.cut_to(String(COURT_SHOTS.get(spk, "wide")), GLIDE_SECONDS)


func _process(delta: float) -> void:
	if camera == null or _shot.is_empty() or not camera.current:
		return
	_shot_time += delta
	var t := clampf(_shot_time / float(_shot["seconds"]), 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	var pos: Vector3 = (_shot["from"] as Vector3).lerp(_shot["to"], t)
	var look: Vector3 = (_shot["look_from"] as Vector3).lerp(_shot["look_to"], t)
	var follow: Variant = _shot.get("follow")
	if follow is Node3D and is_instance_valid(follow):
		look = (follow as Node3D).global_position + Vector3(0.0, 0.95, 0.0)
	camera.look_at_from_position(pos, look)
	if _glide < GLIDE_SECONDS:
		_glide += delta
		var g := clampf(_glide / GLIDE_SECONDS, 0.0, 1.0)
		g = g * g * (3.0 - 2.0 * g)
		var target := camera.global_transform
		var blended := Transform3D(
			Basis(_glide_from.basis.get_rotation_quaternion().slerp(target.basis.get_rotation_quaternion(), g)),
			_glide_from.origin.lerp(target.origin, g))
		camera.global_transform = blended
		camera.fov = lerpf(_glide_fov, float(_shot.get("fov", 60.0)), g)
	else:
		camera.fov = float(_shot.get("fov", 60.0))


## Moves to a new shot. The camera glides there over GLIDE_SECONDS instead of snapping; the first
## shot of a scene (nothing to glide from) is a plain cut.
func _cut(shot: Dictionary) -> void:
	var first := _shot.is_empty()
	_shot = shot
	_shot_time = 0.0
	if first:
		_glide = GLIDE_SECONDS
		camera.fov = float(shot.get("fov", 60.0))
		camera.look_at_from_position(shot["from"], shot["look_from"])
	else:
		_glide = 0.0
		_glide_from = camera.global_transform
		_glide_fov = camera.fov


## How long the words wait for the camera to reach a new speaker (the detention office never moves).
func speaker_lead(scene_id: String) -> float:
	return 0.0 if scene_id == "scene03" else 1.1


# ---- after the scene ---------------------------------------------------------

func cleanup(scene_id: String) -> void:
	for n in _cast:
		if is_instance_valid(n):
			n.queue_free()
	_cast = []
	_elias = null
	_arthur = null
	_elias_actor = null
	_arthur_actor = null
	_whit = null
	_officer = null
	_whit_actor = null
	_officer_actor = null
	_mercer_actor = null
	_actor = null
	_shot = {}
	_held_shot = ""
	if _active_set != null:
		_active_set.visible = false
		_active_set = null
		cases.leave_stage_set()
		return
	match scene_id:
		"scene06", "scene07":
			cases.leave_stage_courtroom()
		"scene02":
			# Back to the player, standing at the desk with the case file in front of them.
			cases.finish_office_cutscene()
		_:
			_street_view(false)
			cases.restore_player_camera()


# ---- sets --------------------------------------------------------------------

func _set_world(hour: float, rain: bool) -> void:
	if clock == null:
		return
	clock.set_hour(hour)
	clock.set_weather(WorldClockScript.Weather.RAIN if rain else WorldClockScript.Weather.CLEAR, true)


## The city is seen with the player out of shot.
func _street_view(on: bool) -> void:
	if player != null:
		player.visible = not on


func _site(id: String) -> Vector3:
	return city.get_site_position(id)


func _city_shot(kind: String) -> Dictionary:
	var p := _site("Office")
	var c := _site("Courthouse")
	match kind:
		"courthouse":
			return {"from": c + Vector3(40, 26, -42), "to": c + Vector3(24, 16, -28),
					"look_from": c + Vector3(0, 4, 28), "look_to": c + Vector3(0, 4, 28), "seconds": 16.0, "fov": 55.0}
		"street":
			return {"from": p + Vector3(12, 2.6, -17), "to": p + Vector3(4, 2.1, -9),
					"look_from": p + Vector3(0, 3.5, 0), "look_to": p + Vector3(0, 3.2, 0), "seconds": 18.0, "fov": 60.0}
		"pull":
			return {"from": p + Vector3(0, 30, -42), "to": p + Vector3(0, 70, -105),
					"look_from": p + Vector3(0, 6, 0), "look_to": p + Vector3(0, 4, 18), "seconds": 24.0, "fov": 55.0}
		_:
			# Opening establishing shot: high and well back, so no rooftop fills the foreground (QA report).
			return {"from": p + Vector3(-92, 72, -126), "to": p + Vector3(-60, 62, -94),
					"look_from": p + Vector3(0, 2, 14), "look_to": p + Vector3(0, 6, 24), "seconds": 22.0, "fov": 56.0}


## Builds (once) and shows a small story set, and puts the scene's people on their marks.
func _enter_set(kind: String) -> void:
	if not _sets.has(kind):
		var built: Node3D = StorySetScript.new()
		built.position = SET_ORIGINS[kind]
		add_child(built)
		built.setup(kind)
		_sets[kind] = built
	_active_set = _sets[kind]
	_active_set.visible = true
	cases.enter_stage_set()
	if kind == "unknown_office":
		var sloane: Node3D = CharacterLibrary.new_figure("sloane")
		_place(sloane, "sloane", false)
		sloane.setup("sloane", 1, false, true)
		_actor = sloane
		var voice: Node3D = CharacterLibrary.new_figure("")
		_place(voice, "voice", false)
		voice.setup("defense", 77, false, false)
		_in_shadow(voice)
		_active_set.handset.position = _active_set.handset_rest
		_active_set.handset.rotation.z = _active_set.handset_rest_tilt
	elif kind == "detention_office":
		_enter_detention()
	elif kind == "hotel_corridor":
		var detective: Node3D = CharacterLibrary.new_figure("mercer")
		_place(detective, "detective", false)
		detective.setup("officer", 1947, false, true)
		_actor = detective
		var arthur: Node3D = PlayerModelScript.new()
		_place(arthur, "arthur", true)
		_arthur = arthur
		_enter_corridor(detective, arthur)
	else:
		var clerk: Node3D = CharacterLibrary.new_figure("receptionist")
		_place(clerk, "clerk", false)
		clerk.setup("reporter", 5, false, true)
		_actor = clerk
		var arthur: Node3D = PlayerModelScript.new()
		_place(arthur, "arthur", true)
		_arthur = arthur
		_arthur_actor = StageActorScript.attach(arthur)
		if _arthur_actor != null:
			# He starts at the street door; the model lobby's door is at the far south end.
			_arthur_actor.place(Vector3(0.0, 0.0, 7.0) if _active_set._model_lobby else Vector3(0.1, 0.0, 2.7), 0.0)


## Adds a person to the active set on one of its marks (`is_player_model`: that model faces +Z).
func _place(person: Node3D, mark_name: String, is_player_model: bool) -> void:
	var m: Dictionary = _active_set.mark(mark_name)
	_active_set.add_child(person)
	person.position = m["pos"]
	person.rotation.y = float(m["yaw"]) + (PI if is_player_model else 0.0)
	_cast.append(person)


## The speaker stays still, with a small nod every fourth line. A model with its own Speak or
## Greet clip uses that instead; the stiff code-made arm raise is not used for speech any more.
func _act(speaking: bool) -> void:
	if not speaking or _actor == null:
		return
	_move(_actor)


func _move(who: Node3D) -> void:
	_gestures += 1
	if who.has_method("has_clip") and (who.has_clip("Speak") or who.has_clip("Greet")):
		who.gesture()
	elif _gestures % 4 == 0 and who.has_method("nod"):
		who.nod()


## Whitmore is already at the table; Arthur comes in through the door; the officer waits outside.
func _enter_detention() -> void:
	_whit = CharacterLibrary.new_figure("whitmore")
	_active_set.add_child(_whit)
	_whit.setup("witness", 1947, false, true)
	_cast.append(_whit)
	_arthur = PlayerModelScript.new()
	_active_set.add_child(_arthur)
	_cast.append(_arthur)
	_officer = CharacterLibrary.new_figure("officer")
	_active_set.add_child(_officer)
	_officer.setup("bailiff", 3, false, true)
	_officer.visible = false
	_cast.append(_officer)
	_whit_actor = StageActorScript.attach(_whit)
	_arthur_actor = StageActorScript.attach(_arthur)
	# The officer's rig is too small (9 bones) to take the clips, so he simply stands and is moved.
	_officer_actor = null
	if _whit_actor == null or _arthur_actor == null:
		_whit_actor = null
		_actor = _whit
		_arthur.position = Vector3(0.8, 0.0, 0.2)
		_arthur.rotation.y = PI
		return
	_whit_actor.start_seated(WHIT_STAND, PI)
	_arthur_actor.place(Vector3(DETENTION_DOOR.x - 0.5, 0.0, 0.3), PI / 2.0)
	_officer.position = DETENTION_DOOR + Vector3(0.3, 0.0, 0.0)
	_officer.rotation.y = PI / 2.0


## Darkens a figure so it stands in shadow (a black see-through layer over every mesh).
func _in_shadow(who: Node3D) -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.0, 0.0, 0.0, 0.72)
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for mesh in who.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_overlay = dark


## Scene 8: Sloane stands at the window; when the telephone rings he turns, steps to the desk, lifts
## the handset to his ear, and puts it back down when he hangs up.
func _stage_sloane(line_id: String) -> void:
	if _actor == null or _active_set == null:
		return
	match line_id:
		"CH01_SLOANE_007":
			var phone: Dictionary = _active_set.mark("phone")
			var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tween.tween_property(_actor, "position", phone["pos"], 1.6)
			tween.tween_property(_actor, "rotation:y", float(phone["yaw"]), 1.4)
			var lift := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			lift.tween_interval(1.2)
			lift.tween_property(_active_set.handset, "position", _active_set.handset_ear, 0.9)
			lift.parallel().tween_property(_active_set.handset, "rotation:z", _active_set.handset_ear_tilt, 0.9)
		"CH01_SLOANE_010":
			var put := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			put.tween_property(_active_set.handset, "position", _active_set.handset_rest, 0.8)
			put.parallel().tween_property(_active_set.handset, "rotation:z", _active_set.handset_rest_tilt, 0.8)


## Scene 5: Mercer waits at the far end, walks down the corridor, and at the end turns and leaves.
const CORRIDOR_MERCER_FAR := Vector3(0.0, 0.0, -4.2)
const CORRIDOR_ARTHUR := Vector3(0.0, 0.0, 2.2)


func _enter_corridor(detective: Node3D, arthur: Node3D) -> void:
	_mercer_actor = StageActorScript.attach(detective)
	_arthur_actor = StageActorScript.attach(arthur)
	if _mercer_actor == null or _arthur_actor == null:
		_mercer_actor = null
		return
	_arthur_actor.place(CORRIDOR_ARTHUR, 0.0)
	_mercer_actor.place(CORRIDOR_MERCER_FAR, PI)
	detective.visible = false


## Cameras that follow the people: over Arthur's shoulder onto Mercer, and the other way round.
func _corridor_shot(kind: String) -> Dictionary:
	var s := _active_set
	match kind:
		"detective":
			return {"from": s.to_global(Vector3(0.55, 1.6, 3.4)), "to": s.to_global(Vector3(0.5, 1.6, 3.0)),
					"look_from": s.to_global(Vector3(0.0, 1.5, -2.0)), "look_to": s.to_global(Vector3(0.0, 1.5, -2.0)),
					"follow": _actor, "seconds": 10.0, "fov": 46.0}
		"arthur":
			return {"from": s.to_global(Vector3(0.8, 1.6, -1.6)), "to": s.to_global(Vector3(0.7, 1.6, -1.3)),
					"look_from": s.to_global(Vector3(0.0, 1.5, 2.0)), "look_to": s.to_global(Vector3(0.0, 1.5, 2.0)),
					"follow": _arthur, "seconds": 10.0, "fov": 46.0}
		_:
			return s.shot("wide")


func _stage_corridor(line_id: String, spk: String) -> void:
	var toward_arthur := PI   # facing convention: 0 looks down -Z, PI down +Z
	var toward_mercer := 0.0
	match line_id:
		"CH01_MERCER_001":
			_actor.visible = true
			_mercer_actor.walk([Vector3(0, 0, -1.8)], toward_arthur)
		"CH01_MERCER_002":
			_mercer_actor.walk([Vector3(0, 0, -1.2)], toward_arthur)
		"CH01_MERCER_003":
			_mercer_actor.walk([Vector3(0, 0, -0.2)], toward_arthur)
		"CH01_MERCER_005":
			_mercer_actor.turn(toward_arthur, true)
		"CH01_ARTHUR_034":
			_arthur_actor.walk([Vector3(0, 0, 1.6)], toward_mercer)
		"CH01_MERCER_007":
			_mercer_actor.walk([Vector3(0, 0, 0.5)], toward_arthur)
		"CH01_MERCER_008":
			_mercer_actor.walk([Vector3(0, 0, 0.3)], toward_arthur)
		"CH01_MERCER_010":
			await _mercer_actor.turn_away("walk")
			_mercer_actor.walk([Vector3(0, 0, -1.5), CORRIDOR_MERCER_FAR], toward_mercer)
			_hide_after(_mercer_actor, _actor)
	_mercer_actor.talking(spk == "MERCER")
	_arthur_actor.talking(false)


## Scene 3: Arthur walks in and sits, Whitmore talks, then the officer takes him away.
func _stage_detention(line_id: String, spk: String) -> void:
	match line_id:
		"CH01_WHIT_001":
			_arthur_actor.walk([Vector3(1.4, 0, 0.58), BELL_STAND], 0.0)
		"CH01_ARTHUR_011":
			_arthur_actor.sit(BELL_STAND, 0.0)
		"CH01_OFFICER_001":
			_officer.visible = true
			_slide(_officer, Vector3(1.15, 0, -0.6), 3.0)
		"CH01_WHIT_019":
			_whit_actor.stand_then_walk([], PI)
		"CH01_ARTHUR_025":
			_arthur_actor.stand_then_walk([], -PI / 2.0)
		"CH01_WHIT_020":
			_slide(_officer, DETENTION_DOOR, 4.0)
			_whit_actor.walk([Vector3(1.3, 0, -0.58), DETENTION_DOOR + Vector3(-0.4, 0, 0)], -PI / 2.0)
			_hide_after(_whit_actor, _whit)
			_hide_after_slide(_officer, 4.0)
	_whit_actor.talking(spk == "WHIT")
	_arthur_actor.talking(false)


func _slide(who: Node3D, to: Vector3, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(who, "position", to, seconds).set_trans(Tween.TRANS_SINE)


func _hide_after_slide(who: Node3D, seconds: float) -> void:
	await get_tree().create_timer(seconds + 0.2).timeout
	if is_instance_valid(who):
		who.visible = false


func _hide_after(actor: Node, who: Node3D) -> void:
	await actor.finished
	if is_instance_valid(who):
		who.visible = false


func _detention_shot(kind: String) -> Dictionary:
	var s := _active_set
	match kind:
		"client":
			return {"from": s.to_global(Vector3(1.6, 1.4, 1.9)), "to": s.to_global(Vector3(1.2, 1.4, 1.5)),
					"look_from": s.to_global(Vector3(0.0, 1.2, -1.0)), "look_to": s.to_global(Vector3(0.0, 1.2, -1.0)),
					"follow": _whit, "seconds": 10.0, "fov": 52.0}
		"arthur":
			return {"from": s.to_global(Vector3(-2.3, 1.4, -0.7)), "to": s.to_global(Vector3(-2.0, 1.4, -0.4)),
					"look_from": s.to_global(Vector3(0.0, 1.2, 1.0)), "look_to": s.to_global(Vector3(0.0, 1.2, 1.0)),
					"follow": _arthur, "seconds": 10.0, "fov": 52.0}
		_:
			return {"from": s.to_global(Vector3(-3.6, 2.4, 3.2)), "to": s.to_global(Vector3(-3.2, 2.2, 2.8)),
					"look_from": s.to_global(Vector3(1.2, 1.0, 0.0)), "look_to": s.to_global(Vector3(1.2, 1.0, 0.0)),
					"seconds": 14.0, "fov": 62.0}


func _enter_office_set() -> void:
	cases.enter_stage_office()
	_elias = CharacterLibrary.new_figure("elias")
	office.add_child(_elias)
	_elias.setup("prosecutor", 1947, false, true)
	_cast.append(_elias)
	_arthur = PlayerModelScript.new()
	office.add_child(_arthur)
	_cast.append(_arthur)
	_elias_actor = StageActorScript.attach(_elias)
	_arthur_actor = StageActorScript.attach(_arthur)
	if _elias_actor != null:
		_elias_actor.seat_drop = ELIAS_SEAT_DROP
		_elias_actor.place(OFFICE_WINDOW, -PI / 2.0)      # at the window, looking out
	else:
		_elias.position = Vector3(-0.9, 0.0, -1.6)
		_elias.rotation.y = -2.52
	if _arthur_actor != null:
		_arthur_actor.seat_drop = ARTHUR_SEAT_DROP
		_arthur_actor.place(OFFICE_DOOR, 0.0)             # just in through the door
	else:
		_arthur.position = Vector3(1.4, 0.0, 1.6)
		_arthur.rotation.y = 0.62 + PI


## Scene 2: Arthur comes in, Elias takes his desk, Arthur is told to sit, and at the end they stand.
func _stage_office(line_id: String, spk: String) -> void:
	if _elias_actor == null or _arthur_actor == null:
		return
	match line_id:
		"CH01_ELIAS_001":
			_arthur_actor.walk([OFFICE_WAIT], _arthur_actor.yaw_for(Vector3(-0.8, 0, -2.0)))
			_elias_actor.turn(PI / 2.0)                   # from the window to the room
		"CH01_ELIAS_002":
			_elias_actor.walk_then_sit([Vector3(1.5, 0, -1.98), ELIAS_STAND], PI)
		"CH01_ARTHUR_002":
			_arthur_actor.walk_then_sit([Vector3(0.8, 0, -0.55), ARTHUR_STAND], 0.0)
		"CH01_ELIAS_012":
			_elias_actor.stand_then_walk([Vector3(1.5, 0, -1.98), Vector3(2.9, 0, -1.0)], -PI / 2.0)
		"CH01_ELIAS_013":
			_elias_actor.turn(PI / 2.0)
		"CH01_ARTHUR_009":
			_arthur_actor.stand_then_walk([], -PI / 2.0)
	_elias_actor.talking(spk == "ELIAS")
	_arthur_actor.talking(false)


func _office_shot(kind: String) -> Dictionary:
	var o := office
	match kind:
		"elias":
			return {"from": o.to_global(Vector3(-0.9, 1.5, -0.2)), "to": o.to_global(Vector3(-0.6, 1.5, -0.4)),
					"look_from": o.to_global(Vector3(0.0, 1.35, -2.0)), "look_to": o.to_global(Vector3(0.0, 1.35, -2.0)),
					"follow": _elias, "seconds": 9.0, "fov": 55.0}
		"arthur":
			return {"from": o.to_global(Vector3(-1.2, 1.6, -2.3)), "to": o.to_global(Vector3(-0.9, 1.6, -2.0)),
					"look_from": o.to_global(Vector3(0.0, 1.3, 0.0)), "look_to": o.to_global(Vector3(0.0, 1.3, 0.0)),
					"follow": _arthur, "seconds": 9.0, "fov": 55.0}
		_:
			return {"from": o.to_global(Vector3(3.6, 1.8, 2.7)), "to": o.to_global(Vector3(3.1, 1.7, 2.3)),
					"look_from": o.to_global(Vector3(-0.3, 1.2, -0.8)), "look_to": o.to_global(Vector3(-0.3, 1.2, -0.8)),
					"seconds": 14.0, "fov": 62.0}
