extends RefCounted
## Step 3 of the city expansion: builds a building from boxes, in a district style. The city model's
## own buildings are baked, so new districts need this. One building is a few meshes (textured walls,
## coloured trim and windows, glowing windows) plus one box collider per tier, so it stays cheap on a phone.
##
## A spec says what to build:
##   center  Vector3  the middle of the footprint on the ground
##   front   Vector3  which way the entrance faces: (+-1, 0, 0) or (0, 0, +-1)
##   style   String   a key of STYLES
##   seed    int      the lit-window pattern
##   tiers   Array    from the ground up: {size: Vector2, floors: int, floor_height: float, ground_height: float}
##                    (ground_height only on the first tier: its ground floor is taller)
##   name, sign_text (the crown lettering), blade_text (the vertical sign, optional)
## build() returns a Node3D with the script generated_building.gd.

const ColorBatch := preload("res://scripts/world/color_batch.gd")
const TexturesScript := preload("res://scripts/world/city_textures.gd")
const GeneratedBuildingScript := preload("res://scripts/world/generated_building.gd")

const STYLES := {
	"uptown": {
		"texture": "concrete", "tile": 2.6, "tint": Color(0.86, 0.79, 0.67),
		"trim": Color("#b8ac92"), "trim_shadow": Color("#6e6552"), "band": Color("#8f846c"),
		"glass": Color("#1c2832"), "glass_lit": Color("#e8b865"), "frame": Color("#2e251b"),
		"roof": Color("#34363a"), "door": Color("#3a2414"), "brass": Color("#b08d3c"),
		"sign_board": Color("#16181a"), "sign_text": Color("#e8d28a"), "blade": Color("#5a1f1c"),
		"awnings": [[Color("#2f4a3c"), Color("#cfc4a4")], [Color("#6b2a24"), Color("#cfc4a4")]],
		"lit_share": 0.3,
		"tints": [Color(0.86, 0.79, 0.67), Color(0.8, 0.78, 0.72), Color(0.74, 0.72, 0.66), Color(0.7, 0.66, 0.6)],
	},
	"civic": {
		"texture": "concrete", "tile": 2.8, "tint": Color(0.8, 0.78, 0.72),
		"trim": Color("#c4baa4"), "trim_shadow": Color("#6a6354"), "band": Color("#9a9078"),
		"glass": Color("#1b2630"), "glass_lit": Color("#e2b96a"), "frame": Color("#2a2a2a"),
		"roof": Color("#3a3c3f"), "door": Color("#2a2018"), "brass": Color("#a88a40"),
		"sign_board": Color("#1a1c1e"), "sign_text": Color("#d8caa0"), "blade": Color("#2a3a4a"),
		"awnings": [[Color("#2d3d33"), Color("#bfb69c")]],
		"lit_share": 0.22,
		"tints": [Color(0.8, 0.78, 0.72), Color(0.74, 0.74, 0.7), Color(0.84, 0.8, 0.7)],
	},
	"tenement": {
		"texture": "brick", "tile": 3.0, "tint": Color(0.8, 0.6, 0.5),
		"tints": [Color(0.82, 0.58, 0.48), Color(0.72, 0.6, 0.5), Color(0.62, 0.5, 0.45), Color(0.74, 0.68, 0.56)],
		"trim": Color("#a89c86"), "trim_shadow": Color("#5f574a"), "band": Color("#7d725e"),
		"glass": Color("#1d2630"), "glass_lit": Color("#e6b560"), "frame": Color("#2a2219"),
		"roof": Color("#2f3133"), "door": Color("#4a2e1c"), "brass": Color("#a07f38"),
		"sign_board": Color("#16181a"), "sign_text": Color("#e8d28a"), "blade": Color("#5a1f1c"),
		"awnings": [[Color("#44583c"), Color("#cfc4a4")], [Color("#7a3a2c"), Color("#cfc4a4")], [Color("#2f4660"), Color("#cfc4a4")]],
		"lit_share": 0.28,
	},
	"harbor": {
		"texture": "brick", "tile": 3.4, "tint": Color(0.56, 0.44, 0.38),
		"tints": [Color(0.56, 0.42, 0.36), Color(0.5, 0.46, 0.42), Color(0.6, 0.5, 0.4)],
		"trim": Color("#756d60"), "trim_shadow": Color("#3d3a34"), "band": Color("#5a544a"),
		"glass": Color("#1a2228"), "glass_lit": Color("#d8b25a"), "frame": Color("#23201b"),
		"roof": Color("#2a2c2e"), "door": Color("#3c4741"), "brass": Color("#8a7236"),
		"sign_board": Color("#16181a"), "sign_text": Color("#d8c690"), "blade": Color("#3a3a3a"),
		"awnings": [[Color("#3a3a3a"), Color("#8a8576")]],
		"lit_share": 0.14,
	},
}

