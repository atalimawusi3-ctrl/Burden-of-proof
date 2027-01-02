extends Node3D
## Loads the district model and adds what the model file does not carry:
## story site triggers, boundary walls and the lamp light pools.

signal site_entered(site_id: String)
signal site_exited(site_id: String)

const ColorBatch := preload("res://scripts/world/color_batch.gd")
const WorldLayout := preload("res://scripts/world/world_layout.gd")
const ChunksScript := preload("res://scripts/world/world_chunks.gd")
const FacadesScript := preload("res://scripts/world/city_facades.gd")
const VehiclesScript := preload("res://scripts/world/city_vehicles.gd")
const MarkingsScript := preload("res://scripts/world/city_markings.gd")
const SouthScript := preload("res://scripts/world/south_district.gd")
const PlacedPropsScript := preload("res://scripts/world/placed_props.gd")
const PropsScript := preload("res://scripts/world/city_props.gd")
const TexturesScript := preload("res://scripts/world/city_textures.gd")
const BUILDING_TINT_SEED := 1947
const CITY_PATH := "res://assets/city/city.glb"
## The walk-in courthouse that replaces the block model's one. It faces +z with its ground at y = -1.2,
## so it is turned to face the road and raised until its lawn lies on the ground.
const COURTHOUSE_PATH := "res://assets/city/courthouse_1940s.glb"
const COURTHOUSE_ORIGIN := Vector3(0.0, 1.22, 143.5)
const SITE_PREFIX := "SITE_"
const SITE_RADIUS := 4.0

## Display names for the story sites marked in the model.
const SITE_NAMES := {
	"Office": "Law Office",
	"Courthouse": "County Courthouse",
	"CrimeScene": "Crime Scene Alley",
	"SyndicateFront": "Harbor Import Co.",
	"WitnessHome": "Rooms to Let",
	"Diner": "All-Nite Diner",
	"Records": "City Clerk's Annex",
	"PawnShop": "Pawn and Loan",
	"Detention": "County Detention Office",
	"ArgentHotel": "Argent Hotel",
	"HallRecords": "Hall of Records",
}

## Sites whose marker in the model sits where nobody can stand (the middle of a building block).
## They are moved to the block's street face, like the other sites, so the player can reach them.
const SITE_MOVES := {"CrimeScene": Vector3(-40.0, 0.0, -13.0)}

## Playable area, slightly inside the model's ground so nobody walks off the edge.
const BOUNDS_MIN := WorldLayout.BOUNDS_MIN
const BOUNDS_MAX := WorldLayout.BOUNDS_MAX
const WALL_HEIGHT := 30.0

## The lamps follow the district layout: columns every 40 m, a lamp every 20 m along them.
const LAMP_COLUMNS := WorldLayout.ROADS_X
const LAMP_ROWS := [-200.0, -160.0, -120.0, -80.0, -60.0, -40.0, -20.0, 0.0, 20.0, 40.0, 60.0, 80.0]
const LAMP_OFFSET := 7.0
## The model also stands lamps on the middle of the cross streets. Those rows are removed.
const ROAD_LAMP_ROWS := [-60.0, -20.0, 20.0, 60.0]
const ROAD_LAMP_RADIUS := 1.5
const POOL_SIZE := 13.0
const POOL_HEIGHT := 0.19
const DAY_GLOW := 0.4  ## brightness of the lit windows in full daylight
const POOL_COLOR := Color(1.0, 0.78, 0.45, 0.55)

var sites := {}  ## site id -> world position on the ground

var _model: Node3D
var props: MeshInstance3D
## The shopfronts, in one mesh per chunk cell (children "Facades_<x>_<z>").
var facades: Node3D
## Switches chunks on and off by distance from the camera.
var chunks: Node
var shop_glow: MeshInstance3D
## The south district (tenements, harbor, quay and water), built from boxes.
var south: Node3D

