extends Control
## A leather-bound book lying open on a dark desk: two paper pages, ribbon tabs down the
## edge, page turning with buttons or the arrow keys.
##
## Spreads are built lazily: each spread is {"tab": String, "build": Callable} and the
## callable returns [left_content, right_content]. Pages are rebuilt every time they are shown
## and freed when turned away from, so a book with many pages stays cheap.

signal closed
signal spread_changed(spread_index: int)

const BookKit := preload("res://scripts/ui/book_kit.gd")

var index := 0

var _tabs: Array = []     # [{"id", "label", "color"}]
var _spreads: Array = []  # [{"tab", "build"}]
var _cover_style: StyleBoxFlat
var _left_holder: VBoxContainer
var _right_holder: VBoxContainer
var _pages_row: HBoxContainer
var _tab_column: VBoxContainer
var _tab_buttons := {}
var _previous: Button
var _next: Button
var _status: Label


func _init() -> void:
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = BookKit.DESK_WOOD
	backdrop.anchor_right = 1.0
	backdrop.anchor_bottom = 1.0
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	add_child(BookKit.vignette())

	var margin := MarginContainer.new()
	margin.anchor_right = 1.0
	margin.anchor_bottom = 1.0
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 0)
	column.add_child(row)

	var cover := PanelContainer.new()
	cover.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cover.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cover_style = BookKit.flat(Color("#24412f"), Color("#10201a"), 14, 4)
	_cover_style.shadow_color = Color(0, 0, 0, 0.6)
	_cover_style.shadow_size = 12
	_cover_style.shadow_offset = Vector2(0, 6)
	_cover_style.content_margin_left = 14.0
	_cover_style.content_margin_right = 14.0
	_cover_style.content_margin_top = 14.0
	_cover_style.content_margin_bottom = 14.0
	cover.add_theme_stylebox_override("panel", _cover_style)
	row.add_child(cover)

	_pages_row = HBoxContainer.new()
	_pages_row.add_theme_constant_override("separation", 0)
	cover.add_child(_pages_row)
	_left_holder = _make_page(true)
	var spine := ColorRect.new()
	spine.color = BookKit.PAPER_EDGE.darkened(0.25)
	spine.custom_minimum_size = Vector2(14, 0)
	_pages_row.add_child(spine)
	_right_holder = _make_page(false)

	_tab_column = VBoxContainer.new()
	_tab_column.custom_minimum_size = Vector2(150, 0)
	_tab_column.add_theme_constant_override("separation", 8)
	var tab_margin := MarginContainer.new()
	tab_margin.add_theme_constant_override("margin_top", 28)
	tab_margin.add_child(_tab_column)
	row.add_child(tab_margin)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	column.add_child(bar)
	_previous = BookKit.brass_button("< Previous")
	_previous.pressed.connect(previous_spread)
	bar.add_child(_previous)
	_status = BookKit.note("")
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_color", Color("#c9b88e"))
	bar.add_child(_status)
	_next = BookKit.brass_button("Next >")
	_next.pressed.connect(next_spread)
	bar.add_child(_next)
	var close_button := BookKit.brass_button("Close book")
	close_button.pressed.connect(func(): closed.emit())
	bar.add_child(close_button)


func _make_page(is_left: bool) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := BookKit.flat(BookKit.PAPER, BookKit.PAPER_EDGE, 3, 1)
	if is_left:
		style.corner_radius_top_left = 10
		style.corner_radius_bottom_left = 10
	else:
		style.corner_radius_top_right = 10
		style.corner_radius_bottom_right = 10
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	panel.add_theme_stylebox_override("panel", style)
	_pages_row.add_child(panel)
	var inner := MarginContainer.new()
	inner.add_theme_constant_override("margin_left", 30)
	inner.add_theme_constant_override("margin_right", 30)
	inner.add_theme_constant_override("margin_top", 24)
	inner.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(inner)
	var holder := VBoxContainer.new()
	holder.add_theme_constant_override("separation", 6)
	inner.add_child(holder)
	return holder


