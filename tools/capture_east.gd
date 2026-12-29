extends SceneTree
## Stills of the east district (hotel, detention office, hall of records, civic square, plaza): /tmp/east_*.png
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
		"a_hotel_front": [Vector3(98, 0, 0), -PI / 2.0, 14.0, 0.25],
		"b_hotel_night": [Vector3(98, 0, -30), -PI / 2.0 - 0.5, 21.0, 0.3],
		"c_civic_square": [Vector3(142, 0, -22), PI + 0.6, 14.0, 0.3],
		"d_detention": [Vector3(160, 0, -56), 0.0, 14.0, 0.3],
		"e_records": [Vector3(98, 0, 80), -PI / 2.0, 14.0, 0.3],
		"f_uptown_street": [Vector3(180, 0, -64), PI, 14.0, 0.15],
		"g_plaza": [Vector3(180, 0, 98), PI, 14.0, 0.2],
	}
	for key in shots:
		player.global_position = shots[key][0]
		player.yaw = shots[key][1]
		clock.set_hour(shots[key][2])
		player.pitch = shots[key][3]
		for i in 16: await process_frame
		root.get_texture().get_image().save_png("/tmp/east_%s.png" % key)
	quit()
