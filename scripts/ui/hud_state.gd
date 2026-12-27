extends Node
## The exploration HUD (minimap, clock, site name, touch buttons) belongs to exploration only.
## While GameInput is locked (dialogue, cutscenes, books, the taxi, fades) it is hidden so it does
## not compete with the scene. The expanded map (M) stays visible because the player asked for it.

const FADE_SPEED := 8.0

var input: Node
var items: Array = []


func _ready() -> void:
	if input == null:
		input = get_node_or_null("/root/GameInput")


## True if the exploration HUD should be on screen.
func hud_shown() -> bool:
	return input == null or not input.locked


func _process(delta: float) -> void:
	var shown := hud_shown()
	for item: CanvasItem in items:
		if not is_instance_valid(item):
			continue
		var want := 1.0 if (shown or _is_expanded_map(item)) else 0.0
		item.modulate.a = move_toward(item.modulate.a, want, FADE_SPEED * delta)


func _is_expanded_map(item: CanvasItem) -> bool:
	return "expanded" in item and item.expanded
