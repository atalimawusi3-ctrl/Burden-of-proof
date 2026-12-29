extends RefCounted
## Step 4 of the city expansion: fills one 28 m block with generated buildings in a district style.
## A block's pavement is 28 m square; the buildings stand on the inner 21 m, leaving the 3.5 m
## sidewalk all round (the same as the original district). Everything is deterministic: the same block
## and seed always give the same buildings.
##
##   tenement  four brick walk-ups, one per quarter of the block, 4 to 7 floors, a street door and a
##             shop window with an awning on the ground floor, roof clutter (stair housing, chimney, tank)
##   harbor    brick warehouses with roller doors: either two long ones (north and south halves) or
##             one big one, two floors tall

const Generator := preload("res://scripts/world/building_generator.gd")

const REACH := 10.5            ## the buildings' faces stand this far from the block's centre
const GAP := 0.4               ## the gap between the two buildings of a row
const PAVEMENT_TOP := 0.15


## What to build for a block, as specs for Generator.build (pure data, so tests can read it).
static func specs(center: Vector2, style: String, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	match style:
		"harbor":
			return _harbor(center, rng, seed_value)
		_:
			return _tenement(center, rng, seed_value)


## One of the style's brick tones, a little lighter or darker, so neighbours do not match.
static func _tint(rng: RandomNumberGenerator, style: String) -> Color:
	var tones: Array = Generator.STYLES[style]["tints"]
	var base: Color = tones[rng.randi_range(0, tones.size() - 1)]
	var shift := rng.randf_range(0.92, 1.08)
	return Color(base.r * shift, base.g * shift, base.b * shift)


static func _tenement(center: Vector2, rng: RandomNumberGenerator, seed_value: int) -> Array:
	var out: Array = []
	var size := REACH - GAP / 2.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var at := Vector2(center.x + sx * (REACH - size / 2.0), center.y + sz * (REACH - size / 2.0))
			# The entrance faces one of the two outer sides (the ones on a street).
			var front := Vector3(sx, 0, 0) if rng.randf() < 0.5 else Vector3(0, 0, sz)
			out.append({
				"name": "Tenement", "style": "tenement", "seed": rng.randi(), "center": Vector3(at.x, PAVEMENT_TOP, at.y),
				"front": front, "entrance": "door", "lite": true, "rooftop": rng.randf() < 0.8, "tint": _tint(rng, "tenement"),
				"tiers": [{"size": Vector2(size, size), "floors": rng.randi_range(4, 7), "floor_height": 3.2, "ground_height": 4.2}],
			})
	return out


static func _harbor(center: Vector2, rng: RandomNumberGenerator, seed_value: int) -> Array:
	var out: Array = []
	var floors := rng.randi_range(2, 3)
	if rng.randf() < 0.5:
		# Two long warehouses, one on the north half and one on the south half, doors on the street side.
		var depth := REACH - GAP / 2.0
		for sz in [-1.0, 1.0]:
			out.append({
				"name": "Warehouse", "style": "harbor", "seed": rng.randi(), "center": Vector3(center.x, PAVEMENT_TOP, center.y + sz * (REACH - depth / 2.0)),
				"front": Vector3(0, 0, sz), "entrance": "loading", "lite": true, "rooftop": rng.randf() < 0.5, "tint": _tint(rng, "harbor"),
				"tiers": [{"size": Vector2(2.0 * REACH, depth), "floors": floors, "floor_height": 4.0, "ground_height": 6.0}],
			})
	else:
		var front := Vector3(0, 0, 1) if rng.randf() < 0.5 else Vector3(1, 0, 0)
		out.append({
			"name": "Warehouse", "style": "harbor", "seed": rng.randi(), "center": Vector3(center.x, PAVEMENT_TOP, center.y),
			"front": front, "entrance": "loading", "lite": true, "rooftop": true, "tint": _tint(rng, "harbor"),
			"tiers": [{"size": Vector2(2.0 * REACH, 2.0 * REACH), "floors": floors, "floor_height": 4.0, "ground_height": 6.0}],
		})
	return out


## The buildings of one block under one node, named "Block_<x>_<z>_<style>".
static func build_block(center: Vector2, style: String, seed_value: int) -> Node3D:
	var root := Node3D.new()
	root.name = "SouthBlock_%d_%d" % [int(center.x), int(center.y)]
	root.set_meta("style", style)
	var triangles := 0
	for spec in specs(center, style, seed_value):
		var building := Generator.build(spec)
		# The building's position is absolute, but it lives under the block node at the origin.
		root.add_child(building)
		triangles += building.triangle_count
	root.set_meta("triangles", triangles)
	return root
