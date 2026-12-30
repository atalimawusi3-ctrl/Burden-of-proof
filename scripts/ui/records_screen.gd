extends PanelContainer
## A records request at the Clerk's Annex or the Hall of Records: read the brief, then pick the right record
## for each question. Wrong picks cost time and money, a clean run also earns reputation.
## Emits `finished` once, with {job_id, site, completed, picks, wrong, money, reputation, minutes}.

signal finished(result: Dictionary)

const UiKit := preload("res://scripts/ui/ui_kit.gd")
const RecordsJobs := preload("res://scripts/cases/records_jobs.gd")

var _site := ""
var _job: Dictionary = {}
var _step := 0
var _picks := 0
var _wrong := 0
var _done := false
var _emitted := false
var _notes: Array = []        ## what each solved step turned up
var _feedback := ""
var _blocked: Array = []      ## options already ruled out on this step
var _column: VBoxContainer


func configure(site_id: String, job: Dictionary) -> void:
	_site = site_id
	_job = job


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	_column = UiKit.column_in(scroll)
	_render()


func step_count() -> int:
	return (_job.get("steps", []) as Array).size()


func current_step() -> Dictionary:
	return (_job["steps"] as Array)[_step]


## A pick on the current step. Returns true when it was right.
func pick(option: int) -> bool:
	if _done or _blocked.has(option):
		return false
	_picks += 1
	var step := current_step()
	if RecordsJobs.is_correct(step, option):
		_notes.append(String(step["found"]))
		_feedback = ""
		_blocked = []
		_step += 1
		if _step >= step_count():
			_done = true
		_render()
		return true
	_wrong += 1
	_blocked.append(option)
	_feedback = "Not that one. Nothing in it matches. That cost you time."
	_render()
	return false


func result() -> Dictionary:
	var pay := RecordsJobs.reward_for(_job, _wrong) if _done else {"money": 0, "reputation": 0}
	return {
		"job_id": String(_job.get("id", "")), "site": _site, "completed": _done,
		"picks": _picks, "wrong": _wrong, "money": int(pay["money"]), "reputation": int(pay["reputation"]),
		"minutes": RecordsJobs.minutes_for(_site, _picks),
	}


func finish() -> void:
	if _emitted:
		return
	_emitted = true
	finished.emit(result())


func _render() -> void:
	if _column == null:
		return
	for child in _column.get_children():
		child.queue_free()
	var info := RecordsJobs.site_info(_site)
	_column.add_child(UiKit.label(String(info.get("name", "")) + "  ·  " + String(info.get("kind", "")), 22))
	_column.add_child(UiKit.label(String(_job.get("title", "")), 34))
	_column.add_child(UiKit.label(String(_job.get("brief", "")), 24))
	for note: String in _notes:
		_column.add_child(UiKit.label("Found: " + note, 22))
	if _done:
		var pay := RecordsJobs.reward_for(_job, _wrong)
		var line := "Job done. You are paid $%d" % int(pay["money"])
		if int(pay["reputation"]) > 0:
			line += " and your name carries further (+%d reputation)" % int(pay["reputation"])
		_column.add_child(UiKit.label(line + ".", 26))
		var close := UiKit.button("Hand it in")
		close.pressed.connect(finish)
		_column.add_child(close)
		return
	var step := current_step()
	_column.add_child(UiKit.label("Step %d of %d" % [_step + 1, step_count()], 20))
	_column.add_child(UiKit.label(String(step["question"]), 28))
	if _feedback != "":
		_column.add_child(UiKit.label(_feedback, 22))
	var options: Array = step["options"]
	for i in options.size():
		var b := UiKit.button(String(options[i]))
		b.disabled = _blocked.has(i)
		b.pressed.connect(pick.bind(i))
		_column.add_child(b)
	var leave := UiKit.button("Leave without finishing")
	leave.pressed.connect(finish)
	_column.add_child(leave)
