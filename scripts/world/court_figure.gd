extends Node3D
## A low-poly stand-in for a person in the courtroom: judge, lawyer, witness, clerk, juror.
## Built from the shared colour batch. Faces -Z; turn the node to face somewhere else.
## Animated figures (judge, prosecutor, witness) are three meshes (body, head, right arm) so
## they can nod, shake their head, gesture and bang a gavel. Static ones (jurors, gallery) are
## one mesh and just bob a little when they react.

const RoomFill := preload("res://scripts/world/room_fill.gd")
const ColorBatch := preload("res://scripts/world/color_batch.gd")

const SKIN := ["#e0b896", "#d4a77f", "#c08f68", "#8d5f43", "#e8c4a4"]
const HAIR := ["#2b1d14", "#4a3322", "#6e5a42", "#9a9a9a", "#1c1c1c", "#7b4a26"]
const SUITS := ["#3a3f4a", "#4a3b32", "#2f3b3a", "#55504a", "#3c3446", "#2e3a52"]
const DRESSES := ["#6b3a3a", "#3f5a52", "#7a6a44", "#4a4f72", "#5c4560"]

const STANDING_HIP := 0.82
const SEATED_HIP := 0.5

var kind := "juror"
var seated := true
var animated := false

var head: Node3D
var arm: Node3D
var _body: MeshInstance3D
var _rest_y := 0.0
var _busy := false


## kind: judge, prosecutor, defense, witness, clerk, reporter, bailiff, juror, spectator.
func setup(figure_kind: String, seed_value: int, is_seated: bool, is_animated := false) -> void:
	kind = figure_kind
	seated = is_seated
	animated = is_animated
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var woman := kind == "reporter" or (kind in ["juror", "spectator", "witness"] and rng.randf() < 0.35)
	var skin := Color(SKIN[rng.randi() % SKIN.size()])
	var hair := Color(HAIR[rng.randi() % HAIR.size()])
	var cloth := _cloth_color(rng, woman)
	var hip := SEATED_HIP if seated else STANDING_HIP

	var body := ColorBatch.new()
	var head_batch := ColorBatch.new() if animated else body
	var arm_batch := ColorBatch.new() if animated else body
	var shoulder := Vector3(0.0, hip + 0.6, 0.0)
	_build_legs(body, hip, cloth, woman)
	_build_torso(body, hip, cloth, woman)
	_build_head(head_batch, shoulder + Vector3(0, 0.2, 0), skin, hair, woman, rng)
	# Left arm hangs (or rests); the right arm is its own mesh when animated.
	_arm(body, shoulder + Vector3(-0.29, 0, 0), cloth, skin)
	_arm(arm_batch, shoulder + Vector3(0.29, 0, 0), cloth, skin)

	_body = body.build_node("Body")
	_body.material_override = RoomFill.material()
	add_child(_body)
	if animated:
		head = Node3D.new()
		head.name = "Head"
		head.position = shoulder + Vector3(0, 0.2, 0)
		var head_mesh := head_batch_node(head_batch)
		head_mesh.position = -head.position
		head.add_child(head_mesh)
		add_child(head)
		arm = Node3D.new()
		arm.name = "Arm"
		arm.position = shoulder + Vector3(0.29, 0, 0)
		var arm_mesh: MeshInstance3D = arm_batch.build_node("ArmMesh")
		arm_mesh.material_override = RoomFill.material()
		arm_mesh.position = -arm.position
		arm.add_child(arm_mesh)
		add_child(arm)
	_rest_y = position.y


func head_batch_node(batch) -> MeshInstance3D:
	var head_mesh: MeshInstance3D = batch.build_node("HeadMesh")
	head_mesh.material_override = RoomFill.material()
	return head_mesh


func _cloth_color(rng: RandomNumberGenerator, woman: bool) -> Color:
	match kind:
		"judge":
			return Color("#16161a")
		"bailiff":
			return Color("#6d5f45")
		"clerk":
			return Color("#4b4a3c")
		"reporter":
			return Color("#d7d0bb")
	if woman:
		return Color(DRESSES[rng.randi() % DRESSES.size()])
	return Color(SUITS[rng.randi() % SUITS.size()])


func _build_legs(b, hip: float, cloth: Color, woman: bool) -> void:
	var trousers := cloth.darkened(0.25) if not woman and kind != "judge" else Color("#1c1c20")
	var shoes := Color("#1a1410")
	if woman and kind != "judge":
		# A skirt hangs from the hip to the knee.
		b.add_cylinder(Vector3(0, hip - 0.12, 0), 0.2, 0.26, 0.4, cloth.darkened(0.1), 8)
	for side in [-1.0, 1.0]:
		var x: float = 0.11 * side
		if seated:
			b.add_box(Vector3(x, hip - 0.02, -0.22), Vector3(0.16, 0.16, 0.46), trousers)
			b.add_box(Vector3(x, hip - 0.25, -0.43), Vector3(0.14, 0.46, 0.14), trousers)
			b.add_box(Vector3(x, 0.04, -0.5), Vector3(0.14, 0.08, 0.26), shoes)
		else:
			b.add_box(Vector3(x, hip / 2.0 + 0.04, 0), Vector3(0.17, hip - 0.04, 0.19), trousers)
			b.add_box(Vector3(x, 0.04, -0.05), Vector3(0.15, 0.08, 0.28), shoes)


