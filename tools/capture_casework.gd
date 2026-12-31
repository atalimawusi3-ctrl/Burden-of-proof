extends SceneTree
## Interview, scene search and guilty options screens: /tmp/cw_*.png
const StoryData := preload("res://scripts/story/story_data.gd")


func _init() -> void:
	StoryData.mark_seen("scene01")
	StoryData.mark_seen("scene02")
	root.size = Vector2i(960, 540)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	var m: Node = main.get_node("Cases")
	m.transitions_enabled = false
	m.autosave_enabled = false
	m.take_case(9)
	var w: Dictionary = m.case_data["witnesses"][0]
	m.open_interview(w["id"])
	for i in 8: await process_frame
	m.ask_person(w["id"], w["tone_best"])
	m.current_screen().show_reply(w["tone_best"], m.ask_person(w["id"], w["tone_worst"]))
	for i in 8: await process_frame
	root.get_texture().get_image().save_png("/tmp/cw_a.png")
	m.close_overlay()
	var scene: Dictionary = m.case_data["scenes"][0]
	m.open_scene_search(scene["id"])
	for i in 6: await process_frame
	var r: Dictionary = m.search_spot(scene["id"], scene["spots"][0]["id"])
	m.current_screen().show_result(scene["spots"][0]["id"], String(r["text"]))
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/cw_b.png")
	m.close_overlay()
	m.open_guilty_options()
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/cw_c.png")
	m.close_overlay()
	m.open_case_book("case")
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/cw_d.png")
	quit()
