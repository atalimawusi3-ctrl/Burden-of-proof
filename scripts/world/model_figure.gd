extends Node3D
## A real (rigged) character model standing in for a CourtFigure. It has the same calls as
## CourtFigure (setup, nod, shake, gesture, bang) so the courtroom and the story director can use
## either one. The model files are T- or A-posed with no animations, so the arms are lowered by
## code and the head and right arm are moved by posing bones.
## Like CourtFigure it faces -Z; the model inside is turned to match.

const CharacterLibrary := preload("res://scripts/world/character_library.gd")

var role := ""
var kind := ""
var seated := false
var animated := false

var skeleton: Skeleton3D
var model: Node3D
var _bones := {}
var _raise := 0.0  ## 0 = arm hangs, 1 = arm raised forward to argue
var _pitch := 0.0
var _yaw := 0.0
var _time := 0.0
var _dirty := true


func setup(figure_kind: String, _seed_value: int, is_seated: bool, is_animated := false) -> void:
	kind = figure_kind
	seated = is_seated
	animated = is_animated
	var info := CharacterLibrary.info(role)
	if info.is_empty():
		push_error("No character model for role '%s'" % role)
		return
	var scene := load(info["file"]) as PackedScene
	if scene == null:
		push_error("Character model failed to load: " + String(info["file"]))
		return
	model = scene.instantiate()
	# glTF characters face +Z; the game's forward is -Z.
	model.rotation.y = PI
	add_child(model)
	skeleton = _find_skeleton(model)
	_fit_height(float(info["height"]))
	if skeleton != null:
		_find_bones()
		_apply_pose()
	set_process(animated)


func _find_skeleton(node: Node) -> Skeleton3D:
	var found := node.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if found.size() > 0 else null


## Scales the model to the wanted height in metres and puts its feet on the floor.
func _fit_height(height: float) -> void:
	var low := INF
	var high := -INF
	var to_figure := global_transform.affine_inverse()
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var box: AABB = to_figure * mi.global_transform * mi.get_aabb()
		low = minf(low, box.position.y)
		high = maxf(high, box.end.y)
	if high <= low:
		return
	var factor := height / (high - low)
	model.scale = Vector3.ONE * model.scale.x * factor
	model.position.y -= low * factor


func _find_bones() -> void:
	_bones = {
		"head": _bone("Head", ["HeadTop", "Head_End"]),
		"r_upper": _bone("RightArm", ["Fore", "Shoulder"]),
		"r_lower": _bone("RightForeArm", []),
		"l_upper": _bone("LeftArm", ["Fore", "Shoulder"]),
		"l_lower": _bone("LeftForeArm", []),
	}


func _bone(needle: String, excluded: Array) -> int:
	for i in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(i)
		if not (needle in bone_name):
			continue
		var skip := false
		for ex in excluded:
			if String(ex) in bone_name:
				skip = true
		if not skip:
			return i
	return -1


# ---- posing --------------------------------------------------------------

func _apply_pose() -> void:
	if skeleton == null or not _dirty:
		return
	_dirty = false
	var hang_r := Vector3(0.12, -1.0, 0.0)
	var raise_r := Vector3(0.3, 0.1, -1.0)
	var fore_hang_r := Vector3(0.05, -1.0, -0.12)
	var fore_raise_r := Vector3(0.0, 0.7, -0.8)
	_aim(_bones["l_upper"], _bones["l_lower"], Vector3(-0.12, -1.0, 0.0))
	_aim(_bones["l_lower"], _hand_of(_bones["l_lower"]), Vector3(-0.05, -1.0, -0.12))
	_aim(_bones["r_upper"], _bones["r_lower"], hang_r.lerp(raise_r, _raise).normalized())
	_aim(_bones["r_lower"], _hand_of(_bones["r_lower"]), fore_hang_r.lerp(fore_raise_r, _raise).normalized())
	_turn_head()


