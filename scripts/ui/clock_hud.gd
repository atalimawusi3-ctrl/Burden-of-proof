extends Label
## Small clock in the top-right corner: the time of day and the weather.

var clock: Node  ## the WorldClock


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	position = Vector2(-24.0, 20.0)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_theme_font_size_override("font_size", 22)
	add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	add_theme_constant_override("outline_size", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if clock != null:
		text = "%s  %s\n%s" % [clock.hour_text(), clock.period(), clock.weather_name()]