## The user's hand-placed models (marquee, statue, crane, boats, cargo, plaza furniture), one group per chunk cell.
var placed_props: Node3D
var courthouse: Node3D
var _pool_material: StandardMaterial3D
var _pools: MultiMeshInstance3D
var _glow_materials: Array[BaseMaterial3D] = []
var _textures := {}


func _ready() -> void:
	if not ResourceLoader.exists(CITY_PATH):
		push_error("City model not found: " + CITY_PATH)
		return
	_model = (load(CITY_PATH) as PackedScene).instantiate()
	add_child(_model)
	_remove_old_courthouse()   # first, so no glass or collision is made from it
	_lighten_black_glass()
	_split_unlit_glass()
	_remove_old_cars()   # before the collision is built, so the old cars are not solid either
	_add_environment_collision()
	_fix_ground()
	_collect_sites()
	_remove_story_building_signs()
	_remove_road_lamps()
	_vary_building_colours()
	_texture_street()
	_add_props()
	_add_markings()
	_add_south_district()
	_add_placed_props()
	_add_courthouse()
	_add_vehicles()
	_add_facades()
	_collect_glow_materials()
	_add_boundary()
	_add_lamp_pools()
	_chunk_world()


## The district GLB is visual-only. Give its ground, roads and building masses static
## collision so the player cannot walk through buildings and the SpringArm can keep
## the camera outside solid geometry. Collision is generated only for the *_mass
## meshes; decorative detail/glow meshes stay non-solid.
func _add_environment_collision() -> void:
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		var mesh_name := String(mesh_node.name)
		var is_mass := mesh_name.ends_with("_mass")
		var is_building_detail := mesh_name.ends_with("_detail") and (mesh_name.begins_with("Block_") or mesh_name == "Courthouse_detail")
		if mesh_node.mesh == null or mesh_node.mesh.get_surface_count() == 0 or not (is_mass or is_building_detail):
			continue
		var body := StaticBody3D.new()
		body.name = "Collision_" + mesh_name
		body.transform = mesh_node.transform
		body.collision_layer = 1
		body.collision_mask = 0
		var collision := CollisionShape3D.new()
		collision.name = "CollisionShape3D"
		if is_building_detail:
			# The detail mesh describes the actual building shell footprint. A solid
			# box here closes gaps around the decorative door/window panels; the wider
			# mass mesh keeps its triangle collision so it does not block the pavement.
			var bounds: AABB = mesh_node.mesh.get_aabb()
			var solid := BoxShape3D.new()
			solid.size = Vector3(bounds.size.x * 0.98, bounds.size.y, bounds.size.z * 0.98)
			collision.position = bounds.get_center()
			collision.shape = solid
		else:
			var shape := mesh_node.mesh.create_trimesh_shape()
			if shape == null:
				push_warning("Could not create city collision for: " + String(mesh_node.name))
				body.free()
				continue
			collision.shape = shape
		body.add_child(collision)
		mesh_node.get_parent().add_child(body)


## The model's base slab is pure black, which shows through gaps in the street mesh
## (such as the spawn point). Give it a dark wet-asphalt colour instead.
func _fix_ground() -> void:
	var slab := _model.find_child("Ground_mass", true, false) as MeshInstance3D
	if slab == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#1b2331")
	mat.roughness = 1.0
	slab.material_override = mat


## Asphalt grain on the roads. The road surface is the ground slab (pavements get their own
## slabs in city_markings.gd); Street_mass only held the old car bodies.
func _texture_street() -> void:
	var slab := _model.find_child("Ground_mass", true, false) as MeshInstance3D
	if slab == null or not slab.material_override is BaseMaterial3D:
		return
	slab.material_override = TexturesScript.apply(slab.material_override, _textures["asphalt"], 5.0, (slab.material_override as BaseMaterial3D).albedo_color * 1.12)


func _collect_glow_materials() -> void:
	for node in _model.find_children("*_glow", "MeshInstance3D", true, false):
		var material := (node as MeshInstance3D).mesh.surface_get_material(0) as BaseMaterial3D
		if material != null and not _glow_materials.has(material):
			_glow_materials.append(material)


