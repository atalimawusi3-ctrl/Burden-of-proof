extends RefCounted
## A walking route along the street grid, for the map. Points are (x, z). The roads are the city's real
## grid (WorldLayout.ROADS_X run north-south, ROADS_Z east-west), so a route is: from the start onto the
## nearest street, along the streets to the street nearest the goal, then off it to the goal.
## Buildings are ignored; the line follows streets only.

const WorldLayout := preload("res://scripts/world/world_layout.gd")

const XS: Array = WorldLayout.ROADS_X
const ZS: Array = WorldLayout.ROADS_Z


## A point on the street grid: the closest one to `p`, and which street segment it lies on, given as the
## two intersections at that segment's ends ([ix, iz] pairs).
static func snap(p: Vector2) -> Dictionary:
	var cx := clampf(p.x, XS[0], XS[XS.size() - 1])
	var cz := clampf(p.y, ZS[0], ZS[ZS.size() - 1])
	var ix := _nearest(XS, cx)
	var iz := _nearest(ZS, cz)
	var on_x := absf(cx - XS[ix])      ## distance to the nearest north-south street
	var on_z := absf(cz - ZS[iz])      ## distance to the nearest east-west street
	if on_x <= on_z:
		# On a north-south street at x = XS[ix], between two east-west streets.
		var lo := _lower(ZS, cz)
		return {"point": Vector2(XS[ix], cz), "ends": [Vector2i(ix, lo), Vector2i(ix, lo + 1)], "line": Vector2i(0, ix), "seg": lo}
	var lo_x := _lower(XS, cx)
	return {"point": Vector2(cx, ZS[iz]), "ends": [Vector2i(lo_x, iz), Vector2i(lo_x + 1, iz)], "line": Vector2i(1, iz), "seg": lo_x}


## The route from `from` to `to` as a list of (x, z) points, start and goal included.
static func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := snap(from)
	var b := snap(to)
	var out := PackedVector2Array([from, a["point"]])
	if a["line"] == b["line"] and a["seg"] == b["seg"]:
		out.append(b["point"])
		out.append(to)
		return _tidy(out)
	# Dijkstra over the intersections, starting from both ends of the start street segment.
	var cols := XS.size()
	var rows := ZS.size()
	var dist := {}
	var came := {}
	var open: Array = []
	for end: Vector2i in a["ends"]:
		var d := _pos(end).distance_to(a["point"])
		dist[end] = d
		came[end] = null
		open.append(end)
	var goals := {}
	for end: Vector2i in b["ends"]:
		goals[end] = _pos(end).distance_to(b["point"])
	var best_goal = null
	var best_total := INF
	while not open.is_empty():
		open.sort_custom(func(m, n): return dist[m] < dist[n])
		var here: Vector2i = open.pop_front()
		if dist[here] >= best_total:
			break
		if goals.has(here) and dist[here] + goals[here] < best_total:
			best_total = dist[here] + goals[here]
			best_goal = here
		for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next: Vector2i = here + step
			if next.x < 0 or next.y < 0 or next.x >= cols or next.y >= rows:
				continue
			var d2: float = dist[here] + _pos(here).distance_to(_pos(next))
			if not dist.has(next) or d2 < dist[next]:
				dist[next] = d2
				came[next] = here
				if not open.has(next):
					open.append(next)
	var chain: Array = []
	var node = best_goal
	while node != null:
		chain.push_front(node)
		node = came[node]
	for n: Vector2i in chain:
		out.append(_pos(n))
	out.append(b["point"])
	out.append(to)
	return _tidy(out)


static func length(points: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	return total


static func _pos(node: Vector2i) -> Vector2:
	return Vector2(XS[node.x], ZS[node.y])


## Drops repeated points.
static func _tidy(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		if out.is_empty() or out[out.size() - 1].distance_to(p) > 0.01:
			out.append(p)
	return out


static func _nearest(values: Array, v: float) -> int:
	var best := 0
	for i in values.size():
		if absf(values[i] - v) < absf(values[best] - v):
			best = i
	return best


## Index of the street at or below `v`, kept so that index + 1 exists.
static func _lower(values: Array, v: float) -> int:
	var lo := 0
	for i in values.size() - 1:
		if values[i] <= v:
			lo = i
	return lo
