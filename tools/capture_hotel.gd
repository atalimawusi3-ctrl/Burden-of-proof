extends SceneTree
## Stills of the generated Argent Hotel next to the existing street: /tmp/hotel_*.png
const StoryData := preload("res://scripts/story/story_data.gd")
const Generator := preload("res://scripts/world/building_generator.gd")
const TexturesScript := preload("res://scripts/world/city_textures.gd")

const LandmarkSpecs := preload("res://scripts/world/landmark_specs.gd")

const CENTER := Vector3(120.0, 0.0, 0.0)


func _init() -> void:
	StoryData.mark_seen("scene01")
	StoryData.mark_seen("scene02")
	root.size = Vector2i(1280, 720)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	var player: CharacterBody3D = main.get_node("Player")
	var clock: Node = main.get_node("WorldClock")
	var hotel: Node3D = Generator.build(LandmarkSpecs.argent_hotel(CENTER))
	main.add_child(hotel)
	# A paved plot and plaza for the test (the district generator will own this later).
	var plot := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(46, 0.3, 60)
	plot.mesh = plane
	plot.material_override = TexturesScripts_ground()
	plot.position = Vector3(129.0, -0.14, 0.0)
	main.add_child(plot)
	print("HOTEL tris=", hotel.triangle_count, " windows=", hotel.window_count, " height=", hotel.height)
	var shots := {
		"a_wide": [Vector3(98, 0, -62), -2.86, 14.0, 0.3],
		"b_corner": [Vector3(98, 0, -26), -2.2, 14.0, 0.12],
		"c_entrance": [Vector3(100, 0, 0), -PI / 2.0, 14.0, 0.02],
		"d_other_way": [Vector3(98, 0, 62), 2.86 - PI + PI, 14.0, 0.3],
		"e_night": [Vector3(98, 0, -62), -2.86, 21.0, 0.3],
		"f_blade": [Vector3(98, 0, -9), -1.2, 14.0, 0.45],
	}
	for key in shots:
		player.global_position = shots[key][0]
		player.yaw = shots[key][1]
		clock.set_hour(shots[key][2])
		player.pitch = shots[key][3]
		for i in 14: await process_frame
		root.get_texture().get_image().save_png("/tmp/hotel_%s.png" % key)
	quit()


func TexturesScripts_ground() -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.36, 0.36, 0.38)
	return TexturesScript.apply(m, TexturesScript.concrete(), 4.0, Color(0.46, 0.46, 0.48))