## 0 in daylight, 1 in the dark. Lamp pools fade in, and lit windows, lamp bulbs and car
## lights (the model's unshaded glow parts) fade from a faint daytime tint to full brightness.
func set_night_amount(amount: float) -> void:
	amount = clampf(amount, 0.0, 1.0)
	if _pools != null:
		_pools.visible = amount > 0.02
		_pool_material.albedo_color = Color(POOL_COLOR, POOL_COLOR.a * amount)
	var glow := lerpf(DAY_GLOW, 1.0, amount)
	if shop_glow != null and shop_glow.material_override is BaseMaterial3D:
		var shop := lerpf(0.55, 1.0, amount)
		(shop_glow.material_override as BaseMaterial3D).albedo_color = Color(shop, shop, shop * 1.05, 1.0)
	for material in _glow_materials:
		material.albedo_color = Color(glow, glow, glow, 1.0)
	if _daylight_glass_material != null:
		var pane := lerpf(1.0, 0.16, amount)
		_daylight_glass_material.albedo_color = Color(pane, pane, pane, 1.0)
	if _parked_lamps != null:
		_parked_lamps.visible = amount > 0.35
	if is_inside_tree():
		get_tree().call_group("night_lights", "set_night_amount", amount)   # the moving traffic


func get_site_position(site_id: String) -> Vector3:
	return sites.get(site_id, Vector3.ZERO)


func get_site_name(site_id: String) -> String:
	return SITE_NAMES.get(site_id, site_id)


func _collect_sites() -> void:
	for node in _model.find_children(SITE_PREFIX + "*", "Node3D", true, false):
		var site_id := String(node.name).trim_prefix(SITE_PREFIX)
		sites[site_id] = SITE_MOVES.get(site_id, (node as Node3D).global_position)
		_add_site_trigger(site_id, sites[site_id])
	# Sites of the districts built from boxes: they are not in the model.
	for site_id in WorldLayout.NEW_SITES:
		sites[site_id] = WorldLayout.NEW_SITES[site_id]
		_add_site_trigger(site_id, sites[site_id])


## The imported district model contains thin, elevated sign panels over the story-site
## buildings. Navigation is now handled by the minimap, so remove those panels while
## keeping the actual building meshes and ground-level shopfront details intact.
func _remove_story_building_signs() -> void:
	for mesh_name in [
		"Mesh", "Mesh2", "Mesh3", "Mesh4", "Mesh5", "Mesh6",
		"Mesh7", "Mesh8", "Mesh9", "Mesh10", "Mesh11", "Mesh12", "Mesh13"
	]:
		var sign_mesh := _model.find_child(mesh_name, true, false) as MeshInstance3D
		if sign_mesh != null:
			sign_mesh.queue_free()


func _add_site_trigger(site_id: String, position_on_ground: Vector3) -> void:
	var area := Area3D.new()
	area.name = "Site" + site_id
	area.position = position_on_ground + Vector3(0.0, 1.0, 0.0)
	area.collision_layer = 0
	area.collision_mask = 1
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = SITE_RADIUS
	shape.shape = sphere
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(_on_site_body_entered.bind(site_id))
	area.body_exited.connect(_on_site_body_exited.bind(site_id))


func _on_site_body_entered(body: Node, site_id: String) -> void:
	if body.is_in_group("player"):
		site_entered.emit(site_id)


func _on_site_body_exited(body: Node, site_id: String) -> void:
	if body.is_in_group("player"):
		site_exited.emit(site_id)


