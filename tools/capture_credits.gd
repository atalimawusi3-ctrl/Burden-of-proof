extends SceneTree
## A still of the rolling credits: /tmp/credits.png
func _init() -> void:
	root.size = Vector2i(1280, 720)
	var screen: Control = load("res://scripts/ui/credits_screen.gd").new()
	root.add_child(screen)
	for i in 3: await process_frame
	screen.offset = 700.0
	for i in 3: await process_frame
	root.get_texture().get_image().save_png("/tmp/credits.png")
	quit()
