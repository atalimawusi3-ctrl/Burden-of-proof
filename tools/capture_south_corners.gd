extends SceneTree
## Close stills of tenement corners at dusk and night, to look for faces that do not draw: /tmp/corner_*.png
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
	var shots := {
		"a_junction_sw": [Vector3(24, 0, -96), 0.785, 20.0, 0.25],
		"b_street_face": [Vector3(-14, 0, -112), -PI / 2.0 * 0.0 + 1.5708 * 0.0, 20.0, 0.35],
		"c_corner_up": [Vector3(26, 0, -140), 0.785, 20.0, 0.55],
		"d_gap_between": [Vector3(0, 0, -100), 0.0, 14.0, 0.3],
	}
	for key in shots:
		player.global_position = shots[key][0]
		player.yaw = shots[key][1]
		clock.set_hour(shots[key][2])
		player.pitch = shots[key][3]
		for i in 16: await process_frame
		root.get_texture().get_image().save_png("/tmp/corner_%s.png" % key)
	quit()
