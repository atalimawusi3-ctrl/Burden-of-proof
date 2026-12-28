extends "res://tests/test_case.gd"
## Driving: arcade handling, getting in and out, and the camera following the car.

const CarScript := preload("res://scripts/world/drive_car.gd")
const DrivingScript := preload("res://scripts/world/driving.gd")
const PlayerScript := preload("res://scripts/player/player.gd")
const GameInputScript := preload("res://scripts/input/game_input.gd")
const VehiclesScript := preload("res://scripts/world/city_vehicles.gd")


func _floor() -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	shape.position.y = -0.6   # top at -0.1 like the city's ground
	body.add_child(shape)
	tree.root.add_child(body)
	return body


func _car(kind := "ford_v8") -> CharacterBody3D:
	var c: CharacterBody3D = CarScript.new()
	c.kind = kind
	tree.root.add_child(c)
	return c


func test_gas_speeds_up_and_the_car_moves_forward() -> void:
	var ground := _floor()
	var car := _car()
	await tree.physics_frame
	for i in 40:
		car.drive(1.0, 0.0, false, 0.05)
		await tree.physics_frame
	check(car.speed > 6.0, "gas builds speed, %.1f" % car.speed)
	check(car.global_position.z < -3.0, "forward is -Z, z=%.1f" % car.global_position.z)
	check(car.speed <= CarScript.MAX_FORWARD + 0.01, "speed is capped")
	car.free()
	ground.free()


func test_brake_stops_then_reverses() -> void:
	var car := _car()
	car.speed = 8.0
	for i in 30:
		car.drive(-1.0, 0.0, false, 0.05)
	check(car.speed < 0.0, "holding back brakes then reverses, %.1f" % car.speed)
	check(car.speed >= -CarScript.MAX_REVERSE - 0.01, "reverse is slow")
	car.free()


func test_steering_needs_speed_and_turns_left_and_right() -> void:
	var car := _car()
	car.drive(0.0, -1.0, false, 0.1)
	check_near(car.rotation.y, 0.0, "a stationary car does not turn")
	car.speed = 8.0
	car.drive(0.0, -1.0, false, 0.1)
	check(car.rotation.y > 0.05, "left steer turns the car left (positive yaw), %.3f" % car.rotation.y)
	car.rotation.y = 0.0
	car.speed = 8.0
	car.drive(0.0, 1.0, false, 0.1)
	check(car.rotation.y < -0.05, "right steer turns the car right, %.3f" % car.rotation.y)
	car.free()


func test_handbrake_and_coasting_slow_the_car() -> void:
	var car := _car()
	car.speed = 10.0
	for i in 10:
		car.drive(0.0, 0.0, true, 0.05)
	check(car.speed < 8.0, "handbrake slows, %.1f" % car.speed)
	car.speed = 5.0
	car.drive(0.0, 0.0, false, 1.0)
	check(car.speed < 5.0 and car.speed > 0.0, "coasting loses speed gently, %.1f" % car.speed)
	car.free()


func test_a_wall_stops_the_car() -> void:
	var ground := _floor()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 4, 1)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0, 2, -12)
	tree.root.add_child(wall)
	var car := _car()
	await tree.physics_frame
	for i in 120:
		car.drive(1.0, 0.0, false, 1.0 / 60.0)
		await tree.physics_frame
	check(car.global_position.z > -11.0, "the car did not pass through the wall, z=%.2f" % car.global_position.z)
	car.global_position = Vector3(0, 0, -9.0)
	car.speed = 10.0
	for i in 4:
		car.drive(0.0, 0.0, false, 1.0 / 60.0)
		await tree.physics_frame
	check(car.speed < 5.0, "hitting the wall head-on costs most of the speed, %.1f" % car.speed)
	car.free()
	wall.free()
	ground.free()


func test_get_in_and_out_moves_the_player_with_the_car() -> void:
	var ground := _floor()
	var game_input := GameInputScript.new()
	game_input.register_actions()
	var player: CharacterBody3D = PlayerScript.new()
	player.input = game_input
	player.show_model = false
	tree.root.add_child(player)
	var layout := [{"kind": "taxi", "position": Vector3(10, 0, 0), "yaw": 0.0, "owned": true}]
	var driving: Node = DrivingScript.new()
	driving.configure(player, null, game_input)
	driving._layout = layout
	tree.root.add_child(driving)
	await tree.physics_frame

	player.global_position = Vector3(10, 0, 8)
	check(driving.prompt_info().is_empty(), "no prompt far from a car")
	player.global_position = Vector3(8.6, 0, 0)
	var info: Dictionary = driving.prompt_info()
	check(not info.is_empty() and info["verb"] == "Drive", "prompt invites you to drive when beside a car")
	check(driving.interact(), "interact gets into the car")
	check(driving.is_driving(), "now driving")
	check(player.collision_layer == 0, "the player no longer collides while driving")

	game_input.touch_move = Vector2(0.0, -1.0)
	var driven: CharacterBody3D = driving.car
	for i in 90:
		await tree.physics_frame
	check(driven.global_position.distance_to(Vector3(10, 0, 0)) > 2.0, "the car drove off")
	check(player.global_position.distance_to(driven.global_position) < 0.5, "the player rides with the car")

	game_input.touch_move = Vector2.ZERO
	driven.speed = 0.0
	check(driving.interact(), "interact gets out")
	check(not driving.is_driving(), "no longer driving")
	check(player.collision_layer == 1, "the player collides again")
	check(player.global_position.distance_to(driven.global_position) > 1.0, "stepped out beside the car, not inside it")
	var again: Dictionary = driving.prompt_info()
	check(not again.is_empty() and again["verb"] == "Drive", "the car left standing can be driven again")
	player.free()
	driving.free()
	game_input.free()
	ground.free()


