extends Node3D
## Visual model of the lawyer: the Mixamo suit character with idle and walk animations.
## Put the files in assets/characters/lawyer/ (other common names are accepted too):
##   lawyer.glb   the slimmed character with the walk animation (made by tools/slim_character.gd)
##   walking.fbx  the original 55 MB export, only used if lawyer.glb is missing
##   idle.fbx     optional: the idle animation is already inside lawyer.glb

const FOLDER := "res://assets/characters/lawyer/"
const MODEL_FILES := ["lawyer.glb", "walking.fbx", "Walking.fbx"]
const IDLE_FILES := ["idle.fbx", "Idle.fbx", "Breathing_Idle.fbx", "Breathing Idle.fbx", "breathing_idle.fbx"]
const ALBEDO_FILE := "textures/lawyer_albedo.png"
const NORMAL_FILE := "textures/lawyer_normal.png"
const HAIR_FILE := "textures/lawyer_hair.png"
const SOURCE_ANIMATION := "mixamo_com"
const HIPS_TRACK := "Skeleton3D:mixamorig7_Hips"
const LIBRARY := "lawyer"
const WALK_STRIDE_SPEED := 1.71  ## metres per second the walk animation covers at speed 1.0
const BLEND_TIME := 0.2
## Extra Mixamo animations (copied from the FBX files in assets/characters/lawyer/anims/).
const ANIM_FILES := {"run": "anims/running.fbx", "sprint": "anims/sprinting.fbx", "jump": "anims/jumping.fbx"}
const RUN_STRIDE_SPEED := 4.55     ## metres per second the run cycle covers at speed 1.0
const SPRINT_STRIDE_SPEED := 5.68
const WALK_MAX := 3.2              ## up to this speed the walk plays, then the run, then the sprint
const RUN_MAX := 5.4
const JUMP_PLAY_SPEED := 2.4       ## the 2.4 s jump clip is played fast, to fit a short hop
const JUMP_MIN_TIME := 0.55        ## seconds before a landing can be cut short by walking on

var animation_player: AnimationPlayer

var _walking := false
var _has_idle := false
var _gait := "idle"
var _jumping := false
var _jump_started_ms := 0
var _body_material: StandardMaterial3D  ## the suit and skin material, tinted by the wardrobe


func _ready() -> void:
	rotation.y = PI  # Mixamo characters face +Z, but the game's forward is -Z
	var model_scene := _load_first(MODEL_FILES)
	if model_scene == null:
		push_error("Player model not found. Expected one of %s in %s (and let Godot import it)." % [MODEL_FILES, FOLDER])
		return
	var model := model_scene.instantiate()
	add_child(model)
	_apply_materials(model)
	animation_player = _find_animation_player(model)

	var library := AnimationLibrary.new()
	library.add_animation("walk", _make_walk(animation_player.get_animation(SOURCE_ANIMATION)))

	var idle_scene := _load_first(IDLE_FILES)
	var embedded_idle := animation_player.get_animation("idle") if animation_player.has_animation("idle") else null
	if embedded_idle != null:
		library.add_animation("idle", _make_loop(embedded_idle))
		_has_idle = true
	elif idle_scene != null:
		var idle_model := idle_scene.instantiate()
		var idle_source := _find_animation_player(idle_model).get_animation(SOURCE_ANIMATION)
		library.add_animation("idle", _make_loop(idle_source))
		idle_model.free()
		_has_idle = true
	else:
		push_error("Idle animation not found. Expected one of %s in %s (and let Godot import it). The character will freeze instead of idling." % [IDLE_FILES, FOLDER])

	_add_extra_animations(library)
	animation_player.add_animation_library(LIBRARY, library)
	if _has_idle:
		animation_player.play(LIBRARY + "/idle")


## Call every physics frame with the player's horizontal speed in metres per second.
## The gait follows the speed: idle, walk, run, sprint. While `airborne` after a jump the jump
## clip keeps playing.
func set_movement(speed: float, airborne := false) -> void:
	if animation_player == null:
		return
	if _jumping:
		var elapsed := float(Time.get_ticks_msec() - _jump_started_ms) / 1000.0
		var clip_time := _clip_length("jump") / JUMP_PLAY_SPEED
		var landed_and_moving := not airborne and elapsed > JUMP_MIN_TIME and speed > 0.1
		if elapsed < clip_time and not landed_and_moving:
			return
		_jumping = false
		_gait = ""   # pick the ground animation again
	var gait := "idle"
	if speed > 0.1:
		gait = "walk" if speed <= WALK_MAX else ("run" if speed <= RUN_MAX else "sprint")
	_walking = gait != "idle"
	if gait != _gait:
		_gait = gait
		if gait != "idle":
			animation_player.play(LIBRARY + "/" + gait, BLEND_TIME)
		elif _has_idle:
			animation_player.play(LIBRARY + "/idle", BLEND_TIME)
		else:
			animation_player.pause()
	match gait:
		"walk":
			animation_player.speed_scale = speed / WALK_STRIDE_SPEED
		"run":
			animation_player.speed_scale = speed / RUN_STRIDE_SPEED
		"sprint":
			animation_player.speed_scale = speed / SPRINT_STRIDE_SPEED
		_:
			animation_player.speed_scale = 1.0


