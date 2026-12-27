extends Control
## The trial HUD, drawn over the 3D courtroom. The meters stay pinned along the top; the
## narration and the choices sit on a paper panel along the bottom, and only the choices scroll.
## Touch: tap a choice. Keyboard: number keys 1-9 pick the numbered choice.
## `staged(kind, data)` tells the 3D courtroom what to show (camera cuts, gavel, jury reactions).

signal finished(verdict: Dictionary)
signal staged(kind: String, data: Dictionary)

const GameData = preload("res://scripts/cases/game_data.gd")
const CourtroomState = preload("res://scripts/cases/courtroom_state.gd")
const BookKit = preload("res://scripts/ui/book_kit.gd")

const JURY_COLOR := Color("#c9a64a")
const PATIENCE_COLOR := Color("#b5563a")
const PANEL_HEIGHT_RATIO := 0.42

var _case: Dictionary
var _collected: Array
var _state
var _jury_bar: ProgressBar
var _patience_bar: ProgressBar
var _info: Label
var _event: Label
var _scroll: ScrollContainer
var _choices: VBoxContainer
var _buttons: Array[Button] = []
var _counters: Array = []
var _header: Control
var _panel: Control


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func setup(case_data: Dictionary, collected: Array) -> void:
	_case = case_data
	_collected = collected
	_state = CourtroomState.new(case_data)
	_build_header()
	_build_panel()
	_event.text = "%s for the People. The court is in session." % case_data["prosecutor"]["name"]
	_refresh()
	staged.emit("open", {})


func _build_header() -> void:
	var box := PanelContainer.new()
	box.name = "Header"
	box.anchor_right = 1.0
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", BookKit.flat(Color(0.05, 0.04, 0.03, 0.82), BookKit.BRASS.darkened(0.3), 0, 2))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	box.add_child(col)
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 14)
	col.add_child(row1)
	row1.add_child(_tag("Jury (win at %d)" % int(_case["trial"]["threshold"]), JURY_COLOR))
	_jury_bar = _make_bar(JURY_COLOR)
	row1.add_child(_jury_bar)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 14)
	col.add_child(row2)
	row2.add_child(_tag("Judge's patience", PATIENCE_COLOR))
	_patience_bar = _make_bar(PATIENCE_COLOR)
	row2.add_child(_patience_bar)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 20)
	_info.add_theme_color_override("font_color", Color("#e9dfc4"))
	col.add_child(_info)
	add_child(box)
	_header = box


func _tag(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(230, 0)
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", color.lightened(0.25))
	return l


func _make_bar(color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.min_value = 0
	b.max_value = 100
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 22)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_stylebox_override("fill", BookKit.flat(color, color.darkened(0.4), 3, 1))
	b.add_theme_stylebox_override("background", BookKit.flat(Color(0.1, 0.08, 0.06), Color(0.4, 0.33, 0.2), 3, 1))
	return b


func _build_panel() -> void:
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0 - PANEL_HEIGHT_RATIO
	panel.anchor_bottom = 1.0
	panel.add_theme_stylebox_override("panel", BookKit.flat(BookKit.PAPER.darkened(0.04), BookKit.INK, 0, 3))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	_event = BookKit.body("")
	_event.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event.custom_minimum_size = Vector2(0, 60)
	col.add_child(_event)
	col.add_child(BookKit.rule())
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_choices = VBoxContainer.new()
	_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices.add_theme_constant_override("separation", 8)
	_scroll.add_child(_choices)
	add_child(panel)
	_panel = panel


func _refresh() -> void:
	_jury_bar.value = _state.jury
	_patience_bar.value = maxi(0, _state.patience)
	_info.text = "Turns left: %d    Prosecutor momentum: %d%s" % [
			_state.turns_left, _state.momentum, "    JUDGE LIMITING YOU" if _state.limited else ""]
	for ch in _choices.get_children():
		ch.queue_free()
	_buttons.clear()

	if _state.over:
		var v: Dictionary = _state.verdict()
		_event.text = String(v["text"])
		_add_choice("Continue", func(): finished.emit(v), true)
		staged.emit("won" if v["result"] == "won" else "lost", {})
		return

	if _state.phase == "await_counter":
		_choices.add_child(BookKit.subheading("The prosecutor objects. How do you answer?"))
		for c in _counters:
			_add_choice(c["label"], _on_counter.bind(c["id"]))
	elif _state.phase == "await_link":
		_choices.add_child(BookKit.subheading("What does this prove?"))
		for c in _counters:
			_add_choice(c["label"], _on_link.bind(c["id"]))
	else:
		_choices.add_child(BookKit.subheading("Present evidence:"))
		for clue in _case["clues"]:
			if not _collected.has(clue["id"]) or _state.presented.has(clue["id"]):
				continue
			var weak := "looks solid"
			if String(clue["flaw"]) != "":
				var fix := "fixable" if bool(clue["curable"]) else "cannot be fixed"
				weak = "weak point: %s, %s" % [String(GameData.objection(clue["flaw"])["label"]), fix]
			_add_choice("%s\n(%s)" % [clue["text"], weak], _on_present.bind(clue["id"]))
	_scroll.scroll_vertical = 0


func _add_choice(text: String, action: Callable, stamp := false) -> void:
	var b := BookKit.ink_button("%d. %s" % [_buttons.size() + 1, text], stamp)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(action)
	_choices.add_child(b)
	_buttons.append(b)


func _clue_is_testimony(clue_id: String) -> bool:
	for clue in _case["clues"]:
		if clue["id"] == clue_id:
			return String(clue.get("source", "")) == "witness" or String(clue.get("witness", "")) != ""
	return false


func _on_present(clue_id: String) -> void:
	var r: Dictionary = _state.present(clue_id)
	_event.text = r["text"]
	staged.emit("present", {"witness": _clue_is_testimony(clue_id), "clue_id": clue_id})
	if r["event"] == "objection":
		_counters = r["counters"]
		staged.emit("objection", {})
	elif r["event"] == "alibi_link":
		_counters = r["counters"]
	elif r["event"] == "admitted":
		staged.emit("admitted", {})
	_refresh()


func _on_counter(counter_id: String) -> void:
	var r: Dictionary = _state.answer_objection(counter_id)
	_event.text = r["text"]
	if r["event"] == "alibi_link":
		_counters = r["counters"]
		staged.emit("admitted", {})
	else:
		staged.emit("admitted" if r["event"] == "admitted" else "sustained", {})
	_refresh()


func _on_link(option_id: String) -> void:
	var r: Dictionary = _state.answer_link(option_id)
	_event.text = r["text"]
	staged.emit("objection" if r.get("link_wrong", false) else "admitted", {})
	_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var idx: int = event.keycode - KEY_1
		if idx >= 0 and idx < _buttons.size():
			_buttons[idx].pressed.emit()
			get_viewport().set_input_as_handled()
