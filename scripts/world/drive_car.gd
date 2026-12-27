extends CharacterBody3D
## One drivable car or truck: arcade handling (no wheel physics), cheap enough for low-end phones.
## Its forward is -Z like every body in the game; the model's nose points +Z, so the mesh sits in a
## holder turned by PI. The body is solid for the street (buildings, props, other vehicles).

const VehiclesScript := preload("res://scripts/world/city_vehicles.gd")
const PropsScript := preload("res://scripts/world/city_props.gd")

const MAX_FORWARD := 13.0  ## m/s, about 47 km/h: plenty for 28 m blocks
const MAX_REVERSE := 4.0
const ACCELERATION := 6.0
const BRAKE := 14.0
const COAST_DRAG := 2.2  ## speed lost per second with no pedal
const HANDBRAKE := 20.0
const TURN_RATE := 1.7  ## radians per second at low speed
const ROAD_Y := -0.04  ## the body floats at this height: its bottom just clears the ground collision (top at -0.1) but not the kerb (0.15)

var kind := "ford_v8"
var speed := 0.0  ## signed forward speed, m/s
var half_length := 2.35
var half_width := 0.95
var driver_present := false

var _holder: Node3D


func _ready() -> void:
	var info: Dictionary = VehiclesScript.MODELS[kind]
	half_length = float(info["length"]) / 2.0
	half_width = float(info["width"]) / 2.0
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING   # a flat street: no floor logic, so a box never snags the ground's triangle edges
	position.y = ROAD_Y
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(float(info["width"]), float(info["height"]), float(info["length"]))
	shape.shape = box
	shape.position.y = float(info["height"]) / 2.0
	add_child(shape)
	_holder = Node3D.new()
	_holder.rotation.y = PI
	_holder.position.y = -ROAD_Y   # the wheels touch the visible road (y = 0)
	add_child(_holder)
	var mesh := PropsScript.merged_mesh(VehiclesScript.DIR + String(info["file"]) + ".glb", "width", float(info["length"]))
	if mesh != null:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		_holder.add_child(node)
	else:
		# Fallback when the model file is missing: a plain box so the car can still be driven.
		var fallback := MeshInstance3D.new()
		var fallback_mesh := BoxMesh.new()
		fallback_mesh.size = box.size
		fallback.mesh = fallback_mesh
		fallback.position.y = box.size.y / 2.0
		add_child(fallback)


## Advances the car one physics step. throttle: -1 (reverse/brake) .. 1 (gas); steer: -1 (left) .. 1 (right).
func drive(throttle: float, steer: float, handbrake: bool, delta: float) -> void:
	if handbrake:
		speed = move_toward(speed, 0.0, HANDBRAKE * delta)
	elif throttle > 0.05:
		# Gas. Pushing forward while rolling backwards brakes first.
		speed += (BRAKE if speed < 0.0 else ACCELERATION * (1.0 - maxf(speed, 0.0) / (MAX_FORWARD * 1.15))) * throttle * delta
	elif throttle < -0.05:
		speed -= (BRAKE if speed > 0.5 else ACCELERATION) * -throttle * delta
	else:
		speed = move_toward(speed, 0.0, COAST_DRAG * delta)
	speed = clampf(speed, -MAX_REVERSE, MAX_FORWARD)

	# Steering bites with speed and eases off when fast, and flips when reversing.
	var grip := clampf(speed / 3.0, -1.0, 1.0)
	var fast := clampf(absf(speed) / MAX_FORWARD, 0.0, 1.0)
	rotation.y += -steer * TURN_RATE * grip * (1.0 - 0.45 * fast) * delta

	var forward := -global_transform.basis.z
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	velocity.y = 0.0
	move_and_slide()
	global_position.y = ROAD_Y
	# Hitting something head-on costs most of the speed; scraping along a wall costs a little.
	for i in get_slide_collision_count():
		var normal := get_slide_collision(i).get_normal()
		if absf(normal.y) < 0.5:
			var along := forward.dot(-normal) * signf(speed)
			if along > 0.5:
				speed *= 0.25
			elif along > 0.1:
				speed *= 0.97


## Local-space distance from a world point to the car's footprint (0 when inside it).
func distance_to_body(point: Vector3) -> float:
	var local := to_local(point)
	var dx := maxf(absf(local.x) - half_width, 0.0)
	var dz := maxf(absf(local.z) - half_length, 0.0)
	return Vector2(dx, dz).length()
