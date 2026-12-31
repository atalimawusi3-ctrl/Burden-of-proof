extends PanelContainer
## A scene of the crime with marked spots. Tap a spot to search it. Some spots take an hour.
## The screen only asks (`spot_chosen`); the case manager answers through show_result().

signal spot_chosen(spot_id: String)
signal closed

const UiKit := preload("res://scripts/ui/ui_kit.gd")

var _scene: Dictionary = {}
var _done: Dictionary = {}     ## spot id -> what was found
var _column: VBoxContainer


func configure(scene: Dictionary, searched: Dictionary) -> void:
	_scene = scene
	_done = searched.duplicate()


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	_column = UiKit.column_in(scroll)
	_render()


func show_result(spot_id: String, text: String) -> void:
	_done[spot_id] = text
	_render()


func _render() -> void:
	for child in _column.get_children():
		child.queue_free()
	_column.add_child(UiKit.label("Search " + String(_scene["name"]), 34))
	_column.add_child(UiKit.label("Tap a spot to search it. Spots marked with a clock take an hour.", 22))
	for spot in _scene["spots"]:
		var id := String(spot["id"])
		if _done.has(id):
			_column.add_child(UiKit.label("%s: %s" % [_first_up(String(spot["label"])), String(_done[id])], 24))
			continue
		var caption := _first_up(String(spot["label"]))
		if float(spot["cost"]) > 0.0:
			caption += "  (1 hour)"
		var b := UiKit.button(caption)
		b.name = "Spot_" + id
		b.pressed.connect(func(): spot_chosen.emit(id))
		_column.add_child(b)
	var leave := UiKit.button("Leave")
	leave.name = "Leave"
	leave.pressed.connect(func(): closed.emit())
	_column.add_child(leave)


func _first_up(text: String) -> String:
	return text.substr(0, 1).to_upper() + text.substr(1)
