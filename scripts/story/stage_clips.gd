extends RefCounted
## Loads the Mixamo stage clips (walk, sit, stand, talk, head turn) onto any Mixamo-rigged model.
## The clips come from assets/characters/lawyer/anims/. Bone names are matched by their plain name
## ("Hips", "LeftArm"...), so Arthur (mixamorig7_Hips) and Elias (mixamorig_Hips_01) both work.
## Walk and the seated loops are made in place; the sit and stand clips keep the hips travel,
## and `offsets` says how far that moves the body so the actor can carry on from there.

const FOLDER := "res://assets/characters/lawyer/anims/"
const LIBRARY := "stage"
const FILES := {
	"walk": "Standard_Walk.fbx",
	"sit_down": "Stand_To_Sit.fbx",
	"sit_idle": "Sitting_Idle_1.fbx",
	"sit_talk": "Sitting_Talking.fbx",
	"stand_up": "Sit_To_Stand.fbx",
	"head_turn": "Cocky_Head_Turn.fbx",
	"turn_away": "Turn_Briefcase.fbx",
	"stand_idle": "Standing_Idle.fbx",
}
const LOOPING := ["walk", "sit_idle", "sit_talk", "stand_idle"]
const IN_PLACE := ["walk", "sit_idle", "sit_talk", "head_turn", "turn_away", "stand_idle"]
const SOURCE_ANIMATION := "mixamo_com"
const CLIP_HIPS_HEIGHT := 0.9887   ## the standing hips height in the clips, in metres
const MAX_SIMPLE_DELTA := 0.75   ## radians; above this the simple rest-pose retarget is not trusted
const CLIP_WALK_SPEED := 1.4917    ## metres per second the walk covers at speed 1 for that height


## Plain bone name: "mixamorig7_Hips" and "mixamorig_Hips_01" are both "Hips".
## Models with a plain (non-Mixamo) rig, such as Mercer's: their bone names map onto Mixamo's.
const ALIASES := {
	"hips": "Hips", "spine": "Spine", "chest": "Spine1", "neck": "Neck", "head": "Head",
	"shoulderL": "LeftShoulder", "upperArmL": "LeftArm", "forearmL": "LeftForeArm", "handL": "LeftHand",
	"shoulderR": "RightShoulder", "upperArmR": "RightArm", "forearmR": "RightForeArm", "handR": "RightHand",
	"thighL": "LeftUpLeg", "shinL": "LeftLeg", "footL": "LeftFoot",
	"thighR": "RightUpLeg", "shinR": "RightLeg", "footR": "RightFoot",
}


static func plain(bone: String) -> String:
	if ALIASES.has(bone):
		return ALIASES[bone]
	var n := bone
	if n.begins_with("mixamorig"):
		n = n.substr(9)
		while n.length() > 0 and n[0] >= "0" and n[0] <= "9":
			n = n.substr(1)
		if n.begins_with("_") or n.begins_with(":"):
			n = n.substr(1)
	var tail := n.rfind("_")
	if tail > 0 and n.substr(tail + 1).is_valid_int():
		n = n.substr(0, tail)
	return n


