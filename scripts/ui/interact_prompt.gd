extends PanelContainer
## "What a tap would do right here": a key badge with a pulsing ring, a verb and a short detail line.
## It sits low and centred. It never takes touches itself: the on-screen controls already turn a quick
## tap on the right side of the screen into "interact", and the E key does the same.

const GOLD := Color("#d9b45a")
const DIM := Color("#8d8574")

var verb_label: Label
var detail_label: Label
var badge: Control
var _badge_text := "E"
var _pulse := 0.0
var _available := true


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_bottom = -36.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.03, 0.82)
	style.border_color = GOLD.darkened(0.35)
	style.set_border_width_all(2)
	style.set_corner_radius_all(30)
	style.content_margin_left = 12.0
	style.content_margin_right = 26.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	badge = Control.new()
	badge.custom_minimum_size = Vector2(64, 64)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.draw.connect(_draw_badge)
	row.add_child(badge)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	verb_label = _label(28, Color("#f1e8cf"))
	detail_label = _label(20, DIM)
	col.add_child(verb_label)
	col.add_child(detail_label)
	_badge_text = "TAP" if OS.has_feature("mobile") else "E"


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## verb: what happens ("Enter court"). detail: a second line, may be empty.
## available: false greys the badge out when the action is not possible yet.
func show_prompt(verb: String, detail := "", available := true) -> void:
	verb_label.text = verb
	detail_label.text = detail
	detail_label.visible = detail != ""
	_available = available
	verb_label.add_theme_color_override("font_color", Color("#f1e8cf") if available else DIM)
	visible = true
	badge.queue_redraw()


func clear() -> void:
	visible = false


## The badge follows whatever you used last: a key press shows E, a touch shows TAP.
func _input(event: InputEvent) -> void:
	var text := _badge_text
	if event is InputEventKey and event.pressed:
		text = "E"
	elif event is InputEventScreenTouch and event.pressed:
		text = "TAP"
	if text != _badge_text:
		_badge_text = text
		badge.queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_pulse = fmod(_pulse + delta * 1.6, 1.0)
	badge.queue_redraw()


func _draw_badge() -> void:
	var c := badge.size / 2.0
	var color := GOLD if _available else DIM
	badge.draw_circle(c, 26.0, Color(0.1, 0.08, 0.05))
	badge.draw_arc(c, 26.0, 0.0, TAU, 40, color, 3.0, true)
	if _available:
		var ring := 26.0 + _pulse * 8.0
		badge.draw_arc(c, ring, 0.0, TAU, 40, Color(color, 1.0 - _pulse), 2.0, true)
	var font := ThemeDB.fallback_font
	var size := 22 if _badge_text.length() > 1 else 28
	var width := font.get_string_size(_badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	badge.draw_string(font, Vector2(c.x - width / 2.0, c.y + size * 0.35), _badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
