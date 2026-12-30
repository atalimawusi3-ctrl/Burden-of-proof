extends "res://tests/test_case.gd"
## Needs assets/city/city.glb (imported by Godot).

const CityScript := preload("res://scripts/world/city.gd")
const PlayerScript := preload("res://scripts/player/player.gd")
const GameInputScript := preload("res://scripts/input/game_input.gd")
const FacadesScript := preload("res://scripts/world/city_facades.gd")
const PropsScript := preload("res://scripts/world/city_props.gd")

const EXPECTED_SITES := ["Office", "Courthouse", "CrimeScene", "SyndicateFront", "WitnessHome", "Diner", "Records", "PawnShop", "Detention", "ArgentHotel", "HallRecords"]
const OFFICE_START := Vector3(0.0, 0.5, -6.0)


func _make_city() -> Node3D:
	var city: Node3D = CityScript.new()
	tree.root.add_child(city)
	return city


func _make_player(city: Node3D, game_input: Node, start: Vector3) -> CharacterBody3D:
	var player: CharacterBody3D = PlayerScript.new()
	player.input = game_input
	player.show_model = false
	player.position = start
	tree.root.add_child(player)
	return player


func test_all_story_sites_found() -> void:
	var city := _make_city()
	for site in EXPECTED_SITES:
		check(city.sites.has(site), "site %s found in the model" % site)
	check(city.sites.size() == EXPECTED_SITES.size(), "exactly %d sites, got %d" % [EXPECTED_SITES.size(), city.sites.size()])
	city.free()


func test_each_site_has_a_trigger() -> void:
	var city := _make_city()
	for site in EXPECTED_SITES:
		check(city.get_node_or_null("Site" + site) is Area3D, "site %s has a trigger area" % site)
	city.free()


func test_site_signals_only_for_the_player() -> void:
	var city := _make_city()
	var state := {"entered": [], "exited": []}
	city.site_entered.connect(func(id: String): state["entered"].append(id))
	city.site_exited.connect(func(id: String): state["exited"].append(id))
	var player := Node3D.new()
	player.add_to_group("player")
	var other := Node3D.new()
	city._on_site_body_entered(other, "Office")
	check(state["entered"].is_empty(), "other bodies do not trigger sites")
	city._on_site_body_entered(player, "Office")
	check(state["entered"] == ["Office"], "player entering emits site_entered")
	city._on_site_body_exited(player, "Office")
	check(state["exited"] == ["Office"], "player leaving emits site_exited")
	player.free()
	other.free()
	city.free()


func test_site_display_names() -> void:
	var city := _make_city()
	check(city.get_site_name("Office") == "Law Office", "office display name")
	check(city.get_site_name("Unknown") == "Unknown", "unknown sites fall back to their id")
	city.free()


func test_lamp_pools_use_one_draw_call() -> void:
	var city := _make_city()
	var pools: MultiMeshInstance3D = city.get_node("LampPools")
	var expected: int = CityScript.lamp_positions().size()
	check(pools.multimesh.instance_count == expected, "one pool per lamp (%d)" % expected)
	city.free()


func test_city_mass_meshes_have_static_collision() -> void:
	var city := _make_city()
	var mass_count := city.find_children("*_mass", "MeshInstance3D", true, false).size()
	var collision_count := city.find_children("Collision_*", "StaticBody3D", true, false).size()
	check(mass_count >= 25, "the district has its expected solid mass meshes (%d)" % mass_count)
	check(collision_count >= mass_count, "ground, roads, buildings and building shells have collision (%d bodies for %d mass meshes)" % [collision_count, mass_count])
	city.free()


func test_building_facade_uses_solid_box_collision() -> void:
	var city := _make_city()
	var collision := city.find_child("Collision_Block_-2_-2_detail", true, false) as StaticBody3D
	check(collision != null, "a block facade has a collision body")
	if collision != null:
		var shape := collision.get_node("CollisionShape3D") as CollisionShape3D
		check(shape.shape is BoxShape3D, "building facade uses a solid box collider around doors and windows")
	city.free()


func test_generated_facades_are_aligned_to_building_fronts() -> void:
	# The imported ground-floor detail projects only about 0.30 m beyond the block
	# origin; the generated door/window panels must sit close to that surface.
	check(absf(FacadesScript.FRONT - 0.36) < 0.001, "doors and windows sit against the imported facade surface")


