extends Node
## Moves one character through a scene: walk a route, sit, talk, stand, turn.
## Every action records where it will end up, so when a later action starts (the player tapped
## through the dialogue) the earlier one is finished at once instead of leaving the body half way.

const StageClips := preload("res://scripts/story/stage_clips.gd")
signal finished  ## an action ran to its end (or was finished early by the next one)

const TURN_SPEED := 4.0  ## radians per second

const StageActorScript := preload("res://scripts/story/stage_actor.gd")

var figure: Node3D
var player: AnimationPlayer
var skeleton: Skeleton3D
var yaw_fix := 0.0          ## PI for the player model, which faces +Z
var idle_clip := "stage/stand_idle"
var seated := false
var info: Dictionary = {}   ## StageClips.install result
var seat_drop := 0.0        ## the seated pose is lifted or dropped by this to meet the chair

var _token := 0
var _final: Dictionary = {}


## Gives a character (a ModelFigure or the PlayerModel) the stage clips and returns its actor, or null
## when the model has no usable skeleton.
static func attach(figure_node: Node3D) -> Node:
	var anim: AnimationPlayer = null
	var skel: Skeleton3D = null
	var fix := 0.0
	var idle := "stage/stand_idle"
	var info := {}
	if figure_node.has_method("enable_stage_clips"):
		anim = figure_node.enable_stage_clips()
		skel = figure_node.skeleton
		info = figure_node.stage
	else:
		anim = figure_node.get("animation_player")
		var found := figure_node.find_children("*", "Skeleton3D", true, false)
		if anim == null or found.is_empty():
			return null
		skel = found[0]
		info = StageClips.install(anim, skel)
		fix = PI
		idle = "lawyer/idle" if anim.has_animation("lawyer/idle") else "stage/stand_idle"
	if anim == null or skel == null or int(info.get("hips", -1)) < 0:
		return null
	var hips: int = info["hips"]
	var parent := skel.get_bone_parent(hips)
	var parent_basis := skel.get_bone_global_rest(parent).basis if parent >= 0 else Basis.IDENTITY
	info["to_room"] = figure_node.global_transform.basis.orthonormalized().inverse() * skel.global_transform.basis * parent_basis
	var hips_world: Vector3 = skel.global_transform * skel.get_bone_global_rest(hips).origin
	info["world_scale"] = maxf(hips_world.y - figure_node.global_position.y, 0.1) / StageClips.CLIP_HIPS_HEIGHT
	var actor: Node = StageActorScript.new()
	actor.setup(figure_node, anim, skel, info, fix, idle)
	return actor


func setup(figure_node: Node3D, anim_player: AnimationPlayer, skel: Skeleton3D, stage_info: Dictionary,
		fix := 0.0, idle := "stage/stand_idle") -> void:
	figure = figure_node
	player = anim_player
	skeleton = skel
	info = stage_info
	yaw_fix = fix
	idle_clip = idle
	figure_node.add_child(self)


## The yaw (figure rotation.y) that makes the figure face along `direction` (x, z of the room).
func yaw_for(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z) + yaw_fix


func place(pos: Vector3, facing: float) -> void:
	figure.position = pos
	figure.rotation.y = facing + yaw_fix


func facing() -> float:
	return figure.rotation.y - yaw_fix


func speed() -> float:
	return StageClips.CLIP_WALK_SPEED * _world_scale()


func _world_scale() -> float:
	return float(info.get("world_scale", 1.0))


func clip_length(clip: String) -> float:
	var path := StageClips.LIBRARY + "/" + clip
	return player.get_animation(path).length if player.has_animation(path) else 0.0


func play(clip: String, blend := 0.25, rate := 1.0) -> void:
	var path := clip if "/" in clip else StageClips.LIBRARY + "/" + clip
	if player != null and player.has_animation(path):
		player.speed_scale = rate
		player.play(path, blend)


## Finishes whatever is running at its destination.
func snap() -> void:
	_token += 1
	if _final.is_empty():
		return
	finished.emit.call_deferred()
	if _final.has("pos"):
		figure.position = _final["pos"]
	if _final.has("yaw"):
		figure.rotation.y = float(_final["yaw"])
	if _final.has("seated"):
		seated = bool(_final["seated"])
	play(String(_final.get("clip", idle_clip)), 0.1)
	_final = {}


func _begin() -> int:
	snap()
	return _token


## Walks through the points (room space) and ends facing `end_facing` (radians, facing convention).
func walk(points: Array, end_facing: float) -> void:
	var token := _begin()
	_final = {"pos": points[points.size() - 1], "yaw": end_facing + yaw_fix, "clip": idle_clip, "seated": false}
	seated = false
	if await _walk(points, end_facing, token):
		play(idle_clip, 0.25)
		_final = {}
		finished.emit()


func _walk(points: Array, end_facing: float, token: int) -> bool:
	play("walk", 0.25)
	for point: Vector3 in points:
		var flat: Vector3 = point - figure.position
		flat.y = 0.0
		if flat.length() < 0.02:
			continue
		if not await _turn_to(yaw_for(flat), token):
			return false
		var tween := create_tween()
		tween.tween_property(figure, "position", Vector3(point.x, figure.position.y, point.z), flat.length() / speed())
		await tween.finished
		if token != _token:
			return false
	return await _turn_to(end_facing + yaw_fix, token)


