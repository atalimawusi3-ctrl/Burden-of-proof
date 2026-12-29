extends "res://tests/test_case.gd"
## The east district (Uptown and Government): layout, generated uptown and civic blocks, the hand-placed landmarks.

const WorldLayout := preload("res://scripts/world/world_layout.gd")
const BlockGenerator := preload("res://scripts/world/block_generator.gd")
const SouthScript := preload("res://scripts/world/south_district.gd")
const CityScript := preload("res://scripts/world/city.gd")


func _block_named(district: Node, x: int, z: int) -> Node3D:
	return district.get_node_or_null("SouthBlock_%d_%d" % [x, z]) as Node3D


func test_the_layout_adds_three_columns_and_roads() -> void:
	var blocks := WorldLayout.east_blocks()
	check(blocks.size() == 24, "three columns of eight rows (%d)" % blocks.size())
	check(WorldLayout.ROADS_X.has(140.0) and WorldLayout.ROADS_X.has(180.0) and WorldLayout.ROADS_X.has(220.0), "three new north-south roads")
	check(WorldLayout.BOUNDS_MAX.x == 242.0, "the world's east edge moved out to 242")
	for block in blocks:
		var c: Vector2 = block["center"]
		check(WorldLayout.ROADS_X.has(c.x - 20.0) and WorldLayout.ROADS_X.has(c.x + 20.0), "the block at x=%d lies between two roads" % c.x)
		check(WorldLayout.cell_of(c - Vector2(14, 14)) == WorldLayout.cell_of(c + Vector2(14, 14)), "the block at (%d, %d) is inside one chunk cell" % [c.x, c.y])
		check(c.x + 14.0 < WorldLayout.BOUNDS_MAX.x, "and inside the world")
	check(WorldLayout.new_blocks().size() == 15 + 24, "south and east together make 39 blocks")
	var plaza := WorldLayout.PLAZA
	check(plaza.position.y >= 100.0 + 6.0 and plaza.end.y <= WorldLayout.BOUNDS_MAX.y and plaza.end.x <= WorldLayout.BOUNDS_MAX.x, "the plaza is north of the last road and inside the world")


func test_the_landmarks_are_placed_in_the_east_district() -> void:
	var landmarks := {}
	for block in WorldLayout.east_blocks():
		if block.has("landmark"):
			landmarks[block["landmark"]] = block["center"]
	check(landmarks == {"argent_hotel": Vector2(120, 0), "detention_office": Vector2(160, -80), "hall_of_records": Vector2(120, 80), "civic_square": Vector2(160, 0)}, "four landmarks at their blocks (%s)" % [landmarks])
	check(landmarks["argent_hotel"].x - 14.0 == 106.0, "the hotel's block starts at the avenue's edge (x = 106)")


func test_uptown_and_civic_blocks_stay_inside_their_pavement() -> void:
	for style in ["uptown", "civic"]:
		for seed_value in range(1, 12):
			var center := Vector2(160.0, 40.0)
			var specs := BlockGenerator.specs(center, style, seed_value)
			check(specs.size() >= 1, "a %s block holds a building" % style)
			for spec in specs:
				var at: Vector3 = spec["center"]
				var size: Vector2 = spec["tiers"][0]["size"]
				check(absf(at.x - center.x) + size.x / 2.0 <= BlockGenerator.REACH + 0.01 and absf(at.z - center.y) + size.y / 2.0 <= BlockGenerator.REACH + 0.01, "a %s building stays inside the sidewalk line" % style)
	var tall := 0
	for seed_value in range(1, 30):
		for spec in BlockGenerator.specs(Vector2(0, 0), "uptown", seed_value):
			var floors := 0
			for tier in spec["tiers"]:
				floors += int(tier["floors"])
			tall = maxi(tall, floors)
	check(tall >= 9, "uptown towers get tall (%d floors)" % tall)


func test_uptown_and_civic_blocks_are_cheap_and_solid() -> void:
	for style in ["uptown", "civic"]:
		for seed_value in [1, 2, 3, 4]:
			var node := BlockGenerator.build_block(Vector2(160, 40), style, seed_value)
			var triangles: int = node.get_meta("triangles")
			check(triangles > 400 and triangles < 14000, "a %s block's triangle count is sane (%d)" % [style, triangles])
			for building in node.get_children():
				var mesh: ArrayMesh = (building.get_node("Walls") as MeshInstance3D).mesh
				var arrays := mesh.surface_get_arrays(0)
				var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var inward := 0
				for t in range(0, index.size(), 3):
					var a := v[index[t]]
					# Godot draws the clockwise side; that side must be the one the stored normal points to.
					if (v[index[t + 2]] - a).cross(v[index[t + 1]] - a).normalized().dot(normals[index[t]]) < 0.9:
						inward += 1
				check(inward == 0, "a %s wall is drawn from outside" % style)
			node.free()