## Invisible walls around the district.
func _add_boundary() -> void:
	var size := BOUNDS_MAX - BOUNDS_MIN
	var center := (BOUNDS_MAX + BOUNDS_MIN) / 2.0
	var thickness := 2.0
	var walls := {
		"West": [Vector3(BOUNDS_MIN.x - thickness / 2.0, WALL_HEIGHT / 2.0, center.y), Vector3(thickness, WALL_HEIGHT, size.y + 2.0 * thickness)],
		"East": [Vector3(BOUNDS_MAX.x + thickness / 2.0, WALL_HEIGHT / 2.0, center.y), Vector3(thickness, WALL_HEIGHT, size.y + 2.0 * thickness)],
		"South": [Vector3(center.x, WALL_HEIGHT / 2.0, BOUNDS_MIN.y - thickness / 2.0), Vector3(size.x + 2.0 * thickness, WALL_HEIGHT, thickness)],
		"North": [Vector3(center.x, WALL_HEIGHT / 2.0, BOUNDS_MAX.y + thickness / 2.0), Vector3(size.x + 2.0 * thickness, WALL_HEIGHT, thickness)],
	}
	for wall_name in walls:
		var body := StaticBody3D.new()
		body.name = "Boundary" + wall_name
		body.position = walls[wall_name][0]
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = walls[wall_name][1]
		shape.shape = box
		body.add_child(shape)
		add_child(body)


## Street lamps that stand on the pavement (x, z). Lamps in the middle of a cross street are left out.
static func lamp_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for column in LAMP_COLUMNS:
		var lamp_x: float = column + (LAMP_OFFSET if column < 100.0 else -LAMP_OFFSET)
		for row in LAMP_ROWS:
			if not ROAD_LAMP_ROWS.has(row):
				out.append(Vector2(lamp_x, row))
	return out


## Every block gets its own slight tint (the colour multiplies the baked vertex colours), so the
## blocks stop reading as the same building repeated. Draw calls do not change: each block already
## has its own meshes. The blocks that hold a story site keep their original look.
func _vary_building_colours() -> void:
	_textures = {"brick": TexturesScript.brick(), "asphalt": TexturesScript.asphalt(), "concrete": TexturesScript.concrete()}
	var rng := RandomNumberGenerator.new()
	rng.seed = BUILDING_TINT_SEED
	for node in _model.find_children("Block_*", "MeshInstance3D", true, false):
		var mesh_name := String(node.name)
		if not (mesh_name.ends_with("_mass") or mesh_name.ends_with("_detail")):
			continue
		var base := mesh_name.rsplit("_", true, 1)[0]
		# The same tint for a block's mass and detail meshes: derive it from the block name.
		rng.seed = BUILDING_TINT_SEED + hash(base)
		var tint := Color.from_hsv(rng.randf_range(0.0, 1.0), rng.randf_range(0.0, 0.18), rng.randf_range(0.78, 1.12))
		# Brighter than 1 because the brick texture darkens what it multiplies.
		tint = Color(tint.r * 1.22, tint.g * 1.22, tint.b * 1.22, 1.0)
		if _block_holds_a_site(node):
			tint = Color(1.22, 1.22, 1.22)   # story blocks keep their painted colours
		var source := (node as MeshInstance3D).mesh.surface_get_material(0)
		if source is BaseMaterial3D:
			(node as MeshInstance3D).material_override = TexturesScript.apply(source, _textures["brick"], 2.4, tint)


func _block_holds_a_site(node: MeshInstance3D) -> bool:
	var box: AABB = (node.global_transform * node.get_aabb()).grow(1.0)
	for id in sites:
		var p: Vector3 = sites[id]
		if box.has_point(Vector3(p.x, box.position.y + 0.5, p.z)):
			return true
	return false