## Adds the "stage" library to `player`, retargeted to `skeleton`. Returns
## {"offsets": {clip: Vector3 hips travel in the hips' parent space}, "hips": bone index,
##  "height_ratio": target hips height / clip hips height}.
static func install(player: AnimationPlayer, skeleton: Skeleton3D) -> Dictionary:
	var result := {"offsets": {}, "hips": -1, "height_ratio": 1.0}
	if player.has_animation_library(LIBRARY):
		return result
	var bones := {}
	for i in skeleton.get_bone_count():
		bones[plain(skeleton.get_bone_name(i))] = skeleton.get_bone_name(i)
	var hips_index := skeleton.find_bone(String(bones.get("Hips", "")))
	if hips_index < 0:
		push_warning("StageClips: no hips bone on " + str(skeleton.get_path()))
		return result
	var ratio := skeleton.get_bone_rest(hips_index).origin.y / CLIP_HIPS_HEIGHT
	result["hips"] = hips_index
	result["height_ratio"] = ratio
	var root: Node = player.get_node(player.root_node)
	var skeleton_path := String(root.get_path_to(skeleton))
	var library := AnimationLibrary.new()
	var standing_pose: Animation = null
	for clip in FILES:
		var scene := load(FOLDER + FILES[clip]) as PackedScene
		if scene == null:
			push_warning("StageClips: missing " + FILES[clip])
			continue
		var holder := scene.instantiate()
		var players := holder.find_children("*", "AnimationPlayer", true, false)
		if players.is_empty() or not (players[0] as AnimationPlayer).has_animation(SOURCE_ANIMATION):
			holder.free()
			continue
		var source: Animation = (players[0] as AnimationPlayer).get_animation(SOURCE_ANIMATION)
		var source_skeletons := holder.find_children("*", "Skeleton3D", true, false)
		var source_skeleton: Skeleton3D = source_skeletons[0] if not source_skeletons.is_empty() else null
		var deltas := _rest_deltas(source_skeleton, skeleton)
		var anim: Animation
		if source_skeleton != null and _worst_angle(deltas) > MAX_SIMPLE_DELTA:
			# A rig that is posed or built differently from Mixamo's: retarget through model space.
			anim = _retarget_global(source, source_skeleton, holder, skeleton, skeleton_path, ratio, clip, hips_index)
		else:
			anim = _retarget(source, bones, skeleton_path, ratio, clip, deltas)
		result["offsets"][clip] = _hips_offset(anim, skeleton_path + ":" + String(bones["Hips"]))
		library.add_animation(clip, anim)
		if clip == "head_turn":
			standing_pose = _first_frame(anim)
		holder.free()
	if standing_pose != null and not library.has_animation("stand_idle"):
		library.add_animation("stand_idle", standing_pose)   # only if the standing idle clip is missing
	player.add_animation_library(LIBRARY, library)
	return result


## For each plain bone name: target rest rotation * inverse(source rest rotation). A model posed
## differently at rest (A-pose instead of T-pose) gets the clip's motion applied on top of its own pose.
static func _rest_deltas(source: Skeleton3D, target: Skeleton3D) -> Dictionary:
	var out := {}
	if source == null:
		return out
	var source_rest := {}
	for i in source.get_bone_count():
		source_rest[plain(source.get_bone_name(i))] = source.get_bone_rest(i).basis.get_rotation_quaternion()
	for i in target.get_bone_count():
		var key := plain(target.get_bone_name(i))
		if source_rest.has(key):
			var q: Quaternion = target.get_bone_rest(i).basis.get_rotation_quaternion() * (source_rest[key] as Quaternion).inverse()
			out[key] = q
	return out


static func _retarget(source: Animation, bones: Dictionary, skeleton_path: String, ratio: float, clip: String, deltas: Dictionary = {}) -> Animation:
	var anim := Animation.new()
	anim.length = source.length
	anim.loop_mode = Animation.LOOP_LINEAR if clip in LOOPING else Animation.LOOP_NONE
	for t in source.get_track_count():
		var path := String(source.track_get_path(t))
		var bone_name := plain(path.get_slice(":", 1))
		if not bones.has(bone_name):
			continue
		var type := source.track_get_type(t)
		if type != Animation.TYPE_POSITION_3D and type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_SCALE_3D:
			continue
		var index := anim.add_track(type)
		anim.track_set_path(index, NodePath(skeleton_path + ":" + String(bones[bone_name])))
		anim.track_set_interpolation_type(index, source.track_get_interpolation_type(t))
		var first := Vector3.ZERO
		if type == Animation.TYPE_POSITION_3D and source.track_get_key_count(t) > 0:
			first = source.track_get_key_value(t, 0)
		for k in source.track_get_key_count(t):
			var value: Variant = source.track_get_key_value(t, k)
			if type == Animation.TYPE_ROTATION_3D and deltas.has(bone_name):
				value = (deltas[bone_name] as Quaternion) * (value as Quaternion)
			if type == Animation.TYPE_POSITION_3D:
				var v: Vector3 = value
				if clip in IN_PLACE:
					v.x = first.x
					v.z = first.z
				value = v * ratio
			anim.track_insert_key(index, source.track_get_key_time(t, k), value)
	return anim


