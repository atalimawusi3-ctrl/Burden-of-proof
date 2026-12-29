extends RefCounted
## Small street furniture for the pavements: hydrants, mailboxes, bins, benches, crates, barrels and
## newsstands. They are scattered deterministically along the pavement strip of every block and
## merged into ONE mesh, so the whole set costs a single draw call.

const WorldLayout := preload("res://scripts/world/world_layout.gd")
const ColorBatch := preload("res://scripts/world/color_batch.gd")

const BLOCK_CENTRES := [-80.0, -40.0, 0.0, 40.0, 80.0]
const STRIP_OFFSET := 12.6   ## distance from a block's centre to the middle of its pavement strip
const SLOTS := [-9.0, -4.5, 4.5, 9.0]
const FILL_CHANCE := 0.28
const KEEP_CLEAR_OF_LAMPS := 2.2
const KEEP_CLEAR_OF_SITES := 5.5
## Weighted by repetition: a kind listed twice turns up twice as often.
const KINDS := ["hydrant", "mailbox", "bin", "bin", "bench", "crates", "barrel", "newsstand", "box", "bag", "bollard", "bush"]

## Kinds drawn from the City Props pack. file, target size (the longest of "height" or "width"
## dimension named by `fit`), and how many metres it is scaled to.
const MODELS := {
	"hydrant": {"file": "hydrant", "fit": "height", "size": 0.85},
	"bin": {"file": "trash_can", "fit": "height", "size": 0.9},
	"bench": {"file": "bench", "fit": "width", "size": 1.8},
	"crates": {"file": "box_pile", "fit": "width", "size": 1.5},
	"box": {"file": "cardboard_box", "fit": "height", "size": 0.55},
	"bag": {"file": "trash_bag", "fit": "height", "size": 0.7},
	"bollard": {"file": "bollard", "fit": "height", "size": 0.95},
	"bush": {"file": "bush", "fit": "height", "size": 1.2},
	"manhole": {"file": "manhole", "fit": "width", "size": 0.95},
}
const MODEL_DIR := "res://assets/props/city/"
static var _mesh_cache := {}


## Where each prop stands: {"kind", "position" (Vector3), "yaw"}. Pure data, so tests can check it.
static func layout(lamps: Array, sites: Array, seed_value := 1940) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	for cx in BLOCK_CENTRES:
		for cz in BLOCK_CENTRES:
			for edge in 4:
				var normal := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][edge] as Vector2
				var along := Vector2(-normal.y, normal.x)
				for slot in SLOTS:
					# Always draw the dice, so the layout does not shift when something is kept clear.
					var roll := rng.randf()
					var kind: String = KINDS[rng.randi_range(0, KINDS.size() - 1)]
					if roll > FILL_CHANCE:
						continue
					var p: Vector2 = Vector2(cx, cz) + normal * STRIP_OFFSET + along * slot
					if _near(p, lamps, KEEP_CLEAR_OF_LAMPS) or _near(p, sites, KEEP_CLEAR_OF_SITES):
						continue
					out.append({"kind": kind, "position": Vector3(p.x, 0.0, p.y), "yaw": atan2(normal.x, normal.y)})
	# The south district's blocks come after the original ones, so the original layout does not move.
	for block in WorldLayout.south_blocks():
		var centre: Vector2 = block["center"]
		for edge in 4:
			var normal := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][edge] as Vector2
			var along := Vector2(-normal.y, normal.x)
			for slot in SLOTS:
				var roll := rng.randf()
				var kind: String = KINDS[rng.randi_range(0, KINDS.size() - 1)]
				if roll > FILL_CHANCE:
					continue
				var p: Vector2 = centre + normal * STRIP_OFFSET + along * slot
				if _near(p, lamps, KEEP_CLEAR_OF_LAMPS) or _near(p, sites, KEEP_CLEAR_OF_SITES):
					continue
				out.append({"kind": kind, "position": Vector3(p.x, 0.0, p.y), "yaw": atan2(normal.x, normal.y)})
	# Manhole covers sit in the roads (the roads run at block centre +/- 20).
	for road in [-60.0, -20.0, 20.0, 60.0]:
		for cross in BLOCK_CENTRES:
			out.append({"kind": "manhole", "position": Vector3(road + 2.5, 0.01, cross), "yaw": 0.0})
			out.append({"kind": "manhole", "position": Vector3(cross, 0.01, road - 2.5), "yaw": 0.0})
	return out


static func _near(p: Vector2, points: Array, distance: float) -> bool:
	for q in points:
		if p.distance_to(q) < distance:
			return true
	return false


static func build(props: Array) -> MeshInstance3D:
	var batch := ColorBatch.new()
	for prop in props:
		if not MODELS.has(prop["kind"]):
			_add(batch, prop["kind"], prop["position"], prop["yaw"])
	return batch.build_node("Props")