const FACES := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
const BAY := 3.2
const MARGIN := 1.8
const WINDOW_W := 1.6
const WINDOW_H := 2.0


static func build(spec: Dictionary) -> Node3D:
	var style: Dictionary = STYLES[String(spec.get("style", "uptown"))]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(spec.get("seed", 1))
	var front: Vector3 = (spec.get("front", Vector3(0, 0, 1)) as Vector3).normalized()
	var walls := ColorBatch.new()
	var trim := ColorBatch.new()
	var glow := ColorBatch.new()
	for batch in [walls, trim, glow]:
		batch.outward_boxes = true   # a building is seen from outside
	var root: Node3D = GeneratedBuildingScript.new()
	root.name = String(spec.get("name", "Building"))
	root.position = spec.get("center", Vector3.ZERO)
	var body := StaticBody3D.new()
	body.name = "Collision"
	root.add_child(body)
	var tiers: Array = spec["tiers"]
	var entrance := String(spec.get("entrance", "hotel"))   ## "hotel", "door", "loading" or "none"
	var lite := bool(spec.get("lite", false))                ## fewer details per window and awning: for blocks of many buildings
	var base_y := 0.0
	var windows := 0
	var labels: Array[Label3D] = []
	for i in tiers.size():
		var tier: Dictionary = tiers[i]
		var size: Vector2 = tier["size"]
		var floors := int(tier["floors"])
		var fh := float(tier.get("floor_height", 3.3))
		var ground_h := float(tier.get("ground_height", fh)) if i == 0 else fh
		var bases: Array[float] = []
		var height := 0.0
		for f in floors:
			bases.append(base_y + height)
			height += ground_h if (i == 0 and f == 0) else fh
		var top := base_y + height
		walls.add_box(Vector3(0, base_y + height / 2.0, 0), Vector3(size.x, height, size.y), Color.WHITE)
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = Vector3(size.x, height, size.y)
		shape.position = Vector3(0, base_y + height / 2.0, 0)
		body.add_child(shape)
		# Corner piers in stone run the full height of the tier.
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				trim.add_box(Vector3(sx * (size.x / 2.0 - 0.05), base_y + height / 2.0, sz * (size.y / 2.0 - 0.05)), Vector3(0.9, height, 0.9), style["trim"])
		var is_top := i == tiers.size() - 1
		for n: Vector3 in FACES:
			var t := Vector3.UP.cross(n)
			var half_depth := (size.x if absf(n.x) > 0.5 else size.y) / 2.0
			var length := size.y if absf(n.x) > 0.5 else size.x
			var is_front := i == 0 and n.is_equal_approx(front)
			windows += _windows(trim, glow, style, rng, n, t, half_depth, length, bases, 1 if i == 0 else 0, lite)
			if i == 0:
				_belt(trim, style, n, t, half_depth, length, ground_h)
			_cornice(trim, style, n, t, half_depth, length, top, is_top, lite)
			if is_front:
				match entrance:
					"door":
						_door(trim, glow, style, n, t, half_depth)
						_ground_windows(trim, glow, style, n, t, half_depth, length, 2.6, lite)
					"loading":
						_loading_doors(trim, style, n, t, half_depth, length)
					"none":
						_ground_windows(trim, glow, style, n, t, half_depth, length, 0.0, lite)
					_:
						_entrance(trim, glow, style, labels, n, t, half_depth, ground_h, String(spec.get("name", "Hotel")))
						_ground_windows(trim, glow, style, n, t, half_depth, length, 4.9, lite)
			elif i == 0:
				if entrance == "loading":
					if n.is_equal_approx(-front):
						_loading_doors(trim, style, n, t, half_depth, length)
				elif bool(spec.get("ground_windows", true)):
					_ground_windows(trim, glow, style, n, t, half_depth, length, 0.0, lite)
			if is_top and String(spec.get("sign_text", "")) != "":
				_crown_sign(trim, style, labels, n, t, half_depth, length, top, String(spec["sign_text"]))
		if not is_top:
			trim.add_box(Vector3(0, top + 0.06, 0), Vector3(size.x - 0.2, 0.12, size.y - 0.2), style["roof"])
		else:
			trim.add_box(Vector3(0, top + 0.12, 0), Vector3(size.x - 0.4, 0.24, size.y - 0.4), style["roof"])
		if i == 1 and String(spec.get("blade_text", "")) != "":
			_blade_sign(trim, style, labels, front, base_y, height, size, String(spec["blade_text"]))
		base_y = top
	if bool(spec.get("rooftop", false)):
		_rooftop(trim, style, base_y, tiers[tiers.size() - 1]["size"], rng)
	root.height = base_y
	root.window_count = windows
	var wall_material := _wall_material(style, spec.get("tint", style["tint"]))
	var wall_mesh := MeshInstance3D.new()
	wall_mesh.name = "Walls"
	wall_mesh.mesh = walls.build()
	wall_mesh.material_override = wall_material
	root.add_child(wall_mesh)
	root.add_child(trim.build_node("Detail"))
	if not glow.is_empty():
		var lit := glow.build_node("LitWindows", true)
		var glow_material: BaseMaterial3D = ColorBatch.glow_material().duplicate()
		lit.material_override = glow_material
		root.glow_materials.append(glow_material)
		root.add_child(lit)
	for label in labels:
		root.add_child(label)
	root.triangle_count = walls.triangle_count() + trim.triangle_count() + glow.triangle_count()
	return root


