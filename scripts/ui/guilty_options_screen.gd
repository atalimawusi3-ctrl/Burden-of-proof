extends PanelContainer
## The client did it, and you know it. Four ways out. Emits `chosen(kind)` or `closed`.

signal chosen(kind: String)
signal closed

const UiKit := preload("res://scripts/ui/ui_kit.gd")

const OPTIONS := [
	{"id": "plead", "label": "Plead them down", "text": "A fair deal for an honest plea. A small fee, a small win, a clear conscience."},
	{"id": "facts", "label": "Defend only the facts", "text": "Make the state prove every word, and say nothing untrue yourself. You win only if its case is weak."},
	{"id": "tricks", "label": "Win by tricks", "text": "Plant doubt that is not real. Big fee, big risk of being found out, and it costs you your integrity either way."},
	{"id": "withdraw", "label": "Withdraw from the case", "text": "Walk away with no fee. Your conscience stays clean."},
]

var _client := ""


func configure(client_name: String) -> void:
	_client = client_name


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	var column := UiKit.column_in(scroll)
	column.add_child(UiKit.label("%s did it." % _client, 34))
	column.add_child(UiKit.label("You know it, and you cannot unknow it. What now?", 26))
	for option in OPTIONS:
		column.add_child(UiKit.label(String(option["text"]), 22))
		var b := UiKit.button(String(option["label"]))
		b.name = "Option_" + String(option["id"])
		b.pressed.connect(func(): chosen.emit(String(option["id"])))
		column.add_child(b)
	var back := UiKit.button("Not yet")
	back.name = "Back"
	back.pressed.connect(func(): closed.emit())
	column.add_child(back)
