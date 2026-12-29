extends "res://tests/test_case.gd"
## The building generator (city expansion, step 3) and the Argent Hotel landmark built with it.

const Generator := preload("res://scripts/world/building_generator.gd")
const LandmarkSpecs := preload("res://scripts/world/landmark_specs.gd")


func _hotel() -> Node3D:
	return Generator.build(LandmarkSpecs.argent_hotel(Vector3(120, 0, 0)))


func _labels(building: Node) -> Array:
	return building.find_children("*", "Label3D", true, false)


func test_the_hotel_has_a_sensible_size_and_cost() -> void:
	var hotel := _hotel()
	check(hotel.height > 30.0 and hotel.height < 45.0, "the hotel is a tall landmark (%.1f m)" % hotel.height)
	check(hotel.triangle_count > 3000 and hotel.triangle_count < 15000, "its triangle count stays phone-friendly (%d)" % hotel.triangle_count)
	check(hotel.window_count >= 100, "it has rows of windows (%d)" % hotel.window_count)
	hotel.free()


func test_one_collision_box_per_tier_matches_the_footprints() -> void:
	var hotel := _hotel()
	var shapes := hotel.get_node("Collision").get_children()
	check(shapes.size() == 3, "three tiers, three collision boxes")
	var sizes: Array = []
	for shape in shapes:
		sizes.append((shape.shape as BoxShape3D).size.x)
	check(sizes == [23.0, 18.0, 12.0], "the boxes step in like the building")
	var tallest := 0.0
	for shape in shapes:
		tallest = maxf(tallest, shape.position.y + (shape.shape as BoxShape3D).size.y / 2.0)
	check(is_equal_approx(tallest, hotel.height), "the highest box reaches the roof")
	hotel.free()


func test_the_walls_sit_on_the_footprint() -> void:
	var hotel := _hotel()
	var walls: MeshInstance3D = hotel.get_node("Walls")
	var box := walls.get_aabb()
	check(is_equal_approx(box.size.x, 23.0) and is_equal_approx(box.size.z, 23.0), "the base tier is 23 m square")
	check(is_equal_approx(box.position.y, 0.0), "the walls start at the ground")
	check(walls.material_override is BaseMaterial3D and (walls.material_override as BaseMaterial3D).albedo_texture != null, "the walls use a stone texture")
	hotel.free()


func test_the_same_seed_builds_the_same_building() -> void:
	var a := _hotel()
	var b := _hotel()
	check(a.triangle_count == b.triangle_count and a.window_count == b.window_count, "same spec, same building")
	var spec := LandmarkSpecs.argent_hotel(Vector3.ZERO)
	spec["seed"] = 5
	var c := Generator.build(spec)
	check(c.triangle_count == a.triangle_count, "a different seed only changes which windows are lit")
	a.free()
	b.free()
	c.free()


func test_the_signs_are_lettered_and_the_front_has_the_plaque() -> void:
	var hotel := _hotel()
	var texts: Array = []
	for label in _labels(hotel):
		texts.append((label as Label3D).text)
	check(texts.count("ARGENT") == 4, "the crown sign reads ARGENT on all four sides")
	check(texts.count("ARGENT HOTEL") == 1, "one name plaque over the entrance")
	check(texts.count("H\nO\nT\nE\nL") == 2, "the blade sign reads HOTEL down both of its faces")
	hotel.free()


func test_lit_windows_follow_the_night_and_the_city_group() -> void:
	var hotel := _hotel()
	tree.root.add_child(hotel)
	check(hotel.is_in_group("night_lights"), "the hotel listens for the city's night changes")
	var material: BaseMaterial3D = hotel.glow_materials[0]
	hotel.set_night_amount(0.0)
	var day := material.albedo_color.r
	hotel.set_night_amount(1.0)
	check(material.albedo_color.r > day and is_equal_approx(material.albedo_color.r, 1.0), "windows glow fully at night")
	tree.call_group("night_lights", "set_night_amount", 0.0)
	check(is_equal_approx(material.albedo_color.r, hotel.DAY_GLOW), "and dim by day when the city says so")
	hotel.free()


func test_the_entrance_faces_where_the_spec_says() -> void:
	var west := Generator.build(LandmarkSpecs.argent_hotel(Vector3.ZERO, Vector3(-1, 0, 0)))
	var north := Generator.build(LandmarkSpecs.argent_hotel(Vector3.ZERO, Vector3(0, 0, -1)))
	var plaque_w: Label3D
	var plaque_n: Label3D
	for label in _labels(west):
		if (label as Label3D).text == "ARGENT HOTEL":
			plaque_w = label
	for label in _labels(north):
		if (label as Label3D).text == "ARGENT HOTEL":
			plaque_n = label
	check(plaque_w != null and plaque_w.position.x < -10.0, "a west-facing hotel has its entrance on the west side")
	check(plaque_n != null and plaque_n.position.z < -10.0, "a north-facing hotel has its entrance on the north side")
	west.free()
	north.free()
