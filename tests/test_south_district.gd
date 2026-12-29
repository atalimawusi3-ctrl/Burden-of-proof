extends "res://tests/test_case.gd"
## The south district: its place in the world layout, the block generator, and the built district.

const WorldLayout := preload("res://scripts/world/world_layout.gd")
const BlockGenerator := preload("res://scripts/world/block_generator.gd")
const SouthScript := preload("res://scripts/world/south_district.gd")
const CityScript := preload("res://scripts/world/city.gd")

func _south() -> Node3D:
	return SouthScript.build()


func test_the_layout_has_three_new_rows_of_blocks() -> void:
	var blocks := WorldLayout.south_blocks()
	check(blocks.size() == 15, "three rows of five blocks (%d)" % blocks.size())
	var styles := {}
	for block in blocks:
		styles[(block["center"] as Vector2).y] = block["style"]
	check(styles == {-120.0: "tenement", -160.0: "tenement", -200.0: "harbor"}, "tenements nearest the old district, the harbor last")
	for block in blocks:
		var c: Vector2 = block["center"]
		check(WorldLayout.cell_of(c - Vector2(14, 14)) == WorldLayout.cell_of(c + Vector2(14, 14)), "the block at (%d, %d) is inside one chunk cell" % [c.x, c.y])
		# A block sits between roads: 14 m from its centre to its edge, and 6 m of road beyond it.
		check(WorldLayout.ROADS_X.has(c.x - 20.0) or WorldLayout.ROADS_X.has(c.x + 20.0), "the block at x=%d has a road beside it" % c.x)
		check(WorldLayout.ROADS_Z.has(c.y + 20.0) and WorldLayout.ROADS_Z.has(c.y - 20.0), "the block at z=%d lies between two east-west roads" % c.y)
	check(WorldLayout.BOUNDS_MIN.y < WorldLayout.QUAY_EDGE, "the quay lies inside the world bounds")


func test_every_building_stays_on_its_blocks_inner_21_metres() -> void:
	for style in ["tenement", "harbor"]:
		for seed_value in [1, 2, 3, 4, 5, 6]:
			var center := Vector2(40.0, -160.0)
			for spec in BlockGenerator.specs(center, style, seed_value):
				var at: Vector3 = spec["center"]
				var size: Vector2 = spec["tiers"][0]["size"]
				check(absf(at.x - center.x) + size.x / 2.0 <= BlockGenerator.REACH + 0.01, "a %s building stays inside the sidewalk line (x, seed %d)" % [style, seed_value])
				check(absf(at.z - center.y) + size.y / 2.0 <= BlockGenerator.REACH + 0.01, "a %s building stays inside the sidewalk line (z, seed %d)" % [style, seed_value])
				check(is_equal_approx(at.y, 0.15), "it stands on the pavement")


func test_a_block_is_deterministic_and_blocks_differ() -> void:
	var a := BlockGenerator.specs(Vector2(0, -120), "tenement", 7)
	var b := BlockGenerator.specs(Vector2(0, -120), "tenement", 7)
	var c := BlockGenerator.specs(Vector2(0, -120), "tenement", 8)
	check(a == b, "the same block and seed give the same buildings")
	check(a != c, "a different seed gives different buildings")
	check(a.size() == 4, "a tenement block holds four buildings")
	for spec in a:
		var floors: int = spec["tiers"][0]["floors"]
		check(floors >= 4 and floors <= 7, "a walk-up has 4 to 7 floors (%d)" % floors)
		check(spec["entrance"] == "door" and spec["lite"], "tenements use a street door and the cheap detail level")


func test_harbor_blocks_are_warehouses_with_roller_doors() -> void:
	var seen_one := false
	var seen_two := false
	for seed_value in range(1, 30):
		var specs := BlockGenerator.specs(Vector2(0, -200), "harbor", seed_value)
		seen_one = seen_one or specs.size() == 1
		seen_two = seen_two or specs.size() == 2
		for spec in specs:
			check(spec["entrance"] == "loading", "a warehouse has loading doors")
			check(spec["tiers"][0]["ground_height"] >= 6.0, "a tall ground floor for the doors")
	check(seen_one and seen_two, "both warehouse layouts turn up")


func test_a_built_block_is_cheap_enough() -> void:
	for style in ["tenement", "harbor"]:
		var node := BlockGenerator.build_block(Vector2(0, -120), style, 3)
		var triangles: int = node.get_meta("triangles")
		check(triangles > 500, "a %s block has real geometry (%d triangles)" % [style, triangles])
		check(triangles < 9000, "a %s block stays phone-friendly (%d triangles)" % [style, triangles])
		node.free()


func test_the_district_holds_fifteen_blocks_with_collision() -> void:
	var district := _south()
	var blocks := SouthScript.blocks_in(district)
	check(blocks.size() == WorldLayout.new_blocks().size(), "one node per block (%d)" % blocks.size())
	for block in blocks:
		check(block.has_meta("cell") and block.get_meta("cell") is Vector2i, "each block carries its chunk cell")
		check(block.get_child_count() >= 1, "and holds buildings")
	var body := district.get_node("Collision") as StaticBody3D
	check(body != null and body.get_child_count() == 3 + blocks.size() + 2, "ground boxes, plaza, a slab per block, the quay and its railing (%d)" % body.get_child_count())
	var ground := body.get_node("Ground") as CollisionShape3D
	var top := ground.position.y + (ground.shape as BoxShape3D).size.y / 2.0
	check(is_equal_approx(top, -0.1), "the ground's walkable top matches the original streets (%.2f)" % top)
	var pavement := body.get_node("Pavement") as CollisionShape3D
	check(is_equal_approx(pavement.position.y + (pavement.shape as BoxShape3D).size.y / 2.0, 0.15), "the pavements are 25 cm above the road")
	district.free()


