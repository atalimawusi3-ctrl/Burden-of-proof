extends "res://tests/test_case.gd"
## The street grid's single source, the chunk cells, mesh splitting and distance culling.

const WorldLayout := preload("res://scripts/world/world_layout.gd")
const ChunksScript := preload("res://scripts/world/world_chunks.gd")
const CityScript := preload("res://scripts/world/city.gd")
const VehiclesScript := preload("res://scripts/world/city_vehicles.gd")
const MinimapScript := preload("res://scripts/ui/minimap.gd")
const MarkingsScript := preload("res://scripts/world/city_markings.gd")


func test_everything_reads_the_same_street_grid() -> void:
	check(MinimapScript.ROADS_X == WorldLayout.ROADS_X and MinimapScript.ROADS_Z == WorldLayout.ROADS_Z, "the minimap uses the layout's roads")
	check(MarkingsScript.ROADS_X == WorldLayout.ROADS_X and MarkingsScript.ROADS_Z == WorldLayout.ROADS_Z, "the markings use the layout's roads")
	check(CityScript.LAMP_COLUMNS == WorldLayout.ROADS_X, "the lamps use the layout's roads")
	check(CityScript.BOUNDS_MIN == WorldLayout.BOUNDS_MIN and CityScript.BOUNDS_MAX == WorldLayout.BOUNDS_MAX, "the city uses the layout's bounds")
	check(MinimapScript.WORLD_MIN == WorldLayout.BOUNDS_MIN and MinimapScript.WORLD_MAX == WorldLayout.BOUNDS_MAX, "the minimap uses the layout's bounds")


func test_chunk_cells_have_their_edges_on_roads() -> void:
	for x in [-2, -1, 0, 1, 2]:
		var rect: Rect2 = WorldLayout.cell_rect(Vector2i(x, x))
		check(WorldLayout.ROADS_X.has(rect.position.x) or rect.position.x < -100.0 or rect.position.x > 100.0, "cell %d's west edge is a road line or outside the grid (%s)" % [x, rect.position.x])
		check(WorldLayout.ROADS_Z.has(rect.position.y) or rect.position.y < -220.0 or rect.position.y > 100.0, "cell %d's south edge is a road line or outside the grid (%s)" % [x, rect.position.y])
	check(WorldLayout.cell_of(Vector2(-60.0, -60.0)) == Vector2i(0, 0), "the cell edge at -60 starts cell 0")
	check(WorldLayout.cell_of(Vector2(19.9, 19.9)) == Vector2i(0, 0), "just short of 20 is still cell 0")
	check(WorldLayout.cell_of(Vector2(20.0, 20.0)) == Vector2i(1, 1), "20 starts cell 1")
	check(WorldLayout.cell_of(Vector2(-80.0, 120.0)) == Vector2i(-1, 2), "a point in the courthouse square")
	# Every block (28 m wide, centred on a multiple of 40) lies inside one cell.
	for cx in [-80.0, -40.0, 0.0, 40.0, 80.0]:
		for cz in [-80.0, -40.0, 0.0, 40.0, 80.0]:
			var a := WorldLayout.cell_of(Vector2(cx - 14.0, cz - 14.0))
			var b := WorldLayout.cell_of(Vector2(cx + 14.0, cz + 14.0))
			check(a == b, "the block at (%d, %d) is not cut by a chunk edge" % [cx, cz])


func test_distance_to_a_cell() -> void:
	var cell := Vector2i(0, 0)   # x and z from -60 to 20
	check(WorldLayout.distance_to_cell(Vector2(-20.0, -20.0), cell) == 0.0, "inside a cell is distance 0")
	check(absf(WorldLayout.distance_to_cell(Vector2(70.0, -20.0), cell) - 50.0) < 0.001, "50 m east of the edge")
	check(absf(WorldLayout.distance_to_cell(Vector2(50.0, 60.0), cell) - 50.0) < 0.001, "a diagonal measures from the corner (30 east, 40 north)")


func _two_quads() -> ArrayMesh:
	# Two quads in different cells, one material, with colours.
	var verts := PackedVector3Array([
		Vector3(-50, 0, -50), Vector3(-40, 0, -50), Vector3(-40, 5, -50), Vector3(-50, 5, -50),
		Vector3(50, 0, 50), Vector3(60, 0, 50), Vector3(60, 5, 50), Vector3(50, 5, 50)])
	var colors := PackedColorArray()
	for i in 8:
		colors.append(Color(i / 8.0, 0.2, 0.3))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	mesh.surface_set_material(0, material)
	return mesh


