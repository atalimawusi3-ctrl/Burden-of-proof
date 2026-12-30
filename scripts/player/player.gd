extends CharacterBody3D
## Third-person player. Reads movement and look from the GameInput layer only.

const PlayerModelScript := preload("res://scripts/player/player_model.gd")

const SPEED := 2.5  ## brisk walk; the walk animation is scaled to match
const RUN_SPEED := 4.6  ## while the run button is held
const SPRINT_SPEED := 6.2  ## after running for SPRINT_AFTER seconds without a break
const SPRINT_AFTER := 2.0
const JUMP_SPEED := 5.0  ## upward launch speed: a hop of about 60 cm
const STEP_HEIGHT := 0.35  ## tallest curb or threshold the player walks up
const TURN_SPEED := 10.0
const GRAVITY := 20.0
const PITCH_MIN := -1.2  ## camera high, looking down
const PITCH_MAX := 0.35  ## camera low, looking up
const CAMERA_DISTANCE := 3.6
const CAMERA_HEIGHT := 1.5
const DRIVE_CAMERA_DISTANCE := 6.5  ## the chase camera sits further back while driving
const DRIVE_CAMERA_HEIGHT := 1.6
const DRIVE_PITCH := -0.2

var input: Node  ## GameInput; set before adding to the tree to override
var show_model := true  ## false uses a plain capsule (used by tests)
var yaw := 0.0
var pitch := -0.25

var _pivot: Node3D
var camera: Camera3D  ## the third-person camera (the trial hands the view back to it)
var _model: Node3D
var _run_time := 0.0
var vehicle: Node3D  ## the car being driven, or null; the player then rides along, hidden
var _arm: SpringArm3D
var _camera_height := CAMERA_HEIGHT
var _saved_layer := 1
var _saved_mask := 1


func _ready() -> void:
	floor_snap_length = 0.45  # stick to the ground when stepping off a curb
	add_to_group("player")
	if input == null:
		input = get_node("/root/GameInput")
	_build()


func _build() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)

	if show_model:
		_model = PlayerModelScript.new()
		add_child(_model)
	else:
		var mesh := MeshInstance3D.new()
		var capsule_mesh := CapsuleMesh.new()
		capsule_mesh.radius = 0.35
		capsule_mesh.height = 1.8
		mesh.mesh = capsule_mesh
		mesh.position.y = 0.9
		add_child(mesh)

	# The pivot does not inherit the body's rotation, so the camera turns on its own.
	_pivot = Node3D.new()
	_pivot.top_level = true
	add_child(_pivot)
	var arm := SpringArm3D.new()
	_arm = arm
	arm.spring_length = CAMERA_DISTANCE
	arm.margin = 0.18
	var camera_probe := SphereShape3D.new()
	camera_probe.radius = 0.22
	arm.shape = camera_probe
	arm.collision_mask = 1
	arm.add_excluded_object(get_rid())
	_pivot.add_child(arm)
	camera = Camera3D.new()
	camera.near = 0.1  # reduce near-plane clipping when the camera is close to walls
	camera.far = 350.0
	arm.add_child(camera)
	_update_camera()


func _physics_process(delta: float) -> void:
	if vehicle != null:
		_ride(delta)
		return
	var look: Vector2 = input.get_look_delta(delta)
	yaw -= look.x
	pitch = clampf(pitch - look.y, PITCH_MIN, PITCH_MAX)

	var move: Vector2 = input.get_move_vector()
	var direction := Basis(Vector3.UP, yaw) * Vector3(move.x, 0.0, move.y)
	var speed := _ground_speed(direction.length() > 0.01, delta)
	if direction.length() > 0.01:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		var target := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target, clampf(TURN_SPEED * delta, 0.0, 1.0))
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	var wants_jump: bool = input.has_method("consume_jump") and input.consume_jump()
	if is_on_floor():
		velocity.y = 0.0
		if wants_jump:
			velocity.y = JUMP_SPEED
			if _model != null and _model.has_method("start_jump"):
				_model.start_jump()
	else:
		velocity.y -= GRAVITY * delta

	_step_up(delta)
	move_and_slide()
	if _model != null:
		_model.set_movement(Vector2(velocity.x, velocity.z).length(), not is_on_floor())
	_update_camera()


## Walking, or running while the run button is held, or sprinting once the run has lasted a while.
func _ground_speed(moving: bool, delta: float) -> float:
	var holding: bool = input.has_method("is_sprinting") and input.is_sprinting()
	if not moving or not holding:
		_run_time = 0.0
		return SPEED
	_run_time += delta
	return SPRINT_SPEED if _run_time >= SPRINT_AFTER else RUN_SPEED


## Curbs and thresholds are about 25 cm high. A character body cannot climb those on its own, so when
## the way is blocked low down but free a little higher, lift the player onto the step.
func _step_up(delta: float) -> void:
	if not is_on_floor():
		return
	var motion := Vector3(velocity.x, 0.0, velocity.z) * delta
	if motion.length() < 0.0001:
		return
	if not test_move(global_transform, motion):
		return
	var raised := global_transform.translated(Vector3.UP * STEP_HEIGHT)
	if test_move(global_transform, Vector3.UP * STEP_HEIGHT) or test_move(raised, motion):
		return
	global_position.y += STEP_HEIGHT


## Changes the suit colour (the wardrobe). A plain capsule (tests) ignores it.
func set_outfit_tint(color: Color) -> void:
	if _model != null and _model.has_method("set_tint"):
		_model.set_tint(color)


## Gets into a car: the character is hidden and no longer collides; the camera swings out behind the car.
func enter_vehicle(car: Node3D) -> void:
	vehicle = car
	_saved_layer = collision_layer
	_saved_mask = collision_mask
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	if _model != null:
		_model.visible = false
	if _arm != null:
		_arm.add_excluded_object(car.get_rid())
		_arm.spring_length = DRIVE_CAMERA_DISTANCE
	_camera_height = DRIVE_CAMERA_HEIGHT
	pitch = DRIVE_PITCH
	_ride(0.0)


## Gets out at `spot` (world position), facing the way the car pointed.
func exit_vehicle(car: Node3D, spot: Vector3) -> void:
	vehicle = null
	collision_layer = _saved_layer
	collision_mask = _saved_mask
	global_position = spot
	velocity = Vector3.ZERO
	if car != null:
		rotation.y = car.rotation.y
		yaw = car.rotation.y
		if _arm != null:
			_arm.remove_excluded_object(car.get_rid())
	if _model != null:
		_model.visible = true
		_model.set_movement(0.0, false)
	if _arm != null:
		_arm.spring_length = CAMERA_DISTANCE
	_camera_height = CAMERA_HEIGHT
	pitch = -0.25
	if input != null and input.has_method("consume_jump"):
		input.consume_jump()  # a handbrake press must not turn into a jump
	_update_camera()


## While driving the player follows the car and the camera sits behind it.
func _ride(delta: float) -> void:
	global_position = vehicle.global_position
	rotation.y = vehicle.rotation.y
	yaw = lerp_angle(yaw, vehicle.rotation.y, 1.0 if delta <= 0.0 else clampf(5.0 * delta, 0.0, 1.0))
	pitch = DRIVE_PITCH
	_update_camera()


func _update_camera() -> void:
	if _pivot == null:
		return
	_pivot.global_position = global_position + Vector3(0.0, _camera_height, 0.0)
	_pivot.rotation = Vector3(pitch, yaw, 0.0)