static var _textures := {}


static func _wall_material(style: Dictionary, tint: Color) -> BaseMaterial3D:
	var key := String(style["texture"])
	if not _textures.has(key):
		_textures[key] = TexturesScript.concrete() if key == "concrete" else TexturesScript.brick()
	return TexturesScript.apply(ColorBatch.material(), _textures[key], float(style["tile"]), tint)


# ---- helpers -----------------------------------------------------------------------------

## A box lying against a face: u along the face, w out from the wall (to the box's middle), y up.
static func _fbox(batch: ColorBatch, n: Vector3, t: Vector3, half_depth: float, u: float, w: float, y: float, width: float, height: float, depth: float, color: Color) -> void:
	var center := n * (half_depth + w) + t * u + Vector3.UP * y
	var size := Vector3(absf(n.x) * depth + absf(t.x) * width, height, absf(n.z) * depth + absf(t.z) * width)
	batch.add_box(center, size, color)


static func _fquad(batch: ColorBatch, n: Vector3, t: Vector3, half_depth: float, u: float, w: float, y: float, width: float, height: float, color: Color) -> void:
	# Godot culls the back of a panel, and add_quad faces the way the right edge turns: so the right edge is -t here.
	batch.add_quad(n * (half_depth + w) + t * u + Vector3.UP * y, -t * (width / 2.0), Vector3.UP * (height / 2.0), color)


static func _windows(trim: ColorBatch, glow: ColorBatch, style: Dictionary, rng: RandomNumberGenerator, n: Vector3, t: Vector3, half_depth: float, length: float, bases: Array[float], first_floor: int, lite := false) -> int:
	var count := int((length - 2.0 * MARGIN) / BAY)
	if count < 1:
		return 0
	var made := 0
	var u0 := -(count - 1) * BAY / 2.0
	for f in range(first_floor, bases.size()):
		for k in count:
			var u := u0 + k * BAY
			var y := bases[f] + 0.85 + WINDOW_H / 2.0
			if rng.randf() < float(style["lit_share"]):
				_fquad(glow, n, t, half_depth, u, 0.04, y, WINDOW_W, WINDOW_H, style["glass_lit"])
			else:
				_fquad(trim, n, t, half_depth, u, 0.04, y, WINDOW_W, WINDOW_H, style["glass"])
			_fbox(trim, n, t, half_depth, u, 0.13, bases[f] + 0.79, WINDOW_W + 0.35, 0.12, 0.26, style["trim"])
			if not lite:
				_fbox(trim, n, t, half_depth, u, 0.07, y, 0.07, WINDOW_H, 0.05, style["frame"])
				_fbox(trim, n, t, half_depth, u, 0.1, bases[f] + 2.95, WINDOW_W + 0.3, 0.16, 0.2, style["trim"])
			made += 1
	return made


