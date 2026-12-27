extends Control
## The rolling credits: white text on black, scrolling up. Tap, or press Space, Enter or E, to
## roll faster while held; Skip ends it. The lines come from data/story/credits.json, so credits
## for new characters and voices are added there.

signal finished

const DATA_PATH := "res://data/story/credits.json"
const GOLD := Color("#d9b45a")
const PAPER := Color("#f1e8cf")
const DIM := Color("#8d8574")
const FAST := 4.0

var done := false
var speed := 46.0  ## pixels per second at normal speed
var offset := 0.0  ## how far the text has risen

var _column: VBoxContainer
var _fast := false
var _skip: Button


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 10)
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_column)
	_skip = Button.new()
	_skip.text = "Skip"
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_skip.offset_left = -110
	_skip.offset_top = 14
	_skip.offset_right = -14
	_skip.offset_bottom = 58
	_skip.pressed.connect(end)
	add_child(_skip)
	ready.connect(_start, CONNECT_ONE_SHOT)


static func load_data() -> Dictionary:
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary else {}


func _start() -> void:
	var data := load_data()
	speed = float(data.get("speed", speed))
	for line in data.get("lines", []):
		_add_line(line)
	# Start with the text just below the screen.
	offset = -size.y
	_layout()


func _add_line(line: Dictionary) -> void:
	match String(line.get("t", "")):
		"title":
			_column.add_child(_label(String(line["text"]), 54, GOLD))
		"heading":
			_column.add_child(_label(String(line["text"]).to_upper(), 30, GOLD))
		"text":
			_column.add_child(_label(String(line["text"]), 22, PAPER))
		"gap":
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(0, 40 * int(line.get("n", 1)))
			_column.add_child(gap)
		"credit":
			_column.add_child(_label(String(line.get("what", "")), 22, PAPER))
			_column.add_child(_label("\"%s\" by %s" % [line.get("title", ""), line.get("by", "")], 18, DIM))
			_column.add_child(_label("%s, %s" % [line.get("licence", ""), line.get("where", "")], 16, DIM))
			var small := Control.new()
			small.custom_minimum_size = Vector2(0, 18)
			_column.add_child(small)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _layout() -> void:
	var width := minf(size.x - 40.0, 720.0)
	_column.size = Vector2(width, 0)
	_column.position = Vector2((size.x - width) * 0.5, size.y - offset)


func _process(delta: float) -> void:
	if done:
		return
	offset += speed * delta * (FAST if _fast else 1.0)
	_layout()
	# Ends once the last line has risen above the top of the screen.
	var text_height := _column.get_combined_minimum_size().y
	if text_height > 0.0 and offset > size.y + text_height:
		end()


func end() -> void:
	if done:
		return
	done = true
	finished.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		_fast = event.pressed
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_E]:
		_fast = event.pressed