func _hand_of(lower: int) -> int:
	if lower < 0:
		return -1
	var children := skeleton.get_bone_children(lower)
	return children[0] if children.size() > 0 else -1


## Direction from figure space (y up, forward -Z) into skeleton space.
func _to_skeleton(direction: Vector3) -> Vector3:
	var rel := (global_transform.affine_inverse() * skeleton.global_transform).basis.orthonormalized()
	return rel.inverse() * direction


## Rotates `bone` so the line from it to `child` points along `figure_dir` (figure space).
func _aim(bone: int, child: int, figure_dir: Vector3) -> void:
	if bone < 0 or child < 0:
		return
	var parent := skeleton.get_bone_parent(bone)
	var parent_global := skeleton.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
	var here: Transform3D = parent_global * skeleton.get_bone_rest(bone)
	var there: Transform3D = here * skeleton.get_bone_rest(child)
	var have := (there.origin - here.origin).normalized()
	var want := _to_skeleton(figure_dir).normalized()
	var turn := Quaternion(have, want)
	var new_basis := Basis(turn) * here.basis.orthonormalized()
	var local := parent_global.basis.orthonormalized().inverse() * new_basis
	skeleton.set_bone_pose_rotation(bone, local.get_rotation_quaternion())


func _turn_head() -> void:
	var head: int = _bones.get("head", -1)
	if head < 0:
		return
	var parent := skeleton.get_bone_parent(head)
	var parent_global := skeleton.get_bone_global_pose(parent)
	var here: Transform3D = parent_global * skeleton.get_bone_rest(head)
	var rel := (global_transform.affine_inverse() * skeleton.global_transform).basis.orthonormalized()
	# Positive pitch looks up when the figure faces -Z, so a nod uses a negative value.
	var turn_figure := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch)
	var turn_skeleton := rel.inverse() * turn_figure * rel
	var new_basis := turn_skeleton * here.basis.orthonormalized()
	var local := parent_global.basis.orthonormalized().inverse() * new_basis
	skeleton.set_bone_pose_rotation(head, local.get_rotation_quaternion())


func _process(delta: float) -> void:
	_time += delta
	# A slow, small turn of the head so animated figures are not frozen.
	var sway := sin(_time * 1.1) * 0.05
	if absf(sway - _yaw) > 0.002 and not _busy():
		_yaw = sway
		_dirty = true
	_apply_pose()


func _busy() -> bool:
	return _raise > 0.01 or absf(_pitch) > 0.01


# ---- reactions (same names as CourtFigure) -------------------------------

func nod() -> void:
	var t := create_tween()
	t.tween_method(_set_pitch, 0.0, -0.4, 0.15)
	t.tween_interval(0.25)
	t.tween_method(_set_pitch, -0.4, 0.0, 0.2)


func shake() -> void:
	var t := create_tween()
	t.tween_method(_set_yaw, 0.0, 0.5, 0.12)
	t.tween_method(_set_yaw, 0.5, -0.5, 0.2)
	t.tween_method(_set_yaw, -0.5, 0.0, 0.12)


func gesture() -> void:
	var t := create_tween()
	t.tween_method(_set_raise, 0.0, 1.0, 0.25)
	t.tween_interval(0.5)
	t.tween_method(_set_raise, 1.0, 0.0, 0.3)


func bang() -> void:
	var t := create_tween()
	t.tween_method(_set_raise, 0.0, 1.0, 0.2)
	t.tween_method(_set_raise, 1.0, 0.6, 0.07)
	t.tween_method(_set_raise, 0.6, 1.0, 0.1)
	t.tween_method(_set_raise, 1.0, 0.0, 0.3)


func _set_pitch(value: float) -> void:
	_pitch = value
	_dirty = true
	_apply_pose()


func _set_yaw(value: float) -> void:
	_yaw = value
	_dirty = true
	_apply_pose()


func _set_raise(value: float) -> void:
	_raise = value
	_dirty = true
	_apply_pose()
