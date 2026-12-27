extends SceneTree
## Renders the lawyer in run, sprint and jump poses to /tmp/move_<clip>_<n>.png
func _initialize():
	var model: Node3D = load("res://scripts/player/player_model.gd").new()
	root.add_child(model)
	var light := DirectionalLight3D.new(); light.rotation = Vector3(-0.8, 0.6, 0); root.add_child(light)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.7, 0.8, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	root.add_child(env)
	var cam := Camera3D.new(); root.add_child(cam)
	await process_frame
	cam.global_position = Vector3(4.0, 1.0, 0.0); cam.look_at(Vector3(0, 0.9, 0))
	var ap: AnimationPlayer = model.animation_player
	for clip in ["run", "sprint", "jump"]:
		var anim := ap.get_animation("lawyer/" + clip)
		var n := 0
		for frac in [0.1, 0.35, 0.6]:
			ap.speed_scale = 0.0
			ap.play("lawyer/" + clip)
			ap.seek(anim.length * frac, true)
			for i in 3: await process_frame
			root.get_texture().get_image().save_png("/tmp/move_%s_%d.png" % [clip, n]); n += 1
	quit()
