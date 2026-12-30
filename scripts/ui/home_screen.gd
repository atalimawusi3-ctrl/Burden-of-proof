extends PanelContainer
## The two screens of the lawyer's room. Mode "bed": rest until morning or save to a slot.
## Mode "wardrobe": wear or buy a suit. The screen only reports what was asked for; the case manager does it
## and calls `refresh` with the new state.

signal rest_requested
signal save_requested(slot: String)
signal outfit_requested(outfit_id: String)
signal closed

const UiKit := preload("res://scripts/ui/ui_kit.gd")
const Outfits := preload("res://scripts/cases/outfits.gd")

var mode := "bed"
var context: Dictionary = {}   ## {money, outfit, owned: Array, saves: Array, hour_text, can_rest}
var _column: VBoxContainer


func configure(screen_mode: String, state: Dictionary) -> void:
	mode = screen_mode
	context = state


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	_column = UiKit.column_in(scroll)
	_render()


func refresh(state: Dictionary) -> void:
	context = state
	_render()


func _render() -> void:
	if _column == null:
		return
	for child in _column.get_children():
		child.queue_free()
	if mode == "wardrobe":
		_render_wardrobe()
	else:
		_render_bed()
	var back := UiKit.button("Done")
	back.pressed.connect(func(): closed.emit())
	_column.add_child(back)


func _render_bed() -> void:
	_column.add_child(UiKit.label("Your bed", 34))
	_column.add_child(UiKit.label("It is %s." % String(context.get("hour_text", "")), 24))
	var rest := UiKit.button("Rest until morning")
	rest.pressed.connect(func(): rest_requested.emit())
	_column.add_child(rest)
	_column.add_child(UiKit.label("Save your game", 28))
	for row: Dictionary in context.get("saves", []):
		if not bool(row.get("can_save", false)):
			continue
		var text := String(row["label"])
		if String(row["status"]) == "ok":
			text += "  ·  " + String(row["summary"])
		else:
			text += "  ·  empty"
		var b := UiKit.button(text)
		var slot: String = row["slot"]
		b.pressed.connect(func(): save_requested.emit(slot))
		_column.add_child(b)


func _render_wardrobe() -> void:
	_column.add_child(UiKit.label("Your wardrobe", 34))
	_column.add_child(UiKit.label("You have $%d." % int(context.get("money", 0)), 24))
	var owned: Array = context.get("owned", [])
	var worn: String = String(context.get("outfit", Outfits.DEFAULT_ID))
	for outfit: Dictionary in Outfits.OUTFITS:
		var id: String = outfit["id"]
		var text := String(outfit["name"])
		var b: Button
		if id == worn:
			b = UiKit.button(text + "  ·  wearing")
			b.disabled = true
		elif owned.has(id) or int(outfit["price"]) == 0:
			b = UiKit.button(text + "  ·  wear")
		elif int(context.get("money", 0)) >= int(outfit["price"]):
			b = UiKit.button(text + "  ·  buy for $%d" % int(outfit["price"]))
		else:
			b = UiKit.button(text + "  ·  $%d" % int(outfit["price"]))
			b.disabled = true
		b.pressed.connect(func(): outfit_requested.emit(id))
		_column.add_child(b)