func test_the_built_district_has_the_three_landmark_buildings() -> void:
	var district := SouthScript.build()
	var hotel := _block_named(district, 120, 0)
	check(hotel != null and hotel.get_child_count() == 1 and hotel.get_child(0).name == "Argent Hotel", "the Argent Hotel stands at (120, 0)")
	check(hotel.get_child(0).height > 30.0, "and it is tall (%.0f m)" % hotel.get_child(0).height)
	var detention := _block_named(district, 160, -80)
	check(detention != null and detention.get_child(0).name == "Detention Office", "the Detention Office stands at (160, -80)")
	var records := _block_named(district, 120, 80)
	check(records != null and records.get_child(0).name == "Hall of Records", "the Hall of Records stands at (120, 80)")
	var labels := detention.get_child(0).find_children("*", "Label3D", true, false).map(func(l: Node) -> String: return (l as Label3D).text)
	check(labels.has("DETENTION OFFICE") and labels.count("DETENTION") == 4, "the detention office is lettered (%s)" % [labels])
	var records_labels := records.get_child(0).find_children("*", "Label3D", true, false).map(func(l: Node) -> String: return (l as Label3D).text)
	check(records_labels.has("HALL OF RECORDS"), "the hall of records is lettered")
	district.free()


func test_the_civic_square_has_a_fountain_trees_and_a_slot_for_an_ornament() -> void:
	var district := SouthScript.build()
	var square := _block_named(district, 160, 0)
	check(square != null and square.has_node("CivicSquare"), "the square at (160, 0) has its furniture")
	var civic := square.get_node("CivicSquare")
	check(civic.get_node("OrnamentSlot_Fountain") is Marker3D, "an empty slot on the fountain for a statue or model")
	var body := civic.get_node("Collision") as StaticBody3D
	check(body.get_child_count() == 1 + 4 + 8, "the fountain, four benches and eight trees are solid (%d)" % body.get_child_count())
	check(square.get_meta("landmark") == "civic_square" and square.get_meta("cell") is Vector2i, "it is marked as a landmark and sits in a chunk cell")
	district.free()


func test_the_city_lights_the_new_columns_and_culls_the_east() -> void:
	var lamps := CityScript.lamp_positions()
	var columns := {}
	for lamp in lamps:
		columns[lamp.x] = true
	check(columns.has(133.0) and columns.has(173.0) and columns.has(213.0), "lamps line the three new roads")
	var city := CityScript.new()
	tree.root.add_child(city)
	var focus := Node3D.new()
	tree.root.add_child(focus)
	focus.global_position = Vector3(-110, 0, -110)
	city.chunks.focus = focus
	city.chunks.update(true)
	check(not city.chunks.is_cell_visible(WorldLayout.cell_of(Vector2(200, 0))), "the far east is not drawn from the south-west corner")
	focus.global_position = Vector3(190, 0, 0)
	city.chunks.update(true)
	check(city.chunks.is_cell_visible(WorldLayout.cell_of(Vector2(200, 0))), "standing in the civic district draws it")
	city.chunks.show_all()
	city.free()
	focus.free()


func test_the_story_sites_stand_at_the_real_entrances() -> void:
	var city := CityScript.new()
	tree.root.add_child(city)
	for id in ["Detention", "ArgentHotel"]:
		check(city.sites.has(id) and city.get_node_or_null("Site" + id) is Area3D, "%s is a site with a trigger" % id)
	# The trigger lies right at the building's entrance: within 4 m of the face of the building it belongs to.
	var detention: Vector3 = city.get_site_position("Detention")
	check(absf(detention.x - 160.0) < 1.0 and absf(detention.z - (-80.0 + 11.0)) < 4.0, "the detention trigger is at the north entrance (%s)" % [detention])
	var hotel: Vector3 = city.get_site_position("ArgentHotel")
	check(absf(hotel.z) < 1.0 and absf(hotel.x - (120.0 - 11.5)) < 4.0, "the hotel trigger is at the west entrance (%s)" % [hotel])
	check(city.get_site_name("Detention") == "County Detention Office" and city.get_site_name("ArgentHotel") == "Argent Hotel", "the sites have display names")
	# No wall in the way: nothing solid between the trigger and the street.
	var inside_building := false
	for id in ["Detention", "ArgentHotel"]:
		var spot: Vector3 = city.sites[id]
		var block_at := Vector2(160, -80) if id == "Detention" else Vector2(120, 0)
		var half := 11.0 if id == "Detention" else 11.5
		inside_building = inside_building or (absf(spot.x - block_at.x) < half and absf(spot.z - block_at.y) < half)
	check(not inside_building, "neither trigger is inside its building")
	city.free()