func test_splitting_a_mesh_keeps_every_triangle_in_the_right_cell() -> void:
	var source := _two_quads()
	var pieces: Dictionary = ChunksScript.split_mesh(source)
	check(pieces.size() == 2, "two cells get a piece (%d)" % pieces.size())
	var triangles := 0
	for cell in pieces:
		var mesh: ArrayMesh = pieces[cell]
		var arrays := mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		triangles += index.size() / 3
		check(arrays[Mesh.ARRAY_COLOR] != null and (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).size() == verts.size(), "colours travel with the vertices")
		check(mesh.surface_get_material(0) == source.surface_get_material(0), "the material is kept")
		for t in range(0, index.size(), 3):
			var middle := (verts[index[t]] + verts[index[t + 1]] + verts[index[t + 2]]) / 3.0
			check(WorldLayout.cell_of(Vector2(middle.x, middle.z)) == cell, "a triangle is in its own cell")
	check(triangles == 4, "no triangle is lost or doubled (%d of 4)" % triangles)


func test_splitting_follows_the_node_transform() -> void:
	# A mesh whose own coordinates are near the origin but which sits far away in the world.
	var source := _two_quads()
	var moved := Transform3D(Basis.IDENTITY, Vector3(100, 0, 100))
	var pieces: Dictionary = ChunksScript.split_mesh(source, moved)
	check(pieces.has(WorldLayout.cell_of(Vector2(50, 50))) and pieces.has(WorldLayout.cell_of(Vector2(160, 150))), "cells are found through the transform")


func test_far_chunks_are_switched_off_and_come_back() -> void:
	var chunks: Node = ChunksScript.new()
	tree.root.add_child(chunks)
	var near := Node3D.new()
	var far := Node3D.new()
	tree.root.add_child(near)
	tree.root.add_child(far)
	chunks.register(Vector2i(0, 0), near)
	chunks.register(Vector2i(5, 5), far)   # x and z from 340
	var focus := Node3D.new()
	tree.root.add_child(focus)
	focus.global_position = Vector3(-20, 0, -20)
	chunks.focus = focus
	chunks.update(true)
	check(near.visible and not far.visible, "the chunk you stand in is drawn, a far one is not")
	focus.global_position = Vector3(330, 0, 330)
	chunks.update()
	check(not near.visible and far.visible, "walking there swaps them")
	focus.global_position = Vector3(332, 0, 331)   # a couple of metres: not worth re-checking
	chunks.update()
	check(not near.visible and far.visible, "a small step changes nothing")
	chunks.show_all()
	check(near.visible and far.visible, "show_all turns everything on")
	chunks.free()
	near.free()
	far.free()
	focus.free()


func test_the_city_is_chunked_and_culls_a_far_corner() -> void:
	var city := CityScript.new()
	tree.root.add_child(city)
	var chunks: Node = city.chunks
	check(chunks != null and chunks.cells().size() >= 9, "the city's geometry is registered in chunks (%d cells)" % chunks.cells().size())
	var focus := Node3D.new()
	tree.root.add_child(focus)
	focus.global_position = Vector3(-120, 0, -120)
	chunks.focus = focus
	chunks.update(true)
	var home := WorldLayout.cell_of(Vector2(-120, -120))
	check(chunks.is_cell_visible(home), "the corner you stand in is drawn")
	var far_corner := WorldLayout.cell_of(Vector2(-20, 130))   # the courthouse square, about 228 m away
	check(chunks.cells().has(far_corner) and not chunks.is_cell_visible(far_corner), "the opposite corner (courthouse square) is not drawn")
	chunks.show_all()
	city.free()
	focus.free()


func test_every_big_batch_sits_in_a_chunk() -> void:
	var city := CityScript.new()
	tree.root.add_child(city)
	var registered := 0
	for cell in city.chunks.cells():
		registered += city.chunks.chunk_nodes(cell).size()
	var expected := city.facades.get_child_count()
	for group in ["ParkedVehicles", "PropModels"]:
		expected += city.get_node(group).get_child_count()
	for node in city.find_children("Block_*", "MeshInstance3D", true, false):
		expected += 1
	for node in city.find_children("Courthouse_*", "MeshInstance3D", true, false):
		expected += 1
	expected += city.SouthScript.blocks_in(city.south).size()
	expected += city.placed_props.get_child_count()
	expected += 1  # the courthouse
	check(registered == expected, "every facade, vehicle, prop and block batch is registered (%d of %d)" % [registered, expected])
	city.free()


func test_a_chunked_parked_car_can_still_be_switched_off() -> void:
	var layout := VehiclesScript.layout()
	var root: Node3D = VehiclesScript.build(layout)
	var slots: Dictionary = root.get_meta("slots")
	check(slots.size() == layout.size(), "every parked car has a place in a batch (%d of %d)" % [slots.size(), layout.size()])
	for slot in slots:
		var node := root.get_node_or_null(String(slots[slot][0])) as MultiMeshInstance3D
		check(node != null and slots[slot][1] < node.multimesh.instance_count, "slot %d points at a real instance" % slot)
	var body := VehiclesScript.build_collision(layout)
	VehiclesScript.hide_slot(root, body, layout, 3)
	check((body.get_child(3) as CollisionShape3D).disabled, "hiding a slot switches its solid box off")
	root.free()
	body.free()
