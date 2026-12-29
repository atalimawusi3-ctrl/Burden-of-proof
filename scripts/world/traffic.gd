extends Node3D
## A little slow traffic on the street grid, for a lived-in city. Cars keep to the right-hand lane of the
## real roads, ease through the junctions (straight on, or a smooth right or left), and stop for the
## player and for each other. They are not drivable: the lawyer has one car of his own.
##
## Cheap by design for low-end tablets: at most MAX_CARS cars, no wheel physics (the movement is plain
## arithmetic on a lane), and distance culling: a car further than CULL_RADIUS from the player is not
## drawn and its solid box is off, though it keeps moving so the street is in order when you look back.
## At night the cars show glowing head and tail lights (no real lights).

const VehiclesScript := preload("res://scripts/world/city_vehicles.gd")
const PropsScript := preload("res://scripts/world/city_props.gd")
const WorldLayout := preload("res://scripts/world/world_layout.gd")
const ColorBatch := preload("res://scripts/world/color_batch.gd")

const MAX_CARS := 6
const LANE := 2.7            ## the lane's centre is this far right of the road's middle line
const CRUISE_MIN := 6.5      ## m/s
const CRUISE_MAX := 8.5
const TURN_SPEED := 5.0
const ACCEL := 4.0
const BRAKE := 12.0
const APPROACH := 9.0        ## a car decides what to do at a junction this far from its middle
const TURN_RADIUS := 6.0     ## a turn starts this far before the lane lines cross
const STOP_AHEAD := 8.5      ## the player this close in front makes a car stop
const STOP_SIDE := 3.2
const CAR_AHEAD := 7.0
const CAR_SIDE := 2.2
const CULL_RADIUS := 70.0
const ROAD_Y := -0.04
const NIGHT_ON := 0.35
const STRAIGHT_ON := 0.6     ## the chance of carrying straight on when that is possible
const KINDS := ["ford_v8", "taxi", "volvo_pv4", "flatbed", "ford_v8", "taxi", "volvo_pv4", "ford_v8"]
const NONE := Vector2(1.0e9, 1.0e9)

var player: Node3D
var enabled := true
var max_cars := MAX_CARS
var cars: Array[Dictionary] = []   ## {node, lamps, pos, f, speed, cruise, plan, turn, decided, waited}

var _rng := RandomNumberGenerator.new()
static var _lamp_meshes := {}


func _ready() -> void:
	add_to_group("night_lights")
	_rng.seed = 1947
	_spawn_cars()


func _physics_process(delta: float) -> void:
	if enabled:
		step(delta)


# ---- the lanes (pure arithmetic, so it can be tested) ---------------------------------------------------

## The lateral direction to the right of a heading f, in (x, z).
static func right_of(f: Vector2) -> Vector2:
	return Vector2(-f.y, f.x)


## A point in the right-hand lane of `road` (the road's middle line coordinate) at `along` the road, for a car
## heading f (one of the four axis directions in (x, z)).
static func lane_point(f: Vector2, road: float, along: float) -> Vector2:
	if absf(f.y) > 0.5:
		return Vector2(road + right_of(f).x * LANE, along)
	return Vector2(along, road + right_of(f).y * LANE)


## The roads a car heading f drives along: the lines it can be on (north-south roads for a car heading
## along z, east-west roads for one heading along x), and the lines it crosses (the other list).
static func roads_on(f: Vector2) -> Array:
	return WorldLayout.ROADS_X if absf(f.y) > 0.5 else WorldLayout.ROADS_Z


static func roads_crossed(f: Vector2) -> Array:
	return WorldLayout.ROADS_Z if absf(f.y) > 0.5 else WorldLayout.ROADS_X


## The next road coordinate beyond `coord` when moving in `direction` (+1 or -1) across `roads`
## (the lines crossed, see roads_crossed), or NAN when there is none.
static func next_road(coord: float, direction: float, roads: Array = WorldLayout.ROADS_Z) -> float:
	if direction > 0.0:
		for r in roads:
			if r > coord + 0.01:
				return r
	else:
		for i in range(roads.size() - 1, -1, -1):
			if roads[i] < coord - 0.01:
				return roads[i]
	return NAN


static func _along(p: Vector2, f: Vector2) -> float:
	return p.y if absf(f.y) > 0.5 else p.x


static func _direction(f: Vector2) -> float:
	return f.y if absf(f.y) > 0.5 else f.x


## The road a car is on (the nearest road line across its heading).
static func road_of(p: Vector2, f: Vector2) -> float:
	var lateral := p.x if absf(f.y) > 0.5 else p.y
	var lines := roads_on(f)
	var best: float = lines[0]
	for r in lines:
		if absf(r - lateral) < absf(best - lateral):
			best = r
	return best


## The junction ahead of a car: {"centre", "distance"}, or an empty dictionary when the road ends.
static func junction_ahead(p: Vector2, f: Vector2) -> Dictionary:
	var direction := _direction(f)
	var coord := _along(p, f)
	var nxt := next_road(coord, direction, roads_crossed(f))
	if is_nan(nxt):
		return {}
	var road := road_of(p, f)
	var centre := Vector2(road, nxt) if absf(f.y) > 0.5 else Vector2(nxt, road)
	return {"centre": centre, "distance": (nxt - coord) * direction}


