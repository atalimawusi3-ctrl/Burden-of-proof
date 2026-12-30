extends "res://tests/test_case.gd"
## The street-grid route for the map.

const Planner := preload("res://scripts/world/route_planner.gd")
const WorldLayout := preload("res://scripts/world/world_layout.gd")


## True when every leg of the route past the first and last is along a street (x or z on a road line).
func _on_streets(route: PackedVector2Array) -> bool:
	for i in range(1, route.size() - 2):
		var a := route[i]
		var b := route[i + 1]
		var along_x: bool = is_equal_approx(a.x, b.x) and WorldLayout.ROADS_X.any(func(r): return is_equal_approx(r, a.x))
		var along_z: bool = is_equal_approx(a.y, b.y) and WorldLayout.ROADS_Z.any(func(r): return is_equal_approx(r, a.y))
		if not (along_x or along_z):
			return false
	return true


func test_route_starts_and_ends_where_asked() -> void:
	var from := Vector2(0.0, 0.0)
	var to := Vector2(160.0, -67.5)
	var r := Planner.route(from, to)
	check(r[0].is_equal_approx(from) and r[r.size() - 1].is_equal_approx(to), "starts at the player and ends at the site")
	check(_on_streets(r), "the middle of the route follows streets")


func test_route_is_not_much_longer_than_the_blocks_between() -> void:
	var from := Vector2(-90.0, -210.0)
	var to := Vector2(210.0, 90.0)
	var r := Planner.route(from, to)
	var manhattan := absf(to.x - from.x) + absf(to.y - from.y)
	check(Planner.length(r) <= manhattan + 60.0, "a cross-town route is about as long as the blocks (%f vs %f)" % [Planner.length(r), manhattan])
	check(Planner.length(r) >= from.distance_to(to), "and never shorter than a straight line")


func test_a_goal_on_the_same_street_is_a_straight_run() -> void:
	var r := Planner.route(Vector2(20.0, -50.0), Vector2(20.0, 10.0))
	check(r.size() <= 3 and absf(Planner.length(r) - 60.0) < 1.0, "same street, same block: straight along it")


func test_standing_on_the_goal_gives_a_tiny_route() -> void:
	var r := Planner.route(Vector2(60.0, 60.0), Vector2(60.0, 60.0))
	check(Planner.length(r) < 1.0, "no distance to cover")


func test_points_outside_the_grid_are_pulled_onto_it() -> void:
	var r := Planner.route(Vector2(-120.0, -240.0), Vector2(240.0, 150.0))
	check(r.size() >= 2 and Planner.length(r) > 100.0, "a start and goal past the edge still route")
	check(_on_streets(r), "and stay on streets")


func test_every_pair_of_sites_routes() -> void:
	var sites: Array = WorldLayout.NEW_SITES.values()
	for a in sites:
		for b in sites:
			var r := Planner.route(Vector2(a.x, a.z), Vector2(b.x, b.z))
			check(r.size() >= 2 and _on_streets(r), "a route exists between two sites")
