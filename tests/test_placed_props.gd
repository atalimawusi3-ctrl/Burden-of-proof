extends "res://tests/test_case.gd"
## The hand-placed models: where they stand, that every file loads, size and triangle checks, and chunk cells.

const PlacedProps := preload("res://scripts/world/placed_props.gd")
const WorldLayout := preload("res://scripts/world/world_layout.gd")


func _count_triangles(node: Node) -> int:
	var total := 0
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		total += (node as MeshInstance3D).mesh.get_faces().size() / 3
	for child in node.get_children():
		total += _count_triangles(child)
	return total


func _height(node: Node, xf := Transform3D.IDENTITY) -> Vector2:
	# Returns (lowest y, highest y) of the meshes under the node.
	var t := xf
	if node is Node3D:
		t = xf * (node as Node3D).transform
	var out := Vector2(INF, -INF)
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var box := t * (node as MeshInstance3D).get_aabb()
		out = Vector2(box.position.y, box.end.y)
	for child in node.get_children():
		var sub := _height(child, t)
		out = Vector2(minf(out.x, sub.x), maxf(out.y, sub.y))
	return out


func test_every_placement_names_a_model_that_loads() -> void:
	var seen := {}
	for p in PlacedProps.placements():
		check(PlacedProps.MODELS.has(p["model"]), "%s is a known model" % p["model"])
		seen[p["model"]] = true
	for model in PlacedProps.MODELS:
		check(seen.has(model), "%s is placed somewhere" % model)
		var node := PlacedProps.instance(model)
		check(node != null, "%s loads" % model)
		if node == null:
			continue
		var tris := _count_triangles(node)
		var expected: int = PlacedProps.MODELS[model]["tris"]
		check(absi(tris - expected) <= maxi(8, expected / 20), "%s has about %d triangles (%d)" % [model, expected, tris])
		var lights := node.find_children("*", "Light3D", true, false)
		check(lights.is_empty(), "%s carries no lights" % model)
		node.free()


func test_models_are_real_world_sizes() -> void:
	var limits := {"crane": [4.0, 9.0], "bench": [0.7, 1.4], "phone_booth": [2.0, 3.2], "crate": [0.8, 1.0], "barrel": [0.8, 1.0], "pallet": [0.1, 0.2], "lifebuoy": [0.8, 1.1]}
	for model in limits:
		var node := PlacedProps.instance(model)
		var span := _height(node)
		var h := span.y - span.x
		var scale_factor := 1.0
		check(h >= limits[model][0] and h <= limits[model][1], "%s is %.2f m tall at scale %.1f" % [model, h, scale_factor])
		node.free()


func test_the_statue_stands_on_the_fountain() -> void:
	var statue := {}
	for p in PlacedProps.placements():
		if p["model"] == "statue":
			statue = p
	var fountain := Vector2(160.0, 0.0)
	check(WorldLayout.LANDMARKS.get(fountain, "") == "civic_square", "the fountain is the civic square landmark")
	check(not statue.is_empty(), "the statue is placed")
	check(Vector2(statue["position"].x, statue["position"].z).distance_to(fountain) < 0.01, "it is over the fountain's centre")
	check(statue["position"].y > 2.5, "it sits on the basin top, not in the water")


func test_the_marquee_and_clock_hang_on_the_front_walls() -> void:
	for p in PlacedProps.placements():
		if p["model"] == "marquee" or p["model"] == "clock":
			check(absf(wrapf(p["yaw"], -PI, PI) + PI / 2.0) < 0.01, "%s faces the street (-x)" % p["model"])
			check(p["position"].x < 108.5 and p["position"].x > 106.5, "%s is within 2 m of the wall at x = 108.5 (x=%.2f)" % [p["model"], p["position"].x])
			check(p["position"].y >= 2.0, "%s hangs above head height" % p["model"])


func test_boats_float_in_the_water_beyond_the_quay() -> void:
	var count := 0
	for p in PlacedProps.placements():
		if p["model"] == "fishing_boat" or p["model"] == "rowboat":
			count += 1
			check(p["position"].z < WorldLayout.BOUNDS_MIN.y, "a boat lies past the quay edge")
			check(p["position"].y < 0.0, "its keel is below the pavement, in the water")
	check(count == 3, "three boats")


func test_nothing_blocks_a_road_or_a_door() -> void:
	for p in PlacedProps.placements():
		var at: Vector3 = p["position"]
		if p["model"] in ["marquee", "clock", "statue", "fishing_boat", "rowboat", "lifebuoy"]:
			continue
		# The roads only run inside the street grid; the plaza and the quay lie beyond their ends.
		var in_grid_z: bool = at.z > WorldLayout.ROADS_Z[0] - 6.0 and at.z < WorldLayout.ROADS_Z[-1] + 6.0
		var in_grid_x: bool = at.x > WorldLayout.ROADS_X[0] - 6.0 and at.x < WorldLayout.ROADS_X[-1] + 6.0
		if in_grid_z:
			for x in WorldLayout.ROADS_X:
				check(absf(at.x - x) > 5.0, "%s at (%.1f, %.1f) is off the road at x = %d" % [p["model"], at.x, at.z, x])
		if in_grid_x and not p["model"] in ["lanterns", "newsstand", "phone_booth"]:
			for z in WorldLayout.ROADS_Z:
				check(absf(at.z - z) > 5.0, "%s at (%.1f, %.1f) is off the road at z = %d" % [p["model"], at.x, at.z, z])


func test_the_built_groups_are_chunk_cells_within_budget() -> void:
	var root := PlacedProps.build()
	var cells := {}
	for group in root.get_children():
		check(group.has_meta("cell"), "%s carries its cell" % group.name)
		cells[group.get_meta("cell")] = group
	var load_by_cell := {}
	for p in PlacedProps.placements():
		var cell := PlacedProps.cell_of(p)
		check(cells.has(cell), "the cell %s has a group" % cell)
		load_by_cell[cell] = int(load_by_cell.get(cell, 0)) + int(PlacedProps.MODELS[p["model"]]["tris"])
	for cell in load_by_cell:
		check(load_by_cell[cell] <= PlacedProps.CELL_TRIANGLE_BUDGET, "cell %s holds %d triangles" % [cell, load_by_cell[cell]])
	# The statue's group is the fountain's cell, and the groups hold collision for the solid parts.
	var shapes := 0
	for group in root.get_children():
		shapes += (group.get_node("Collision") as StaticBody3D).get_child_count()
	check(shapes >= 20, "solid models have collision (%d shapes)" % shapes)
	root.free()


func test_the_city_carries_the_placed_props_and_culls_them() -> void:
	var city: Node3D = preload("res://scripts/world/city.gd").new()
	tree.root.add_child(city)
	check(city.placed_props != null, "the city built the placed props")
	for group in city.placed_props.get_children():
		check(city.chunks.chunk_nodes(group.get_meta("cell")).has(group), "%s is registered with the chunk culler" % group.name)
	city.chunks.show_all()
	city.free()