func test_the_whole_district_stays_inside_the_world() -> void:
	var district := _south()
	var rect := Rect2(WorldLayout.BOUNDS_MIN, WorldLayout.BOUNDS_MAX - WorldLayout.BOUNDS_MIN).grow(0.5)
	for block in SouthScript.blocks_in(district):
		for building in block.get_children():
			var spot := Vector2((building as Node3D).position.x, (building as Node3D).position.z)
			check(rect.has_point(spot), "a building stands inside the bounds")
	var water := district.get_node("Water") as MeshInstance3D
	check(water.get_aabb().position.y < 0.0 and water.get_aabb().position.z < WorldLayout.BOUNDS_MIN.y, "the water lies beyond the quay")
	district.free()


func test_the_city_builds_the_district_and_moves_its_edge() -> void:
	var city := CityScript.new()
	tree.root.add_child(city)
	check(city.south != null and SouthScript.blocks_in(city.south).size() == WorldLayout.new_blocks().size(), "the city owns the new districts")
	var wall := city.get_node("BoundarySouth") as StaticBody3D
	check(wall != null and wall.position.z < WorldLayout.BOUNDS_MIN.y, "the south wall stands at the new edge (z=%.0f)" % wall.position.z)
	var lamp_rows := {}
	for lamp in CityScript.lamp_positions():
		lamp_rows[lamp.y] = true
	check(lamp_rows.has(-120.0) and lamp_rows.has(-160.0) and lamp_rows.has(-200.0), "street lamps line the new rows")
	var near := Node3D.new()
	tree.root.add_child(near)
	near.global_position = Vector3(0, 0, -200)
	city.chunks.focus = near
	city.chunks.update(true)
	var south_cell := WorldLayout.cell_of(Vector2(0, -200))
	check(city.chunks.is_cell_visible(south_cell), "standing in the harbor draws its chunk")
	near.global_position = Vector3(0, 0, 150)
	city.chunks.update(true)
	check(not city.chunks.is_cell_visible(south_cell), "the harbor is not drawn from the courthouse square")
	city.chunks.show_all()
	city.free()
	near.free()


func test_the_district_does_not_leak_into_the_old_one() -> void:
	# New roads have crosswalks and the old grid has none missing: the markings cover the whole grid.
	var crosswalks := load("res://scripts/world/city_markings.gd").build_crosswalks() as MeshInstance3D
	var box := crosswalks.get_aabb()
	check(box.position.z < -220.0 and box.end.z > 100.0, "crosswalks run from the harbor road to the north (%.0f to %.0f)" % [box.position.z, box.end.z])
	crosswalks.free()



## Godot draws the clockwise side of a triangle. A face is outward when (c-a) x (b-a) points away from the middle.
func _faces_outward(mesh: ArrayMesh) -> Vector2i:
	var outward := 0
	var inward := 0
	var arrays := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var middle := mesh.get_aabb().get_center()
	for t in range(0, index.size(), 3):
		var a := v[index[t]]
		var normal := (v[index[t + 2]] - a).cross(v[index[t + 1]] - a)
		if normal.dot(a - middle) > 0.0:
			outward += 1
		else:
			inward += 1
	return Vector2i(outward, inward)


func test_walls_of_generated_buildings_show_their_outer_faces() -> void:
	for style in ["tenement", "harbor"]:
		var block := BlockGenerator.build_block(Vector2(0, -120), style, 3)
		for building in block.get_children():
			var count := _faces_outward((building.get_node("Walls") as MeshInstance3D).mesh)
			check(count.y == 0 and count.x > 0, "a %s wall box is drawn from outside (%d outward, %d inward)" % [style, count.x, count.y])
		block.free()


func test_a_plain_batch_box_still_shows_its_inside_for_rooms() -> void:
	var batch := preload("res://scripts/world/color_batch.gd").new()
	batch.add_box(Vector3.ZERO, Vector3(2, 2, 2), Color.WHITE)
	var count := _faces_outward(batch.build())
	check(count.x == 0 and count.y == 12, "the default keeps the interiors of the office and court as they were")
	var solid := preload("res://scripts/world/color_batch.gd").new()
	solid.outward_boxes = true
	solid.add_box(Vector3.ZERO, Vector3(2, 2, 2), Color.WHITE)
	solid.add_box(Vector3.ZERO, Vector3(2, 2, 2), Color.WHITE, Basis.IDENTITY.scaled(Vector3(-1, 1, 1)))
	count = _faces_outward(solid.build())
	check(count.x == 24 and count.y == 0, "outward boxes face out, mirrored or not")


func test_the_quay_railing_stops_the_player_before_the_edge() -> void:
	var district := _south()
	var railing := district.get_node("Collision/Railing") as CollisionShape3D
	var wall_z := WorldLayout.BOUNDS_MIN.y
	check(railing.position.z > wall_z and railing.position.z < WorldLayout.QUAY_EDGE, "the solid railing stands inside the world edge (z=%.1f)" % railing.position.z)
	var drawn := district.get_node("Quay/Railing") as MeshInstance3D
	check(drawn.get_aabb().position.z + drawn.global_position.z < railing.position.z and drawn.get_aabb().end.z + drawn.global_position.z > railing.position.z, "and it is where the drawn railing is")
	district.free()
