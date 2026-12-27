extends Node
## Stages story scenes in the live world: puts the characters on their marks, runs the camera,
## and cuts to whoever is speaking, while the dialogue box shows subtitles over the top.
## Scenes without a built set return false from has_set() and fall back to a plain subtitle card.

const PlayerModelScript := preload("res://scripts/player/player_model.gd")
const WorldClockScript := preload("res://scripts/world/world_clock.gd")
const CharacterLibrary := preload("res://scripts/world/character_library.gd")
const StorySetScript := preload("res://scripts/world/story_set.gd")

const STAGED := ["scene01", "scene02", "scene03", "scene04", "scene05", "scene06", "scene07", "scene08"]
## Scenes played in a small built set, far from the street: which set, and where it stands.
const SET_FOR := {"scene03": "detention_office", "scene04": "hotel_lobby", "scene05": "hotel_corridor", "scene08": "unknown_office"}
const SET_ORIGINS := {"detention_office": Vector3(-400, 0, 1200), "hotel_lobby": Vector3(-400, 0, 800), "hotel_corridor": Vector3(-400, 0, 1600), "unknown_office": Vector3(-400, 0, 400)}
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
var _shot: Dictionary = {}
var _shot_time := 0.0
var _cast: Array = []
var _elias: Node3D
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
	var spk := String(beat["spk"])
	match _scene:
		"scene01":
			var table := {"CH01_NARR_005": "courthouse", "CH01_NARR_009": "street", "CH01_NARR_011": "pull"}
			if table.has(String(beat["id"])):
				_cut(_city_shot(table[String(beat["id"])]))
		"scene02":
			_cut(_office_shot("elias" if spk == "ELIAS" else ("arthur" if spk == "ARTHUR" else "wide")))
			if spk == "ELIAS" and _elias != null:
				_gestures += 1
				if _gestures % 3 == 0:
					_elias.nod()
				else:
					_elias.gesture()
		"scene03":
			_cut(_active_set.shot("client" if spk == "WHIT" else ("arthur" if spk == "ARTHUR" else "wide")))
			_act(spk == "WHIT")
		"scene04":
			_cut(_active_set.shot("clerk" if spk == "HOTEL" else ("arthur" if spk == "ARTHUR" else "wide")))
			_act(spk == "HOTEL")
		"scene05":
			_cut(_active_set.shot("detective" if spk == "MERCER" else ("arthur" if spk == "ARTHUR" else "wide")))
			_act(spk == "MERCER")
		"scene08":
			_cut(_active_set.shot("sloane" if spk == "SLOANE" else ("voice" if spk == "VOICE2" else "wide")))
			_act(spk == "SLOANE")
		"scene06", "scene07":
			courtroom.cut_to(String(COURT_SHOTS.get(spk, "wide")), 0.5)


func _process(delta: float) -> void:
	if camera == null or _shot.is_empty() or not camera.current:
		return
	_shot_time += delta
	var t := clampf(_shot_time / float(_shot["seconds"]), 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	var pos: Vector3 = (_shot["from"] as Vector3).lerp(_shot["to"], t)
	var look: Vector3 = (_shot["look_from"] as Vector3).lerp(_shot["look_to"], t)
	camera.look_at_from_position(pos, look)


func _cut(shot: Dictionary) -> void:
	_shot = shot
	_shot_time = 0.0
	camera.fov = float(shot.get("fov", 60.0))
	camera.look_at_from_position(shot["from"], shot["look_from"])


# ---- after the scene ---------------------------------------------------------

func cleanup(scene_id: String) -> void:
	for n in _cast:
		if is_instance_valid(n):
			n.queue_free()
	_cast = []
	_elias = null
	_actor = null
	_shot = {}
	if _active_set != null:
		if scene_id in ["scene03", "scene04", "scene05"]:
			# Keep the destination environment loaded for free-roam after its cutscene.
			cases.leave_stage_set()
			cases.restore_player_camera()
			return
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
			return {"from": c + Vector3(55, 50, 55), "to": c + Vector3(34, 40, 36),
					"look_from": c + Vector3(0, 8, 0), "look_to": c + Vector3(0, 8, 0), "seconds": 16.0, "fov": 55.0}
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
	elif kind == "detention_office":
		var client: Node3D = CharacterLibrary.new_figure("")
		_place(client, "client", false)
		client.setup("witness", 1947, false, true)
		_actor = client
		var arthur: Node3D = PlayerModelScript.new()
		_place(arthur, "arthur", true)
	elif kind == "hotel_corridor":
		var detective: Node3D = CharacterLibrary.new_figure("officer")
		_place(detective, "detective", false)
		detective.setup("officer", 1947, false, true)
		_actor = detective
		var arthur: Node3D = PlayerModelScript.new()
		_place(arthur, "arthur", true)
	else:
		var clerk: Node3D = CharacterLibrary.new_figure("")
		_place(clerk, "clerk", false)
		clerk.setup("reporter", 5, false, true)  # placeholder: a code-built woman until a model is found
		_actor = clerk
		var arthur: Node3D = PlayerModelScript.new()
		_place(arthur, "arthur", true)


## Adds a person to the active set on one of its marks (`is_player_model`: that model faces +Z).
func _place(person: Node3D, mark_name: String, is_player_model: bool) -> void:
	var m: Dictionary = _active_set.mark(mark_name)
	_active_set.add_child(person)
	person.position = m["pos"]
	person.rotation.y = float(m["yaw"]) + (PI if is_player_model else 0.0)
	_cast.append(person)


## The speaker moves a little: a gesture, and every third line a nod.
func _act(speaking: bool) -> void:
	if not speaking or _actor == null or not _actor.has_method("gesture"):
		return
	_gestures += 1
	if _gestures % 3 == 0:
		_actor.nod()
	else:
		_actor.gesture()


func _enter_office_set() -> void:
	cases.enter_stage_office()
	_elias = CharacterLibrary.new_figure("elias")
	office.add_child(_elias)
	_elias.setup("prosecutor", 1947, false, true)
	_elias.position = Vector3(-0.9, 0.0, -1.6)
	_elias.rotation.y = -2.52
	_cast.append(_elias)
	var arthur: Node3D = PlayerModelScript.new()
	office.add_child(arthur)
	arthur.position = Vector3(1.4, 0.0, 1.6)
	arthur.rotation.y = 0.62 + PI  # the model faces +Z
	_cast.append(arthur)


func _office_shot(kind: String) -> Dictionary:
	var o := office
	match kind:
		"elias":
			return {"from": o.to_global(Vector3(1.0, 1.55, 0.2)), "to": o.to_global(Vector3(0.8, 1.55, -0.1)),
					"look_from": o.to_global(Vector3(-0.9, 1.5, -1.6)), "look_to": o.to_global(Vector3(-0.9, 1.5, -1.6)),
					"seconds": 9.0, "fov": 48.0}
		"arthur":
			return {"from": o.to_global(Vector3(-0.3, 1.5, -1.0)), "to": o.to_global(Vector3(0.0, 1.5, -0.7)),
					"look_from": o.to_global(Vector3(1.4, 1.55, 1.6)), "look_to": o.to_global(Vector3(1.4, 1.55, 1.6)),
					"seconds": 9.0, "fov": 50.0}
		_:
			return {"from": o.to_global(Vector3(3.6, 1.8, 2.7)), "to": o.to_global(Vector3(3.1, 1.7, 2.3)),
					"look_from": o.to_global(Vector3(-0.3, 1.2, -0.8)), "look_to": o.to_global(Vector3(-0.3, 1.2, -0.8)),
					"seconds": 14.0, "fov": 62.0}
