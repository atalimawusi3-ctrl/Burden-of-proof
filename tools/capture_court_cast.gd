extends SceneTree
## Stills of the courtroom with the real prosecutor model: /tmp/cc_*.png
const CourtroomScript := preload("res://scripts/world/courtroom.gd")


func _init() -> void:
	root.size = Vector2i(1280, 720)
	await process_frame
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.85, 0.75)
	env.environment.ambient_light_energy = 0.8
	root.add_child(env)
	var room: Node3D = CourtroomScript.new()
	root.add_child(room)
	room.camera.current = true
	for i in 5: await process_frame
	for shot in ["wide", "prosecutor", "judge"]:
		room.cut_to(shot, 0.0)
		for i in 4: await process_frame
		root.get_texture().get_image().save_png("/tmp/cc_%s.png" % shot)
	room.prosecutor.gesture()
	room.cut_to("prosecutor", 0.0)
	for i in 20: await process_frame
	root.get_texture().get_image().save_png("/tmp/cc_prosecutor_arm.png")
	room.camera.global_position = Vector3(0.9, 2.5, -5.9)
	room.camera.look_at(Vector3(0.9, 1.85, -7.6))
	room.camera.fov = 40
	for i in 4: await process_frame
	root.get_texture().get_image().save_png("/tmp/cc_gavel.png")
	room._judge_bangs()
	for i in 12: await process_frame
	root.get_texture().get_image().save_png("/tmp/cc_gavel_bang.png")
	quit()