## Shop fronts, doors, signs, awnings and fire escapes over the plain ground floors.
func _add_facades() -> void:
	var blocks: Array = []
	for node in _model.find_children("Block_*_mass", "MeshInstance3D", true, false):
		var parts := String(node.name).split("_")
		var centre := Vector2(float(parts[1]) * 40.0, float(parts[2]) * 40.0)
		var heights := {}
		var vertices: PackedVector3Array = (node as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v in vertices:
			var key := "%d,%d" % [1 if v.x > centre.x else -1, 1 if v.z > centre.y else -1]
			heights[key] = maxf(float(heights.get(key, 0.0)), v.y)
		blocks.append({"centre": centre, "heights": heights})
	var site_points: Array = []
	for id in sites:
		site_points.append(Vector2(sites[id].x, sites[id].z))
	var built: Dictionary = FacadesScript.build(blocks, site_points)
	shop_glow = built["glow"]
	facades = Node3D.new()
	facades.name = "Facades"
	var lit: MeshInstance3D = built["lit"]
	var pieces := ChunksScript.split_mesh(lit.mesh)
	for cell in pieces:
		var piece := MeshInstance3D.new()
		piece.name = "Facades_%d_%d" % [cell.x, cell.y]
		piece.mesh = pieces[cell]
		piece.material_override = lit.material_override
		piece.set_meta("cell", cell)
		facades.add_child(piece)
	lit.free()
	add_child(facades)
	add_child(shop_glow)


## Every big batch of geometry is registered with the chunk culler under the cell it stands in: the model's
## blocks and courthouse, the shopfronts, the parked cars and the street props.
func _chunk_world() -> void:
	chunks = ChunksScript.new()
	chunks.name = "Chunks"
	add_child(chunks)
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		if String(node.name).begins_with("Block_") or String(node.name).begins_with("Courthouse_"):
			var box: AABB = (node as MeshInstance3D).get_aabb()
			var middle: Vector3 = ((node as MeshInstance3D).global_transform if node.is_inside_tree() else (node as MeshInstance3D).transform) * box.get_center()
			chunks.register(WorldLayout.cell_of(Vector2(middle.x, middle.z)), node)
	chunks.adopt(facades)
	if south != null:
		chunks.adopt(south)
	if placed_props != null:
		chunks.adopt(placed_props)
	chunks.adopt(_vehicle_pictures)
	if courthouse != null:
		chunks.register(WorldLayout.cell_of(Vector2(COURTHOUSE_ORIGIN.x, COURTHOUSE_ORIGIN.z)), courthouse)
	for child in get_children():
		if child.name == "PropModels":
			chunks.adopt(child)


func _add_south_district() -> void:
	south = SouthScript.build(_textures)
	add_child(south)


func _add_placed_props() -> void:
	placed_props = PlacedPropsScript.build()
	add_child(placed_props)


func _remove_old_courthouse() -> void:
	for node in _model.find_children("Courthouse_*", "MeshInstance3D", true, false):
		node.get_parent().remove_child(node)
		node.free()


func _add_courthouse() -> void:
	courthouse = (load(COURTHOUSE_PATH) as PackedScene).instantiate()
	courthouse.name = "Courthouse1940s"
	courthouse.position = COURTHOUSE_ORIGIN
	courthouse.rotation.y = PI
	add_child(courthouse)
	# The lawn is 70 m deep and would cross the road and the map edge: squeeze it to fit between them.
	var lawn := courthouse.find_child("exterior_grass", true, false) as Node3D
	if lawn != null:
		lawn.scale.z = 0.8
		lawn.position.z = 6.3


func _add_markings() -> void:
	add_child(MarkingsScript.build_pavement(_textures["concrete"]))
	add_child(MarkingsScript.build_crosswalks())


func _add_props() -> void:
	var site_points: Array = []
	for id in sites:
		site_points.append(Vector2(sites[id].x, sites[id].z))
	var layout: Array = PropsScript.layout(lamp_positions(), site_points)
	props = PropsScript.build(layout)
	add_child(props)
	add_child(PropsScript.build_models(layout))
	add_child(PropsScript.build_collision(layout))


## Takes the lamp posts and lamp heads that stand in the middle of a cross street out of the street
## meshes (only their triangles are dropped, so nothing else changes).
func _remove_road_lamps() -> void:
	var spots: Array[Vector2] = []
	for column in LAMP_COLUMNS:
		var lamp_x: float = column + (LAMP_OFFSET if column < 100.0 else -LAMP_OFFSET)
		for row in ROAD_LAMP_ROWS:
			spots.append(Vector2(lamp_x, row))
	for mesh_name in ["Street_detail", "Street_glow"]:
		var node := _model.find_child(mesh_name, true, false) as MeshInstance3D
		if node != null and node.mesh != null:
			node.mesh = _without_triangles_near(node.mesh, node.global_transform, spots)


## The model's own boxy parked cars come out of the street mesh; real vehicle models replace them.
func _remove_old_cars() -> void:
	for mesh_name in ["Street_detail", "Street_glow", "Street_mass"]:   # the dark car bodies are in Street_mass
		var node := _model.find_child(mesh_name, true, false) as MeshInstance3D
		if node != null and node.mesh != null:
			node.mesh = _without_triangles(node.mesh, node.global_transform, _is_old_car_triangle)


## The city model paints shop glass pure black. In daylight glass reflects the sky, so those vertices
## become a blue-grey that is a little darker toward the floor (the room behind), which also reads as depth.
const SHOP_GLASS_TOP := Color("#7a95a3")
const SHOP_GLASS_BOTTOM := Color("#3f5560")


func _lighten_black_glass() -> void:
	var node := _model.find_child("Street_detail", true, false) as MeshInstance3D
	if node == null or node.mesh == null:
		return
	var source := node.mesh
	var out := ArrayMesh.new()
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var colors = arrays[Mesh.ARRAY_COLOR]
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if colors != null and colors.size() == verts.size():
			var fixed: PackedColorArray = colors
			var world := node.global_transform
			for i in verts.size():
				var y := (world * verts[i]).y
				if fixed[i].get_luminance() < 0.004 and y > 0.3:
					fixed[i] = SHOP_GLASS_BOTTOM.lerp(SHOP_GLASS_TOP, clampf((y - 0.5) / 2.5, 0.0, 1.0))
			arrays[Mesh.ARRAY_COLOR] = fixed
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, source.surface_get_material(s))
	node.mesh = out