func test_cannot_get_out_at_speed() -> void:
	var game_input := GameInputScript.new()
	game_input.register_actions()
	var player: CharacterBody3D = PlayerScript.new()
	player.input = game_input
	player.show_model = false
	tree.root.add_child(player)
	var driving: Node = DrivingScript.new()
	driving.configure(player, null, game_input)
	tree.root.add_child(driving)
	var car := _car()
	driving.get_in(car)
	car.speed = 12.0
	driving.interact()
	check(driving.is_driving(), "still in the car at 12 m/s")
	check(driving.prompt_info()["available"] == false, "the prompt says it is not available at speed")
	car.speed = 0.0
	driving.interact()
	check(not driving.is_driving(), "out once stopped")
	player.free()
	driving.free()
	car.free()
	game_input.free()


func test_hide_slot_switches_off_the_picture_and_box() -> void:
	var layout := VehiclesScript.layout()
	var root: Node3D = VehiclesScript.build(layout)
	var boxes: StaticBody3D = VehiclesScript.build_collision(layout)
	tree.root.add_child(root)
	tree.root.add_child(boxes)
	VehiclesScript.hide_slot(root, boxes, layout, 0)
	await tree.process_frame
	check((boxes.get_child(0) as CollisionShape3D).disabled, "the solid box of slot 0 is off")
	check(not (boxes.get_child(1) as CollisionShape3D).disabled, "other slots stay solid")
	# (The picture itself is a MultiMesh instance; the headless renderer cannot read it back, so a render checks that.)
	root.free()
	boxes.free()


func test_only_the_lawyers_own_car_can_be_driven() -> void:
	var layout := VehiclesScript.layout()
	var owned := 0
	for v in layout:
		if bool(v.get("owned", false)):
			owned += 1
	check(owned == 1, "exactly one car is the player's (%d)" % owned)
	var driving: Node = DrivingScript.new()
	var player := CharacterBody3D.new()
	tree.root.add_child(player)
	tree.root.add_child(driving)
	driving._layout = layout
	driving.configure(player, null, null)
	# Beside any other parked car: nothing to drive.
	for v in layout:
		if not bool(v.get("owned", false)):
			player.global_position = (v["position"] as Vector3) + Vector3(0, 0, 0.5)
			check(driving.nearest_target().is_empty(), "a stranger's %s cannot be taken" % v["kind"])
			break
	var own: Dictionary = VehiclesScript.OWN_CAR
	player.global_position = (own["position"] as Vector3) + Vector3(0, 0, 2.0)
	check(driving.nearest_target().has("slot"), "the car outside the office can be driven")
	check(String(driving.prompt_info().get("detail", "")).begins_with("Your "), "the prompt calls it yours")
	var office: Vector3 = Vector3(-40.0, 0.0, -53.0)
	check(absf((own["position"] as Vector3).x - office.x) < 12.0 and absf((own["position"] as Vector3).z - office.z) < 8.0, "it is parked right outside the law office")
	driving.free()
	player.free()


func test_the_drive_prompt_follows_the_player_and_goes_away() -> void:
	var manager: Node = load("res://scripts/cases/case_manager.gd").new()
	var driving: Node = DrivingScript.new()
	var player := CharacterBody3D.new()
	tree.root.add_child(player)
	tree.root.add_child(driving)
	driving.configure(player, null, null)
	driving._layout = VehiclesScript.layout()
	manager.vehicles = driving
	var own: Vector3 = VehiclesScript.OWN_CAR["position"]
	player.global_position = own + Vector3(0, 0, 1.6)
	check(not manager.prompt_info().is_empty(), "the prompt shows next to the car")
	player.global_position = own + Vector3(0, 0, 12.0)
	check(manager.prompt_info().is_empty(), "and is gone 12 m away")
	manager.free()
	driving.free()
	player.free()
