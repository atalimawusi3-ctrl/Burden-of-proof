extends SceneTree
## One-off tool: slims a downloaded model for phones and writes it as a .glb into the project.
##   godot --headless --path . --script res://tools/prep_model.gd -- <source .gltf/.glb> <target res:// .glb> <max triangles> <max texture px> [keep node name]
## Each mesh is reduced with Godot's mesh simplifier until the whole model is under the triangle
## budget, textures are shrunk, and (optionally) only one named top-level variant is kept.
## Skeletons and skin weights are kept, so rigged models stay rigged.


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 4:
		print("usage: -- <source> <target> <max tris> <max tex px> [keep node]")
		quit(1)
		return
	var source: String = args[0]
	var target: String = args[1]
	var budget := int(args[2])
	var tex_px := int(args[3])
	var keep: String = args[4] if args.size() > 4 else ""

	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(source, state) != OK:
		print("LOAD FAIL ", source)
		quit(1)
		return
	var scene: Node = doc.generate_scene(state)
	root.add_child(scene)
	await process_frame

	if keep != "":
		_keep_only(scene, keep)
	var meshes: Array = []
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		if (node as MeshInstance3D).mesh != null:
			meshes.append(node)
	var before := 0
	var imps := {}
	var lod_tris := {}
	for mi in meshes:
		var arrays: Array = mi.mesh.surface_get_arrays(0)
		before += arrays[Mesh.ARRAY_INDEX].size() / 3
		var imp := ImporterMesh.new()
		imp.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mi.mesh.surface_get_material(0), "s")
		imp.generate_lods(25.0, 25.0, [])
		imps[mi] = imp
		lod_tris[mi] = _level_sizes(imp)
	# Pick one detail level for all meshes, the highest that fits the budget.
	var level := 0
	while level < 8:
		var total := 0
		for mi in meshes:
			var sizes: Array = lod_tris[mi]
			total += sizes[mini(level, sizes.size() - 1)]
		if total <= budget:
			break
		level += 1
	var after := 0
	for mi in meshes:
		var arrays: Array = mi.mesh.surface_get_arrays(0)
		var imp: ImporterMesh = imps[mi]
		var sizes: Array = lod_tris[mi]
		var use := mini(level, sizes.size() - 1)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if use == 0 else imp.get_surface_lod_indices(0, use - 1)
		after += indices.size() / 3
		var slim := _compact(arrays, indices)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, slim)
		var mat := (mi as MeshInstance3D).mesh.surface_get_material(0)
		if mat is BaseMaterial3D:
			mat = _shrink_material(mat, tex_px)
		mesh.surface_set_material(0, mat)
		(mi as MeshInstance3D).mesh = mesh
	print("triangles ", before, " -> ", after, " (level ", level, ")")
	_merge_skinned(scene)

	var out_state := GLTFState.new()
	var out_doc := GLTFDocument.new()
	var err := out_doc.append_from_scene(scene, out_state)
	if err == OK:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(target).get_base_dir())
		err = out_doc.write_to_filesystem(out_state, ProjectSettings.globalize_path(target))
	print("export ", target, " result ", err)
	quit(0 if err == OK else 1)


## Number of triangles at each simplified level (level 0 here is the first reduction).
func _level_sizes(imp: ImporterMesh) -> Array:
	var sizes := [imp.get_surface_arrays(0)[Mesh.ARRAY_INDEX].size() / 3]
	for i in imp.get_surface_lod_count(0):
		sizes.append(imp.get_surface_lod_indices(0, i).size() / 3)
	return sizes


func _keep_only(scene: Node, keep: String) -> void:
	var target := scene.find_child(keep, true, false)
	if target == null:
		print("keep node not found: ", keep)
		return
	# Remove the other variants that sit beside it (same parent), keeping everything else.
	var parent := target.get_parent()
	for sibling in parent.get_children():
		if sibling != target and sibling.get_child_count() > 0:
			parent.remove_child(sibling)
			sibling.free()


var _material_cache := {}
var _texture_cache := {}


