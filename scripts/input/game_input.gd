extends Node
## Single input layer. Keyboard and touch both feed the same game actions,
## so gameplay code never reads raw devices.
## Registered as the autoload "GameInput".

signal interact_requested

const DEADZONE := 0.15
const KEY_LOOK_SPEED := 2.0  ## radians per second for arrow-key look
const TOUCH_LOOK_SENSITIVITY := 0.005  ## radians per pixel of drag

## Keyboard bindings (physical keys, so they work on any layout).
const KEY_ACTIONS := {
	"move_forward": KEY_W,
	"move_back": KEY_S,
	"move_left": KEY_A,
	"move_right": KEY_D,
	"look_left": KEY_LEFT,
	"look_right": KEY_RIGHT,
	"look_up": KEY_UP,
	"look_down": KEY_DOWN,
	"interact": KEY_E,
	"sprint": KEY_SHIFT,
	"jump": KEY_SPACE,
}

## Set by the on-screen joystick, each axis from -1 to 1.
var touch_move := Vector2.ZERO

## Set by the on-screen RUN button (held).
var touch_sprint := false
## Set by the on-screen JUMP button while it is held (the handbrake when driving).
var touch_handbrake := false
var _jump_requested := false

## True while a full-screen overlay (case desk, notebook, courtroom) is open.
## Movement, look and interact are ignored so the player stands still.
var locked := false:
	set(value):
		locked = value
		if locked:
			_touch_look = Vector2.ZERO

var _touch_look := Vector2.ZERO


func _ready() -> void:
	register_actions()


func register_actions() -> void:
	for action in KEY_ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, DEADZONE)
		var event := InputEventKey.new()
		event.physical_keycode = KEY_ACTIONS[action]
		InputMap.action_add_event(action, event)


## Movement input, x = right, y = back (forward is negative y). Length is at most 1.
func get_move_vector() -> Vector2:
	if locked:
		return Vector2.ZERO
	var move := touch_move
	if move.length() < DEADZONE:
		move = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return move.limit_length(1.0)


## Look change this frame in radians: x = turn right, y = look down.
## Touch drag is consumed by this call.
func get_look_delta(delta: float) -> Vector2:
	if locked:
		_touch_look = Vector2.ZERO
		return Vector2.ZERO
	var keys := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	var look := keys * KEY_LOOK_SPEED * delta + _touch_look * TOUCH_LOOK_SENSITIVITY
	_touch_look = Vector2.ZERO
	return look


func add_touch_look(pixels: Vector2) -> void:
	_touch_look += pixels


func request_interact() -> void:
	if locked:
		return
	interact_requested.emit()


func _process(_delta: float) -> void:
	if not locked and Input.is_action_just_pressed("interact"):
		interact_requested.emit()
	if not locked and Input.is_action_just_pressed("jump"):
		_jump_requested = true


## True while the player holds run (Shift on a keyboard, the RUN button on touch).
func is_sprinting() -> bool:
	if locked:
		return false
	return touch_sprint or Input.is_action_pressed("sprint")


func request_jump() -> void:
	if not locked:
		_jump_requested = true


## Returns true once per jump press, and clears it.
func consume_jump() -> bool:
	var requested := _jump_requested and not locked
	_jump_requested = false
	return requested
