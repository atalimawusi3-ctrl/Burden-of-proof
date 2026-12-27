extends RefCounted
## Small helpers so every screen builds touch-friendly controls the same way.

static func label(text: String, size: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	return l


static func button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(0, 72)   # big enough for a phone thumb
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


static func column_in(scroll: ScrollContainer) -> VBoxContainer:
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 14)
	scroll.add_child(v)
	return v


static func place_name(case_data: Dictionary, place_id: String) -> String:
	for s in case_data["scenes"]:
		if s["id"] == place_id:
			return s["name"]
	for w in case_data["witnesses"]:
		if w["id"] == place_id:
			return "witness " + String(w["name"])
	return place_id