static func _hips_offset(anim: Animation, hips_path: String) -> Vector3:
	var track := anim.find_track(NodePath(hips_path), Animation.TYPE_POSITION_3D)
	if track < 0 or anim.track_get_key_count(track) == 0:
		return Vector3.ZERO
	var first: Vector3 = anim.track_get_key_value(track, 0)
	var last: Vector3 = anim.track_get_key_value(track, anim.track_get_key_count(track) - 1)
	return Vector3(last.x - first.x, 0.0, last.z - first.z)


## A still standing pose: every track keeps only its first key.
static func _first_frame(anim: Animation) -> Animation:
	var still: Animation = anim.duplicate()
	still.loop_mode = Animation.LOOP_LINEAR
	still.length = 1.0
	for t in still.get_track_count():
		while still.track_get_key_count(t) > 1:
			still.track_remove_key(t, still.track_get_key_count(t) - 1)
		if still.track_get_key_count(t) == 1:
			still.track_set_key_time(t, 0, 0.0)
	return still


static func _worst_angle(deltas: Dictionary) -> float:
	var worst := 0.0
	for key in deltas:
		var angle: float = (deltas[key] as Quaternion).get_angle()
		if angle > PI:
			angle = TAU - angle
		worst = maxf(worst, angle)
	return worst


## Rotation of a node's frame relative to `stop`, with scale removed.
static func _frame_of(node: Node3D, stop: Node) -> Quaternion:
	var b := Basis.IDENTITY
	var cursor: Node = node
	while cursor != null and cursor != stop:
		if cursor is Node3D:
			b = (cursor as Node3D).transform.basis.orthonormalized() * b
		cursor = cursor.get_parent()
	return b.get_rotation_quaternion()


static func _global_rests(skeleton: Skeleton3D, frame: Quaternion) -> Array:
	var out: Array = []
	for i in skeleton.get_bone_count():
		out.append(frame * skeleton.get_bone_global_rest(i).basis.orthonormalized().get_rotation_quaternion())
	return out


