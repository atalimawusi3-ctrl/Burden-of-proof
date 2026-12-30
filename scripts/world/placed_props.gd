extends RefCounted
## Hand-placed models the user generated (three.js, no licence needed): the hotel marquee and statue, the
## entrance lanterns, the Hall of Records clock, the harbor crane, boats and cargo, and the plaza furniture.
## `placements()` is pure data; `build()` turns it into one Node3D per chunk cell (meta "cell"), so the
## chunk culler can switch whole groups off. Imported GLBs keep their automatic LODs, which is why the
## scenes are instanced instead of merged. Embedded lights are dropped: a phone should not pay for them.

const WorldLayout := preload("res://scripts/world/world_layout.gd")

const DIR := "res://assets/props/"
const TOP := 0.15              ## pavement height
const WATER := -0.9
const QUAY_RAIL_Z := -241.4    ## the quay railing (south_district.gd: world edge + RAIL_INSET)
const BOLLARD_Z := -239.8
## The most triangles one chunk cell may hold from these models.
const CELL_TRIANGLE_BUDGET := 60000

## file: under assets/props/; part: keep only the child of that name (the east bundle holds four props);
## tris: the model's triangle count at scale 1 (a test checks it).
const MODELS := {
	"marquee": {"file": "east/argent_hotel_marquee", "tris": 4410},
	"statue": {"file": "east/argent_hotel_statue", "tris": 9840},
	"lanterns": {"file": "east/entrance_lanterns", "tris": 1924},
	"clock": {"file": "east/hall_of_records_clock", "tris": 5532},
	"bench": {"file": "east/east_district_bundle", "part": "Park_Bench", "tris": 5428},
	"planter": {"file": "east/east_district_bundle", "part": "Stepped_Planter", "tris": 5500},
	"newsstand": {"file": "east/east_district_bundle", "part": "Newspaper_Stand", "tris": 1186},
	"phone_booth": {"file": "east/east_district_bundle", "part": "Telephone_Booth", "tris": 1358},
	"crane": {"file": "harbor/dock_crane_hero", "tris": 1716},
	"fishing_boat": {"file": "harbor/fishing_boat", "tris": 780},
	"rowboat": {"file": "harbor/rowboat", "tris": 580},
	"lifebuoy": {"file": "harbor/lifebuoy", "tris": 1648},
	"rope": {"file": "harbor/rope_coil", "tris": 1744},
	"barrel": {"file": "harbor/wooden_barrel_single", "tris": 2080},
	"barrels": {"file": "harbor/wooden_barrels_stacked", "tris": 8320},
	"crate": {"file": "harbor/wooden_crate_single", "tris": 204},
	"crates": {"file": "harbor/wooden_crates_stacked", "tris": 1020},
	"pallet": {"file": "harbor/wooden_pallet", "tris": 108},
}

## Solid parts per model at scale 1, in the model's own frame: [centre, size].
const SOLIDS := {
	"lanterns": [[Vector3(-1.21, 0.5, 0), Vector3(0.5, 1.0, 0.5)], [Vector3(1.21, 0.5, 0), Vector3(0.5, 1.0, 0.5)]],
	"bench": [[Vector3(0, 0.45, 0), Vector3(2.1, 0.9, 0.7)]],
	"planter": [[Vector3(0, 0.6, 0), Vector3(1.4, 1.2, 1.4)]],
	"newsstand": [[Vector3(0, 1.1, 0), Vector3(2.1, 2.2, 1.1)]],
	"phone_booth": [[Vector3(0, 1.3, 0), Vector3(1.2, 2.6, 1.3)]],
	"crane": [[Vector3(0, 1.3, 0), Vector3(2.0, 2.6, 2.0)]],
	"barrel": [[Vector3(0, 0.44, 0), Vector3(0.66, 0.88, 0.66)]],
	"barrels": [[Vector3(0, 0.88, 0), Vector3(1.4, 1.76, 1.3)]],
	"crate": [[Vector3(0, 0.45, 0), Vector3(0.9, 0.9, 0.9)]],
	"crates": [[Vector3(0, 0.84, -0.2), Vector3(1.8, 1.68, 1.6)]],
}