## The model's lit windows live in the "*_glow" meshes, and its unlit ones are painted near-black there, which
## those meshes dim even further by day. Those panes move into a mesh of their own: sky-coloured by day,
## dark at night (set_night_amount).
var _daylight_glass: MeshInstance3D
var _daylight_glass_material: StandardMaterial3D


func _split_unlit_glass() -> void:
	var batch := ColorBatch.new()
	for node in _model.find_children("*_glow", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var to_world := mi.global_transform
		var out := ArrayMesh.new()
		for surface in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var colors = arrays[Mesh.ARRAY_COLOR]
			var index = arrays[Mesh.ARRAY_INDEX]
			if colors == null or colors.size() != verts.size() or index == null:
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				out.surface_set_material(out.get_surface_count() - 1, mi.mesh.surface_get_material(surface))
				continue
			var kept := PackedInt32Array()
			for t in index.size() / 3:
				var tri := [index[t * 3], index[t * 3 + 1], index[t * 3 + 2]]
				var dark := true
				for i in tri:
					var c: Color = colors[i]
					dark = dark and c.get_luminance() < 0.02 and c.b >= c.r
				if dark:
					var w: Array = []
					for i in tri:
						w.append(to_world * verts[i])
					batch.add_triangle(w[0], w[1], w[2], SHOP_GLASS_BOTTOM.lerp(SHOP_GLASS_TOP, clampf((((w[0] as Vector3).y + (w[1] as Vector3).y + (w[2] as Vector3).y) / 3.0 - 0.5) / 2.5, 0.0, 1.0)))
				else:
					kept.append_array(PackedInt32Array(tri))
			arrays[Mesh.ARRAY_INDEX] = kept
			if kept.size() > 0:
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				out.surface_set_material(out.get_surface_count() - 1, mi.mesh.surface_get_material(surface))
		mi.mesh = out
	if batch.is_empty():
		return
	_daylight_glass = batch.build_node("WindowGlass", true)
	_daylight_glass_material = ColorBatch.glow_material().duplicate()
	_daylight_glass.material_override = _daylight_glass_material
	add_child(_daylight_glass)


func _is_old_car_triangle(a: Vector3, b: Vector3, c: Vector3) -> bool:
	var top := maxf(a.y, maxf(b.y, c.y))
	if top < 0.1 or top > 2.2:
		return false   # flat road markings stay; so do taller things such as buildings
	return VehiclesScript.in_old_car((a.x + b.x + c.x) / 3.0, (a.z + b.z + c.z) / 3.0)


## The parked vehicles' layout ({"kind", "position", "yaw"} each); the driving system turns them into cars.
var vehicle_layout: Array = []
var _vehicle_pictures: Node3D
var _vehicle_boxes: StaticBody3D


var _parked_lamps: MeshInstance3D


func _add_vehicles() -> void:
	vehicle_layout = VehiclesScript.layout()
	_vehicle_pictures = VehiclesScript.build(vehicle_layout)
	_vehicle_boxes = VehiclesScript.build_collision(vehicle_layout)
	add_child(_vehicle_pictures)
	add_child(_vehicle_boxes)
	_parked_lamps = VehiclesScript.build_parked_lamps(vehicle_layout)
	_parked_lamps.visible = false   # on after dusk (set_night_amount)
	add_child(_parked_lamps)


## A parked vehicle becomes a drivable car: its picture and solid box go away.
func hide_parked_vehicle(slot: int) -> void:
	VehiclesScript.hide_slot(_vehicle_pictures, _vehicle_boxes, vehicle_layout, slot)


func _without_triangles_near(source: Mesh, to_world: Transform3D, spots: Array[Vector2]) -> ArrayMesh:
	return _without_triangles(source, to_world, func(a: Vector3, b: Vector3, c: Vector3) -> bool: return _is_road_lamp_triangle(a, b, c, spots))


## A copy of the mesh without the triangles (in world space) for which `drop` returns true.
func _without_triangles(source: Mesh, to_world: Transform3D, drop: Callable) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays: Array = source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var old_index = arrays[Mesh.ARRAY_INDEX]
		var triangle_count: int = (old_index.size() if old_index != null else vertices.size()) / 3
		var kept := PackedInt32Array()
		for t in triangle_count:
			var i0: int = old_index[t * 3] if old_index != null else t * 3
			var i1: int = old_index[t * 3 + 1] if old_index != null else t * 3 + 1
			var i2: int = old_index[t * 3 + 2] if old_index != null else t * 3 + 2
			if not drop.call(to_world * vertices[i0], to_world * vertices[i1], to_world * vertices[i2]):
				kept.append(i0)
				kept.append(i1)
				kept.append(i2)
		if kept.is_empty():
			continue   # every triangle of this surface was dropped
		arrays[Mesh.ARRAY_INDEX] = kept
		result.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays)
		result.surface_set_material(result.get_surface_count() - 1, source.surface_get_material(surface))
	return result