func test_boundary_walls_exist() -> void:
	var city := _make_city()
	for wall in ["West", "East", "South", "North"]:
		check(city.get_node_or_null("Boundary" + wall) is StaticBody3D, "%s wall exists" % wall)
	city.free()


func test_start_point_is_walkable_ground() -> void:
	var city := _make_city()
	var game_input := GameInputScript.new()
	game_input.register_actions()
	var player := _make_player(city, game_input, city.get_site_position("Office") + OFFICE_START)
	for i in 40:
		await tree.physics_frame
	check(player.is_on_floor(), "player lands on the ground at the start point")
	check(player.global_position.y > -0.5 and player.global_position.y < 1.0, "player stands at street level, y=%s" % player.global_position.y)
	player.free()
	game_input.free()
	city.free()


func test_boundary_stops_the_player() -> void:
	var city := _make_city()
	var game_input := GameInputScript.new()
	game_input.register_actions()
	var player := _make_player(city, game_input, Vector3(-120.5, 0.5, 60.0))
	game_input.touch_move = Vector2(-1.0, 0.0)  # walk west, toward the edge
	for i in 150:
		await tree.physics_frame
	check(player.global_position.x > CityScript.BOUNDS_MIN.x - 0.5, "player stopped by the west wall, x=%s" % player.global_position.x)
	player.free()
	game_input.free()
	city.free()


func test_building_collision_stops_the_player() -> void:
	var city := _make_city()
	var game_input := GameInputScript.new()
	game_input.register_actions()
	# Block_-2_-2 occupies x=-94..-66; approach its west face from the road.
	var player := _make_player(city, game_input, Vector3(-98.0, 0.5, -80.0))
	game_input.touch_move = Vector2(1.0, 0.0)
	for i in 150:
		await tree.physics_frame
	check(player.global_position.x < -91.0 and player.global_position.x > -93.0, "the player stops at the building face instead of entering it (x=%.2f)" % player.global_position.x)
	check(player.is_on_floor(), "the player remains grounded beside the building")
	player.free()
	game_input.free()
	city.free()


func test_player_walks_up_the_curb_onto_the_pavement() -> void:
	var city := _make_city()
	var game_input := GameInputScript.new()
	game_input.register_actions()
	var player := _make_player(city, game_input, Vector3(17.0, 0.3, 40.0))
	game_input.touch_move = Vector2(-1.0, 0.0)  # west, from the road toward the block's pavement
	for i in 150:
		await tree.physics_frame
	check(player.global_position.x < 13.8, "the player stepped up onto the pavement, x=%.2f" % player.global_position.x)
	check(player.global_position.y > 0.05, "and stands on it, y=%.2f" % player.global_position.y)
	player.free()
	game_input.free()
	city.free()


