extends RefCounted
## Collects boxes, cylinders and spheres, each with its own vertex colour, and turns them into
## ONE mesh. A whole room built this way costs one draw call, which matters on low-end phones.
## Faces use flat normals for boxes and smooth normals around cylinders and spheres.

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()

## Boxes are wound so that they show their INSIDE faces: right for rooms (the law office, the court)
## that you stand in, wrong for a building you walk around. Set this on a batch that builds solid
## outside objects and its boxes show their outer faces instead. (Godot draws clockwise faces.)
var outward_boxes := false

static var _material: StandardMaterial3D
static var _glow_material: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.roughness = 0.9
	return _material


## Lit windows, lamp shades and the like: vertex colours, but unaffected by light.
static func glow_material() -> StandardMaterial3D:
	if _glow_material == null:
		_glow_material = StandardMaterial3D.new()
		_glow_material.vertex_color_use_as_albedo = true
		_glow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _glow_material


func is_empty() -> bool:
	return _vertices.is_empty()


func triangle_count() -> int:
	return _indices.size() / 3


## A flat one-sided panel. half_right and half_up are the vectors from the centre to the middle of
## its right and top edges; the panel faces along half_right x half_up.
func add_quad(center: Vector3, half_right: Vector3, half_up: Vector3, color: Color) -> void:
	var normal := half_right.cross(half_up).normalized()
	var base := _vertices.size()
	for corner in [-half_right - half_up, half_right - half_up, half_right + half_up, -half_right + half_up]:
		_vertices.append(center + corner)
		_normals.append(normal)
		_colors.append(color)
	_indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


## One flat triangle, wound so it faces the same way as the corners are given counter-clockwise.
func add_triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var base := _vertices.size()
	for corner in [a, b, c]:
		_vertices.append(corner)
		_normals.append(normal)
		_colors.append(color)
	_indices.append_array([base, base + 1, base + 2])


## A box. `basis` turns it around its own centre (for example Basis(Vector3.UP, yaw)).
func add_box(center: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY) -> void:
	var h := size / 2.0
	var faces := [
		[Vector3(0, 0, 1), Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)],
		[Vector3(0, 0, -1), Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z)],
		[Vector3(1, 0, 0), Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z)],
		[Vector3(-1, 0, 0), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z)],
		[Vector3(0, 1, 0), Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z)],
		[Vector3(0, -1, 0), Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z)],
	]
	var mirrored := (basis.determinant() < 0.0) != outward_boxes   # a mirror image turns the winding inside out
	for face in faces:
		var normal: Vector3 = basis * face[0]
		var base := _vertices.size()
		for i in range(1, 5):
			_vertices.append(center + basis * face[i])
			_normals.append(normal)
			_colors.append(color)
		if mirrored:
			_indices.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
		else:
			_indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


## A cylinder (or cone, or tapered column) standing along its local Y axis.
func add_cylinder(center: Vector3, radius_top: float, radius_bottom: float, height: float, color: Color, sides := 10, basis := Basis.IDENTITY) -> void:
	var half := height / 2.0
	var side_start := _vertices.size()
	for i in range(sides + 1):
		var a := TAU * float(i) / float(sides)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var slope := (radius_bottom - radius_top) / maxf(height, 0.0001)
		var normal: Vector3 = basis * Vector3(dir.x, slope, dir.z).normalized()
		_vertices.append(center + basis * (dir * radius_bottom + Vector3(0, -half, 0)))
		_vertices.append(center + basis * (dir * radius_top + Vector3(0, half, 0)))
		_normals.append(normal)
		_normals.append(normal)
		_colors.append(color)
		_colors.append(color)
	for i in range(sides):
		var b := side_start + i * 2
		_indices.append_array([b, b + 2, b + 1, b + 1, b + 2, b + 3])
	for cap in [[1.0, radius_top], [-1.0, radius_bottom]]:
		if cap[1] <= 0.001:
			continue
		var normal: Vector3 = basis * Vector3(0, cap[0], 0)
		var centre_index := _vertices.size()
		_vertices.append(center + basis * Vector3(0, half * cap[0], 0))
		_normals.append(normal)
		_colors.append(color)
		for i in range(sides + 1):
			var a := TAU * float(i) / float(sides)
			_vertices.append(center + basis * Vector3(cos(a) * cap[1], half * cap[0], sin(a) * cap[1]))
			_normals.append(normal)
			_colors.append(color)
		for i in range(sides):
			if cap[0] > 0.0:
				_indices.append_array([centre_index, centre_index + 2 + i, centre_index + 1 + i])
			else:
				_indices.append_array([centre_index, centre_index + 1 + i, centre_index + 2 + i])


## A low-poly ball, slightly stretched with `scale` if you want a head rather than a sphere.
func add_sphere(center: Vector3, radius: float, color: Color, segments := 8, rings := 5, scale := Vector3.ONE) -> void:
	var start := _vertices.size()
	for r in range(rings + 1):
		var v := PI * float(r) / float(rings)
		for s in range(segments + 1):
			var u := TAU * float(s) / float(segments)
			var n := Vector3(sin(v) * cos(u), cos(v), sin(v) * sin(u))
			_vertices.append(center + n * radius * scale)
			_normals.append((n / scale).normalized())
			_colors.append(color)
	for r in range(rings):
		for s in range(segments):
			var a := start + r * (segments + 1) + s
			var b := a + segments + 1
			_indices.append_array([a, a + 1, b, a + 1, b + 1, b])


func build() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if _vertices.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The mesh as a node, using the shared vertex-colour material (or the glowing one).
func build_node(node_name: String, glowing := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = build()
	node.material_override = glow_material() if glowing else material()
	return node
