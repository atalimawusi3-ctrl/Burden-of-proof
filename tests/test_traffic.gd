extends "res://tests/test_case.gd"

const WorldLayout := preload("res://scripts/world/world_layout.gd")
## The slow traffic: right-hand lanes, junction choices that stay on the roads, stopping for the player,
## distance culling, night lamps and the car cap.

const TrafficScript := preload("res://scripts/world/traffic.gd")
const VehiclesScript := preload("res://scripts/world/city_vehicles.gd")


func _make(player_at := Vector3(0, 0, 0)) -> Dictionary:
	var player := Node3D.new()
	tree.root.add_child(player)
	player.global_position = player_at
	var traffic: Node3D = TrafficScript.new()
	traffic.player = player
	traffic.enabled = false   # the tests step it by hand
	tree.root.add_child(traffic)
	return {"traffic": traffic, "player": player}


func _free(env: Dictionary) -> void:
	env["traffic"].free()
	env["player"].free()


func test_cars_keep_to_the_right_hand_lane() -> void:
	# Heading -Z, your right is +X: the lane is east of the road's middle line. And so on round the compass.
	check(TrafficScript.lane_point(Vector2(0, -1), -60.0, 10.0) == Vector2(-60.0 + TrafficScript.LANE, 10.0), "heading -Z keeps to +X of the middle")
	check(TrafficScript.lane_point(Vector2(0, 1), -60.0, 10.0) == Vector2(-60.0 - TrafficScript.LANE, 10.0), "heading +Z keeps to -X of the middle")
	check(TrafficScript.lane_point(Vector2(1, 0), -60.0, 10.0) == Vector2(10.0, -60.0 + TrafficScript.LANE), "heading +X keeps to +Z of the middle")
	check(TrafficScript.lane_point(Vector2(-1, 0), -60.0, 10.0) == Vector2(10.0, -60.0 - TrafficScript.LANE), "heading -X keeps to -Z of the middle")
	for f in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
		var lane: Vector2 = TrafficScript.lane_point(f, 20.0, 0.0)
		var middle := Vector2(20.0, 0.0) if absf(f.y) > 0.5 else Vector2(0.0, 20.0)
		check((lane - middle).normalized().is_equal_approx(TrafficScript.right_of(f)), "the lane is on the car's right for heading %s" % f)


func test_the_lane_clears_the_kerbside_parked_cars() -> void:
	# Roads are 12 m wide. Parked cars sit against the kerb, so the lane plus half a car must stay inside them.
	var parked_inner := 6.0 - 0.4 - 1.9   # the kerb, a gap, and a car's width
	check(TrafficScript.LANE + 0.95 < parked_inner + 0.1, "a car in the lane does not clip a parked car at the kerb")


func test_the_next_road_and_the_ends_of_the_grid() -> void:
	check(TrafficScript.next_road(-60.0, 1.0) == -20.0, "-20 follows -60")
	check(TrafficScript.next_road(-50.0, 1.0) == -20.0, "from between roads, the next one up")
	check(TrafficScript.next_road(-50.0, -1.0) == -60.0, "and the next one down")
	check(is_nan(TrafficScript.next_road(100.0, 1.0)), "nothing beyond the last road")
	check(is_nan(TrafficScript.next_road(-220.0, -1.0)), "nothing before the first road")
	check(TrafficScript.next_road(-100.0, -1.0) == -140.0, "the south district's roads continue below -100")
	check(is_nan(TrafficScript.next_road(-100.0, -1.0, WorldLayout.ROADS_X)), "but the north-south roads do not")


func test_a_car_never_chooses_to_leave_the_grid() -> void:
	var corner := Vector2(220, 100)   # the far north-east junction
	var options: Array = TrafficScript.options_at(corner, Vector2(0, 1))
	check(options == [Vector2(-1, 0)], "at the corner heading +Z the only way is the right turn (%s)" % [options])
	var middle: Array = TrafficScript.options_at(Vector2(20, 20), Vector2(0, 1))
	check(middle.size() == 3, "in the middle of the grid all three ways are open")


func test_the_street_has_up_to_six_cars_in_lanes() -> void:
	var env := _make(Vector3(0, 0, 0))
	var traffic: Node3D = env["traffic"]
	check(traffic.cars.size() == TrafficScript.MAX_CARS, "six cars are on the street (%d)" % traffic.cars.size())
	for c in traffic.cars:
		var f: Vector2 = c["f"]
		var pos: Vector2 = c["pos"]
		var road: float = TrafficScript.road_of(pos, f)
		var lateral := pos.x if absf(f.y) > 0.5 else pos.y
		check(absf(lateral - TrafficScript.lane_point(f, road, 0.0)[0 if absf(f.y) > 0.5 else 1]) < 0.01, "a car starts in its lane")
	_free(env)


