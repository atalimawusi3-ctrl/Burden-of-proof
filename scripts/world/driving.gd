extends Node
## Lets the player get into any of the street's parked vehicles and drive it.
##  - Walk up to a car: the interact prompt says "Drive". Interact again to get out.
##  - Joystick or W/A/S/D: up/W is gas, down/S brakes then reverses, left/right steers.
##  - JUMP or Space is the handbrake.
## A parked vehicle is only a picture and a solid box until it is driven. The first time you get in, its
## picture and box are switched off and a real DriveCar takes its place; the car then stays wherever you
## leave it.

const CarScript := preload("res://scripts/world/drive_car.gd")
const VehiclesScript := preload("res://scripts/world/city_vehicles.gd")

const ENTER_RANGE := 1.8  ## metres from the body of the car
const EXIT_GAP := 0.9  ## where you step out, beside the door
const NAMES := {"ford_v8": "1940 Ford V8", "volvo_pv4": "Volvo PV4", "flatbed": "1938 flatbed truck", "taxi": "Checker taxi"}

var city: Node
var player: CharacterBody3D
var input: Node
var enabled := true

var car: CharacterBody3D  ## the vehicle being driven, or null
var cars: Array = []  ## every DriveCar made so far
var _layout: Array = []
var _used: Dictionary = {}  ## layout index -> DriveCar already made from that parked slot
var _car_root: Node3D


func configure(p_player: CharacterBody3D, p_city: Node, p_input: Node) -> void:
	player = p_player
	city = p_city
	input = p_input


func _ready() -> void:
	if input == null:
		input = get_node_or_null("/root/GameInput")
	_car_root = Node3D.new()
	_car_root.name = "DrivableCars"
	add_child(_car_root)
	if city != null and city.get("vehicle_layout") != null:
		_layout = city.vehicle_layout


func is_driving() -> bool:
	return car != null


## {"verb", "detail", "available"} for the interact prompt, or an empty dictionary.
func prompt_info() -> Dictionary:
	if not enabled:
		return {}
	if car != null:
		return {"verb": "Get out", "detail": "Stop first for a safe exit", "available": absf(car.speed) < 6.0}
	if input != null and input.locked:
		return {}
	var target := nearest_target()
	if target.is_empty():
		return {}
	return {"verb": "Drive", "detail": "Your " + String(NAMES.get(target["kind"], "car")), "available": true}


## Handles an interact press. Returns true if it was used (so other interactions are skipped).
func interact() -> bool:
	if not enabled:
		return false
	if car != null:
		if absf(car.speed) < 6.0:
			get_out()
		return true
	if input != null and input.locked:
		return false
	var target := nearest_target()
	if target.is_empty():
		return false
	get_in(_car_for_target(target))
	return true


## The closest car of the player's own (one left standing after a drive, or the parked car outside the office) within reach of the player.
func nearest_target() -> Dictionary:
	if player == null:
		return {}
	var best := {}
	var best_distance := ENTER_RANGE
	var point := player.global_position
	for existing in cars:
		var d: float = existing.distance_to_body(point)
		if d < best_distance:
			best_distance = d
			best = {"car": existing, "kind": existing.kind}
	for i in _layout.size():
		if _used.has(i):
			continue
		var v: Dictionary = _layout[i]
		if not bool(v.get("owned", false)):
			continue   # the street's other cars are somebody else's: a lawyer does not take them
		var info: Dictionary = VehiclesScript.MODELS[v["kind"]]
		var local := Basis(Vector3.UP, float(v["yaw"])).inverse() * (point - (v["position"] as Vector3))
		var d := Vector2(maxf(absf(local.x) - float(info["width"]) / 2.0, 0.0), maxf(absf(local.z) - float(info["length"]) / 2.0, 0.0)).length()
		if d < best_distance:
			best_distance = d
			best = {"slot": i, "kind": v["kind"]}
	return best


func _car_for_target(target: Dictionary) -> CharacterBody3D:
	if target.has("car"):
		return target["car"]
	var slot: int = target["slot"]
	var v: Dictionary = _layout[slot]
	var made: CharacterBody3D = CarScript.new()
	made.kind = v["kind"]
	made.name = "Car%d" % slot
	_car_root.add_child(made)
	made.global_position = Vector3((v["position"] as Vector3).x, CarScript.ROAD_Y, (v["position"] as Vector3).z)
	made.rotation.y = float(v["yaw"]) + PI  # the layout yaw faces +Z; a body's forward is -Z
	_used[slot] = made
	cars.append(made)
	if city != null and city.has_method("hide_parked_vehicle"):
		city.hide_parked_vehicle(slot)
	return made


func get_in(target_car: CharacterBody3D) -> void:
	if target_car == null or car != null:
		return
	car = target_car
	car.speed = 0.0
	player.enter_vehicle(car)


func get_out() -> void:
	if car == null:
		return
	var leaving := car
	car = null
	leaving.speed = 0.0
	player.exit_vehicle(leaving, _exit_position(leaving))


## A free spot beside the car: the left (driver) side first, then the right, behind and in front.
func _exit_position(c: CharacterBody3D) -> Vector3:
	var gap_x: float = c.half_width + EXIT_GAP
	var gap_z: float = c.half_length + EXIT_GAP
	var offsets := [Vector3(-gap_x, 0, 0), Vector3(gap_x, 0, 0), Vector3(0, 0, gap_z), Vector3(0, 0, -gap_z)]
	var space := c.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	for offset in offsets:
		var spot: Vector3 = c.to_global(offset)
		spot.y = c.global_position.y + 0.15
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = capsule
		query.transform = Transform3D(Basis(), spot + Vector3(0, 1.0, 0))
		query.collision_mask = 1
		query.exclude = [c.get_rid(), player.get_rid()]
		if space.intersect_shape(query, 1).is_empty():
			return spot
	return c.to_global(offsets[0]) + Vector3(0, 0.15, 0)


func _physics_process(delta: float) -> void:
	if car == null or player == null:
		return
	# Something else moved the player (a cutscene, a teleport): stop driving, leave the player there.
	if player.global_position.distance_to(car.global_position) > 3.0:
		var leaving := car
		car = null
		leaving.speed = 0.0
		player.exit_vehicle(leaving, player.global_position)
		return
	var move: Vector2 = Vector2.ZERO
	var brake := false
	if input != null and not input.locked:
		move = input.get_move_vector()
		brake = Input.is_action_pressed("jump") or (input.get("touch_handbrake") == true)
	car.drive(-move.y, move.x, brake, delta)
