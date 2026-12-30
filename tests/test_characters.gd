extends "res://tests/test_case.gd"
## The character library: real models for the roles that have one, code-built figures for the rest.

const Library := preload("res://scripts/world/character_library.gd")
const CourtFigureScript := preload("res://scripts/world/court_figure.gd")


func _stand(role: String) -> Node3D:
	var figure: Node3D = Library.new_figure(role)
	tree.root.add_child(figure)
	figure.setup("prosecutor", 1, false, true)
	return figure


func test_every_listed_model_exists_and_loads() -> void:
	for role in Library.ROLES:
		check(Library.has_model(role), "%s has an imported model file" % role)
		var scene := load(Library.ROLES[role]["file"]) as PackedScene
		check(scene != null, "%s model loads" % role)


func test_unknown_role_falls_back_to_the_code_built_figure() -> void:
	check(not Library.has_model("nobody"), "no model for an unknown role")
	var figure: Node3D = Library.new_figure("nobody")
	check(figure.get_script() == CourtFigureScript, "fallback is a CourtFigure")
	figure.free()


func test_prosecutor_kind_uses_the_reed_model() -> void:
	check(Library.role_for_kind("prosecutor") == "reed", "the prosecutor is Reed")
	check(Library.role_for_kind("juror") == "", "jurors keep the code-built figures")


func test_model_stands_at_the_right_height_on_the_floor() -> void:
	for role in ["reed", "elias"]:
		var figure := _stand(role)
		var low := INF
		var high := -INF
		for node in figure.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			var box: AABB = figure.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
			low = minf(low, box.position.y)
			high = maxf(high, box.end.y)
		check_near(low, 0.0, "%s feet are on the floor" % role, 0.05)
		check_near(high - low, Library.ROLES[role]["height"], "%s is the wanted height" % role, 0.08)
		figure.free()


func test_arms_hang_down_and_can_be_raised() -> void:
	for role in ["reed", "elias"]:
		var figure := _stand(role)
		var skeleton: Skeleton3D = figure.skeleton
		figure._take_over()   ## models with their own clips pose by code only during a gesture
		var hand := _bone_y(figure, "RightHand", true)
		var shoulder := _bone_y(figure, "RightArm", false)
		check(hand < shoulder - 0.3, "%s right hand hangs below the shoulder" % role)
		figure._set_raise(1.0)
		var raised := _bone_y(figure, "RightHand", true)
		check(raised > hand + 0.3, "%s right hand rises when gesturing" % role)
		figure._set_raise(0.0)
		check(skeleton != null, "%s has a skeleton" % role)
		figure.free()


func test_reactions_run_without_errors() -> void:
	var figure := _stand("reed")
	figure.nod()
	figure.shake()
	figure.gesture()
	figure.bang()
	check(true, "reactions start")
	figure.free()


## Height (in figure space) of the first bone whose name contains `needle`.
func _bone_y(figure: Node3D, needle: String, exact_hand: bool) -> float:
	var skeleton: Skeleton3D = figure.skeleton
	var short := {"RightHand": "handR", "RightArm": "upperArmR"}
	for i in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(i)
		if bone_name == short.get(needle, "-") or (needle in bone_name and not ("Fore" in bone_name and needle == "RightArm") and not (exact_hand and ("Thumb" in bone_name or "Index" in bone_name or "Middle" in bone_name or "Ring" in bone_name or "Pinky" in bone_name))):
			var global := skeleton.global_transform * skeleton.get_bone_global_pose(i)
			return (figure.global_transform.affine_inverse() * global).origin.y
	return 0.0