func _turn_to(target: float, token: int) -> bool:
	var diff := wrapf(target - figure.rotation.y, -PI, PI)
	if absf(diff) > 0.02:
		var tween := create_tween()
		tween.tween_property(figure, "rotation:y", figure.rotation.y + diff, absf(diff) / TURN_SPEED)
		await tween.finished
	return token == _token


## Turns on the spot, with the head turn clip when `head` is set.
func turn(end_facing: float, head := true) -> void:
	var token := _begin()
	_final = {"yaw": end_facing + yaw_fix, "clip": _rest_clip()}
	if head and not seated:
		play("head_turn", 0.2)
	if not await _turn_to(end_facing + yaw_fix, token):
		return
	if head and not seated:
		await get_tree().create_timer(maxf(0.0, clip_length("head_turn") - 0.8)).timeout
		if token != _token:
			return
	play(_rest_clip(), 0.3)
	_final = {}


## Turns round on the spot with the 180-degree turn clip (the clip turns the body, so the figure is
## rotated by the same half turn once it ends) and carries straight on into `then_clip`.
func turn_away(then_clip := "") -> void:
	var token := _begin()
	if seated or not player.has_animation(StageClips.LIBRARY + "/turn_away"):
		return
	var end_yaw := figure.rotation.y + PI
	_final = {"yaw": end_yaw, "clip": _rest_clip()}
	play("turn_away", 0.15)
	await get_tree().create_timer(clip_length("turn_away")).timeout
	if token != _token:
		return
	figure.rotation.y = end_yaw
	play(then_clip if then_clip != "" else _rest_clip(), 0.0)
	_final = {}


## Walks the route, then sits back onto the chair behind the last point (facing `facing_dir`).
func walk_then_sit(points: Array, facing_dir: float) -> void:
	var token := _begin()
	var stand_pos: Vector3 = points[points.size() - 1]
	_final = _sit_final(stand_pos, facing_dir)
	seated = false
	if not await _walk(points, facing_dir, token):
		return
	await _sit(stand_pos, facing_dir, token)


func sit(stand_pos: Vector3, facing_dir: float) -> void:
	var token := _begin()
	_final = _sit_final(stand_pos, facing_dir)
	figure.position = stand_pos
	if not await _turn_to(facing_dir + yaw_fix, token):
		return
	await _sit(stand_pos, facing_dir, token)


## Starts the scene already sitting: the body is put where sitting down from `stand_pos` would end.
func start_seated(stand_pos: Vector3, facing_dir: float) -> void:
	snap()
	var final := _sit_final(stand_pos, facing_dir)
	figure.position = final["pos"]
	figure.rotation.y = facing_dir + yaw_fix
	seated = true
	play("sit_idle", 0.0)


func _sit_final(stand_pos: Vector3, facing_dir: float) -> Dictionary:
	var end_pos := stand_pos + _travel("sit_down", facing_dir) + Vector3(0, seat_drop, 0)
	return {"pos": end_pos, "yaw": facing_dir + yaw_fix, "clip": "sit_idle", "seated": true}


func _sit(stand_pos: Vector3, facing_dir: float, token: int) -> void:
	var end_pos: Vector3 = _sit_final(stand_pos, facing_dir)["pos"]
	play("sit_down", 0.2)
	await get_tree().create_timer(clip_length("sit_down")).timeout
	if token != _token:
		return
	seated = true
	figure.position = end_pos
	play("sit_idle", 0.0)
	_final = {}


## Gets up from the chair, then walks the route (if any) and ends facing `end_facing`.
func stand_then_walk(points: Array, end_facing: float) -> void:
	var token := _begin()
	var stand_pos := figure.position - Vector3(0, seat_drop, 0) + _travel("stand_up", facing())
	var last: Vector3 = points[points.size() - 1] if not points.is_empty() else stand_pos
	_final = {"pos": last, "yaw": end_facing + yaw_fix, "clip": idle_clip, "seated": false}
	play("stand_up", 0.2)
	await get_tree().create_timer(clip_length("stand_up")).timeout
	if token != _token:
		return
	seated = false
	figure.position = stand_pos
	if points.is_empty():
		if await _turn_to(end_facing + yaw_fix, token):
			play(idle_clip, 0.0)
			_final = {}
		return
	if await _walk(points, end_facing, token):
		play(idle_clip, 0.25)
		_final = {}


## Seated characters talk with the talking clip while they speak, and sit quietly otherwise.
func talking(on: bool) -> void:
	if not seated:
		return
	play("sit_talk" if on else "sit_idle", 0.3)
	if on:
		var anim := player.get_animation(StageClips.LIBRARY + "/sit_talk")
		if anim != null:
			player.seek(randf() * maxf(anim.length - 8.0, 0.0), true)


func _rest_clip() -> String:
	return "sit_idle" if seated else idle_clip


## How far the body moves (room space) when `clip` plays while facing `facing_dir`.
func _travel(clip: String, facing_dir: float) -> Vector3:
	var local: Vector3 = info.get("offsets", {}).get(clip, Vector3.ZERO)
	var basis_to_room: Basis = info.get("to_room", Basis.IDENTITY)
	var world_basis := Basis(Vector3.UP, facing_dir + yaw_fix) * basis_to_room
	return world_basis * local