func _build_torso(b, hip: float, cloth: Color, woman: bool) -> void:
	if kind == "judge":
		# The robe is wide and falls to the knees, with a white collar band.
		b.add_cylinder(Vector3(0, hip + 0.22, 0), 0.26, 0.34, 0.78, cloth, 10)
		b.add_box(Vector3(0, hip + 0.57, -0.12), Vector3(0.14, 0.12, 0.06), Color("#e8e4d6"))
		return
	b.add_box(Vector3(0, hip + 0.3, 0), Vector3(0.46, 0.62, 0.27), cloth)
	if not woman and kind != "reporter":
		b.add_box(Vector3(0, hip + 0.42, -0.14), Vector3(0.14, 0.34, 0.02), Color("#e8e4d6"))
		b.add_box(Vector3(0, hip + 0.36, -0.15), Vector3(0.05, 0.3, 0.02), Color("#6b2a2a") if kind != "bailiff" else Color("#3b3326"))
	if kind == "bailiff":
		b.add_box(Vector3(0, hip + 0.05, -0.14), Vector3(0.48, 0.05, 0.03), Color("#201a12"))
		b.add_box(Vector3(0.1, hip + 0.45, -0.14), Vector3(0.07, 0.07, 0.02), Color("#c9a64a"))


func _build_head(b, centre: Vector3, skin: Color, hair: Color, woman: bool, rng: RandomNumberGenerator) -> void:
	b.add_sphere(centre, 0.115, skin, 8, 5, Vector3(0.9, 1.1, 0.95))
	b.add_box(centre + Vector3(-0.04, 0.02, -0.105), Vector3(0.022, 0.02, 0.012), Color("#1a1410"))
	b.add_box(centre + Vector3(0.04, 0.02, -0.105), Vector3(0.022, 0.02, 0.012), Color("#1a1410"))
	b.add_box(centre + Vector3(0, -0.015, -0.115), Vector3(0.02, 0.04, 0.025), skin.darkened(0.08))
	if kind == "judge" or (kind == "witness" and rng.randf() < 0.4):
		hair = Color("#b8b8b8")
	# Hair sits on the back and top of the head; women get a longer bun.
	b.add_sphere(centre + Vector3(0, 0.035, 0.025), 0.118, hair, 8, 4, Vector3(0.92, 0.85, 0.98))
	if woman:
		b.add_sphere(centre + Vector3(0, -0.03, 0.115), 0.07, hair, 6, 4)
	var hat := kind in ["bailiff", "spectator"] and rng.randf() < 0.6
	hat = hat or (kind == "juror" and rng.randf() < 0.3)
	if hat:
		var felt := Color("#3b3a3a") if kind != "bailiff" else Color("#6d5f45")
		b.add_cylinder(centre + Vector3(0, 0.1, 0), 0.19, 0.19, 0.02, felt, 10)
		b.add_cylinder(centre + Vector3(0, 0.15, 0), 0.115, 0.125, 0.1, felt, 10)
		b.add_cylinder(centre + Vector3(0, 0.125, 0), 0.127, 0.127, 0.02, felt.darkened(0.4), 10)


func _arm(b, shoulder: Vector3, cloth: Color, skin: Color) -> void:
	var tilt := Basis(Vector3.RIGHT, -0.7) if seated else Basis.IDENTITY
	var drop := -0.27
	var centre := shoulder + tilt * Vector3(0, drop, 0)
	b.add_box(centre, Vector3(0.1, 0.5, 0.1), cloth, tilt)
	b.add_box(shoulder + tilt * Vector3(0, -0.55, 0), Vector3(0.08, 0.1, 0.08), skin, tilt)


# ---- reactions -----------------------------------------------------------

func nod() -> void:
	if animated and head != null:
		_tween_rotation(head, Vector3(0.35, 0, 0))
	else:
		_bob(0.05)


func shake() -> void:
	if animated and head != null:
		var t := create_tween()
		t.tween_property(head, "rotation:y", 0.45, 0.12)
		t.tween_property(head, "rotation:y", -0.45, 0.2)
		t.tween_property(head, "rotation:y", 0.0, 0.12)
	else:
		_bob(0.02)


## Raises the right arm to point or argue, then lowers it.
func gesture() -> void:
	if animated and arm != null:
		var t := create_tween()
		t.tween_property(arm, "rotation:x", -1.5, 0.25)
		t.tween_interval(0.5)
		t.tween_property(arm, "rotation:x", 0.0, 0.3)


## Raises the right arm high and brings it down hard (the judge's gavel).
func bang() -> void:
	if animated and arm != null:
		var t := create_tween()
		t.tween_property(arm, "rotation:x", -2.4, 0.2)
		t.tween_property(arm, "rotation:x", -0.6, 0.07)
		t.tween_property(arm, "rotation:x", -2.0, 0.1)
		t.tween_property(arm, "rotation:x", -0.6, 0.07)
		t.tween_property(arm, "rotation:x", 0.0, 0.3)


func _tween_rotation(node: Node3D, target: Vector3) -> void:
	var t := create_tween()
	t.tween_property(node, "rotation", target, 0.15)
	t.tween_interval(0.25)
	t.tween_property(node, "rotation", Vector3.ZERO, 0.2)


func _bob(height: float) -> void:
	if _busy or not is_inside_tree():
		return
	_busy = true
	var t := create_tween()
	t.tween_property(self, "position:y", _rest_y + height, 0.12)
	t.tween_property(self, "position:y", _rest_y, 0.18)
	t.tween_callback(func(): _busy = false)
