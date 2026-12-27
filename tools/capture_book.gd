extends SceneTree
func _initialize() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 20: await process_frame
	var cases: Node = main.get_node("Cases")
	cases.autosave_enabled = false
	cases.transitions_enabled = false
	cases._set_interior(true)
	cases.take_case(707978)
	cases.collect_all_evidence()
	cases.open_case_book("witnesses")
	for i in 15: await process_frame
	root.get_texture().get_image().save_png("/tmp/book_witnesses.png")
	cases.open_case_book("evidence")
	for i in 15: await process_frame
	root.get_texture().get_image().save_png("/tmp/book_evidence.png")
	quit(0)
