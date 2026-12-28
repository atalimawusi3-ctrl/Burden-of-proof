extends Node
## Draws only the chunks of the world near the camera. Big batches of geometry (facades, parked cars, street
## props, the model's blocks) are split per chunk cell (see WorldLayout); this node switches each chunk on
## while its nearest edge is within `view_range` of the camera, and off beyond it. A far chunk costs nothing:
## it is not drawn and not sent to the GPU. Colliders are left alone (they are cheap).
##
## Chunk nodes announce their cell with meta "cell" (a Vector2i); `adopt` registers a parent's children.

const WorldLayout := preload("res://scripts/world/world_layout.gd")

const REFRESH_DISTANCE := 4.0   ## the camera must move this far before the chunks are re-checked
const POLL_SECONDS := 0.2

var focus: Node3D               ## what the chunks are measured from; empty means the current 3D camera
var view_range := WorldLayout.VIEW_RANGE
var enabled := true

var _chunks: Dictionary = {}    ## Vector2i -> Array of nodes
var _last := Vector2(1.0e9, 1.0e9)
var _poll := 0.0


func register(cell: Vector2i, node: Node3D) -> void:
	if not _chunks.has(cell):
		_chunks[cell] = []
	(_chunks[cell] as Array).append(node)


## Registers every child of `parent` that carries a "cell" meta.
func adopt(parent: Node) -> void:
	for child in parent.get_children():
		if child is Node3D and child.has_meta("cell"):
			register(child.get_meta("cell"), child)


func cells() -> Array:
	return _chunks.keys()


func chunk_nodes(cell: Vector2i) -> Array:
	return _chunks.get(cell, [])


func is_cell_visible(cell: Vector2i) -> bool:
	for node in chunk_nodes(cell):
		return (node as Node3D).visible
	return false


func _process(delta: float) -> void:
	if not enabled:
		return
	_poll += delta
	if _poll < POLL_SECONDS:
		return
	_poll = 0.0
	update()


## Switches each chunk on or off for the camera's (or focus') position. Skipped when it has barely moved.
func update(force := false) -> void:
	var at := _position()
	if is_nan(at.x):
		return
	if not force and at.distance_to(_last) < REFRESH_DISTANCE:
		return
	_last = at
	for cell in _chunks:
		var show := WorldLayout.distance_to_cell(at, cell) <= view_range
		for node in _chunks[cell]:
			if is_instance_valid(node) and (node as Node3D).visible != show:
				(node as Node3D).visible = show


func show_all() -> void:
	_last = Vector2(1.0e9, 1.0e9)
	for cell in _chunks:
		for node in _chunks[cell]:
			if is_instance_valid(node):
				(node as Node3D).visible = true


func _position() -> Vector2:
	var node: Node3D = focus
	if node == null and is_inside_tree():
		node = get_viewport().get_camera_3d()
	if node == null or not node.is_inside_tree():
		return Vector2(NAN, NAN)
	return Vector2(node.global_position.x, node.global_position.z)


## Cuts a mesh into one mesh per chunk cell: each triangle goes to the cell holding its middle (measured
## through `to_world`). Vertices stay in the mesh's own space, so each piece is placed where the original
## was. Surface materials are kept. Returns {cell: ArrayMesh}.
static func split_mesh(source: Mesh, to_world := Transform3D.IDENTITY) -> Dictionary:
	var pieces := {}   # cell -> {surface index -> builder}
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals = arrays[Mesh.ARRAY_NORMAL]
		var colors = arrays[Mesh.ARRAY_COLOR]
		var uvs = arrays[Mesh.ARRAY_TEX_UV]
		var index = arrays[Mesh.ARRAY_INDEX]
		var triangles: int = (index.size() if index != null and index.size() > 0 else verts.size()) / 3
		for t in triangles:
			var ids: Array[int] = []
			for k in 3:
				ids.append(index[t * 3 + k] if index != null and index.size() > 0 else t * 3 + k)
			var middle := (to_world * verts[ids[0]] + to_world * verts[ids[1]] + to_world * verts[ids[2]]) / 3.0
			var cell := WorldLayout.cell_of(Vector2(middle.x, middle.z))
			if not pieces.has(cell):
				pieces[cell] = {}
			if not (pieces[cell] as Dictionary).has(s):
				pieces[cell][s] = {"verts": [], "normals": [], "colors": [], "uvs": [], "index": [], "remap": {}}
			var b: Dictionary = pieces[cell][s]
			for id in ids:
				var mapped = (b["remap"] as Dictionary).get(id)
				if mapped == null:
					mapped = (b["verts"] as Array).size()
					(b["remap"] as Dictionary)[id] = mapped
					(b["verts"] as Array).append(verts[id])
					if normals != null and normals.size() == verts.size():
						(b["normals"] as Array).append(normals[id])
					if colors != null and colors.size() == verts.size():
						(b["colors"] as Array).append(colors[id])
					if uvs != null and uvs.size() == verts.size():
						(b["uvs"] as Array).append(uvs[id])
				(b["index"] as Array).append(mapped)
	var out := {}
	for cell in pieces:
		var mesh := ArrayMesh.new()
		for s in (pieces[cell] as Dictionary).keys():
			var b: Dictionary = pieces[cell][s]
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			var count: int = (b["verts"] as Array).size()
			arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(b["verts"])
			if (b["normals"] as Array).size() == count:
				arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(b["normals"])
			if (b["colors"] as Array).size() == count:
				arrays[Mesh.ARRAY_COLOR] = PackedColorArray(b["colors"])
			if (b["uvs"] as Array).size() == count:
				arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(b["uvs"])
			arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(b["index"])
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, source.surface_get_material(s))
		out[cell] = mesh
	return out
