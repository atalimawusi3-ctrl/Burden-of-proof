extends Control
## On-screen controls: virtual joystick on the left, drag to look on the right,
## and a quick tap on the right to interact. Feeds the GameInput autoload.

const JOY_RADIUS := 110.0
const LEFT_ZONE := 0.45  ## fraction of screen width reserved for the joystick
const TAP_MAX_TIME := 0.25  ## seconds
const TAP_MAX_MOVE := 20.0  ## pixels

var input: Node

const BUTTON_RADIUS := 44.0
const BUTTON_MARGIN := 70.0

var _joy_finger := -1
var _run_finger := -1
var _jump_finger := -1
var _joy_origin := Vector2.ZERO
var _joy_knob := Vector2.ZERO
var _look_finger := -1
var _look_start_time := 0.0
var _look_moved := 0.0


func _ready() -> void:
	if input == null:
		input = get_node_or_null("/root/GameInput")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_drag(event)


## Centres of the two buttons in the bottom-right corner: JUMP lowest, RUN above it.
func _jump_button() -> Vector2:
	var size := get_viewport_rect().size
	return Vector2(size.x - BUTTON_MARGIN - BUTTON_RADIUS, size.y - BUTTON_MARGIN - BUTTON_RADIUS)


func _run_button() -> Vector2:
	return _jump_button() - Vector2(0.0, BUTTON_RADIUS * 2.0 + 24.0)


func _on_touch(event: InputEventScreenTouch) -> void:
	var width := get_viewport_rect().size.x
	if event.pressed and event.position.distance_to(_jump_button()) <= BUTTON_RADIUS * 1.3:
		input.request_jump()
		_jump_finger = event.index
		input.touch_handbrake = true
		queue_redraw()
		return
	if not event.pressed and event.index == _jump_finger:
		_jump_finger = -1
		input.touch_handbrake = false
		queue_redraw()
		return
	if event.pressed and event.position.distance_to(_run_button()) <= BUTTON_RADIUS * 1.3:
		_run_finger = event.index
		input.touch_sprint = true
		queue_redraw()
		return
	if not event.pressed and event.index == _run_finger:
		_run_finger = -1
		input.touch_sprint = false
		queue_redraw()
		return
	if event.pressed:
		if event.position.x < width * LEFT_ZONE:
			if _joy_finger == -1:
				_joy_finger = event.index
				_joy_origin = event.position
				_joy_knob = event.position
		elif _look_finger == -1:
			_look_finger = event.index
			_look_start_time = Time.get_ticks_msec() / 1000.0
			_look_moved = 0.0
	else:
		if event.index == _joy_finger:
			_joy_finger = -1
			input.touch_move = Vector2.ZERO
		elif event.index == _look_finger:
			var elapsed := Time.get_ticks_msec() / 1000.0 - _look_start_time
			if elapsed <= TAP_MAX_TIME and _look_moved <= TAP_MAX_MOVE:
				input.request_interact()
			_look_finger = -1
	queue_redraw()


func _on_drag(event: InputEventScreenDrag) -> void:
	if event.index == _joy_finger:
		var offset := event.position - _joy_origin
		input.touch_move = (offset / JOY_RADIUS).limit_length(1.0)
		_joy_knob = _joy_origin + offset.limit_length(JOY_RADIUS)
		queue_redraw()
	elif event.index == _look_finger:
		_look_moved += event.relative.length()
		input.add_touch_look(event.relative)


func _draw() -> void:
	for pair in [[_jump_button(), "JUMP", _jump_finger != -1], [_run_button(), "RUN", _run_finger != -1]]:
		draw_circle(pair[0], BUTTON_RADIUS, Color(1, 1, 1, 0.3 if pair[2] else 0.12))
		draw_arc(pair[0], BUTTON_RADIUS, 0.0, TAU, 32, Color(1, 1, 1, 0.4), 2.0)
		var font := ThemeDB.fallback_font
		var label: String = pair[1]
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(font, pair[0] + Vector2(-width / 2.0, 6.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.75))
	if _joy_finger == -1:
		return
	draw_circle(_joy_origin, JOY_RADIUS, Color(1, 1, 1, 0.1))
	draw_arc(_joy_origin, JOY_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 2.0)
	draw_circle(_joy_knob, JOY_RADIUS * 0.4, Color(1, 1, 1, 0.3))
