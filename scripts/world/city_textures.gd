extends RefCounted
## Small procedural textures for the city, drawn once at start-up (no image files to ship):
## brick for the walls, asphalt for the road and concrete for the pavements. They are applied
## with triplanar mapping, so the model needs no UV coordinates. Each one multiplies the colours
## already painted into the model, so they are kept light and use mid values.

const SIZE := 256


static func brick() -> ImageTexture:
	var img := Image.create(SIZE, SIZE, true, Image.FORMAT_RGB8)
	var course_h := 16
	var brick_w := 64
	for y in SIZE:
		var course := y / course_h
		var row_y := y % course_h
		var shift := (brick_w / 2) if course % 2 == 1 else 0
		for x in SIZE:
			var bx := (x + shift) % SIZE
			var col := bx / brick_w
			var in_x := bx % brick_w
			var mortar := row_y < 2 or in_x < 2
			var v: float
			if mortar:
				v = 0.93 - _hash(x, y, 3) * 0.05
			else:
				var shade := 0.74 + _hash(col, course, 11) * 0.2
				# Each brick is a little darker toward its bottom edge and speckled.
				v = shade - float(row_y) / course_h * 0.04 + (_hash(x, y, 5) - 0.5) * 0.06
			img.set_pixel(x, y, Color(v, v * 0.97, v * 0.94))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func asphalt() -> ImageTexture:
	var img := Image.create(SIZE, SIZE, true, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var grain := 0.78 + (_hash(x, y, 1) - 0.5) * 0.16
			# Broad dark and light patches, like patched tarmac and tyre wear.
			grain += (_value_noise(x, y, 48) - 0.5) * 0.14
			img.set_pixel(x, y, Color(grain, grain, grain * 1.02))
	# A few hairline cracks.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for crack in 5:
		var p := Vector2(rng.randf() * SIZE, rng.randf() * SIZE)
		var angle := rng.randf() * TAU
		for step in 70:
			angle += rng.randf_range(-0.35, 0.35)
			p += Vector2.from_angle(angle) * 1.6
			img.set_pixel(posmod(int(p.x), SIZE), posmod(int(p.y), SIZE), Color(0.42, 0.42, 0.43))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func concrete() -> ImageTexture:
	var img := Image.create(SIZE, SIZE, true, Image.FORMAT_RGB8)
	var slab := SIZE / 2
	for y in SIZE:
		for x in SIZE:
			var v := 0.86 + (_hash(x, y, 2) - 0.5) * 0.08 + (_value_noise(x, y, 40) - 0.5) * 0.08
			# Each slab is a touch different, with a dark joint around it.
			v += (_hash(x / slab, y / slab, 9) - 0.5) * 0.1
			if x % slab < 2 or y % slab < 2:
				v = 0.52
			img.set_pixel(x, y, Color(v, v, v * 0.98))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A material that draws `texture` over the surface in world space, `tile` metres per repeat,
## keeping the model's own vertex colours (and an optional tint).
static func apply(material: BaseMaterial3D, texture: Texture2D, tile: float, tint := Color.WHITE) -> BaseMaterial3D:
	var out: BaseMaterial3D = material.duplicate()
	out.albedo_texture = texture
	out.albedo_color = tint
	out.uv1_triplanar = true
	out.uv1_world_triplanar = true
	out.uv1_scale = Vector3.ONE / tile
	out.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return out


static func _hash(x: int, y: int, salt: int) -> float:
	var h := (x * 374761393 + y * 668265263 + salt * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float((h ^ (h >> 16)) & 0xffff) / 65535.0


## Smooth noise on a SIZE-wide tile that repeats seamlessly.
static func _value_noise(x: int, y: int, cell: int) -> float:
	var cells := SIZE / cell
	var gx := float(x) / cell
	var gy := float(y) / cell
	var x0 := int(gx)
	var y0 := int(gy)
	var fx := smoothstep(0.0, 1.0, gx - x0)
	var fy := smoothstep(0.0, 1.0, gy - y0)
	var a := _hash(x0 % cells, y0 % cells, 4)
	var b := _hash((x0 + 1) % cells, y0 % cells, 4)
	var c := _hash(x0 % cells, (y0 + 1) % cells, 4)
	var d := _hash((x0 + 1) % cells, (y0 + 1) % cells, 4)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)