## The kinds that come from real models: one MultiMesh (one draw call) per kind.
static func build_models(props: Array) -> Node3D:
	var root := Node3D.new()
	root.name = "PropModels"
	for kind in MODELS:
		var mesh := model_mesh(kind)
		if mesh == null:
			continue
		# One batch per chunk cell, so props far from the player are not drawn.
		var groups := {}   # cell -> transforms
		for prop in props:
			if prop["kind"] == kind:
				var at: Vector3 = prop["position"]
				var cell := WorldLayout.cell_of(Vector2(at.x, at.z))
				if not groups.has(cell):
					groups[cell] = []
				groups[cell].append(Transform3D(Basis(Vector3.UP, prop["yaw"]), at))
		for cell in groups:
			var transforms: Array = groups[cell]
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = mesh
			multi.instance_count = transforms.size()
			for i in transforms.size():
				multi.set_instance_transform(i, transforms[i])
			var node := MultiMeshInstance3D.new()
			node.name = "%s_%d_%d" % [kind.capitalize(), cell.x, cell.y]
			node.multimesh = multi
			node.set_meta("cell", cell)
			root.add_child(node)
	return root


## Models whose colour clashes with the muted 1940s street are pulled toward this colour.
const TINTS := {"bush": Color("#4d5a3b")}
const TINT_AMOUNT := 0.7


## Re-colours every material of the mesh (on copies, so the loaded model file is not changed).
static func _tint(mesh: ArrayMesh, target: Color) -> void:
	for s in mesh.get_surface_count():
		var material := mesh.surface_get_material(s) as BaseMaterial3D
		if material == null:
			continue
		var copy := material.duplicate() as BaseMaterial3D
		copy.albedo_color = copy.albedo_color.lerp(target, TINT_AMOUNT)
		mesh.surface_set_material(s, copy)


## One merged mesh for the kind, scaled to its real-world size, standing on y = 0 and centred on x/z.
static func model_mesh(kind: String) -> ArrayMesh:
	if _mesh_cache.has(kind):
		return _mesh_cache[kind]
	var info: Dictionary = MODELS[kind]
	var out := merged_mesh(MODEL_DIR + info["file"] + ".glb", info["fit"], float(info["size"]))
	if out != null and TINTS.has(kind):
		_tint(out, TINTS[kind])
	_mesh_cache[kind] = out
	return out


## Loads a .glb and merges every mesh in it into one ArrayMesh (materials kept). `fit` is "height" or
## "width" (the longer horizontal side) and `size` the length in metres that side is scaled to.
## Meshes whose name starts with "Text" (floating labels baked into some downloads) are left out.
static func merged_mesh(path: String, fit: String, size: float) -> ArrayMesh:
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var root := scene.instantiate() as Node3D
	var parts: Array = []   # [mesh, transform relative to root]
	_collect(root, Transform3D.IDENTITY, parts)
	var bounds := AABB()
	var first := true
	for part in parts:
		var box: AABB = (part[1] as Transform3D) * (part[0] as Mesh).get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	var reference: float = bounds.size.y if fit == "height" else maxf(bounds.size.x, bounds.size.z)
	var scale_factor: float = size / maxf(reference, 0.0001)
	var shift := Vector3(-(bounds.position.x + bounds.size.x / 2.0), -bounds.position.y, -(bounds.position.z + bounds.size.z / 2.0))
	var out := ArrayMesh.new()
	for part in parts:
		var mesh: Mesh = part[0]
		var xf: Transform3D = part[1]
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i in verts.size():
				verts[i] = (xf * verts[i] + shift) * scale_factor
				if i < normals.size():
					normals[i] = (xf.basis * normals[i]).normalized()
			arrays[Mesh.ARRAY_VERTEX] = verts
			if normals.size() > 0:
				arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_TANGENT] = null
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s))
	root.free()
	return out


static func _collect(node: Node, xf: Transform3D, parts: Array) -> void:
	var here := xf
	if node is Node3D:
		here = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null and not String(node.name).begins_with("Text"):
		parts.append([(node as MeshInstance3D).mesh, here])
	for child in node.get_children():
		_collect(child, here, parts)