## Plays the jump clip once. Call it the moment the player leaves the ground.
func start_jump() -> void:
	if animation_player == null or not animation_player.has_animation(LIBRARY + "/jump"):
		return
	_jumping = true
	_jump_started_ms = Time.get_ticks_msec()
	animation_player.speed_scale = JUMP_PLAY_SPEED
	animation_player.play(LIBRARY + "/jump", 0.1)


func is_walking() -> bool:
	return _walking


func is_jumping() -> bool:
	return _jumping


func current_gait() -> String:
	return _gait


func _clip_length(clip: String) -> float:
	var path := LIBRARY + "/" + clip
	return animation_player.get_animation(path).length if animation_player.has_animation(path) else 1.0


func _add_extra_animations(library: AnimationLibrary) -> void:
	for clip in ANIM_FILES:
		var path: String = FOLDER + ANIM_FILES[clip]
		if not ResourceLoader.exists(path):
			push_warning("Animation not found: " + path)
			continue
		var scene := load(path) as PackedScene
		if scene == null:
			continue
		var instance := scene.instantiate()
		var players := instance.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty() and (players[0] as AnimationPlayer).has_animation(SOURCE_ANIMATION):
			var source: Animation = (players[0] as AnimationPlayer).get_animation(SOURCE_ANIMATION)
			library.add_animation(clip, _make_once(source) if clip == "jump" else _make_walk(source))
		instance.free()


## A one-shot copy (the jump), with any forward travel of the hips removed.
func _make_once(source: Animation) -> Animation:
	var anim: Animation = _make_walk(source)
	anim.loop_mode = Animation.LOOP_NONE
	return anim


## The FBX textures are 4096 px and embedded in the file, so they are not used. The game
## applies its own 1024 px copies instead, which are small enough for low-end phones.
func _apply_materials(model: Node) -> void:
	var body := _make_material(ALBEDO_FILE, NORMAL_FILE, false)
	_body_material = body
	var hair := _make_material(HAIR_FILE, "", true)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		var is_hair := "Hair" in mesh_node.name or "Eyelash" in mesh_node.name
		for surface in mesh_node.mesh.get_surface_count():
			mesh_node.set_surface_override_material(surface, hair if is_hair else body)


## The wardrobe tints the suit. White leaves the original look.
func set_tint(color: Color) -> void:
	if _body_material != null:
		_body_material.albedo_color = color


func _make_material(albedo_file: String, normal_file: String, cutout: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = _load_texture(albedo_file)
	material.roughness = 1.0
	if normal_file != "":
		material.normal_enabled = true
		material.normal_texture = _load_texture(normal_file)
	if cutout:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _load_texture(file: String) -> Texture2D:
	var path := FOLDER + file
	if not ResourceLoader.exists(path):
		push_error("Texture not found: " + path)
		return null
	return load(path) as Texture2D


func _load_first(files: Array) -> PackedScene:
	for file in files:
		var path: String = FOLDER + file
		if ResourceLoader.exists(path):
			var scene := load(path) as PackedScene
			if scene != null:
				return scene
	return null


func _find_animation_player(root: Node) -> AnimationPlayer:
	return root.find_children("*", "AnimationPlayer", true, false)[0]


func _make_loop(source: Animation) -> Animation:
	var anim: Animation = source.duplicate()
	anim.loop_mode = Animation.LOOP_LINEAR
	return anim


## The source walk moves the hips forward by about 1.7 m per cycle. The game moves the
## player body instead, so the forward travel is removed to make the walk in place.
func _make_walk(source: Animation) -> Animation:
	var anim := _make_loop(source)
	var track := anim.find_track(NodePath(HIPS_TRACK), Animation.TYPE_POSITION_3D)
	if track >= 0:
		var first: Vector3 = anim.track_get_key_value(track, 0)
		for i in anim.track_get_key_count(track):
			var value: Vector3 = anim.track_get_key_value(track, i)
			anim.track_set_key_value(track, i, Vector3(value.x, value.y, first.z))
	return anim
