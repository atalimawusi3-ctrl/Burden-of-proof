extends RefCounted
## Street-level detail for the buildings: shop windows, doors, signs, awnings, stoops, garage doors
## and fire escapes, drawn over the plain ground floors of the city model. Everything is merged into
## two meshes (one lit, one for the shop windows that glow at night).

const ColorBatch := preload("res://scripts/world/color_batch.gd")

const NEAR := 0.7           ## a building's near edge, measured from its block's centre
const FAR := 10.5           ## its far (street-side) edge
const WIDTH := 9.8
const GROUND := 3.3         ## top of the ground floor
const FLOOR_HEIGHT := 3.3
const KEEP_CLEAR_OF_SITES := 6.5
## The imported ground-floor facade sits about 0.30 m proud of the block origin. Keep
## generated doors/windows just outside that surface so they do not float in front of it.
const FRONT := 0.36

const FRAME_COLORS := [Color("#2b2118"), Color("#26382f"), Color("#3a1f1d"), Color("#1f2a3a"), Color("#4a3a26")]
const SIGN_COLORS := [Color("#1d2a22"), Color("#3a1815"), Color("#1a2236"), Color("#2a2420"), Color("#3a3326"), Color("#16181a")]
const AWNINGS := [
	[Color("#6b2a24"), Color("#d8ccb0")], [Color("#2f4a3c"), Color("#d8ccb0")],
	[Color("#2b3a58"), Color("#cfc4a4")], [Color("#7a5a22"), Color("#d8ccb0")],
]
const CORNICE := Color("#b8ac92")
const CORNICE_SHADOW := Color("#6e6552")
const GLASS_DARK := Color("#1f2a33")
const GLASS_LIT := Color("#e8b865")
const GLASS_SHOP := Color("#66808f")   # daytime shop glass: reflects the sky instead of reading black
const GLASS_SHOP_LOW := Color("#3f5560")
const WALL_TRIM := Color("#a89d86")
const IRON := Color("#18181b")
const DOOR_COLORS := [Color("#4a2e1a"), Color("#1f3a2e"), Color("#4e1f1b"), Color("#222a45")]


## Builds the facades. `blocks` is a list of {"centre": Vector2, "heights": {"1,1": float, ...}}
## (the height of the building in each quadrant, keyed "sx,sz"); `sites` are Vector2 points to
## keep clear. Returns {"lit": MeshInstance3D, "glow": MeshInstance3D}.
static func build(blocks: Array, sites: Array, seed_value := 1947) -> Dictionary:
	var lit := ColorBatch.new()
	var glow := ColorBatch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for block in blocks:
		var centre: Vector2 = block["centre"]
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				var height: float = block["heights"].get("%d,%d" % [sx, sz], 0.0)
				if height < 6.0:
					continue
				# The two street-side faces of this building.
				for face in 2:
					var normal := Vector3(sx, 0, 0) if face == 0 else Vector3(0, 0, sz)
					var along_axis := Vector3(0, 0, sz) if face == 0 else Vector3(sx, 0, 0)
					var origin := Vector3(centre.x, 0, centre.y)
					if face == 0:
						origin += Vector3(sx * FAR, 0, sz * (NEAR + FAR) / 2.0)
					else:
						origin += Vector3(sx * (NEAR + FAR) / 2.0, 0, sz * FAR)
					var spot := Vector2(origin.x, origin.z)
					var rolled := rng.randf()
					var seed_for_face := rng.randi()
					if _near(spot, sites):
						continue
					_face(lit, glow, origin, normal, height, rolled, seed_for_face)
	return {"lit": lit.build_node("Facades"), "glow": _glow_node(glow)}


static func _near(p: Vector2, sites: Array) -> bool:
	for s in sites:
		if p.distance_to(s) < KEEP_CLEAR_OF_SITES:
			return true
	return false


static func _glow_node(glow: ColorBatch) -> MeshInstance3D:
	var node := glow.build_node("ShopGlow")
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	node.material_override = material
	return node


