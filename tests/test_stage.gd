extends "res://tests/test_case.gd"

const StageClips := preload("res://scripts/story/stage_clips.gd")
const StageActor := preload("res://scripts/story/stage_actor.gd")
const CharacterLibrary := preload("res://scripts/world/character_library.gd")


func test_bone_names_match_across_rigs() -> void:
	check(StageClips.plain("mixamorig7_Hips") == "Hips", "Arthur's hips")
	check(StageClips.plain("mixamorig_Hips_01") == "Hips", "Elias's hips")
	check(StageClips.plain("mixamorig_Spine1_03") == "Spine1", "a numbered bone keeps its own digit")
	check(StageClips.plain("mixamorig7_LeftHandIndex1") == "LeftHandIndex1", "finger bones")


func _elias() -> Node3D:
	var figure: Node3D = CharacterLibrary.new_figure("elias")
	tree.root.add_child(figure)
	figure.setup("prosecutor", 1, false, true)
	return figure


func test_elias_gets_all_the_stage_clips() -> void:
	var figure := _elias()
	var player: AnimationPlayer = figure.enable_stage_clips()
	check(player != null, "Elias can take the clips")
	for clip in ["walk", "sit_down", "sit_idle", "sit_talk", "stand_up", "head_turn", "stand_idle"]:
		check(player.has_animation("stage/" + clip), "clip " + clip)
	check(player.get_animation("stage/walk").loop_mode == Animation.LOOP_LINEAR, "walk loops")
	check(player.get_animation("stage/sit_down").loop_mode == Animation.LOOP_NONE, "sitting down plays once")
	var offset: Vector3 = figure.stage["offsets"]["sit_down"]
	check(offset.length() > 0.1, "sitting down moves the body back")
	check(figure.stage["offsets"]["walk"].length() < 0.001, "the walk is in place")
	figure.nod()
	check(player.current_animation != "", "code gestures leave the clips alone")
	figure.free()


func test_an_interrupted_action_is_finished_at_its_end() -> void:
	var figure := _elias()
	var actor: Node = StageActor.attach(figure)
	check(actor != null, "an actor is made")
	actor.place(Vector3(3, 0, -1), 0.0)
	actor.walk([Vector3(1, 0, -2), Vector3(0, 0, -2)], PI)
	actor.snap()
	check(figure.position.distance_to(Vector3(0, 0, -2)) < 0.01, "snap puts the walker at the end of the route")
	actor.sit(Vector3(0, 0, -2), PI)
	actor.snap()
	check(actor.seated, "snap leaves the actor seated")
	check(figure.position.z < -2.0, "sitting moves the body back onto the chair")
	figure.free()


func test_mercer_rig_names_map_to_mixamo() -> void:
	check(StageClips.plain("upperArmL") == "LeftArm", "Mercer's plain rig names map onto Mixamo's")
	check(StageClips.plain("hips") == "Hips", "hips maps")
	check(StageClips.FILES.has("turn_away"), "the turn clip is registered")


func test_standing_idle_is_a_real_looping_clip() -> void:
	var figure := _elias()
	var player: AnimationPlayer = figure.enable_stage_clips()
	var anim := player.get_animation("stage/stand_idle")
	check(anim != null and anim.length > 1.0, "the standing idle is a moving clip, not a single pose")
	check(anim.loop_mode == Animation.LOOP_LINEAR, "the standing idle loops")
	figure.free()
