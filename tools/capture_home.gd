extends SceneTree
## Stills of Rooms to Let and the records screens: /tmp/home_*.png
const StoryData := preload("res://scripts/story/story_data.gd")


func _init() -> void:
	StoryData.mark_seen("scene01")
	StoryData.mark_seen("scene02")
	root.size = Vector2i(1280, 720)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	var player: CharacterBody3D = main.get_node("Player")
	var cases: Node = main.get_node("Cases")
	var home: Node3D = main.get_node("HomeRoom")
	var clock: Node = main.get_node("WorldClock")
	cases.transitions_enabled = false
	cases.autosave_enabled = false
	clock.set_hour(10.0)
	# Inside the room: from the door looking at the bed and wardrobe, then from the bed looking at the door.
	cases._place_player(home.to_global(Vector3(1.4, 0.05, 1.3)), 0.35)
	cases._set_home_interior(true)
	for i in 14: await process_frame
	root.get_texture().get_image().save_png("/tmp/home_a_room.png")
	cases._place_player(home.to_global(Vector3(-0.6, 0.05, -0.6)), PI - 0.5)
	for i in 14: await process_frame
	root.get_texture().get_image().save_png("/tmp/home_b_door.png")
	cases.money = 120
	cases.open_wardrobe()
	for i in 8: await process_frame
	root.get_texture().get_image().save_png("/tmp/home_c_wardrobe.png")
	cases.close_overlay()
	cases.open_bed()
	for i in 8: await process_frame
	root.get_texture().get_image().save_png("/tmp/home_d_bed.png")
	cases.close_overlay()
	cases.inside_home = true
	cases.open_records("HallRecords")
	for i in 8: await process_frame
	root.get_texture().get_image().save_png("/tmp/home_e_records.png")
	quit()
