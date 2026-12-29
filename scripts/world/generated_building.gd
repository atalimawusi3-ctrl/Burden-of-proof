extends Node3D
## The root of a generated building (see building_generator.gd). It owns the lit-window materials and
## dims them by day, the same way the city's own lit windows are handled, so a generated building can
## sit in the group the city calls every time the light changes.

const DAY_GLOW := 0.4  ## brightness of lit windows in full daylight (same as city.gd)

var glow_materials: Array[BaseMaterial3D] = []
var height := 0.0  ## top of the highest tier
var window_count := 0
var triangle_count := 0


func _ready() -> void:
	add_to_group("night_lights")
	set_night_amount(0.0)


func set_night_amount(amount: float) -> void:
	var level := lerpf(DAY_GLOW, 1.0, clampf(amount, 0.0, 1.0))
	for material in glow_materials:
		material.albedo_color = Color(level, level, level, 1.0)
