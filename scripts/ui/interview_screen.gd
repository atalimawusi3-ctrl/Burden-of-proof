extends PanelContainer
## Questioning a witness or the client. Pick a tone for each question: push, press or gentle.
## The screen only asks (`tone_chosen`); the case manager answers through show_reply().

signal tone_chosen(tone: String)
signal closed

const UiKit := preload("res://scripts/ui/ui_kit.gd")
const Interview := preload("res://scripts/cases/interview.gd")

var _person: Dictionary = {}
var _opening := ""
var _clammed := false
var _lines: Array = []
var _column: VBoxContainer


## person: {name, demeanour}; clammed: they will not talk today.
func configure(person: Dictionary, opening: String, clammed: bool, earlier: Array = []) -> void:
	_person = person
	_opening = opening
	_clammed = clammed
	_lines = earlier.duplicate()


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	_column = UiKit.column_in(scroll)
	_render()


func show_reply(tone: String, result: Dictionary) -> void:
	_lines.append("You (%s)" % Interview.tone_label(tone).to_lower())
	_lines.append(String(result["text"]))
	if String(result["event"]) == "clam" or String(result["event"]) == "closed":
		_clammed = true
	_render()


func lines() -> Array:
	return _lines


func is_clammed() -> bool:
	return _clammed


func _render() -> void:
	for child in _column.get_children():
		child.queue_free()
	_column.add_child(UiKit.label(String(_person["name"]), 34))
	_column.add_child(UiKit.label(String(_person.get("demeanour", "")), 22))
	_column.add_child(UiKit.label(_opening, 26))
	for line in _lines:
		_column.add_child(UiKit.label(String(line), 26))
	if _clammed:
		_column.add_child(UiKit.label("%s has had enough for today. Try again tomorrow." % _person["name"], 24))
	else:
		_column.add_child(UiKit.label("How do you ask the next question?", 24))
		for tone in Interview.TONES:
			var b := UiKit.button("%s: %s" % [Interview.tone_label(tone), Interview.tone_hint(tone)])
			b.name = "Tone_" + String(tone)
			b.pressed.connect(func(): tone_chosen.emit(tone))
			_column.add_child(b)
	var done := UiKit.button("Done")
	done.name = "Done"
	done.pressed.connect(func(): closed.emit())
	_column.add_child(done)
