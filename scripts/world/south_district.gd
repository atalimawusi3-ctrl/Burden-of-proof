extends RefCounted
## The south district: three rows of blocks south of the original district (two of tenements, then the
## harbor), their roads, a quay and the water beyond. The roads come from WorldLayout; the crosswalks
## are drawn by city_markings.gd for every junction in the grid, so this file adds only what is new:
## the asphalt, the pavements, lane paint, the quay edge, the water and the buildings of each block.

const WorldLayout := preload("res://scripts/world/world_layout.gd")
const ColorBatch := preload("res://scripts/world/color_batch.gd")
const TexturesScript := preload("res://scripts/world/city_textures.gd")
const BlockGenerator := preload("res://scripts/world/block_generator.gd")

const ROAD_SURFACE := 0.0       ## the drawn road, the same as the original streets
const ROAD_COLLISION_TOP := -0.1
const PAVEMENT_TOP := 0.15
const NORTH_EDGE := -122.0      ## the south district starts where the original ground ends
const WATER_LEVEL := -0.9
const WATER_REACH := 260.0      ## how far the water runs past the quay
const RAIL_INSET := 0.6        ## the railing stands this far inside the world edge
const DASH := 2.6
const DASH_GAP := 3.4
const LINE_PAINT := Color("#c9a63a")
const ROAD_TINT := Color(0.31, 0.33, 0.37)


