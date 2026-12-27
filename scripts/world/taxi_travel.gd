extends Node3D
## Reusable 1940s taxi placeholder. The player approaches, interacts, watches a short
## pull-away and fade, then arrives at the next Chapter One destination.

const DESTINATIONS := [
	{"id": "detention", "label": "County Detention Office", "scene": "scene03", "origin": Vector3(-400.0, 0.0, 1200.0)},
	{"id": "hotel", "label": "Argent Hotel", "scene": "scene04", "origin": Vector3(-400.0, 0.0, 800.0)},
	{"id": "corridor", "label": "Argent Hotel Service Corridor", "scene": "scene05", "origin": Vector3(-400.0, 0.0, 1600.0)},
	{"id": "courthouse", "label": "County Courthouse", "scene": "scene06", "origin": Vector3(0.0, 0.0, 105.0)},
]
const TaxiColor := Color("#c99a36")
const StoryDataScript := preload("res://scripts/story/story_data.gd")

var player: Node3D
var cases: Node
var input: Node
var layer: CanvasLayer
var enabled := false
var case_file_examined := false
var nearby := false
var busy := false
var route_index := 0
var _area: Area3D
var _fade: ColorRect
var _destination_label := ""
var _pending_scene := ""

func _ready() -> void:
	_build_taxi()
	enabled = "scene02" in StoryDataScript.seen_scenes()
	case_file_examined = StoryDataScript.case_file_examined()
	route_index = clampi(StoryDataScript.travel_stage(), 0, DESTINATIONS.size())
	if input != null:
		input.interact_requested.connect(_on_interact)
	if cases != null:
		cases.story_scene_finished.connect(_on_story_scene_finished)

func configure(world_player: Node3D, case_manager: Node, game_input: Node, ui_layer: CanvasLayer) -> void:
	player = world_player
	cases = case_manager
	input = game_input
	layer = ui_layer

const TAXI_MODEL := "res://assets/vehicles/taxi.glb"
const TAXI_LENGTH := 5.0  ## metres, the model is scaled to this length


## The real 1950s Checker taxi model; the box taxi below is only the fallback if it is missing.
func _build_taxi() -> void:
	var packed := load(TAXI_MODEL) as PackedScene if ResourceLoader.exists(TAXI_MODEL) else null
	if packed == null:
		_build_placeholder_taxi()
	else:
		var model := packed.instantiate() as Node3D
		var holder := Node3D.new()
		holder.name = "TaxiModel"
		holder.add_child(model)
		add_child(holder)
		# The model's nose points +Z; the taxi's nose points -Z (it pulls away toward -Z).
		holder.rotation.y = PI
		var box := _model_bounds(model)
		var factor := TAXI_LENGTH / maxf(maxf(box.size.x, box.size.z), 0.001)
		holder.scale = Vector3.ONE * factor
		var centre := box.get_center()
		model.position = Vector3(-centre.x, -box.position.y, -centre.z)
	_build_interaction_area()


static func _model_bounds(model: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var node := mi as MeshInstance3D
		if node.mesh == null:
			continue
		# Transform relative to the model root, not the world.
		var xf := Transform3D.IDENTITY
		var walk: Node = node
		while walk != null and walk != model.get_parent():
			if walk is Node3D:
				xf = (walk as Node3D).transform * xf
			walk = walk.get_parent()
		var box: AABB = xf * node.mesh.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


func _build_placeholder_taxi() -> void:
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(2.0, 0.72, 4.0)
	body.mesh = body_mesh
	body.position.y = 0.82
	body.material_override = _mat(TaxiColor)
	add_child(body)
	var hood := MeshInstance3D.new()
	var hood_mesh := BoxMesh.new()
	hood_mesh.size = Vector3(1.9, 0.42, 1.05)
	hood.mesh = hood_mesh
	hood.position = Vector3(0, 0.9, -1.35)
	hood.material_override = _mat(TaxiColor.lightened(0.08))
	add_child(hood)
	var cabin := MeshInstance3D.new()
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(1.68, 0.78, 1.9)
	cabin.mesh = cabin_mesh
	cabin.position = Vector3(0, 1.48, 0.15)
	cabin.material_override = _mat(Color("#26313a"))
	add_child(cabin)
	var roof := MeshInstance3D.new()
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(0.55, 0.18, 0.35)
	roof.mesh = roof_mesh
	roof.position = Vector3(0, 2.0, 0.1)
	roof.material_override = _mat(Color("#e8d9ae"))
	add_child(roof)
	for x in [-0.94, 0.94]:
		for z in [-1.25, 1.25]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.34
			wheel_mesh.bottom_radius = 0.34
			wheel_mesh.height = 0.18
			wheel_mesh.radial_segments = 12
			wheel.mesh = wheel_mesh
			wheel.position = Vector3(x, 0.38, z)
			wheel.rotation.z = PI / 2.0
			wheel.material_override = _mat(Color("#17191b"))
			add_child(wheel)


func _build_interaction_area() -> void:
	var area := Area3D.new()
	area.name = "TaxiInteractionArea"
	area.collision_layer = 0
	area.collision_mask = 1
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 4.2
	collision.shape = sphere
	collision.position.y = 1.0
	area.add_child(collision)
	add_child(area)
	_area = area
	area.body_entered.connect(_on_taxi_body_entered)
	area.body_exited.connect(_on_taxi_body_exited)

func _on_taxi_body_entered(body_node: Node) -> void:
	if body_node == player:
		nearby = true
		if cases != null: cases._update_hint()

func _on_taxi_body_exited(body_node: Node) -> void:
	if body_node == player:
		nearby = false
		if cases != null: cases._update_hint()

func _mat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	return material

func prompt_info() -> Dictionary:
	if not enabled or not case_file_examined or not nearby or busy or route_index >= DESTINATIONS.size():
		return {}
	return {"verb": "Enter taxi", "detail": "Travel to " + String(DESTINATIONS[route_index]["label"]), "available": true}

func _on_interact() -> void:
	if nearby and enabled and not busy:
		begin_trip()

func begin_trip() -> void:
	if busy or not nearby or route_index >= DESTINATIONS.size() or player == null:
		return
	busy = true
	_destination_label = String(DESTINATIONS[route_index]["label"])
	if input != null: input.locked = true
	if cases != null: cases.show_toast("Taxi to " + _destination_label)
	var tween := create_tween()
	tween.tween_property(self, "position", position + Vector3(0, 0, -2.2), 0.85)
	tween.tween_callback(_fade_out_and_arrive)

func _fade_out_and_arrive() -> void:
	if layer == null:
		_arrive()
		return
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.45)
	tween.tween_callback(_arrive)

