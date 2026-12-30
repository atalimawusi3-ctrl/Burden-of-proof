extends SceneTree
## Contact sheet of the east/harbor prop GLBs, front (+Z) view and a side view: /tmp/props_sheet.png
const FILES := [
	"east/argent_hotel_marquee", "east/argent_hotel_statue", "east/entrance_lanterns", "east/hall_of_records_clock",
	"east/east_district_bundle", "harbor/dock_crane_hero", "harbor/fishing_boat", "harbor/rowboat",
	"harbor/lifebuoy", "harbor/rope_coil", "harbor/wooden_barrel_single", "harbor/wooden_barrels_stacked",
	"harbor/wooden_crate_single", "harbor/wooden_crates_stacked", "harbor/wooden_pallet",
]
const TILE := Vector2i(320, 320)


func _init() -> void:
	var cols := 5
	var rows := int(ceil(FILES.size() / float(cols)))
	var sheet := Image.create(TILE.x * cols, TILE.y * rows * 2, false, Image.FORMAT_RGB8)
	root.size = TILE
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.6, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.7)
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	await process_frame
	for i in FILES.size():
		var scene := load("res://assets/props/%s.glb" % FILES[i]) as PackedScene
		var inst := scene.instantiate() as Node3D
		root.add_child(inst)
		var box := _aabb(inst, Transform3D.IDENTITY)
		var centre := box.get_center()
		var r := box.size.length() * 0.9
		for view in 2:
			var dir := Vector3(0.45, 0.3, 1.0).normalized() if view == 0 else Vector3(1.0, 0.25, 0.1).normalized()
			cam.position = centre + dir * r
			cam.look_at(centre)
			for f in 4: await process_frame
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var side := mini(img.get_width(), img.get_height())
			img = img.get_region(Rect2i((img.get_width() - side) / 2, (img.get_height() - side) / 2, side, side))
			img.resize(TILE.x, TILE.y, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, TILE), Vector2i((i % cols) * TILE.x, ((i / cols) * 2 + view) * TILE.y))
		inst.queue_free()
		await process_frame
	sheet.save_png("/tmp/props_sheet.png")
	quit()


func _aabb(n: Node, xf: Transform3D) -> AABB:
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	var out := AABB()
	var first := true
	if n is MeshInstance3D:
		out = t * (n as MeshInstance3D).get_aabb()
		first = false
	for c in n.get_children():
		var b := _aabb(c, t)
		if b.size != Vector3.ZERO:
			out = b if first else out.merge(b)
			first = false
	return out