## The whole district as one node ("SouthDistrict"). Its children: Ground, Pavements, Paint, Quay, Water,
## Collision and one "SouthBlock_<x>_<z>" per block (each carrying the meta "cell" for the chunk culler).
static func build(textures: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	root.name = "SouthDistrict"
	var blocks := WorldLayout.south_blocks()
	root.add_child(_ground(textures))
	root.add_child(_pavements(blocks, textures))
	root.add_child(_paint())
	root.add_child(_quay(textures))
	root.add_child(_water())
	root.add_child(_collision(blocks))
	for i in blocks.size():
		var block: Dictionary = blocks[i]
		var center: Vector2 = block["center"]
		var node := BlockGenerator.build_block(center, String(block["style"]), 1947 + i * 31)
		node.set_meta("cell", WorldLayout.cell_of(center))
		root.add_child(node)
	return root


static func blocks_in(root: Node) -> Array:
	var out: Array = []
	for child in root.get_children():
		if String(child.name).begins_with("SouthBlock_"):
			out.append(child)
	return out


static func _ground(textures: Dictionary) -> MeshInstance3D:
	var batch := ColorBatch.new()
	batch.outward_boxes = true
	var south := WorldLayout.BOUNDS_MIN.y
	var x0 := WorldLayout.BOUNDS_MIN.x
	var x1 := WorldLayout.BOUNDS_MAX.x
	var depth := NORTH_EDGE - south
	batch.add_quad(Vector3((x0 + x1) / 2.0, ROAD_SURFACE, (NORTH_EDGE + south) / 2.0), Vector3((x1 - x0) / 2.0, 0, 0), Vector3(0, 0, -depth / 2.0), Color.WHITE)
	var node := batch.build_node("Ground")
	var base := StandardMaterial3D.new()
	base.roughness = 1.0
	base.cull_mode = BaseMaterial3D.CULL_DISABLED
	var asphalt: Texture2D = textures["asphalt"] if textures.has("asphalt") else TexturesScript.asphalt()
	# The original streets are lighter than their ground slab's colour (the street mesh lies over it),
	# so this tint is matched by eye to what the player sees there.
	node.material_override = TexturesScript.apply(base, asphalt, 5.0, ROAD_TINT)
	return node


static func _pavements(blocks: Array, textures: Dictionary) -> MeshInstance3D:
	var batch := ColorBatch.new()
	batch.outward_boxes = true
	var half := WorldLayout.BLOCK_SIZE / 2.0
	for block in blocks:
		var c: Vector2 = block["center"]
		batch.add_box(Vector3(c.x, (ROAD_COLLISION_TOP + PAVEMENT_TOP) / 2.0, c.y), Vector3(2.0 * half, PAVEMENT_TOP - ROAD_COLLISION_TOP, 2.0 * half), Color.WHITE)
	var node := batch.build_node("Pavements")
	var base := StandardMaterial3D.new()
	base.roughness = 1.0
	var concrete: Texture2D = textures["concrete"] if textures.has("concrete") else TexturesScript.concrete()
	node.material_override = TexturesScript.apply(base, concrete, 3.0, Color(0.56, 0.52, 0.46))
	return node


## Dashed yellow lane lines down the middle of every new road stretch, outside the junctions.
static func _paint() -> MeshInstance3D:
	var batch := ColorBatch.new()
	batch.outward_boxes = true
	var y := ROAD_SURFACE + 0.03
	var south := WorldLayout.BOUNDS_MIN.y
	# North-south roads, through the new rows: from the last original junction (z = -100) to the south road.
	for x in WorldLayout.ROADS_X:
		_dashes(batch, Vector2(x, -100.0), Vector2(x, -220.0), y)
	# East-west roads in the new rows.
	var columns: Array = WorldLayout.ROADS_X
	for z in WorldLayout.ROADS_Z:
		if z >= -100.0:
			continue
		for i in columns.size() - 1:
			_dashes(batch, Vector2(columns[i], z), Vector2(columns[i + 1], z), y)
	var node := batch.build_node("Paint")
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 1.0
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = paint
	return node


## Dashes along the line from a to b, keeping clear of the crossing roads at both ends.
static func _dashes(batch: ColorBatch, a: Vector2, b: Vector2, y: float) -> void:
	var along := (b - a).normalized()
	var length := a.distance_to(b)
	var across := Vector2(-along.y, along.x)
	var start := 7.0
	while start + DASH <= length - 7.0:
		var mid := a + along * (start + DASH / 2.0)
		var half_along := Vector3(along.x, 0, along.y) * (DASH / 2.0)
		var half_across := Vector3(across.x, 0, across.y) * 0.12
		if half_across.cross(half_along).y > 0.0:
			batch.add_quad(Vector3(mid.x, y, mid.y), half_across, half_along, LINE_PAINT)
		else:
			batch.add_quad(Vector3(mid.x, y, mid.y), half_along, half_across, LINE_PAINT)
		start += DASH + DASH_GAP


## The quay: pavement from the harbor road to the edge, a kerb and a railing with posts.
static func _quay(textures: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Quay"
	var x0 := WorldLayout.BOUNDS_MIN.x
	var x1 := WorldLayout.BOUNDS_MAX.x
	var z_edge := WorldLayout.BOUNDS_MIN.y
	var z_start := WorldLayout.QUAY_EDGE
	var deck := ColorBatch.new()
	deck.outward_boxes = true
	deck.add_box(Vector3((x0 + x1) / 2.0, (ROAD_COLLISION_TOP + PAVEMENT_TOP) / 2.0, (z_start + z_edge) / 2.0), Vector3(x1 - x0, PAVEMENT_TOP - ROAD_COLLISION_TOP, z_start - z_edge), Color.WHITE)
	var deck_node := deck.build_node("Deck")
	var base := StandardMaterial3D.new()
	base.roughness = 1.0
	var planks: Texture2D = textures["concrete"] if textures.has("concrete") else TexturesScript.concrete()
	deck_node.material_override = TexturesScript.apply(base, planks, 3.0, Color(0.42, 0.38, 0.33))
	root.add_child(deck_node)
	var rail := ColorBatch.new()
	rail.outward_boxes = true
	var iron := Color("#2b2e30")
	var z_rail := z_edge + RAIL_INSET
	rail.add_box(Vector3((x0 + x1) / 2.0, PAVEMENT_TOP + 0.95, z_rail), Vector3(x1 - x0, 0.08, 0.08), iron)
	rail.add_box(Vector3((x0 + x1) / 2.0, PAVEMENT_TOP + 0.5, z_rail), Vector3(x1 - x0, 0.06, 0.06), iron)
	var x := x0 + 2.0
	while x < x1:
		rail.add_box(Vector3(x, PAVEMENT_TOP + 0.5, z_rail), Vector3(0.12, 1.0, 0.12), iron)
		x += 6.0
	# Mooring bollards along the edge.
	x = x0 + 12.0
	while x < x1:
		rail.add_cylinder(Vector3(x, PAVEMENT_TOP + 0.3, z_edge + 2.2), 0.2, 0.28, 0.6, Color("#3a3d3f"), 8)
		x += 24.0
	root.add_child(rail.build_node("Railing"))
	return root


static func _water() -> MeshInstance3D:
	var batch := ColorBatch.new()
	batch.outward_boxes = true
	var z_edge := WorldLayout.BOUNDS_MIN.y
	var wide := 400.0
	batch.add_quad(Vector3(0, WATER_LEVEL, z_edge - WATER_REACH / 2.0), Vector3(wide, 0, 0), Vector3(0, 0, -WATER_REACH / 2.0), Color.WHITE)
	var node := batch.build_node("Water")
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#1f3c47")
	material.roughness = 0.18
	material.metallic = 0.25
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = material
	return node


## Solid ground under the new roads, the pavements and the quay (the original ground has its own).
static func _collision(blocks: Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = 1
	body.collision_mask = 0
	var x0 := WorldLayout.BOUNDS_MIN.x
	var x1 := WorldLayout.BOUNDS_MAX.x
	var south := WorldLayout.BOUNDS_MIN.y
	var ground := CollisionShape3D.new()
	ground.name = "Ground"
	ground.shape = BoxShape3D.new()
	(ground.shape as BoxShape3D).size = Vector3(x1 - x0, 2.0, NORTH_EDGE - south)
	ground.position = Vector3((x0 + x1) / 2.0, ROAD_COLLISION_TOP - 1.0, (NORTH_EDGE + south) / 2.0)
	body.add_child(ground)
	var half := WorldLayout.BLOCK_SIZE / 2.0
	for block in blocks:
		var c: Vector2 = block["center"]
		var slab := CollisionShape3D.new()
		slab.name = "Pavement"
		slab.shape = BoxShape3D.new()
		(slab.shape as BoxShape3D).size = Vector3(2.0 * half, PAVEMENT_TOP - ROAD_COLLISION_TOP, 2.0 * half)
		slab.position = Vector3(c.x, (ROAD_COLLISION_TOP + PAVEMENT_TOP) / 2.0, c.y)
		body.add_child(slab)
	var quay := CollisionShape3D.new()
	quay.name = "Quay"
	quay.shape = BoxShape3D.new()
	(quay.shape as BoxShape3D).size = Vector3(x1 - x0, PAVEMENT_TOP - ROAD_COLLISION_TOP, WorldLayout.QUAY_EDGE - south)
	quay.position = Vector3((x0 + x1) / 2.0, (ROAD_COLLISION_TOP + PAVEMENT_TOP) / 2.0, (WorldLayout.QUAY_EDGE + south) / 2.0)
	body.add_child(quay)
	# The railing is solid: without this the player walked past it to the invisible wall at the edge.
	var railing := CollisionShape3D.new()
	railing.name = "Railing"
	railing.shape = BoxShape3D.new()
	(railing.shape as BoxShape3D).size = Vector3(x1 - x0, 1.4, 0.3)
	railing.position = Vector3((x0 + x1) / 2.0, PAVEMENT_TOP + 0.7, south + RAIL_INSET)
	body.add_child(railing)
	return body
