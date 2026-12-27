extends RefCounted
## The look shared by the in-game books: cream paper, dark ink, leather and brass.

const PAPER := Color("#e9dfc4")
const PAPER_DARK := Color("#d6c8a4")
const PAPER_EDGE := Color("#9c8a66")
const INK := Color("#2a211a")
const INK_FAINT := Color("#6f604b")
const STAMP_RED := Color("#8c2b22")
const DESK_WOOD := Color("#23140c")
const BRASS := Color("#b08d3c")

static var _serif: SystemFont
static var _typed: SystemFont


static func serif() -> Font:
	if _serif == null:
		_serif = SystemFont.new()
		_serif.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Book Antiqua",
				"Times New Roman", "Noto Serif", "DejaVu Serif", "serif"])
	return _serif


static func typed_font() -> Font:
	if _typed == null:
		_typed = SystemFont.new()
		_typed.font_names = PackedStringArray(["Courier New", "Liberation Mono", "Noto Sans Mono",
				"DejaVu Sans Mono", "monospace"])
	return _typed


# ---- text ----------------------------------------------------------------

static func _label(text: String, size: int, color: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func heading(text: String) -> Label:
	return _label(text, 32, INK, serif())


static func subheading(text: String) -> Label:
	return _label(text, 24, INK_FAINT, serif())


static func body(text: String) -> Label:
	return _label(text, 22, INK, serif())


static func typed(text: String) -> Label:
	return _label(text, 20, INK, typed_font())


static func note(text: String) -> Label:
	return _label(text, 19, INK_FAINT, serif())


static func rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(INK_FAINT, 0.5)
	r.custom_minimum_size = Vector2(0, 2)
	return r


static func gap(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c


# ---- controls ------------------------------------------------------------

static func flat(bg: Color, border: Color, radius := 6, border_width := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 8.0
	s.content_margin_bottom = 8.0
	return s


static func _style_button(b: Button, normal: StyleBoxFlat, hover: StyleBoxFlat, pressed: StyleBoxFlat, text_color: Color) -> void:
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_stylebox_override("disabled", flat(normal.bg_color.darkened(0.06), Color(normal.border_color, 0.4)))
	b.add_theme_font_override("font", serif())
	b.add_theme_font_size_override("font_size", 22)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(color_name, text_color)
	b.add_theme_color_override("font_disabled_color", Color(text_color, 0.45))


## A button that looks like a label pasted on the page. stamp = red ink for serious actions.
static func ink_button(text: String, stamp := false) -> Button:
	var b := Button.new()
	b.text = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(0, 62)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var edge := STAMP_RED if stamp else INK
	_style_button(b, flat(PAPER_DARK, edge), flat(PAPER.lightened(0.12), edge), flat(PAPER_EDGE.lightened(0.25), edge), edge)
	return b


## Brass-edged button for the bar under the book.
static func brass_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 60)
	_style_button(b, flat(BRASS.darkened(0.35), BRASS), flat(BRASS.darkened(0.2), BRASS.lightened(0.2)),
			flat(BRASS.darkened(0.5), BRASS), Color("#f0e2b4"))
	return b


## A ribbon tab sticking out of the book's edge.
static func tab_button(text: String, color: Color, selected: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 58)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var base := color if selected else color.darkened(0.35)
	var edge := Color(1, 1, 1, 0.55) if selected else Color(0, 0, 0, 0.5)
	var normal := flat(base, edge, 8, 2)
	normal.corner_radius_top_left = 2
	normal.corner_radius_bottom_left = 2
	_style_button(b, normal, flat(color.lightened(0.1), edge, 8, 2), flat(color.darkened(0.2), edge, 8, 2), Color("#f6efd8"))
	return b


static func seed_field(placeholder: String) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.custom_minimum_size = Vector2(0, 58)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s := StyleBoxFlat.new()
	s.bg_color = Color(1, 1, 1, 0.25)
	s.border_color = INK_FAINT
	s.border_width_bottom = 2
	s.content_margin_left = 10.0
	s.content_margin_right = 10.0
	s.content_margin_top = 8.0
	s.content_margin_bottom = 8.0
	e.add_theme_stylebox_override("normal", s)
	e.add_theme_stylebox_override("focus", s)
	e.add_theme_font_override("font", typed_font())
	e.add_theme_font_size_override("font_size", 22)
	e.add_theme_color_override("font_color", INK)
	e.add_theme_color_override("font_placeholder_color", Color(INK_FAINT, 0.7))
	e.add_theme_color_override("caret_color", INK)
	return e


# ---- page structure ------------------------------------------------------

## Returns [scroll, column]: put page content in the column; long pages scroll.
static func page_column() -> Array:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	scroll.add_child(column)
	return [scroll, column]


## A page with faint ruled lines, optionally with a short note at the top.
static func blank_page(text := "") -> Control:
	var page := Control.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.draw.connect(func():
		var y := 44.0
		while y < page.size.y:
			page.draw_line(Vector2(0, y), Vector2(page.size.x, y), Color(0.45, 0.38, 0.28, 0.28), 1.0)
			y += 38.0)
	page.resized.connect(page.queue_redraw)
	if text != "":
		var note_label := note(text)
		note_label.position = Vector2(0, 4)
		note_label.size = Vector2(300, 40)
		note_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
		page.add_child(note_label)
	return page


## Puts content on a page of faint ruled lines, like writing paper.
static func ruled_page(content: Control) -> Control:
	var page := blank_page()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_child(content)
	return page


## Darkens the edges of the screen so the book is lit like a pool of lamplight.
static func vignette() -> TextureRect:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gradient.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.05), Color(0, 0, 0, 0.7)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.anchor_right = 1.0
	rect.anchor_bottom = 1.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