## Where everything stands: {"model", "position" (Vector3), "yaw", "scale"}. Yaw 0 faces +Z (the model's front);
## yaw -PI/2 faces -X, PI faces -Z, PI/2 faces +X.
static func placements() -> Array:
	var out: Array = []
	# --- Argent Hotel (centre 120, 0; front toward -x, wall at x = 108.5) ---
	# The marquee hangs on the front wall beside the door; its backboard is 1.33 m behind the model's origin.
	out.append(_p("marquee", Vector3(108.5 - 1.33, 2.5, 8.2), -PI / 2.0))
	# --- Hall of Records (centre 120, 80; front toward -x): lanterns at the steps, the clock above the door ---
	out.append(_p("lanterns", Vector3(106.1, TOP, 80.0), -PI / 2.0, 1.7))
	out.append(_p("clock", Vector3(108.5 - 0.31 * 1.5, 6.6, 80.0), -PI / 2.0, 1.5))
	# --- County Detention Office (centre 160, -80; front toward +z, wall at z = -69) ---
	out.append(_p("lanterns", Vector3(160.0, TOP, -66.1), 0.0, 1.7))
	# --- Civic square: the statue crowns the fountain (basin top about y = 2.85) ---
	out.append(_p("statue", Vector3(160.0, 2.85, 0.0), 0.0, 0.75))
	# --- The plaza (122..242 x 106..162): seats, planters, a newsstand and a phone booth ---
	out.append(_p("bench", Vector3(164.0, TOP, 134.0), PI / 2.0))
	out.append(_p("bench", Vector3(200.0, TOP, 134.0), -PI / 2.0))
	out.append(_p("planter", Vector3(182.0, TOP, 120.0), 0.0))
	out.append(_p("planter", Vector3(182.0, TOP, 148.0), 0.0))
	out.append(_p("newsstand", Vector3(150.0, TOP, 108.5), PI))
	out.append(_p("phone_booth", Vector3(214.0, TOP, 108.5), PI, 0.9))
	# --- The quay: two cranes, three boats, cargo, lifebuoys and rope ---
	for x in [-45.0, 125.0]:
		out.append(_p("crane", Vector3(x, TOP, -234.5), PI, 1.2))
	out.append(_p("fishing_boat", Vector3(30.0, WATER - 0.1, -250.0), PI / 2.0))
	out.append(_p("fishing_boat", Vector3(160.0, WATER - 0.1, -253.0), -PI / 2.0 + 0.08))
	out.append(_p("rowboat", Vector3(-70.0, WATER - 0.1, -248.0), 0.25))
	out.append(_p("pallet", Vector3(-90.0, TOP, -230.0), 0.1))
	out.append(_p("crate", Vector3(-90.0, TOP + 0.13, -230.0), 0.3, 0.85))
	out.append(_p("barrels", Vector3(-62.0, TOP, -232.0), 0.5))
	out.append(_p("barrel", Vector3(-59.5, TOP, -229.2), 0.0))
	out.append(_p("crates", Vector3(-12.0, TOP, -229.0), 0.2))
	out.append(_p("barrel", Vector3(28.0, TOP, -231.0), 0.0))
	out.append(_p("barrel", Vector3(29.0, TOP, -230.0), 0.0))
	out.append(_p("barrel", Vector3(27.2, TOP, -229.9), 0.0))
	out.append(_p("pallet", Vector3(66.0, TOP, -230.0), -0.15))
	out.append(_p("crates", Vector3(66.0, TOP + 0.13, -230.0), -0.15, 0.8))
	out.append(_p("barrels", Vector3(100.0, TOP, -232.0), -0.4))
	out.append(_p("crates", Vector3(160.0, TOP, -230.0), 0.1))
	out.append(_p("crate", Vector3(162.4, TOP, -228.8), 0.5))
	out.append(_p("pallet", Vector3(196.0, TOP, -231.0), 0.0))
	out.append(_p("pallet", Vector3(197.4, TOP, -229.6), 0.4))
	# Lifebuoys hang on the railing posts (posts every 6 m from x = -120); the landward side is +z.
	for x in [-60.0, 0.0, 60.0, 150.0]:
		out.append(_p("lifebuoy", Vector3(x, TOP + 0.3, QUAY_RAIL_Z + 0.15), 0.0))
	# Rope coils at three of the mooring bollards (every 24 m from x = -110).
	for x in [-38.0, 82.0, 202.0]:
		out.append(_p("rope", Vector3(x + 1.0, TOP, BOLLARD_Z + 0.2), 0.0, 1.4))
	return out


static func _p(model: String, position: Vector3, yaw: float, scale := 1.0) -> Dictionary:
	return {"model": model, "position": position, "yaw": yaw, "scale": scale}


## The chunk cell a placement belongs to.
static func cell_of(placement: Dictionary) -> Vector2i:
	var p: Vector3 = placement["position"]
	return WorldLayout.cell_of(Vector2(p.x, p.z))


## One Node3D per cell, each with meta "cell", the models as children, and one StaticBody3D for the solid parts.
static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "PlacedProps"
	var groups := {}   # cell -> Node3D
	var bodies := {}   # cell -> StaticBody3D
	for placement: Dictionary in placements():
		var cell := cell_of(placement)
		if not groups.has(cell):
			var group := Node3D.new()
			group.name = "PlacedProps_%d_%d" % [cell.x, cell.y]
			group.set_meta("cell", cell)
			var body := StaticBody3D.new()
			body.name = "Collision"
			group.add_child(body)
			root.add_child(group)
			groups[cell] = group
			bodies[cell] = body
		var model: String = placement["model"]
		var scale_factor: float = placement["scale"]
		var at: Vector3 = placement["position"]
		var yaw: float = placement["yaw"]
		var node := instance(model)
		if node != null:
			node.position = at
			node.rotation.y = yaw
			node.scale = Vector3.ONE * scale_factor
			node.name = model.capitalize().replace(" ", "")
			(groups[cell] as Node3D).add_child(node)
		var turn := Basis(Vector3.UP, yaw)
		for solid: Array in SOLIDS.get(model, []):
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			(shape.shape as BoxShape3D).size = (solid[1] as Vector3) * scale_factor
			shape.transform = Transform3D(turn, at + turn * ((solid[0] as Vector3) * scale_factor))
			(bodies[cell] as StaticBody3D).add_child(shape)
	return root


## A fresh instance of the model with its lights removed. For a model that names a `part`, only that child
## of the bundle is kept, moved to the origin.
static func instance(model: String) -> Node3D:
	var info: Dictionary = MODELS[model]
	var scene := load(DIR + String(info["file"]) + ".glb") as PackedScene
	if scene == null:
		return null
	var root := scene.instantiate() as Node3D
	_strip_lights(root)
	if info.has("part"):
		var keep := root.find_child(String(info["part"]), true, false) as Node3D
		if keep == null:
			root.free()
			return null
		keep.get_parent().remove_child(keep)
		root.free()
		keep.transform = Transform3D.IDENTITY
		keep.owner = null
		return keep
	return root


static func _strip_lights(node: Node) -> void:
	for child in node.get_children():
		if child is Light3D:
			node.remove_child(child)
			child.free()
		else:
			_strip_lights(child)