## Model-space retarget: every bone's swing away from its own rest pose (in model space) is applied
## to the matching bone of the target, whatever local axes either rig uses.
static func _retarget_global(source: Animation, source_skeleton: Skeleton3D, holder: Node,
		target: Skeleton3D, skeleton_path: String, ratio: float, clip: String, hips_index: int) -> Animation:
	var anim := Animation.new()
	anim.length = source.length
	anim.loop_mode = Animation.LOOP_LINEAR if clip in LOOPING else Animation.LOOP_NONE
	var source_frame := _frame_of(source_skeleton, holder)
	var target_frame := _frame_of(target, target.owner if target.owner != null else target.get_parent())
	var source_rest := _global_rests(source_skeleton, source_frame)
	var target_rest := _global_rests(target, target_frame)
	# Which source bone drives each target bone, and the source rotation track of each source bone.
	var source_index := {}
	var source_track := {}
	var source_position_track := -1
	var hips_path := ""
	for i in source_skeleton.get_bone_count():
		var key := plain(source_skeleton.get_bone_name(i))
		source_index[key] = i
	for t in source.get_track_count():
		var path := String(source.track_get_path(t))
		var key := plain(path.get_slice(":", 1))
		if source.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			source_track[key] = t
		elif source.track_get_type(t) == Animation.TYPE_POSITION_3D and key == "Hips":
			source_position_track = t
	var times: Array[float] = []
	var hips_rotation: int = source_track.get("Hips", -1)
	if hips_rotation >= 0:
		for k in source.track_get_key_count(hips_rotation):
			times.append(source.track_get_key_time(hips_rotation, k))
	if times.is_empty():
		times = [0.0, source.length]
	# Tracks for every target bone.
	var target_tracks := {}
	for i in target.get_bone_count():
		var index := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(index, NodePath(skeleton_path + ":" + target.get_bone_name(i)))
		target_tracks[i] = index
	var source_parent := []
	for i in source_skeleton.get_bone_count():
		source_parent.append(source_skeleton.get_bone_parent(i))
	var align := _rest_alignment(source_skeleton, source_frame, source_index, target, target_frame)
	for time in times:
		# Source global rotations at this time.
		var source_local := {}
		var source_global := {}
		for i in source_skeleton.get_bone_count():
			var key := plain(source_skeleton.get_bone_name(i))
			var local_q: Quaternion = source_skeleton.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()
			if source_track.has(key):
				local_q = source.rotation_track_interpolate(source_track[key], time)
			source_local[i] = local_q
		for i in source_skeleton.get_bone_count():
			source_global[i] = _global_of(i, source_parent, source_local, source_frame, source_skeleton, source_global)
		var target_global := {}
		for i in target.get_bone_count():
			var key := plain(target.get_bone_name(i))
			var parent := target.get_bone_parent(i)
			var parent_global: Quaternion = target_global[parent] if parent >= 0 else target_frame
			var parent_rest: Quaternion = target_rest[parent] if parent >= 0 else target_frame
			var global_q: Quaternion
			if source_index.has(key):
				var si: int = source_index[key]
				var swing: Quaternion = (source_global[si] as Quaternion) * (source_rest[si] as Quaternion).inverse()
				global_q = swing * (align[i] as Quaternion) * (target_rest[i] as Quaternion)
			else:
				global_q = parent_global * (parent_rest.inverse() * (target_rest[i] as Quaternion))
			target_global[i] = global_q
			var local: Quaternion = parent_global.inverse() * global_q
			anim.rotation_track_insert_key(target_tracks[i], time, local.normalized())
	# The hips travel: carried from the source's parent space through model space into the target's.
	if source_position_track >= 0:
		var hips_parent := target.get_bone_parent(hips_index)
		var target_parent_frame: Quaternion = target_rest[hips_parent] if hips_parent >= 0 else target_frame
		var source_hips := int(source_index.get("Hips", 0))
		var sp := source_skeleton.get_bone_parent(source_hips)
		var source_parent_frame: Quaternion = source_rest[sp] if sp >= 0 else source_frame
		var index := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(index, NodePath(skeleton_path + ":" + target.get_bone_name(hips_index)))
		var first: Vector3 = source.track_get_key_value(source_position_track, 0)
		for k in source.track_get_key_count(source_position_track):
			var v: Vector3 = source.track_get_key_value(source_position_track, k)
			if clip in IN_PLACE:
				v.x = first.x
				v.z = first.z
			var in_model: Vector3 = source_parent_frame * v * ratio
			anim.position_track_insert_key(index, source.track_get_key_time(source_position_track, k), target_parent_frame.inverse() * in_model)
	return anim


static func _global_of(i: int, parents: Array, locals: Dictionary, frame: Quaternion, skeleton: Skeleton3D, cache: Dictionary) -> Quaternion:
	if cache.has(i):
		return cache[i]
	var parent: int = parents[i]
	var parent_global: Quaternion = _global_of(parent, parents, locals, frame, skeleton, cache) if parent >= 0 else frame
	var q: Quaternion = parent_global * (locals[i] as Quaternion)
	cache[i] = q
	return q


## For each target bone, the turn that points it the way the matching Mixamo bone points at rest
## (an A-posed model gets its arms lifted to the T the clips were made from).
static func _rest_alignment(source: Skeleton3D, source_frame: Quaternion, source_index: Dictionary,
		target: Skeleton3D, target_frame: Quaternion) -> Dictionary:
	var out := {}
	for i in target.get_bone_count():
		var parent := target.get_bone_parent(i)
		var turn: Quaternion = out[parent] if parent >= 0 else Quaternion.IDENTITY
		var child := -1
		for c in target.get_bone_count():
			if target.get_bone_parent(c) == i:
				child = c
				break
		var key := plain(target.get_bone_name(i))
		if child >= 0 and source_index.has(key) and source_index.has(plain(target.get_bone_name(child))):
			var si: int = source_index[key]
			var sc: int = source_index[plain(target.get_bone_name(child))]
			var d_target: Vector3 = target_frame * (target.get_bone_global_rest(child).origin - target.get_bone_global_rest(i).origin)
			var d_source: Vector3 = source_frame * (source.get_bone_global_rest(sc).origin - source.get_bone_global_rest(si).origin)
			if d_target.length() > 0.000001 and d_source.length() > 0.000001:
				turn = Quaternion(d_target.normalized(), d_source.normalized())
		out[i] = turn
	return out
