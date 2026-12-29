extends SceneTree
## Stills of the south district (tenements, harbor, quay and water): /tmp/south_*.png
const StoryData := preload("res://scripts/story/story_data.gd")


func _init() -> void:
	StoryData.mark_seen("scene01")
	StoryData.mark_seen("scene02")
	root.size = Vector2i(1280, 720)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	var player: CharacterBody3D = main.get_node("Player")
	var clock: Node = main.get_node("WorldClock")
	# name: [position, yaw (0 faces south, -PI/2 faces east), hour, pitch]
	var shots := {
		"a_into_tenements": [Vector3(-20, 0, -98), 0.0, 14.0, 0.14],
		"b_tenement_street": [Vector3(-60, 0, -146), -PI / 2.0, 14.0, 0.08],
		"c_harbor_street": [Vector3(20, 0, -186), 0.0, 14.0, 0.1],
		"d_quay": [Vector3(0, 0, -232), 0.0, 14.0, 0.18],
		"e_harbor_night": [Vector3(60, 0, -190), -PI / 2.0, 21.0, 0.1],
		"f_from_old_district": [Vector3(60, 0, -88), 0.35, 14.0, 0.3],
	}
	for key in shots:
		player.global_position = shots[key][0]
		player.yaw = shots[key][1]
		clock.set_hour(shots[key][2])
		player.pitch = shots[key][3]
		for i in 16: await process_frame
		root.get_texture().get_image().save_png("/tmp/south_%s.png" % key)
	quit()