## Which ways a car arriving at `centre` heading f may go: the road must carry on beyond the junction.
## Returns the list of new headings (f itself means straight on).
static func options_at(centre: Vector2, f: Vector2) -> Array:
	var out: Array = []
	for heading in [f, right_of(f), -right_of(f)]:
		if not is_nan(next_road(_along(centre, heading), _direction(heading), roads_crossed(heading))):
			out.append(heading)
	return out


## Where the lane lines cross when turning from heading f to g at `centre`, with the car at p.
static func turn_corner(p: Vector2, f: Vector2, g: Vector2, centre: Vector2) -> Vector2:
	if absf(f.y) > 0.5:
		return Vector2(p.x, centre.y + right_of(g).y * LANE)
	return Vector2(centre.x + right_of(g).x * LANE, p.y)


static func _bezier(a: Vector2, k: Vector2, b: Vector2, u: float) -> Vector2:
	return a * (1.0 - u) * (1.0 - u) + k * 2.0 * (1.0 - u) * u + b * u * u


static func _bezier_tangent(a: Vector2, k: Vector2, b: Vector2, u: float) -> Vector2:
	return ((k - a) * (1.0 - u) + (b - k) * u).normalized()


# ---- the cars -------------------------------------------------------------------------------------------

func _spawn_cars() -> void:
	var tries := 0
	while cars.size() < max_cars and tries < 200:
		tries += 1
		var f: Vector2 = [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)][_rng.randi_range(0, 3)]
		var lines := roads_on(f)
		var crossed := roads_crossed(f)
		var road: float = lines[_rng.randi_range(0, lines.size() - 1)]
		var segment := _rng.randi_range(0, crossed.size() - 2)
		var along := _rng.randf_range(float(crossed[segment]) + 12.0, float(crossed[segment + 1]) - 12.0)
		var pos := lane_point(f, road, along)
		if _too_close(pos, 14.0):
			continue
		var kind: String = KINDS[cars.size() % KINDS.size()]
		var node := _make_node(kind)
		add_child(node)
		var cruise := _rng.randf_range(CRUISE_MIN, CRUISE_MAX)
		cars.append({"node": node, "lamps": node.get_node("Holder/Lamps"), "kind": kind, "pos": pos, "f": f, "speed": cruise,
			"cruise": cruise, "plan": {}, "turn": {}, "decided": NONE, "waited": 0.0})
		_place(cars[cars.size() - 1])


func _too_close(pos: Vector2, distance: float) -> bool:
	if player != null and pos.distance_to(Vector2(player.global_position.x, player.global_position.z)) < distance:
		return true
	for c in cars:
		if pos.distance_to(c["pos"]) < distance:
			return true
	return false


func _make_node(kind: String) -> AnimatableBody3D:
	var info: Dictionary = VehiclesScript.MODELS[kind]
	var body := AnimatableBody3D.new()
	body.name = "Traffic" + String(kind).capitalize()
	body.sync_to_physics = false   # moved by code every step; the node must follow its position at once
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(float(info["width"]), float(info["height"]), float(info["length"]))
	shape.shape = box
	shape.name = "Shape"
	shape.position.y = float(info["height"]) / 2.0
	body.add_child(shape)
	var holder := Node3D.new()
	holder.name = "Holder"
	holder.rotation.y = PI   # the model's nose points +Z; the body's forward is -Z
	holder.position.y = -ROAD_Y
	body.add_child(holder)
	var mesh := PropsScript.merged_mesh(VehiclesScript.DIR + String(info["file"]) + ".glb", "width", float(info["length"]))
	if mesh != null:
		var picture := MeshInstance3D.new()
		picture.mesh = mesh
		holder.add_child(picture)
	var lamps := _lamp_mesh(kind)
	lamps.visible = false
	holder.add_child(lamps)
	return body


## Head and tail light patches for a model (in the model's own frame, nose towards +Z), built once per kind.
func _lamp_mesh(kind: String) -> MeshInstance3D:
	if not _lamp_meshes.has(kind):
		var info: Dictionary = VehiclesScript.MODELS[kind]
		var half_length := float(info["length"]) / 2.0
		var half_width := float(info["width"]) / 2.0
		var batch := ColorBatch.new()
		for side in [-1.0, 1.0]:
			batch.add_box(Vector3(side * half_width * 0.62, 0.72, half_length - 0.06), Vector3(0.3, 0.17, 0.12), Color("#fff1c2"))
			batch.add_box(Vector3(side * half_width * 0.62, 0.78, -half_length + 0.06), Vector3(0.26, 0.14, 0.1), Color("#ff2f1c"))
		var built := batch.build_node("Lamps", true)
		_lamp_meshes[kind] = {"mesh": built.mesh, "material": built.material_override}
		built.free()   # only the mesh and material are kept, so nothing is left alive at exit
	var made := MeshInstance3D.new()
	made.name = "Lamps"
	made.mesh = _lamp_meshes[kind]["mesh"]
	made.material_override = _lamp_meshes[kind]["material"]
	return made