func test_pavements_have_slabs_and_junctions_have_crosswalks() -> void:
	var city := _make_city()
	var slabs := city.find_child("PavementSlabs", true, false) as MeshInstance3D
	var walks := city.find_child("Crosswalks", true, false) as MeshInstance3D
	check(slabs != null and slabs.mesh != null, "pavement slabs exist")
	check(walks != null and walks.mesh != null, "crosswalks exist")
	if walks != null and walks.mesh != null:
		var arrays: Array = walks.mesh.surface_get_arrays(0)
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var up := 0
		for n in normals:
			if n.y > 0.9:
				up += 1
		check(up == normals.size(), "every crosswalk stripe faces up")
		check((arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 < 16000, "crosswalks stay cheap (%d triangles)" % ((arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3))
	city.free()


func test_parked_vehicles_replace_the_boxy_model_cars() -> void:
	var city := _make_city()
	var parked := city.find_child("ParkedVehicles", true, false) as Node3D
	check(parked != null and parked.get_child_count() >= 3, "parked vehicles exist, one multimesh per model")
	var count := 0
	if parked != null:
		for node in parked.get_children():
			count += (node as MultiMeshInstance3D).multimesh.instance_count
	check(count == 15, "a vehicle stands in each of the 14 old car spots, plus the lawyer's own car (%d)" % count)
	check(city.get_node_or_null("VehicleCollision") != null, "vehicles are solid")
	var detail := city.find_child("Street_detail", true, false) as MeshInstance3D
	var left := 0
	var vertices: PackedVector3Array = detail.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = detail.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	for t in index.size() / 3:
		var a: Vector3 = detail.global_transform * vertices[index[t * 3]]
		var b: Vector3 = detail.global_transform * vertices[index[t * 3 + 1]]
		var c: Vector3 = detail.global_transform * vertices[index[t * 3 + 2]]
		if maxf(a.y, maxf(b.y, c.y)) >= 0.3 and city.VehiclesScript.in_old_car((a.x + b.x + c.x) / 3.0, (a.z + b.z + c.z) / 3.0):
			left += 1
	check(left == 0, "none of the old model cars are left in the street mesh (%d triangles)" % left)
	city.free()


func test_no_street_lamp_stands_in_the_middle_of_a_cross_street() -> void:
	var city: Node3D = load("res://scripts/world/city.gd").new()
	tree.root.add_child(city)
	var rows := {}
	for lamp in city.lamp_positions():
		rows[lamp.y] = true
	for road_row in city.ROAD_LAMP_ROWS:
		check(not rows.has(road_row), "no lamp pool on the cross street at z=%d" % int(road_row))
	check(city.lamp_positions().size() > 20, "the pavements keep their lamps")
	var removed := 0
	for mesh_name in ["Street_detail", "Street_glow"]:
		var node := city.find_child(mesh_name, true, false) as MeshInstance3D
		check(node != null, mesh_name + " exists")
		if node == null:
			continue
		var arrays: Array = node.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for t in idx.size() / 3:
			var p: Vector3 = node.global_transform * v[idx[t * 3]]
			if p.y < 0.3:
				continue
			for column in city.LAMP_COLUMNS:
				var lamp_x: float = column + (city.LAMP_OFFSET if column < 100.0 else -city.LAMP_OFFSET)
				for row in city.ROAD_LAMP_ROWS:
					if Vector2(p.x, p.z).distance_to(Vector2(lamp_x, row)) < 1.2:
						removed += 1
	check(removed == 0, "no lamp geometry left on the cross streets (%d triangles)" % removed)
	city.free()


func test_blocks_have_their_own_tint_and_the_pavements_have_props() -> void:
	var city := _make_city()
	var tints := {}
	for node in city.find_children("Block_*_mass", "MeshInstance3D", true, false):
		if node.material_override is BaseMaterial3D:
			tints[var_to_str(node.material_override.albedo_color)] = true
	check(tints.size() >= 10, "blocks are tinted differently (%d distinct)" % tints.size())
	check(city.props != null and city.props.mesh != null, "the props exist as one mesh")
	var tris := 0
	if city.props != null and city.props.mesh != null:
		var idx: PackedInt32Array = city.props.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		tris = idx.size() / 3
	check(tris > 50 and tris < 8000, "props stay cheap (%d triangles)" % tris)
	var sites: Array = []
	for id in city.sites:
		sites.append(Vector2(city.sites[id].x, city.sites[id].z))
	for prop in load("res://scripts/world/city_props.gd").layout(CityScript.lamp_positions(), sites):
		var p := Vector2(prop["position"].x, prop["position"].z)
		for lamp in CityScript.lamp_positions():
			check(p.distance_to(lamp) >= 2.0, "a prop does not stand on a lamp")
		for site in sites:
			check(p.distance_to(site) >= 5.0, "a prop does not block a story site")
	city.free()


func test_buildings_have_shopfronts_and_props_are_solid() -> void:
	var city := _make_city()
	check(city.facades != null and city.facades.get_child_count() > 1, "shopfronts exist, one mesh per chunk (%d)" % city.facades.get_child_count())
	check(city.shop_glow != null and city.shop_glow.mesh != null, "shop windows glow in a second mesh")
	var tris := 0
	var meshes: Array = []
	for piece in city.facades.get_children():
		meshes.append((piece as MeshInstance3D).mesh)
	meshes.append(city.shop_glow.mesh)
	for mesh in meshes:
		var arrays: Array = (mesh as Mesh).surface_get_arrays(0)
		tris += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	# Whole-city facade detail (frames, cornices, signs) is a few tens of thousands of triangles: tiny next to what a phone GPU draws per frame.
	check(tris > 3000 and tris < 70000, "facade detail stays affordable (%d triangles)" % tris)
	var collision := city.get_node_or_null("PropsCollision") as StaticBody3D
	check(collision != null and collision.get_child_count() > 40, "props have collision")
	city.set_night_amount(1.0)
	var night_shop: Color = (city.shop_glow.material_override as BaseMaterial3D).albedo_color
	city.set_night_amount(0.0)
	var day_shop: Color = (city.shop_glow.material_override as BaseMaterial3D).albedo_color
	check(night_shop.r > day_shop.r, "shop windows are brighter at night")
	city.free()


func test_city_prop_layout_contains_no_trees() -> void:
	var layout := PropsScript.layout([], [])
	for prop in layout:
		check(prop["kind"] != "tree", "city prop layout contains no trees")


func test_city_has_no_tree_multimesh() -> void:
	var city := _make_city()
	check(city.find_child("Tree", true, false) == null, "city has no tree model instances")
	city.free()


func test_elevated_story_building_sign_panels_are_removed() -> void:
	var city := _make_city()
	await tree.process_frame
	for mesh_name in ["Mesh", "Mesh2", "Mesh3", "Mesh4", "Mesh5", "Mesh6", "Mesh7", "Mesh8", "Mesh9", "Mesh10", "Mesh11", "Mesh12", "Mesh13"]:
		check(city._model.find_child(mesh_name, true, false) == null, "%s elevated story sign panel removed" % mesh_name)
	city.free()


func test_bushes_are_muted_olive() -> void:
	var props := load("res://scripts/world/city_props.gd")
	var mesh: ArrayMesh = props.model_mesh("bush")
	if mesh == null:
		return
	for s in mesh.get_surface_count():
		var material := mesh.surface_get_material(s) as BaseMaterial3D
		if material != null:
			var c := material.albedo_color
			check(c.g - c.r < 0.35 and c.g < 0.7, "bush colour is muted olive, not lime: %s" % str(c))


func test_shop_glass_is_not_black() -> void:
	var city := _make_city()
	var node := city.find_child("Street_detail", true, false) as MeshInstance3D
	var black := 0
	for s in node.mesh.get_surface_count():
		var arrays := node.mesh.surface_get_arrays(s)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in verts.size():
			if colors[i].get_luminance() < 0.004 and (node.global_transform * verts[i]).y > 0.3:
				black += 1
	city.queue_free()
	check(black == 0, "no pure-black vertices above street level, found %d" % black)


## Every one-sided panel and box face must wind counter-clockwise seen from outside, on mirrored walls too.
func test_facade_faces_point_outward_on_every_wall() -> void:
	var facade_script := load("res://scripts/world/city_facades.gd")
	var bad := 0
	for sign_x in [-1.0, 1.0]:
		for sign_z in [-1.0, 1.0]:
			for face in 2:
				var normal := Vector3(sign_x, 0, 0) if face == 0 else Vector3(0, 0, sign_z)
				var along := Vector3(0, 0, sign_z) if face == 0 else Vector3(sign_x, 0, 0)
				var frame = facade_script._Frame.new(Vector3.ZERO, along, normal)
				var batch = load("res://scripts/world/color_batch.gd").new()
				frame.quad(batch, Vector3(0, 2, 0.06), 1.0, 1.0, Color.WHITE)
				frame.box(batch, Vector3(0, 2, 0.5), Vector3(1, 1, 1), Color.WHITE)
				var arrays: Array = batch.build().surface_get_arrays(0)
				var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var nrm: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				for t in range(0, idx.size(), 3):
					var geometric := (v[idx[t + 1]] - v[idx[t]]).cross(v[idx[t + 2]] - v[idx[t]])
					if geometric.dot(nrm[idx[t]]) <= 0.0:
						bad += 1
	check(bad == 0, "%d triangles wind against their normal" % bad)


func test_unlit_window_panes_get_their_own_daylight_mesh() -> void:
	var city := _make_city()
	var glass := city.find_child("WindowGlass", true, false) as MeshInstance3D
	check(glass != null, "the model's black window panes are split into a WindowGlass mesh")
	city.set_night_amount(0.0)
	var day := (glass.material_override as BaseMaterial3D).albedo_color.get_luminance()
	city.set_night_amount(1.0)
	var night := (glass.material_override as BaseMaterial3D).albedo_color.get_luminance()
	check(day > night * 3.0, "window glass is bright by day and dark at night")
	city.queue_free()
