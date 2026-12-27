extends "res://tests/test_case.gd"
## Needs walking.fbx and idle.fbx in assets/characters/lawyer/ (imported by Godot).

const PlayerModelScript := preload("res://scripts/player/player_model.gd")


func _make_model() -> Node3D:
	var model: Node3D = PlayerModelScript.new()
	tree.root.add_child(model)
	return model


func test_animations_loop() -> void:
	var model := _make_model()
	var player: AnimationPlayer = model.animation_player
	for anim_name in ["lawyer/idle", "lawyer/walk"]:
		check(player.has_animation(anim_name), "%s exists" % anim_name)
		if player.has_animation(anim_name):
			check(player.get_animation(anim_name).loop_mode == Animation.LOOP_LINEAR, "%s loops" % anim_name)
	model.free()


func test_walk_is_in_place() -> void:
	var model := _make_model()
	var anim: Animation = model.animation_player.get_animation("lawyer/walk")
	var track := anim.find_track(NodePath(PlayerModelScript.HIPS_TRACK), Animation.TYPE_POSITION_3D)
	check(track >= 0, "walk animation animates the hips")
	if track >= 0:
		var first: Vector3 = anim.track_get_key_value(track, 0)
		var last: Vector3 = anim.track_get_key_value(track, anim.track_get_key_count(track) - 1)
		check_near(last.z - first.z, 0.0, "hips do not travel forward during the walk")
	model.free()


func test_every_mesh_has_a_texture() -> void:
	var model := _make_model()
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	check(meshes.size() > 0, "model has meshes")
	for node in meshes:
		var material := (node as MeshInstance3D).get_surface_override_material(0) as BaseMaterial3D
		check(material != null and material.albedo_texture != null, "%s has an albedo texture" % node.name)
		if material != null and material.albedo_texture != null:
			check(material.albedo_texture.get_width() <= 1024, "%s texture is at most 1024 px" % node.name)
	model.free()


func test_model_faces_game_forward() -> void:
	var model := _make_model()
	check_near(model.rotation.y, PI, "model is turned to face -z")
	model.free()


func test_set_movement_switches_animation() -> void:
	var model := _make_model()
	check(not model.is_walking(), "starts idle")
	model.set_movement(2.5)
	check(model.is_walking(), "walks when moving")
	check(model.animation_player.current_animation == "lawyer/walk", "walk animation playing")
	check_near(model.animation_player.speed_scale, 2.5 / PlayerModelScript.WALK_STRIDE_SPEED, "walk speed matches movement")
	model.set_movement(0.0)
	check(not model.is_walking(), "idle when stopped")
	check(model.animation_player.current_animation == "lawyer/idle", "idle animation playing")
	model.free()


func test_run_sprint_and_jump_animations_are_wired() -> void:
	var model := _make_model()
	var player: AnimationPlayer = model.animation_player
	for clip in ["run", "sprint", "jump"]:
		check(player.has_animation("lawyer/" + clip), "%s animation exists" % clip)
	for clip in ["run", "sprint"]:
		var anim: Animation = player.get_animation("lawyer/" + clip)
		check(anim.loop_mode == Animation.LOOP_LINEAR, "%s loops" % clip)
		var track := anim.find_track(NodePath(PlayerModelScript.HIPS_TRACK), Animation.TYPE_POSITION_3D)
		check(track >= 0, "%s animates the hips" % clip)
		if track >= 0:
			var first: Vector3 = anim.track_get_key_value(track, 0)
			var last: Vector3 = anim.track_get_key_value(track, anim.track_get_key_count(track) - 1)
			check_near(last.z - first.z, 0.0, "%s runs in place" % clip)
	check(player.get_animation("lawyer/jump").loop_mode == Animation.LOOP_NONE, "the jump plays once")
	model.free()


func test_the_gait_follows_the_speed() -> void:
	var model := _make_model()
	model.set_movement(0.0)
	check(model.current_gait() == "idle", "standing is idle")
	model.set_movement(2.5)
	check(model.current_gait() == "walk", "2.5 m/s walks")
	model.set_movement(4.6)
	check(model.current_gait() == "run", "4.6 m/s runs")
	model.set_movement(6.2)
	check(model.current_gait() == "sprint", "6.2 m/s sprints")
	model.start_jump()
	check(model.is_jumping(), "the jump starts")
	model.set_movement(0.0, true)
	check(model.is_jumping(), "the jump keeps playing in the air")
	model.free()
