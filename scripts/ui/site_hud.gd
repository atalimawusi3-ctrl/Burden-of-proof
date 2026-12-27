extends Label
## Shows the name of the story site the player is standing at, at the top of the screen.


func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	position.y = 24.0
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_font_size_override("font_size", 28)
	add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	add_theme_constant_override("outline_size", 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func connect_to(city: Node) -> void:
	city.site_entered.connect(func(site_id: String): _show(city.get_site_name(site_id)))
	city.site_exited.connect(func(_site_id: String): visible = false)


func _show(site_name: String) -> void:
	text = site_name
	visible = true