func _is_road_lamp_triangle(a: Vector3, b: Vector3, c: Vector3, spots: Array[Vector2]) -> bool:
	if maxf(a.y, maxf(b.y, c.y)) < 0.3:
		return false   # flat road markings lie on the ground
	var centre := Vector2((a.x + b.x + c.x) / 3.0, (a.z + b.z + c.z) / 3.0)
	for spot in spots:
		if centre.distance_to(spot) < ROAD_LAMP_RADIUS:
			return true
	return false


## Soft glowing pools of light on the street under each lamp. One draw call for all of them.
func _add_lamp_pools() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.albedo_color = Color(POOL_COLOR, 0.0)
	material.albedo_texture = texture
	_pool_material = material

	var plane := PlaneMesh.new()
	plane.size = Vector2(POOL_SIZE, POOL_SIZE)
	plane.material = material

	var positions: Array[Vector3] = []
	for lamp in lamp_positions():
		positions.append(Vector3(lamp.x, POOL_HEIGHT, lamp.y))

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = plane
	multimesh.instance_count = positions.size()
	for i in positions.size():
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, positions[i]))

	var pools := MultiMeshInstance3D.new()
	pools.name = "LampPools"
	pools.multimesh = multimesh
	pools.visible = false  # off until it gets dark (set_night_amount)
	_pools = pools
	add_child(pools)