func test_cars_drive_round_the_grid_and_stay_on_it() -> void:
	var env := _make(Vector3(0, 0, 0))
	var traffic: Node3D = env["traffic"]
	(env["player"] as Node3D).global_position = Vector3(500, 0, 500)   # far away, so nothing waits for the player
	var start: Array = traffic.cars.map(func(c: Dictionary) -> Vector2: return c["pos"])
	var moved := 0.0
	var worst := 0.0
	for i in 2400:   # 4 minutes at 10 steps a second
		traffic.step(0.1)
		for c in traffic.cars:
			var pos: Vector2 = c["pos"]
			worst = maxf(worst, maxf(maxf(-100.0 - pos.x, pos.x - 220.0), maxf(pos.y - 100.0, -220.0 - pos.y)))   # how far outside the road grid
			if is_nan(pos.x) or is_nan(pos.y):
				check(false, "a car's position went NaN")
				_free(env)
				return
	for i in traffic.cars.size():
		moved += (traffic.cars[i]["pos"] as Vector2).distance_to(start[i])
	check(worst < 6.0, "no car left the street grid (%.1f m outside the outer roads)" % worst)
	check(moved > 100.0, "the cars really moved (%.0f m in total)" % moved)
	_free(env)


func test_a_car_stops_for_the_player_in_front_of_it() -> void:
	var env := _make(Vector3(500, 0, 500))
	var traffic: Node3D = env["traffic"]
	var player: Node3D = env["player"]
	var c: Dictionary = traffic.cars[0]
	for other in traffic.cars:
		if other != c:
			other["pos"] = Vector2(900, 900)   # out of the way
	var f: Vector2 = c["f"]
	c["pos"] = TrafficScript.lane_point(f, 20.0, 0.0)
	c["plan"] = {}
	c["turn"] = {}
	c["decided"] = Vector2(1.0e8, 1.0e8)
	var pos: Vector2 = c["pos"]
	var at := pos + f * 6.0
	player.global_position = Vector3(at.x, 0, at.y)
	for i in 40:
		traffic.step(0.1)
	check(float(c["speed"]) < 0.05, "the car has stopped (%.2f m/s)" % float(c["speed"]))
	check((c["pos"] as Vector2).distance_to(at) > 2.5, "and it did not run the player down")
	player.global_position = Vector3(500, 0, 500)
	for i in 60:
		traffic.step(0.1)
	check(float(c["speed"]) > 2.0, "once the player is gone it drives on")
	_free(env)


func test_only_cars_within_range_are_drawn_and_solid() -> void:
	var env := _make(Vector3(0, 0, 0))
	var traffic: Node3D = env["traffic"]
	var player: Node3D = env["player"]
	var c: Dictionary = traffic.cars[0]
	c["pos"] = Vector2(20, 20)
	player.global_position = Vector3(20, 0, 30)
	traffic.step(0.0)
	check((c["node"] as Node3D).visible, "a car 10 m away is drawn")
	player.global_position = Vector3(20, 0, 20 + TrafficScript.CULL_RADIUS + 30.0)
	traffic.step(0.0)
	check(not (c["node"] as Node3D).visible, "a car beyond the cull range is not drawn")
	await tree.process_frame
	check((c["node"].get_node("Shape") as CollisionShape3D).disabled, "and its solid box is off")
	player.global_position = Vector3(20, 0, 30)
	traffic.step(0.0)
	await tree.process_frame
	check((c["node"] as Node3D).visible and not (c["node"].get_node("Shape") as CollisionShape3D).disabled, "back in range it is drawn and solid again")
	_free(env)


func test_head_and_tail_lights_glow_only_after_dusk() -> void:
	var env := _make()
	var traffic: Node3D = env["traffic"]
	traffic.set_night_amount(0.0)
	var any_lit := false
	for c in traffic.cars:
		any_lit = any_lit or (c["lamps"] as Node3D).visible
	check(not any_lit, "no lamps by day")
	traffic.set_night_amount(1.0)
	var all_lit := true
	for c in traffic.cars:
		all_lit = all_lit and (c["lamps"] as Node3D).visible
	check(all_lit, "every car shows its lamps at night")
	_free(env)


func test_a_few_parked_cars_are_left_with_their_lights_on() -> void:
	var layout := VehiclesScript.layout()
	var lamps: MeshInstance3D = VehiclesScript.build_parked_lamps(layout)
	check(lamps != null and lamps.mesh != null and lamps.mesh.get_surface_count() == 1, "the parked lamps are a single mesh")
	var triangles := int(lamps.mesh.surface_get_array_len(0) / 2)
	check(triangles > 0 and triangles < 1000, "and a light one (%d vertices)" % lamps.mesh.surface_get_array_len(0))
	lamps.free()


func test_each_car_node_follows_its_lane_position() -> void:
	var env := _make(Vector3(0, 0, 0))
	var traffic: Node3D = env["traffic"]
	for i in 20:
		traffic.step(0.1)
	for c in traffic.cars:
		var node: Node3D = c["node"]
		var pos: Vector2 = c["pos"]
		check(Vector2(node.global_position.x, node.global_position.z).distance_to(pos) < 0.01, "the car's node is where the car is (%s vs %s)" % [node.global_position, pos])
		var f: Vector2 = c["f"]
		var forward := -node.global_transform.basis.z
		check(Vector2(forward.x, forward.z).distance_to(f) < 0.01, "and it faces the way it is heading")
	_free(env)