func _arrive() -> void:
	var destination: Dictionary = DESTINATIONS[route_index]
	_pending_scene = String(destination["scene"])
	var origin: Vector3 = destination["origin"]
	if String(destination["id"]) != "courthouse":
		_ensure_destination_ground(origin, String(destination["id"]))
	player.global_position = origin + Vector3(0.0, 0.15, 5.0)
	player.rotation.y = PI
	if "yaw" in player: player.yaw = PI
	if player is CharacterBody3D: player.velocity = Vector3.ZERO
	global_position = origin + Vector3(3.8, 0.0, 5.0)
	nearby = true
	if destination["id"] == "courthouse":
		player.global_position = origin + Vector3(0.0, 0.15, -10.0)
		global_position = origin + Vector3(4.0, 0.0, -10.0)
	if cases != null:
		cases.inside_office = false
		cases.active_site = ""
		cases.active_hotspot = ""
		cases._set_interior(false)
		cases.restore_player_camera()
	if input != null: input.locked = false
	if _fade != null:
		var tween := create_tween()
		tween.tween_property(_fade, "color:a", 0.0, 0.55)
		tween.tween_callback(_finish_fade_and_start_scene)
	else:
		_start_destination_scene(_pending_scene)

func _finish_fade_and_start_scene() -> void:
	if is_instance_valid(_fade):
		_fade.queue_free()
	_fade = null
	_start_destination_scene(_pending_scene)


func _ensure_destination_ground(origin: Vector3, destination_id: String) -> void:
	var ground_name := "TravelGround_" + destination_id
	if get_parent() == null or get_parent().has_node(ground_name):
		return
	var body := StaticBody3D.new()
	body.name = ground_name
	body.position = origin + Vector3(0.0, -0.5, 0.0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(32.0, 1.0, 32.0)
	shape.shape = box
	body.add_child(shape)
	var pavement := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(32.0, 32.0)
	pavement.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#55534e")
	material.roughness = 1.0
	pavement.material_override = material
	pavement.position.y = 0.51
	body.add_child(pavement)
	get_parent().add_child(body)

func _start_destination_scene(scene_id: String) -> void:
	busy = false
	if cases != null:
		cases._update_hint()
		if scene_id == "scene06":
			cases.play_story(["scene06", "scene07", "scene08"])
		else:
			cases.play_scene(scene_id)

func _on_story_scene_finished(result: Dictionary) -> void:
	var scene_id := String(result.get("scene_id", ""))
	if scene_id == "scene02":
		enabled = true
	elif route_index < DESTINATIONS.size() and scene_id == String(DESTINATIONS[route_index]["scene"]):
		route_index += 1
		StoryDataScript.set_travel_stage(route_index)
		if route_index < DESTINATIONS.size():
			nearby = true
			if cases != null: cases._update_hint()
		elif cases != null:
			cases.show_toast("Hotel investigation complete. The courthouse is marked on your map.")
	elif scene_id == "scene08":
		enabled = false
		nearby = false
		StoryDataScript.set_travel_stage(DESTINATIONS.size())