static func _belt(trim: ColorBatch, style: Dictionary, n: Vector3, t: Vector3, half_depth: float, length: float, y: float) -> void:
	_fbox(trim, n, t, half_depth, 0.0, 0.14, y, length + 0.4, 0.5, 0.3, style["band"])


## The roofline: a stepped cornice that projects, with a dark shadow strip under it.
static func _cornice(trim: ColorBatch, style: Dictionary, n: Vector3, t: Vector3, half_depth: float, length: float, top: float, heavy: bool, lite := false) -> void:
	var projection := 0.9 if heavy else 0.55
	_fbox(trim, n, t, half_depth, 0.0, projection / 2.0, top - 0.25, length + 2.0 * projection, 0.5, projection, style["trim"])
	if lite:
		return
	_fbox(trim, n, t, half_depth, 0.0, projection / 4.0 + 0.05, top - 0.7, length + projection, 0.4, projection / 2.0, style["trim_shadow"])
	if heavy:
		_fbox(trim, n, t, half_depth, 0.0, 0.1, top - 1.15, length + 0.6, 0.5, 0.2, style["band"])


## Big ground-floor windows and a striped awning over each, either side of the entrance.
static func _ground_windows(trim: ColorBatch, glow: ColorBatch, style: Dictionary, n: Vector3, t: Vector3, half_depth: float, length: float, keep_clear: float, lite := false) -> void:
	var count := int((length - 2.0 * MARGIN) / (BAY * 1.35))
	if count < 1:
		return
	var step := BAY * 1.35
	var u0 := -(count - 1) * step / 2.0
	var awnings: Array = style["awnings"]
	for k in count:
		var u := u0 + k * step
		if absf(u) < keep_clear:
			continue
		_fquad(glow, n, t, half_depth, u, 0.04, 2.15, 2.3, 3.0, style["glass_lit"].darkened(0.25))
		if not lite:
			_fbox(trim, n, t, half_depth, u, 0.06, 2.15, 0.08, 3.0, 0.05, style["frame"])
			_fbox(trim, n, t, half_depth, u, 0.1, 3.75, 2.6, 0.22, 0.22, style["trim"])
		_fbox(trim, n, t, half_depth, u, 0.14, 0.58, 2.7, 0.18, 0.3, style["trim"])
		_awning(trim, n, t, half_depth, u, 2.5, 3.7, 0.55, 1.15, awnings[k % awnings.size()], 4 if lite else 6)


## A slanted striped awning: stripes alternate across its width, with a short valance at the front edge.
static func _awning(trim: ColorBatch, n: Vector3, t: Vector3, half_depth: float, u: float, width: float, y_top: float, drop: float, projection: float, colors: Array, stripes := 6) -> void:
	for s in stripes:
		var u_a := u - width / 2.0 + width * s / float(stripes)
		var u_b := u - width / 2.0 + width * (s + 1) / float(stripes)
		var colour: Color = colors[s % 2]
		var a := n * (half_depth + 0.05) + t * u_a + Vector3.UP * y_top
		var b := n * (half_depth + 0.05) + t * u_b + Vector3.UP * y_top
		var c := n * (half_depth + projection) + t * u_b + Vector3.UP * (y_top - drop)
		var d := n * (half_depth + projection) + t * u_a + Vector3.UP * (y_top - drop)
		for pair in [[a, b, c], [a, c, d], [a, c, b], [a, d, c]]:
			trim.add_triangle(pair[0], pair[1], pair[2], colour)
		var v1 := n * (half_depth + projection) + t * u_a + Vector3.UP * (y_top - drop)
		var v2 := n * (half_depth + projection) + t * u_b + Vector3.UP * (y_top - drop)
		var v3 := v2 + Vector3.DOWN * 0.22
		var v4 := v1 + Vector3.DOWN * 0.22
		for pair in [[v1, v2, v3], [v1, v3, v4], [v1, v3, v2], [v1, v4, v3]]:
			trim.add_triangle(pair[0], pair[1], pair[2], colour)