## The prop's local +Z points toward the street.
static func _add(b: ColorBatch, kind: String, origin: Vector3, yaw: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	match kind:
		"hydrant":
			_cyl(b, origin, turn, Vector3(0, 0.33, 0), 0.14, 0.17, 0.66, Color("#a83a2e"))
			_cyl(b, origin, turn, Vector3(0, 0.7, 0), 0.17, 0.17, 0.08, Color("#8c2e25"))
			_box(b, origin, turn, Vector3(0, 0.45, 0), Vector3(0.5, 0.1, 0.1), Color("#a83a2e"))
		"mailbox":
			_box(b, origin, turn, Vector3(0, 0.4, 0), Vector3(0.1, 0.8, 0.1), Color("#2a2a2e"))
			_box(b, origin, turn, Vector3(0, 1.0, 0), Vector3(0.5, 0.45, 0.4), Color("#2d4a78"))
			_cyl(b, origin, turn, Vector3(0, 1.22, 0), 0.2, 0.2, 0.4, Color("#2d4a78"), Basis(Vector3.BACK, PI / 2.0))
		"bin":
			_cyl(b, origin, turn, Vector3(0, 0.4, 0), 0.3, 0.26, 0.8, Color("#5d6166"))
			_cyl(b, origin, turn, Vector3(0, 0.83, 0), 0.32, 0.32, 0.06, Color("#44474b"))
		"bench":
			_box(b, origin, turn, Vector3(0, 0.45, 0), Vector3(1.6, 0.07, 0.5), Color("#6b4a2b"))
			_box(b, origin, turn, Vector3(0, 0.8, -0.22), Vector3(1.6, 0.4, 0.06), Color("#6b4a2b"))
			for side in [-0.7, 0.7]:
				_box(b, origin, turn, Vector3(side, 0.22, 0), Vector3(0.08, 0.44, 0.46), Color("#2a2a2e"))
		"crates":
			_box(b, origin, turn, Vector3(-0.2, 0.3, 0), Vector3(0.7, 0.6, 0.7), Color("#8a6a3e"))
			_box(b, origin, turn, Vector3(0.5, 0.25, 0.1), Vector3(0.55, 0.5, 0.55), Color("#76592f"))
			_box(b, origin, turn, Vector3(-0.1, 0.8, 0.0), Vector3(0.55, 0.4, 0.55), Color("#9b7a47"))
		"barrel":
			_cyl(b, origin, turn, Vector3(0, 0.45, 0), 0.32, 0.32, 0.9, Color("#5a3d27"))
			_cyl(b, origin, turn, Vector3(0, 0.3, 0), 0.34, 0.34, 0.07, Color("#2a2a2e"))
			_cyl(b, origin, turn, Vector3(0, 0.65, 0), 0.34, 0.34, 0.07, Color("#2a2a2e"))
		"newsstand":
			_box(b, origin, turn, Vector3(0, 0.55, 0), Vector3(1.5, 1.1, 0.9), Color("#4a5a3e"))
			_box(b, origin, turn, Vector3(0, 1.1, 0.35), Vector3(1.5, 0.9, 0.1), Color("#d8c9a0"))
			_box(b, origin, turn, Vector3(0, 1.95, 0.05), Vector3(1.8, 0.1, 1.2), Color("#7a2f27"))
			for pole in [-0.8, 0.8]:
				_box(b, origin, turn, Vector3(pole, 1.4, 0.5), Vector3(0.06, 1.1, 0.06), Color("#2a2a2e"))


static func _box(b: ColorBatch, origin: Vector3, turn: Basis, local: Vector3, size: Vector3, color: Color) -> void:
	b.add_box(origin + turn * local, size, color, turn)


static func _cyl(b: ColorBatch, origin: Vector3, turn: Basis, local: Vector3, top: float, bottom: float, height: float, color: Color, extra := Basis.IDENTITY) -> void:
	b.add_cylinder(origin + turn * local, top, bottom, height, color, 6, turn * extra)


## Footprint (width, height, depth) of the solid part of each kind, used for its collision box.
const SOLID_SIZE := {
	"hydrant": Vector3(0.4, 0.8, 0.4), "mailbox": Vector3(0.5, 1.4, 0.45), "bin": Vector3(0.6, 0.9, 0.6),
	"bench": Vector3(1.6, 0.9, 0.55), "crates": Vector3(1.4, 1.0, 0.8), "barrel": Vector3(0.7, 0.9, 0.7),
	"newsstand": Vector3(1.8, 2.0, 1.1), "box": Vector3(0.55, 0.55, 0.55), "bag": Vector3(0.6, 0.7, 0.6),
	"bollard": Vector3(0.4, 0.95, 0.4), "bush": Vector3(1.0, 1.2, 1.0),
}


## One static body with a box for every prop, so the player cannot walk through them.
static func build_collision(props: Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "PropsCollision"
	for prop in props:
		if not SOLID_SIZE.has(prop["kind"]):
			continue   # manhole covers are flat
		var size: Vector3 = SOLID_SIZE[prop["kind"]]
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		shape.position = prop["position"] + Vector3(0, size.y / 2.0, 0)
		shape.rotation.y = prop["yaw"]
		body.add_child(shape)
	return body