## spreads: [{"tab": id, "build": Callable -> [left, right]}]; tabs: [{"id", "label", "color"}].
func set_content(cover_color: Color, tabs: Array, spreads: Array, start_tab := "") -> void:
	_cover_style.bg_color = cover_color
	_cover_style.border_color = cover_color.darkened(0.55)
	_tabs = tabs
	_spreads = spreads
	_rebuild_tabs()
	index = 0
	for i in _spreads.size():
		if start_tab != "" and _spreads[i]["tab"] == start_tab:
			index = i
			break
	_render()


func spread_count() -> int:
	return _spreads.size()


func current_tab() -> String:
	if _spreads.is_empty():
		return ""
	return String(_spreads[index]["tab"])


func go_to(spread_index: int) -> void:
	if _spreads.is_empty():
		return
	index = clampi(spread_index, 0, _spreads.size() - 1)
	_render()
	spread_changed.emit(index)


func go_to_tab(tab_id: String) -> bool:
	for i in _spreads.size():
		if _spreads[i]["tab"] == tab_id:
			go_to(i)
			return true
	return false


func next_spread() -> void:
	go_to(index + 1)


func previous_spread() -> void:
	go_to(index - 1)


## Every piece of text on the two visible pages, for tests.
func visible_text() -> String:
	var parts: PackedStringArray = []
	for holder in [_left_holder, _right_holder]:
		_collect_text(holder, parts)
	return "\n".join(parts)


func _collect_text(node: Node, out: PackedStringArray) -> void:
	if node is Label:
		out.append(node.text)
	elif node is Button:
		out.append(node.text)
	for child in node.get_children():
		_collect_text(child, out)


func _rebuild_tabs() -> void:
	for child in _tab_column.get_children():
		_tab_column.remove_child(child)
		child.queue_free()
	_tab_buttons.clear()
	for tab in _tabs:
		var b := BookKit.tab_button(tab["label"], tab["color"], false)
		b.pressed.connect(func(): go_to_tab(tab["id"]))
		_tab_column.add_child(b)
		_tab_buttons[tab["id"]] = b


func _render() -> void:
	for holder in [_left_holder, _right_holder]:
		for child in holder.get_children():
			holder.remove_child(child)
			child.queue_free()
	if _spreads.is_empty():
		return
	var pair: Array = _spreads[index]["build"].call()
	_fill(_left_holder, pair[0], index * 2 + 1)
	_fill(_right_holder, pair[1], index * 2 + 2)

	var current := current_tab()
	for tab in _tabs:
		var old: Button = _tab_buttons[tab["id"]]
		var fresh := BookKit.tab_button(tab["label"], tab["color"], tab["id"] == current)
		fresh.pressed.connect(func(): go_to_tab(tab["id"]))
		old.get_parent().add_child(fresh)
		old.get_parent().move_child(fresh, old.get_index())
		old.get_parent().remove_child(old)
		old.queue_free()
		_tab_buttons[tab["id"]] = fresh
	_previous.disabled = index <= 0
	_next.disabled = index >= _spreads.size() - 1
	_status.text = "Pages %d and %d of %d" % [index * 2 + 1, index * 2 + 2, _spreads.size() * 2]
	if is_inside_tree():
		_pages_row.modulate.a = 0.0
		create_tween().tween_property(_pages_row, "modulate:a", 1.0, 0.15)


func _fill(holder: VBoxContainer, content: Control, page_number: int) -> void:
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.add_child(content)
	var number := BookKit.note(str(page_number))
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.size_flags_vertical = Control.SIZE_SHRINK_END
	holder.add_child(number)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_RIGHT or event.keycode == KEY_PAGEDOWN:
			next_spread()
			_mark_handled()
		elif event.keycode == KEY_LEFT or event.keycode == KEY_PAGEUP:
			previous_spread()
			_mark_handled()


func _mark_handled() -> void:
	if is_inside_tree():
		get_viewport().set_input_as_handled()
