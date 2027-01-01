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
}
const LOOPING := ["walk", "sit_idle", "sit_talk"]
const IN_PLACE := ["walk", "sit_idle", "sit_talk", "head_turn"]
const SOURCE_ANIMATION := "mixamo_com"
const CLIP_HIPS_HEIGHT := 0.9887   ## the standing hips height in the clips, in metres
const CLIP_WALK_SPEED := 1.4917    ## metres per second the walk covers at speed 1 for that height


## Plain bone name: "mixamorig7_Hips" and "mixamorig_Hips_01" are both "Hips".
static func plain(bone: String) -> String:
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
		var anim := _retarget(source, bones, skeleton_path, ratio, clip)
		result["offsets"][clip] = _hips_offset(anim, skeleton_path + ":" + String(bones["Hips"]))
		library.add_animation(clip, anim)
		if clip == "head_turn":
			standing_pose = _first_frame(anim)
		holder.free()
	if standing_pose != null:
		library.add_animation("stand_idle", standing_pose)
	player.add_animation_library(LIBRARY, library)
	return result


static func _retarget(source: Animation, bones: Dictionary, skeleton_path: String, ratio: float, clip: String) -> Animation:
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