## The main entrance: steps, stone columns, a flat canopy on top, double doors, lamps and the name.
static func _entrance(trim: ColorBatch, glow: ColorBatch, style: Dictionary, labels: Array[Label3D], n: Vector3, t: Vector3, half_depth: float, _ground_h: float, hotel_name: String) -> void:
	# Steps, widest at the bottom.
	_fbox(trim, n, t, half_depth, 0.0, 1.3, 0.09, 7.4, 0.18, 2.6, style["trim"])
	_fbox(trim, n, t, half_depth, 0.0, 0.95, 0.27, 6.8, 0.18, 1.9, style["trim"])
	_fbox(trim, n, t, half_depth, 0.0, 0.6, 0.45, 6.2, 0.18, 1.2, style["trim"])
	# The door frame, two leaves with glass, and a lit transom above.
	_fbox(trim, n, t, half_depth, 0.0, 0.12, 2.35, 3.1, 3.8, 0.24, style["frame"])
	for side: float in [-1.0, 1.0]:
		_fbox(trim, n, t, half_depth, side * 0.62, 0.2, 2.2, 1.14, 3.4, 0.1, style["door"])
		_fquad(glow, n, t, half_depth, side * 0.62, 0.26, 2.45, 0.74, 2.0, style["glass_lit"])
		_fbox(trim, n, t, half_depth, side * 0.62, 0.27, 1.0, 0.9, 0.5, 0.04, style["brass"])
	_fquad(glow, n, t, half_depth, 0.0, 0.2, 4.0, 2.7, 0.5, style["glass_lit"])
	# Columns carry the canopy; a heavy lintel sits over the doorway.
	for side: float in [-1.0, 1.0]:
		var base: Vector3 = n * (half_depth + 2.7) + t * (side * 3.45)
		trim.add_cylinder(base + Vector3.UP * 0.2, 0.5, 0.5, 0.4, style["band"], 10)
		trim.add_cylinder(base + Vector3.UP * 2.2, 0.34, 0.38, 3.6, style["trim"], 10)
		trim.add_cylinder(base + Vector3.UP * 4.1, 0.5, 0.5, 0.2, style["band"], 10)
	_fbox(trim, n, t, half_depth, 0.0, 0.45, 4.45, 8.2, 0.6, 0.9, style["trim"])
	_fbox(trim, n, t, half_depth, 0.0, 1.75, 4.2, 8.6, 0.32, 3.5, style["trim_shadow"])
	_fbox(trim, n, t, half_depth, 0.0, 3.45, 4.2, 8.7, 0.34, 0.14, style["brass"])
	_fbox(trim, n, t, half_depth, 0.0, 1.75, 4.4, 8.6, 0.12, 3.5, style["roof"])
	# Wall lanterns either side of the door.
	for side: float in [-1.0, 1.0]:
		var lantern: Vector3 = n * (half_depth + 0.35) + t * (side * 2.1) + Vector3.UP * 3.2
		trim.add_cylinder(lantern + Vector3.DOWN * 0.1, 0.05, 0.05, 0.4, style["frame"], 6)
		glow.add_sphere(lantern + Vector3.UP * 0.2, 0.2, style["glass_lit"], 8, 5)
	if hotel_name != "":
		var plaque := Label3D.new()
		plaque.text = hotel_name.to_upper()
		plaque.font_size = 64
		plaque.pixel_size = 0.0058
		plaque.modulate = style["sign_text"]
		plaque.shaded = false
		plaque.position = n * (half_depth + 3.58) + Vector3.UP * 4.37
		plaque.rotation.y = atan2(n.x, n.z)
		labels.append(plaque)


## Lettering across the crown, on a dark board with a brass rule, on every side of the top tier.
static func _crown_sign(trim: ColorBatch, style: Dictionary, labels: Array[Label3D], n: Vector3, t: Vector3, half_depth: float, length: float, top: float, text: String) -> void:
	var board_y := top - 2.0
	_fbox(trim, n, t, half_depth, 0.0, 0.07, board_y, length * 0.82, 1.5, 0.14, style["sign_board"])
	_fbox(trim, n, t, half_depth, 0.0, 0.1, board_y + 0.8, length * 0.82, 0.07, 0.2, style["brass"])
	_fbox(trim, n, t, half_depth, 0.0, 0.1, board_y - 0.8, length * 0.82, 0.07, 0.2, style["brass"])
	var label := Label3D.new()
	label.text = text.to_upper()
	label.font_size = 64
	label.pixel_size = 0.016
	label.modulate = style["sign_text"]
	label.shaded = false
	label.position = n * (half_depth + 0.2) + Vector3.UP * board_y
	label.rotation.y = atan2(n.x, n.z)
	labels.append(label)


