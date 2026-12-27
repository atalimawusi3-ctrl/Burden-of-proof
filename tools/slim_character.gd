extends SceneTree
## One-off tool: turns the 55 MB walking.fbx into a small lawyer.glb.
## It keeps the skeleton and the walk animation, drops the embedded 4096 px textures
## (the game applies its own 1024 px ones) and reduces each mesh to a lower level of detail.
##   godot --headless --path . --script res://tools/slim_character.gd

const SOURCE := "res://assets/characters/lawyer/walking.fbx"
const IDLE_SOURCE := "res://assets/characters/lawyer/idle.fbx"
const TARGET := "res://assets/characters/lawyer/lawyer.glb"
## Mesh name -> which of the generated levels of detail to keep (each level halves the triangles).
const LOD_FOR := {
	"Ch33_Shoes": 2, "Ch33_Suit": 1, "Ch33_Belt": 1, "Ch33_Shirt": 1, "Ch33_Tie": 1,
	"Ch33_Pants": 1, "Ch33_Body": 1, "Ch33_Eyelashes": 1, "Ch33_Hair": 1,
}


func _initialize() -> void:
	var scene: Node = (load(SOURCE) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var before := 0
	var after := 0
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var arrays: Array = mi.mesh.surface_get_arrays(0)
		before += arrays[Mesh.ARRAY_INDEX].size() / 3
		var importer := ImporterMesh.new()
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "s")
		importer.generate_lods(25.0, 25.0, [])
		var level: int = mini(LOD_FOR.get(mi.name, 1), importer.get_surface_lod_count(0) - 1)
		var indices: PackedInt32Array = importer.get_surface_lod_indices(0, level)
		var slim := _compact(arrays, indices)
		after += indices.size() / 3
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, slim)
		mesh.resource_name = mi.mesh.resource_name
		mi.mesh = mesh
	print("triangles ", before, " -> ", after)
	_add_idle(scene)
	var state := GLTFState.new()
	var doc := GLTFDocument.new()
	var err := doc.append_from_scene(scene, state)
	if err == OK:
		err = doc.write_to_filesystem(state, ProjectSettings.globalize_path(TARGET))
	print("export result: ", err)
	quit(0 if err == OK else 1)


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
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR,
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


## Copies the idle animation from idle.fbx into the character so one file carries both.
func _add_idle(scene: Node) -> void:
	var player := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var idle_scene: Node = (load(IDLE_SOURCE) as PackedScene).instantiate()
	var idle_player := idle_scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var idle_anim: Animation = idle_player.get_animation("mixamo_com").duplicate()
	var library := player.get_animation_library("")
	library.add_animation("idle", idle_anim)
	idle_scene.free()
