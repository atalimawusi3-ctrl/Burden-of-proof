extends PanelContainer
## One page of a city errand: either the hand-over at the pickup ("take it" or "not now") or the delivery.
## Emits `finished(accepted)` once.

signal finished(accepted: bool)

const UiKit := preload("res://scripts/ui/ui_kit.gd")
const Errands := preload("res://scripts/cases/errands.gd")

var _job: Dictionary = {}
var _delivering := false
var _emitted := false


func configure(job: Dictionary, delivering: bool) -> void:
	_job = job
	_delivering = delivering


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	var column := UiKit.column_in(scroll)
	var place := Errands.site_name(String(_job["to"] if _delivering else _job["from"]))
	column.add_child(UiKit.label(place + "  ·  Errand", 22))
	column.add_child(UiKit.label(String(_job["title"]), 34))
	var reward: Dictionary = _job["reward"]
	if _delivering:
		column.add_child(UiKit.label(String(_job["delivery"]), 26))
		var pay := "You are paid $%d" % int(reward["money"])
		if int(reward["reputation"]) > 0:
			pay += " and word gets around (+%d reputation)" % int(reward["reputation"])
		column.add_child(UiKit.label(pay + ".", 24))
		var done := UiKit.button("Done")
		done.pressed.connect(finish.bind(true))
		column.add_child(done)
		return
	column.add_child(UiKit.label(String(_job["brief"]), 26))
	column.add_child(UiKit.label("Deliver %s to %s. It pays $%d." % [_job["item"], Errands.site_name(String(_job["to"])), int(reward["money"])], 24))
	var take := UiKit.button("Take it")
	take.pressed.connect(finish.bind(true))
	column.add_child(take)
	var no := UiKit.button("Not now")
	no.pressed.connect(finish.bind(false))
	column.add_child(no)


func finish(accepted: bool) -> void:
	if _emitted:
		return
	_emitted = true
	finished.emit(accepted)
