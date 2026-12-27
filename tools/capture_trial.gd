extends SceneTree
## xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/capture_trial.gd
func _initialize() -> void:
	await process_frame
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#101015")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#5a4636")
	e.ambient_light_energy = 0.8
	we.environment = e
	root.add_child(we)
	var room: Node3D = load("res://scripts/world/courtroom.gd").new()
	root.add_child(room)
	room.make_camera_current()
	var data: Dictionary = load("res://scripts/cases/case_generator.gd").generate(7)
	var ids: Array = []
	for c in data["clues"]:
		ids.append(c["id"])
	var screen: Control = load("res://scripts/ui/courtroom_screen.gd").new()
	screen.staged.connect(room.stage_event)
	var layer := CanvasLayer.new()
	var th := Theme.new()
	th.default_font_size = 22
	var holder := Control.new()
	holder.theme = th
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(screen)
	layer.add_child(holder)
	root.add_child(layer)
	screen.setup(data, ids)
	for i in 100: await process_frame
	root.get_texture().get_image().save_png("/tmp/trial_1_open.png")
	for c in data["clues"]:
		if String(c["flaw"]) != "":
			screen._on_present(c["id"])
			break
	for i in 100: await process_frame
	root.get_texture().get_image().save_png("/tmp/trial_2_objection.png")
	quit(0)
