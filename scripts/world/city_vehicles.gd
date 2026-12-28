extends RefCounted
## Parked vehicles for the street: 1940 Ford V8, Volvo PV4, 1938 flatbed truck and the Checker taxi.
## They replace the city model's own boxy cars (which are cut out of the street mesh by the city).
## One MultiMesh per model, so the whole street of cars costs four draw calls.

const PropsScript := preload("res://scripts/world/city_props.gd")
const DIR := "res://assets/vehicles/"

## file, length in metres, solid footprint (width, height)
const MODELS := {
	"ford_v8": {"file": "ford_v8", "length": 4.7, "width": 1.9, "height": 1.6},
	"volvo_pv4": {"file": "volvo_pv4", "length": 4.3, "width": 1.8, "height": 1.8},
	"flatbed": {"file": "flatbed", "length": 5.8, "width": 2.1, "height": 2.0},
	"taxi": {"file": "taxi", "length": 5.0, "width": 2.0, "height": 1.7},
}
## Which model stands in each of the old car spots, in order.
const ORDER := ["ford_v8", "volvo_pv4", "taxi", "ford_v8", "flatbed", "volvo_pv4", "ford_v8", "taxi", "volvo_pv4", "ford_v8", "flatbed", "volvo_pv4", "ford_v8", "taxi"]

## The 14 parked-car spots of the city model: (x, z of the old car's lower body). The old car
## spans body_z - 1.5 .. body_z + 3.3 along the road and 2.8 m across, centred on x.
const OLD_CARS := [
	Vector2(-17.0, 21.6), Vector2(-17.0, 3.6), Vector2(-57.0, -25.4), Vector2(-57.0, -43.4), Vector2(-57.0, -61.4),
	Vector2(-97.0, -72.4), Vector2(-97.0, 41.6), Vector2(-97.0, 59.6), Vector2(103.0, -5.4), Vector2(103.0, 12.6),
	Vector2(23.0, 50.6), Vector2(23.0, 68.6), Vector2(63.0, -34.4), Vector2(63.0, -52.4),
]
const OLD_HALF_WIDTH := 1.4
const ColorBatchScript := preload("res://scripts/world/color_batch.gd")
const OLD_BEHIND := 2.4   ## the old cars' tail lights stand about 2.2 m behind the lower body
const OLD_AHEAD := 3.6
## The lawyer's own car, the only one that can be driven. It waits at the kerb right outside the law
## office (the office door is at (-40, -53) and the street runs along z = -60), facing east.
const OWN_CAR := {"kind": "ford_v8", "position": Vector3(-33.0, 0.0, -55.4), "yaw": PI / 2.0, "owned": true}
const CENTRE_OFFSET := 0.85   ## the old car's middle lies this far past its lower body


## True if a point (x, z) lies where one of the city model's own cars stands.
static func in_old_car(x: float, z: float) -> bool:
	for spot in OLD_CARS:
		if absf(x - spot.x) <= OLD_HALF_WIDTH and z >= spot.y - OLD_BEHIND and z <= spot.y + OLD_AHEAD:
			return true
	return false


## {"kind", "position", "yaw"} for each vehicle; only the lawyer's own car has "owned": true. They face -Z or +Z, alternating, like parked traffic.
static func layout() -> Array:
	var out: Array = []
	for i in OLD_CARS.size():
		var spot: Vector2 = OLD_CARS[i]
		var yaw := 0.0 if i % 3 != 1 else PI
		out.append({"kind": ORDER[i % ORDER.size()], "position": Vector3(spot.x, 0.0, spot.y + CENTRE_OFFSET), "yaw": yaw})
	out.append(OWN_CAR.duplicate())
	return out


static func build(vehicles: Array) -> Node3D:
	var root := Node3D.new()
	root.name = "ParkedVehicles"
	for kind in MODELS:
		var info: Dictionary = MODELS[kind]
		var mesh := PropsScript.merged_mesh(DIR + String(info["file"]) + ".glb", "width", float(info["length"]))
		var transforms: Array[Transform3D] = []
		for v in vehicles:
			if v["kind"] == kind:
				# The models' noses point +Z; yaw 0 therefore faces +Z here.
				transforms.append(Transform3D(Basis(Vector3.UP, v["yaw"]), v["position"]))
		if mesh == null or transforms.is_empty():
			continue
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = transforms.size()
		for i in transforms.size():
			multi.set_instance_transform(i, transforms[i])
		var node := MultiMeshInstance3D.new()
		node.name = String(kind).capitalize()
		node.multimesh = multi
		root.add_child(node)
	return root


static func build_collision(vehicles: Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "VehicleCollision"
	for v in vehicles:
		var info: Dictionary = MODELS[v["kind"]]
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(float(info["width"]), float(info["height"]), float(info["length"]))
		shape.shape = box
		shape.position = v["position"] + Vector3(0.0, float(info["height"]) / 2.0, 0.0)
		shape.rotation.y = v["yaw"]
		body.add_child(shape)
	return body


## Switches off parked vehicle `slot` (its picture and its solid box), because a drivable car replaces it.
static func hide_slot(root: Node3D, collision: StaticBody3D, vehicles: Array, slot: int) -> void:
	var kind: String = vehicles[slot]["kind"]
	var instance := 0
	for i in slot:
		if vehicles[i]["kind"] == kind:
			instance += 1
	var node := root.get_node_or_null(String(kind).capitalize()) as MultiMeshInstance3D
	if node != null and instance < node.multimesh.instance_count:
		node.multimesh.set_instance_transform(instance, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0.0, -50.0, 0.0)))
	if collision != null and slot < collision.get_child_count():
		(collision.get_child(slot) as CollisionShape3D).disabled = true


## Dim tail-light glow on every third parked car (not the lawyer's own), shown after dusk: a few cars
## look left with their lights on. One mesh, a few boxes each.
static func build_parked_lamps(vehicles: Array) -> MeshInstance3D:
	var batch := ColorBatchScript.new()
	for i in vehicles.size():
		var v: Dictionary = vehicles[i]
		if i % 3 != 0 or bool(v.get("owned", false)):
			continue
		var info: Dictionary = MODELS[v["kind"]]
		var basis := Basis(Vector3.UP, float(v["yaw"]))
		var half_width := float(info["width"]) / 2.0
		var half_length := float(info["length"]) / 2.0
		for side in [-1.0, 1.0]:
			var local := Vector3(side * half_width * 0.62, 0.78, -half_length + 0.06)
			batch.add_box((v["position"] as Vector3) + basis * local, Vector3(0.26, 0.14, 0.1), Color("#8f1d14"), basis)
	return batch.build_node("ParkedLamps", true)
