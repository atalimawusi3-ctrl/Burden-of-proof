extends SceneTree
## Stills of the hand-placed props: /tmp/props_*.png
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
	# name: [position, yaw (0 faces south, PI faces north, -PI/2 faces east), hour, pitch]
	var shots := {
		"c_statue": [Vector3(152, 0, -12), -2.15, 14.0, 0.55],
		"k_statue_night": [Vector3(152, 0, -12), -2.15, 22.0, 0.55],
	}
	for key in shots:
		player.global_position = shots[key][0]
		player.yaw = shots[key][1]
		clock.set_hour(shots[key][2])
		player.pitch = shots[key][3]
		for i in 16: await process_frame
		root.get_texture().get_image().save_png("/tmp/props_%s.png" % key)
	quit()