func _shrink_material(mat: BaseMaterial3D, px: int) -> BaseMaterial3D:
	# Meshes that share a material keep sharing one shrunk copy, so textures are stored once.
	if _material_cache.has(mat):
		return _material_cache[mat]
	var out: BaseMaterial3D = mat.duplicate()
	_material_cache[mat] = out
	out.albedo_texture = _shrink(mat.albedo_texture, px)
	if mat.normal_enabled:
		out.normal_texture = _shrink(mat.normal_texture, px)
	# Specular and roughness maps are dropped to save memory; the game uses flat roughness.
	out.metallic_texture = null
	out.roughness_texture = null
	out.roughness = 0.9
	out.metallic = 0.0
	return out


func _shrink(tex: Texture2D, px: int) -> Texture2D:
	if tex == null:
		return null
	if _texture_cache.has(tex):
		return _texture_cache[tex]
	var img := tex.get_image()
	if img == null:
		return tex
	if img.is_compressed():
		img.decompress()
	var longest := maxi(img.get_width(), img.get_height())
	if longest > px:
		var scale := float(px) / float(longest)
		img.resize(maxi(1, int(img.get_width() * scale)), maxi(1, int(img.get_height() * scale)), Image.INTERPOLATE_LANCZOS)
	var shrunk := ImageTexture.create_from_image(img)
	_texture_cache[tex] = shrunk
	return shrunk


## Keeps only the vertices the chosen triangles use and renumbers the indices.
func _compact(arrays: Array, indices: PackedInt32Array) -> Array:
	var vertex_count: int = arrays[Mesh.ARRAY_VERTEX].size()
	var remap := {}
	var used := PackedInt32Array()
	var new_indices := PackedInt32Array()
	new_indices.resize(indices.size())
	for i in indices.size():
		var old: int = indices[i]
		if not remap.has(old):
			remap[old] = used.size()
			used.append(old)
		new_indices[i] = remap[old]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR,
			Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		var source = arrays[slot]
		if source == null or source.size() == 0:
			continue
		var stride: int = source.size() / vertex_count
		var dest = source.duplicate()
		dest.resize(used.size() * stride)
		for n in used.size():
			for k in stride:
				dest[n * stride + k] = source[used[n] * stride + k]
		out[slot] = dest
	out[Mesh.ARRAY_INDEX] = new_indices
	return out


## Joins the skinned meshes of a rig into one mesh with a surface per material, so a character costs
## one node and as many draw calls as it has materials. Only meshes with the same skeleton and skin are joined.
func _merge_skinned(scene: Node) -> void:
	var groups := {}
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.skin == null or mi.skeleton == NodePath("") or mi.mesh == null:
			continue
		var key := str(mi.get_parent().get_path()) + "|" + str(mi.skeleton)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(mi)
	for key in groups:
		var list: Array = groups[key]
		if list.size() < 2:
			continue
		var by_material := {}
		var order: Array = []
		for mi: MeshInstance3D in list:
			for surface in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(surface)
				if not by_material.has(mat):
					by_material[mat] = []
					order.append(mat)
				by_material[mat].append(mi.mesh.surface_get_arrays(surface))
		var merged := ArrayMesh.new()
		for mat in order:
			var joined := _join_arrays(by_material[mat])
			merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, joined)
			merged.surface_set_material(merged.get_surface_count() - 1, mat)
		var first: MeshInstance3D = list[0]
		first.mesh = merged
		first.name = "Body"
		for i in range(1, list.size()):
			var extra: Node = list[i]
			extra.get_parent().remove_child(extra)
			extra.free()
		print("merged ", list.size(), " meshes into one with ", order.size(), " surfaces")


func _join_arrays(parts: Array) -> Array:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var offset := 0
	for arrays: Array in parts:
		for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR,
				Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
			var source = arrays[slot]
			if source == null or source.size() == 0:
				continue
			if out[slot] == null:
				out[slot] = source.duplicate()
			else:
				out[slot].append_array(source)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var shifted := PackedInt32Array()
		shifted.resize(indices.size())
		for i in indices.size():
			shifted[i] = indices[i] + offset
		if out[Mesh.ARRAY_INDEX] == null:
			out[Mesh.ARRAY_INDEX] = shifted
		else:
			out[Mesh.ARRAY_INDEX].append_array(shifted)
		offset += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return out