## A tall vertical sign hanging off the front corner of the second tier, readable from both ways along the street.
static func _blade_sign(trim: ColorBatch, style: Dictionary, labels: Array[Label3D], front: Vector3, base_y: float, height: float, size: Vector2, text: String) -> void:
	var n := front
	var t := Vector3.UP.cross(n)
	var half_depth := (size.x if absf(n.x) > 0.5 else size.y) / 2.0
	var length := size.y if absf(n.x) > 0.5 else size.x
	var u := length / 2.0 - 0.9
	var y := base_y + height * 0.55
	var span := minf(7.0, height * 0.7)
	_fbox(trim, n, t, half_depth, u, 1.0, y, 1.3, span, 0.35, style["blade"])
	_fbox(trim, n, t, half_depth, u, 0.5, y + span / 2.0 - 0.3, 0.12, 0.12, 1.0, style["frame"])
	_fbox(trim, n, t, half_depth, u, 0.5, y - span / 2.0 + 0.3, 0.12, 0.12, 1.0, style["frame"])
	for side: float in [-1.0, 1.0]:
		var label := Label3D.new()
		label.text = "\n".join(text.to_upper().split(""))
		label.font_size = 64
		label.pixel_size = 0.0105
		label.line_spacing = 0.0
		label.modulate = style["sign_text"]
		label.shaded = false
		label.position = n * (half_depth + 1.0) + t * (u + side * 0.2) + Vector3.UP * y
		label.rotation.y = atan2(t.x * side, t.z * side)
		labels.append(label)


## A plain street door: a step, a dark frame, a leaf with a lit pane, a transom and a stone lintel.
static func _door(trim: ColorBatch, glow: ColorBatch, style: Dictionary, n: Vector3, t: Vector3, half_depth: float) -> void:
	_fbox(trim, n, t, half_depth, 0.0, 0.5, 0.09, 2.6, 0.18, 1.0, style["trim"])
	_fbox(trim, n, t, half_depth, 0.0, 0.1, 1.65, 1.9, 3.1, 0.2, style["frame"])
	_fbox(trim, n, t, half_depth, 0.0, 0.17, 1.5, 1.5, 2.8, 0.08, style["door"])
	_fquad(glow, n, t, half_depth, 0.0, 0.22, 2.0, 0.8, 1.2, style["glass_lit"])
	_fbox(trim, n, t, half_depth, 0.0, 0.14, 3.35, 2.4, 0.3, 0.28, style["trim"])


## Roller doors along a warehouse wall: a dark door in a stone frame for every ~7 m, with a few ribs.
static func _loading_doors(trim: ColorBatch, style: Dictionary, n: Vector3, t: Vector3, half_depth: float, length: float) -> void:
	var count := maxi(1, int(length / 7.0))
	var step := length / count
	var u0 := -length / 2.0 + step / 2.0
	for k in count:
		var u := u0 + k * step
		_fbox(trim, n, t, half_depth, u, 0.08, 2.35, 4.6, 4.7, 0.16, style["trim"])
		_fbox(trim, n, t, half_depth, u, 0.16, 2.2, 4.0, 4.4, 0.1, style["door"])
		for rib in 3:
			_fbox(trim, n, t, half_depth, u, 0.23, 1.0 + rib * 1.3, 3.9, 0.1, 0.05, style["frame"])


## Roof clutter that breaks the skyline: a stair housing, a chimney, sometimes a water tank on legs.
static func _rooftop(trim: ColorBatch, style: Dictionary, top: float, size: Vector2, rng: RandomNumberGenerator) -> void:
	var sx := (rng.randf() - 0.5) * (size.x - 5.0)
	var sz := (rng.randf() - 0.5) * (size.y - 5.0)
	trim.add_box(Vector3(sx, top + 0.24 + 1.2, sz), Vector3(2.6, 2.4, 2.6), style["trim_shadow"])
	trim.add_box(Vector3(-sx * 0.6, top + 0.24 + 1.6, -sz * 0.6), Vector3(0.9, 3.2, 0.9), style["band"])
	if rng.randf() < 0.5:
		var at := Vector3(-sx, top + 0.24, sz * 0.7)
		for lx in [-0.7, 0.7]:
			for lz in [-0.7, 0.7]:
				trim.add_box(at + Vector3(lx, 0.9, lz), Vector3(0.12, 1.8, 0.12), style["frame"])
		trim.add_cylinder(at + Vector3(0, 2.9, 0), 1.0, 1.0, 2.2, style["door"], 8)
