extends SceneTree
## One-off tool: gives an unrigged T-posed character a small skeleton (hips, spine, head, both arms)
## so the game can lower the arms and nod the head. The weights are painted by position: vertices far
## out along the arm go to the arm bones, vertices high on the body go to the head bone.
##   godot --headless --path . --script res://tools/rig_arms.gd -- <source res:// .glb> <target res:// .glb>
## The character must face +Z with its arms out along the X axis (a T-pose).

const BONES := ["Hips", "Spine", "Head", "RightArm", "RightForeArm", "RightHand", "LeftArm", "LeftForeArm", "LeftHand"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var scene := (load(args[0]) as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await process_frame

	# Gather every mesh in the model's space (all nested scales and rotations baked in).
	var parts: Array = []
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	var to_root := scene.global_transform.affine_inverse()
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var xf: Transform3D = to_root * mi.global_transform
		var arrays: Array = mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var out_v := PackedVector3Array()
		var out_n := PackedVector3Array()
		out_v.resize(verts.size())
		out_n.resize(verts.size())
		for i in verts.size():
			out_v[i] = xf * verts[i]
			out_n[i] = (xf.basis * normals[i]).normalized() if normals.size() > 0 else Vector3.UP
			low = low.min(out_v[i])
			high = high.max(out_v[i])
		parts.append({"name": mi.name, "verts": out_v, "normals": out_n, "arrays": arrays, "material": mi.mesh.surface_get_material(0)})
	var height := high.y - low.y
	var base_y := low.y
	var centre_x := (low.x + high.x) * 0.5
	print("height ", height, " width ", high.x - low.x, " centre x ", centre_x)

	# Joints, as fractions of the height (T-pose proportions).
	var shoulder_y := base_y + 0.81 * height
	var shoulder_x := 0.14 * height
	var elbow_x := 0.33 * height
	var wrist_x := 0.46 * height
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	var hips := Vector3(centre_x, base_y + 0.52 * height, 0)
	var spine := Vector3(centre_x, base_y + 0.62 * height, 0)
	var head := Vector3(centre_x, base_y + 0.86 * height, 0)
	_add(skeleton, "Hips", -1, hips, hips)
	_add(skeleton, "Spine", 0, spine, hips)
	_add(skeleton, "Head", 1, head, spine)
	var arm_bones := {}
	for side in [-1.0, 1.0]:
		var prefix := "Right" if side < 0.0 else "Left"  # the model faces +Z, so its right side is -X
		var p_arm := Vector3(centre_x + side * shoulder_x, shoulder_y, 0)
		var p_fore := Vector3(centre_x + side * elbow_x, shoulder_y, 0)
		var p_hand := Vector3(centre_x + side * wrist_x, shoulder_y, 0)
		var a := _add(skeleton, prefix + "Arm", 1, p_arm, spine)
		var f := _add(skeleton, prefix + "ForeArm", a, p_fore, p_arm)
		_add(skeleton, prefix + "Hand", f, p_hand, p_fore)
		arm_bones[side] = [a, f]
	scene.get_parent().remove_child(scene)
	scene.free()

	var holder := Node3D.new()
	holder.name = "Rigged"
	holder.add_child(skeleton)
	var skin := skeleton.create_skin_from_rest_transforms()
	for part in parts:
		var verts: PackedVector3Array = part["verts"]
		var count := verts.size()
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		bones.resize(count * 4)
		weights.resize(count * 4)
		for i in count:
			var v := verts[i] - Vector3(centre_x, base_y, 0.0)
			var side := -1.0 if v.x < 0.0 else 1.0
			var ax := absf(v.x)
			var t_arm := smoothstep(0.15 * height, 0.21 * height, ax) if v.y > 0.6 * height else 0.0
			var t_fore := smoothstep(0.30 * height, 0.36 * height, ax)
			var w_head := smoothstep(0.84 * height, 0.89 * height, v.y) * (1.0 - smoothstep(0.16 * height, 0.2 * height, ax))
			var w_fore := t_arm * t_fore * (1.0 - w_head)
			var w_upper := t_arm * (1.0 - t_fore) * (1.0 - w_head)
			var w_body := 1.0 - w_fore - w_upper - w_head
			bones[i * 4] = 0
			weights[i * 4] = w_body
			bones[i * 4 + 1] = arm_bones[side][0]
			weights[i * 4 + 1] = w_upper
			bones[i * 4 + 2] = arm_bones[side][1]
			weights[i * 4 + 2] = w_fore
			bones[i * 4 + 3] = 2
			weights[i * 4 + 3] = w_head
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = part["normals"]
		var src: Array = part["arrays"]
		arrays[Mesh.ARRAY_TEX_UV] = src[Mesh.ARRAY_TEX_UV]
		arrays[Mesh.ARRAY_INDEX] = src[Mesh.ARRAY_INDEX]
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, part["material"])
		var mi := MeshInstance3D.new()
		mi.name = part["name"]
		mi.mesh = mesh
		mi.skin = skin
		skeleton.add_child(mi)
		mi.skeleton = NodePath("..")

	var state := GLTFState.new()
	var doc := GLTFDocument.new()
	root.add_child(holder)
	await process_frame
	var err := doc.append_from_scene(holder, state)
	if err == OK:
		err = doc.write_to_filesystem(state, ProjectSettings.globalize_path(args[1]))
	print("rigged ", args[1], " result ", err, " bones ", skeleton.get_bone_count())
	quit(0 if err == OK else 1)


func _add(skeleton: Skeleton3D, bone_name: String, parent: int, position: Vector3, parent_position: Vector3) -> int:
	var index := skeleton.get_bone_count()
	skeleton.add_bone(bone_name)
	if parent >= 0:
		skeleton.set_bone_parent(index, parent)
	var rest := Transform3D(Basis.IDENTITY, position - (parent_position if parent >= 0 else Vector3.ZERO))
	skeleton.set_bone_rest(index, rest)
	skeleton.set_bone_pose_position(index, rest.origin)
	return index
