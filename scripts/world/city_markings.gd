extends RefCounted
## Ground detail for the 1940s look: concrete paving slabs over every block's pavement and
## zebra crosswalks across the roads at each junction. Both are flat overlays, so they cost
## almost nothing: one mesh each.

const WorldLayout := preload("res://scripts/world/world_layout.gd")
const ColorBatch := preload("res://scripts/world/color_batch.gd")
const TexturesScript := preload("res://scripts/world/city_textures.gd")

const BLOCK_CENTRES := [-80.0, -40.0, 0.0, 40.0, 80.0]
const ROADS_X := WorldLayout.ROADS_X
const ROADS_Z := WorldLayout.ROADS_Z
const BLOCK_HALF := 14.0          ## the pavement top spans the block's 28 m footprint
const PAVEMENT_TOP := 0.15
const ROAD_TOP := -0.1
const ROAD_HALF := 6.0
const STRIPE_START := 6.8         ## from the junction centre, just outside the crossing roads
const STRIPE_LENGTH := 3.0
const STRIPE_WIDTH := 0.55
const STRIPE_PITCH := 1.1
const LIMIT := 1.0           ## a crossing must lie this far inside the world bounds
const PAINT := Color("#cfc7b0")


## Concrete slabs on the pavement of every block (drawn just above the block's top face).
static func build_pavement(concrete: Texture2D) -> MeshInstance3D:
	var batch := ColorBatch.new()
	for cx in BLOCK_CENTRES:
		for cz in BLOCK_CENTRES:
			batch.add_quad(Vector3(cx, PAVEMENT_TOP + 0.012, cz), Vector3(0, 0, BLOCK_HALF), Vector3(BLOCK_HALF, 0, 0), Color.WHITE)
	var node := batch.build_node("PavementSlabs")
	var base := StandardMaterial3D.new()
	base.roughness = 1.0
	base.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = TexturesScript.apply(base, concrete, 3.0, Color(0.56, 0.52, 0.46))
	return node


## Zebra stripes across all four arms of every junction.
static func build_crosswalks() -> MeshInstance3D:
	var batch := ColorBatch.new()
	for rx in ROADS_X:
		for rz in ROADS_Z:
			for dir in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				var mid: Vector2 = Vector2(rx, rz) + dir * (STRIPE_START + STRIPE_LENGTH / 2.0)
				if mid.x < WorldLayout.BOUNDS_MIN.x + LIMIT or mid.x > WorldLayout.BOUNDS_MAX.x - LIMIT or mid.y < WorldLayout.BOUNDS_MIN.y + LIMIT or mid.y > WorldLayout.BOUNDS_MAX.y - LIMIT:
					continue
				var across := Vector2(-dir.y, dir.x)
				var offset := -4.95
				while offset <= 4.96:
					var c: Vector2 = mid + across * offset
					var half_along := Vector3(dir.x, 0, dir.y) * (STRIPE_LENGTH / 2.0)
					var half_across := Vector3(across.x, 0, across.y) * (STRIPE_WIDTH / 2.0)
					# half_right x half_up must point up, so pick the order that does.
					if half_across.cross(half_along).y > 0.0:
						batch.add_quad(Vector3(c.x, ROAD_TOP + 0.13, c.y), half_across, half_along, PAINT)
					else:
						batch.add_quad(Vector3(c.x, ROAD_TOP + 0.13, c.y), half_along, half_across, PAINT)
					offset += STRIPE_PITCH
	var node := batch.build_node("Crosswalks")
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 1.0
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = paint
	return node