## One street-side wall. The local frame: x along the wall (tangent), y up, z out into the street.
static func _face(lit: ColorBatch, glow: ColorBatch, origin: Vector3, normal: Vector3, height: float, roll: float, seed_for_face: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_for_face
	var t := Vector3.UP.cross(normal)
	var wall := _Frame.new(origin, t, normal)
	var f := _Frame.new(origin + normal * FRONT, t, normal)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var frame_color: Color = FRAME_COLORS[rng.randi_range(0, FRAME_COLORS.size() - 1)]
	var door_color: Color = DOOR_COLORS[rng.randi_range(0, DOOR_COLORS.size() - 1)]
	var sign_color: Color = SIGN_COLORS[rng.randi_range(0, SIGN_COLORS.size() - 1)]
	# A band of trim separating the ground floor from the floors above.
	f.box(lit, Vector3(0, GROUND + 0.12, 0.12), Vector3(WIDTH, 0.24, 0.24), WALL_TRIM)
	if roll < 0.5:
		_shop(lit, glow, f, rng, side, frame_color, door_color, sign_color, 2)
	elif roll < 0.68:
		_shop(lit, glow, f, rng, side, frame_color, door_color, sign_color, 1)
	elif roll < 0.92:
		_stoop(lit, glow, f, rng, side, frame_color, door_color)
	else:
		_garage(lit, f, rng, side, frame_color, sign_color)
	_cornice(lit, wall, height)
	if rng.randf() < 0.12 and height > GROUND + 6.0:
		_fire_escape(lit, wall, -side * 3.6, height)


## The projecting stone cornice at the roofline: a deep band on brackets and a parapet cap above.
static func _cornice(lit: ColorBatch, wall, height: float) -> void:
	wall.box(lit, Vector3(0, height - 0.32, 0.38), Vector3(WIDTH + 0.2, 0.64, 0.76), CORNICE)
	wall.box(lit, Vector3(0, height - 0.7, 0.2), Vector3(WIDTH + 0.1, 0.18, 0.4), CORNICE_SHADOW)
	for i in 5:
		wall.box(lit, Vector3(-3.9 + i * 1.95, height - 0.95, 0.15), Vector3(0.42, 0.55, 0.3), CORNICE)
	wall.box(lit, Vector3(0, height + 0.18, 0.12), Vector3(WIDTH, 0.36, 0.24), CORNICE.darkened(0.12))


static func _window(lit: ColorBatch, glow: ColorBatch, f, u: float, y0: float, w: float, h: float, frame_color: Color, is_lit: bool, shop_rng: RandomNumberGenerator = null) -> void:
	var bar := 0.16
	# Four bars frame the glass; the glass sits 6 cm in front of the wall, behind the bars.
	f.box(lit, Vector3(u, y0 + h + bar / 2.0, 0.08), Vector3(w + 2.0 * bar, bar, 0.16), frame_color)
	f.box(lit, Vector3(u, y0 - bar / 2.0, 0.08), Vector3(w + 2.0 * bar, bar, 0.16), frame_color)
	f.box(lit, Vector3(u - w / 2.0 - bar / 2.0, y0 + h / 2.0, 0.08), Vector3(bar, h, 0.16), frame_color)
	f.box(lit, Vector3(u + w / 2.0 + bar / 2.0, y0 + h / 2.0, 0.08), Vector3(bar, h, 0.16), frame_color)
	var target: ColorBatch = glow if is_lit else lit
	f.quad(target, Vector3(u, y0 + h / 2.0, 0.06), w / 2.0, h / 2.0, GLASS_LIT if is_lit else (GLASS_SHOP if shop_rng != null else GLASS_DARK))
	if shop_rng != null:
		_shop_interior(lit, glow, f, u, y0, w, h, is_lit, shop_rng)
	# A mullion down the middle and a transom bar across the top make it read as a shop window.
	f.box(lit, Vector3(u, y0 + h / 2.0, 0.11), Vector3(0.08, h, 0.06), frame_color)
	# The bulkhead under the window and a stone sill.
	f.box(lit, Vector3(u, (y0 - bar) / 2.0, 0.1), Vector3(w + 2.0 * bar, y0 - bar, 0.2), frame_color.lightened(0.05))


static func _shop_interior(lit: ColorBatch, glow: ColorBatch, f, u: float, y0: float, w: float, h: float, is_lit: bool, rng: RandomNumberGenerator) -> void:
	# Cheap cues behind the glass: a darker lower half (the room), a counter, and a few goods on display.
	if not is_lit:
		f.quad(lit, Vector3(u, y0 + h * 0.28, 0.065), w / 2.0, h * 0.28, GLASS_SHOP_LOW)
	f.box(lit, Vector3(u, y0 + 0.5, 0.09), Vector3(w - 0.2, 0.08, 0.08), Color("#3a2c22"))   # counter edge
	var palette := [Color("#8c3b32"), Color("#2f5d6b"), Color("#b08d3c"), Color("#5b4a7a"), Color("#6b7a3a")]
	var count := maxi(2, int(w / 0.9))
	for i in count:
		var x := u - w / 2.0 + (i + 0.5) * w / count + rng.randf_range(-0.12, 0.12)
		var bh := rng.randf_range(0.25, 0.7)
		f.box(lit, Vector3(x, y0 + 0.54 + bh / 2.0, 0.085), Vector3(rng.randf_range(0.25, 0.5), bh, 0.07), palette[rng.randi_range(0, palette.size() - 1)])
	if not is_lit and rng.randf() < 0.5:
		f.quad(glow, Vector3(u + rng.randf_range(-w * 0.3, w * 0.3), y0 + h - 0.35, 0.07), 0.22, 0.1, Color("#d9a85a"))   # a dim hanging lamp


static func _door(lit: ColorBatch, glow: ColorBatch, f, u: float, y0: float, frame_color: Color, door_color: Color) -> void:
	f.box(lit, Vector3(u, y0 + 1.15, 0.06), Vector3(1.5, 2.3, 0.12), frame_color)
	f.quad(lit, Vector3(u, y0 + 1.1, 0.18), 0.55, 1.05, door_color)
	f.quad(glow, Vector3(u, y0 + 1.55, 0.23), 0.32, 0.5, GLASS_LIT)   # the little glass panel
	f.quad(lit, Vector3(u + 0.38, y0 + 1.05, 0.28), 0.04, 0.04, Color("#b08d3c"))   # handle


static func _sign(lit: ColorBatch, f, u: float, width: float, color: Color, rng: RandomNumberGenerator) -> void:
	f.box(lit, Vector3(u, GROUND - 0.42, 0.14), Vector3(width, 0.62, 0.14), color)
	var letter := color.lightened(0.6) if color.get_luminance() < 0.5 else color.darkened(0.65)
	# Painted lettering, suggested with a few light blocks.
	var x := u - width / 2.0 + 0.4
	while x < u + width / 2.0 - 0.5:
		var glyph_w := rng.randf_range(0.2, 0.45)
		f.quad(lit, Vector3(x + glyph_w / 2.0, GROUND - 0.42, 0.27), glyph_w / 2.0, 0.17, letter)
		x += glyph_w + rng.randf_range(0.1, 0.18)


static func _awning(lit: ColorBatch, f, u: float, width: float, pair: Array) -> void:
	var stripes := int(width / 0.5)
	var stripe_w := width / stripes
	for i in stripes:
		var x := u - width / 2.0 + stripe_w * (i + 0.5)
		# Slopes from the wall (high) out to the street (low).
		f.slanted(lit, Vector3(x, 2.75, 0.1), stripe_w / 2.0, 0.8, 0.4, pair[i % 2])


static func _shop(lit: ColorBatch, glow: ColorBatch, f, rng: RandomNumberGenerator, side: float, frame_color: Color, door_color: Color, sign_color: Color, windows: int) -> void:
	_door(lit, glow, f, 3.6 * side, 0.0, frame_color, door_color)
	var lit_chance := 0.65
	if windows == 2:
		_window(lit, glow, f, -2.9 * side, 0.55, 2.6, 1.9, frame_color, rng.randf() < lit_chance, rng)
		_window(lit, glow, f, 0.2 * side, 0.55, 2.6, 1.9, frame_color, rng.randf() < lit_chance, rng)
		_sign(lit, f, -1.35 * side, 6.4, sign_color, rng)
		if rng.randf() < 0.5:
			_awning(lit, f, -1.35 * side, 6.4, AWNINGS[rng.randi_range(0, AWNINGS.size() - 1)])
	else:
		_window(lit, glow, f, -1.4 * side, 0.55, 5.2, 1.9, frame_color, rng.randf() < lit_chance, rng)
		_sign(lit, f, -1.4 * side, 5.8, sign_color, rng)


static func _stoop(lit: ColorBatch, glow: ColorBatch, f, rng: RandomNumberGenerator, side: float, frame_color: Color, door_color: Color) -> void:
	# An apartment entrance up a few steps, with two barred windows.
	for i in 3:
		f.box(lit, Vector3(2.8 * side, 0.15 + i * 0.3, 0.35 + (2 - i) * 0.25), Vector3(2.4, 0.3, 0.5), Color("#8a8278"))
	_door(lit, glow, f, 2.8 * side, 0.9, frame_color, door_color)
	f.box(lit, Vector3(2.8 * side, 3.1, 0.35), Vector3(2.0, 0.12, 0.8), WALL_TRIM)   # a little hood over the door
	for u in [-3.3, -0.6]:
		_window(lit, glow, f, u * side, 0.9, 1.6, 1.7, frame_color, rng.randf() < 0.5)
		for bar in 4:
			f.quad(lit, Vector3(u * side - 0.6 + bar * 0.4, 1.75, 0.2), 0.02, 0.85, IRON)


static func _garage(lit: ColorBatch, f, rng: RandomNumberGenerator, side: float, frame_color: Color, sign_color: Color) -> void:
	f.box(lit, Vector3(-0.8 * side, 1.5, 0.06), Vector3(4.6, 3.0, 0.12), frame_color)
	for i in 6:
		f.quad(lit, Vector3(-0.8 * side, 0.25 + i * 0.5, 0.19), 2.15, 0.22, Color("#5b5f63").darkened(0.08 * (i % 2)))
	_sign(lit, f, 3.3 * side, 2.4, sign_color, rng)


static func _fire_escape(lit: ColorBatch, f, u: float, height: float) -> void:
	var y := GROUND + 1.2
	var top := minf(height - 1.5, GROUND + 1.2 + 3.0 * FLOOR_HEIGHT)
	while y <= top:
		f.box(lit, Vector3(u, y, 0.55), Vector3(2.4, 0.07, 1.1), IRON)                 # platform
		f.box(lit, Vector3(u, y + 0.5, 1.07), Vector3(2.4, 0.9, 0.04), IRON)           # front rail
		for end in [-1.0, 1.0]:
			f.box(lit, Vector3(u + end * 1.18, y + 0.5, 0.55), Vector3(0.04, 0.9, 1.1), IRON)
		if y + FLOOR_HEIGHT <= top:
			f.stair(lit, Vector3(u, y + FLOOR_HEIGHT / 2.0, 0.55), FLOOR_HEIGHT, IRON)
		y += FLOOR_HEIGHT


## Converts positions and sizes from a wall's local frame (x along the wall, y up, z out) to the world.
class _Frame:
	var origin: Vector3
	var t: Vector3
	var n: Vector3
	var basis: Basis
	## +1, or -1 on the walls whose frame is a mirror image (tangent x up is not the normal). A one-sided
	## panel built the normal way would face into the wall there and vanish, so its width flips instead.
	var _hand := 1.0

	func _init(o: Vector3, tangent: Vector3, normal: Vector3) -> void:
		origin = o
		_hand = -1.0 if tangent.cross(Vector3.UP).dot(normal) < 0.0 else 1.0
		t = tangent
		n = normal
		basis = Basis(tangent, Vector3.UP, normal)

	func world(local: Vector3) -> Vector3:
		return origin + basis * local

	func box(b: ColorBatch, local: Vector3, size: Vector3, color: Color) -> void:
		if size.x <= 0.0:
			return
		b.add_box(world(local), size, color, basis)

	func quad(b: ColorBatch, local: Vector3, half_w: float, half_h: float, color: Color) -> void:
		b.add_quad(world(local), basis * Vector3(half_w * _hand, 0, 0), basis * Vector3(0, half_h, 0), color)

	## A strip of awning: starts at `local` (high, against the wall) and slopes out and down.
	func slanted(b: ColorBatch, local: Vector3, half_w: float, run: float, drop: float, color: Color) -> void:
		var slope := Vector3(0, -drop, run)
		var mid := local + slope / 2.0
		b.add_quad(world(mid), basis * Vector3(half_w * _hand, 0, 0), basis * (-slope / 2.0), color)

	## A thin box tilted so it climbs along the wall (a fire-escape stair).
	func stair(b: ColorBatch, local: Vector3, rise: float, color: Color) -> void:
		var angle := deg_to_rad(50.0)
		var length := rise / sin(angle)
		b.add_box(world(local), Vector3(length, 0.06, 0.7), color, basis * Basis(Vector3.BACK, angle))
