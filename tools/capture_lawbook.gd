extends SceneTree
const LawBookScript := preload("res://scripts/ui/law_book_screen.gd")
const GameDataScript := preload("res://scripts/cases/game_data.gd")
func _init() -> void:
	var book: Control = LawBookScript.new()
	book.configure(GameDataScript.load_json("law_book"))
	book.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(book)
	root.size = Vector2i(1280, 720)
	for i in 4: await process_frame
	book.go_to_tab("penal")
	for i in 4: await process_frame
	root.get_texture().get_image().save_png("/tmp/lb1.png")
	quit()