## Advances every car by delta seconds.
func step(delta: float) -> void:
	for c in cars:
		_drive(c, delta)
		_place(c)
		_cull(c)


func _drive(c: Dictionary, delta: float) -> void:
	var blocked := _blocked(c)
	var target: float = c["cruise"]
	if not (c["turn"] as Dictionary).is_empty():
		target = minf(target, TURN_SPEED)
	if blocked:
		target = 0.0
		c["waited"] += delta
	else:
		c["waited"] = 0.0
	c["speed"] = move_toward(c["speed"], target, (BRAKE if target < c["speed"] else ACCEL) * delta)
	if not (c["turn"] as Dictionary).is_empty():
		_follow_turn(c, delta)
		return
	var f: Vector2 = c["f"]
	c["pos"] += f * float(c["speed"]) * delta
	var ahead := junction_ahead(c["pos"], f)
	if ahead.is_empty():
		return
	var centre: Vector2 = ahead["centre"]
	if float(ahead["distance"]) <= APPROACH and c["decided"] != centre:
		c["decided"] = centre
		_decide(c, centre)
	var plan: Dictionary = c["plan"]
	if not plan.is_empty():
		var dist := ((plan["corner"] as Vector2) - (c["pos"] as Vector2)).dot(f)
		if dist <= TURN_RADIUS:
			c["turn"] = {"from": c["pos"], "corner": plan["corner"], "to": (plan["corner"] as Vector2) + (plan["heading"] as Vector2) * dist,
				"heading": plan["heading"], "u": 0.0, "length": maxf(dist, 1.0) * 1.57}
			c["plan"] = {}


func _decide(c: Dictionary, centre: Vector2) -> void:
	var f: Vector2 = c["f"]
	var options := options_at(centre, f)
	if options.is_empty():
		return
	var chosen: Vector2 = options[0]
	if options.size() > 1:
		var straight_possible := options.has(f)
		if straight_possible and _rng.randf() < STRAIGHT_ON:
			chosen = f
		else:
			var turns := options.filter(func(h: Vector2) -> bool: return h != f)
			chosen = turns[_rng.randi_range(0, turns.size() - 1)]
	if chosen != f:
		c["plan"] = {"heading": chosen, "corner": turn_corner(c["pos"], f, chosen, centre)}


func _follow_turn(c: Dictionary, delta: float) -> void:
	var t: Dictionary = c["turn"]
	t["u"] = minf(1.0, float(t["u"]) + float(c["speed"]) * delta / float(t["length"]))
	var u: float = t["u"]
	c["pos"] = _bezier(t["from"], t["corner"], t["to"], u)
	c["f"] = _bezier_tangent(t["from"], t["corner"], t["to"], u)
	if u >= 1.0:
		c["pos"] = t["to"]
		c["f"] = t["heading"]
		c["turn"] = {}


## True when the player is in front of the car (it stops for people on the road), or another car is close
## ahead. Two cars that have waited for each other for a few seconds stop waiting (a junction deadlock).
func _blocked(c: Dictionary) -> bool:
	var f: Vector2 = c["f"]
	var right := right_of(f)
	var pos: Vector2 = c["pos"]
	if player != null:
		var rel := Vector2(player.global_position.x, player.global_position.z) - pos
		var ahead := rel.dot(f)
		if ahead > -1.0 and ahead < STOP_AHEAD and absf(rel.dot(right)) < STOP_SIDE:
			return true
	if float(c["waited"]) > 4.0:
		return false
	for other in cars:
		if other == c:
			continue
		var rel2: Vector2 = (other["pos"] as Vector2) - pos
		var ahead2 := rel2.dot(f)
		if ahead2 > 0.0 and ahead2 < CAR_AHEAD and absf(rel2.dot(right)) < CAR_SIDE:
			return true
	return false


func _place(c: Dictionary) -> void:
	var node: Node3D = c["node"]
	var pos: Vector2 = c["pos"]
	var f: Vector2 = c["f"]
	node.global_position = Vector3(pos.x, ROAD_Y, pos.y)
	node.rotation.y = atan2(-f.x, -f.y)


## Cars beyond CULL_RADIUS are not drawn and their solid box is off.
func _cull(c: Dictionary) -> void:
	if player == null:
		return
	var node: Node3D = c["node"]
	var near := Vector2(player.global_position.x, player.global_position.z).distance_to(c["pos"]) <= CULL_RADIUS
	if node.visible != near:
		node.visible = near
		(node.get_node("Shape") as CollisionShape3D).set_deferred("disabled", not near)


## 0 in daylight, 1 in the dark; the lamps glow once it is dusk.
func set_night_amount(amount: float) -> void:
	for c in cars:
		(c["lamps"] as Node3D).visible = amount > NIGHT_ON
