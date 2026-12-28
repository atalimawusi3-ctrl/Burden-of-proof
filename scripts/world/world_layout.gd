extends RefCounted
## The one place that says where the streets are and how the world is cut into chunks. The city markings,
## lamps, minimap, traffic and the chunk culler all read it, so the world can grow by editing this file.
##
## The grid: roads run along x = r and z = r for every r in ROADS, 12 m wide, 40 m apart. Blocks sit
## between them (centred on multiples of 40).
##
## Chunks: the world is cut into square cells CELL metres wide whose edges lie on roads, so a cell holds
## whole blocks. Big batches of geometry are split per cell, and only the cells near the player are drawn.

const ROADS := [-100.0, -60.0, -20.0, 20.0, 60.0, 100.0]
const ROAD_WIDTH := 12.0
const BLOCK_SPACING := 40.0

## The playable district's outer edge (x, z). Beyond it is the invisible wall.
const BOUNDS_MIN := Vector2(-122.0, -122.0)
const BOUNDS_MAX := Vector2(122.0, 162.0)

const CELL := 80.0          ## a chunk is two blocks wide
const CELL_ORIGIN := -60.0  ## cell 0 starts at this coordinate: -60, 20 and 100 are all road lines
const VIEW_RANGE := 220.0   ## a chunk whose nearest edge is further than this from the player is not drawn


## The chunk cell holding the world point (x, z).
static func cell_of(point: Vector2) -> Vector2i:
	return Vector2i(floori((point.x - CELL_ORIGIN) / CELL), floori((point.y - CELL_ORIGIN) / CELL))


## The cell's square on the ground, in world (x, z).
static func cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell) * CELL + Vector2(CELL_ORIGIN, CELL_ORIGIN), Vector2(CELL, CELL))


## How far the point is from the nearest edge of the cell (0 inside it).
static func distance_to_cell(point: Vector2, cell: Vector2i) -> float:
	var rect := cell_rect(cell)
	var nearest := Vector2(clampf(point.x, rect.position.x, rect.end.x), clampf(point.y, rect.position.y, rect.end.y))
	return point.distance_to(nearest)
