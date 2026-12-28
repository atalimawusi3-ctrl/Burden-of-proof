extends Node
## Chapter One as a short chain of missions you walk to. Each one points the minimap at a place, and
## stepping into that place plays its scenes as cutscenes (on their own sets where they have one).
## Which mission is current is worked out from the scenes already seen, so there is no extra save
## data: delete story_progress.json and the chapter starts over.
##
## The first mission unlocks once the opening is over and the case file on the desk has been read.
## The city has no detention office or hotel yet, so the Hall of Records stands in for the detention
## office and Rooms to Let for the Argent Hotel. To move a mission, change its "site" below.
##
## The last mission waits for the first real verdict (the trial you play), then plays scene 8.

const StoryDataScript := preload("res://scripts/story/story_data.gd")

const POLL_SECONDS := 0.25
const OPENING_DONE_SCENE := "scene02"
const READ_CASE_FILE_TEXT := "Read the case file on your desk"

const STEPS := [
	{"id": "client", "site": "Records", "scenes": ["scene03"],
		"text": "Meet your client at the detention office (Hall of Records)"},
	{"id": "hotel", "site": "WitnessHome", "scenes": ["scene04", "scene05"],
		"text": "Investigate the Argent Hotel (Rooms to Let)"},
	{"id": "trial", "site": "Courthouse", "scenes": ["scene06", "scene07"],
		"text": "Go to the County Courthouse"},
	{"id": "verdict", "site": "Office", "scenes": ["scene08"], "after_verdict": true,
		"text": "Take a case at your office, gather evidence and win it in court"},
]

var cases: Node  ## the CaseManager (active_site, can_play_story, play_story and its signals)
var minimap: Control  ## gets the highlighted site and the mission line (optional)
var enabled := true
var require_case_file := true  ## the first mission waits until the case file has been opened
var read_progress := true  ## tests turn this off and set `seen` and `case_file_read` themselves
var seen: Array = []
var case_file_read := false

var _verdict_arrived := false
var _poll := 0.0


func _ready() -> void:
	if cases != null:
		cases.story_scene_finished.connect(_on_scene_finished)
		cases.case_finished.connect(_on_case_finished)
		cases.overlay_closed.connect(refresh)  # the case book closing may have unlocked the first mission
	refresh()


## Re-reads which scenes have been seen and moves the minimap mission to match.
func refresh() -> void:
	if read_progress:
		seen = StoryDataScript.seen_scenes()
		case_file_read = StoryDataScript.case_file_examined()
	_update_objective()


func _opening_over() -> bool:
	return OPENING_DONE_SCENE in seen


func _waiting_for_case_file() -> bool:
	return _opening_over() and require_case_file and not case_file_read


## -1 before the first mission is unlocked, 0..STEPS.size()-1 for the current mission, STEPS.size() when done.
func current_step() -> int:
	if not _opening_over() or _waiting_for_case_file():
		return -1
	for i in STEPS.size():
		for id in STEPS[i]["scenes"]:
			if not (id in seen):
				return i
	return STEPS.size()


func step_data() -> Dictionary:
	var i := current_step()
	return STEPS[i] if i >= 0 and i < STEPS.size() else {}


func objective_site() -> String:
	return String(step_data().get("site", ""))


func objective_text() -> String:
	if _waiting_for_case_file():
		return READ_CASE_FILE_TEXT
	return String(step_data().get("text", ""))


func _unseen_scenes(step: Dictionary) -> Array:
	var todo: Array = []
	for id in step["scenes"]:
		if not (id in seen):
			todo.append(id)
	return todo


func _update_objective() -> void:
	if minimap == null:
		return
	if enabled:
		minimap.set_objective(objective_site(), objective_text())
	else:
		minimap.set_objective("", "")


func _process(delta: float) -> void:
	if not enabled or cases == null:
		return
	_poll += delta
	if _poll < POLL_SECONDS:
		return
	_poll = 0.0
	try_trigger()


## Starts the current mission's scenes if the player is at its place (or the verdict is in) and
## nothing else is on screen. Returns true if it started them.
func try_trigger() -> bool:
	var step := step_data()
	if step.is_empty() or cases == null:
		return false
	if bool(step.get("after_verdict", false)):
		if not _verdict_arrived:
			return false
	elif String(cases.active_site) != String(step["site"]):
		return false
	if not cases.can_play_story():
		return false
	cases.play_story(_unseen_scenes(step))
	return true


func _on_scene_finished(_result: Dictionary) -> void:
	# The case manager marks the scene as seen right after this signal, so look a moment later.
	if not is_inside_tree():
		return
	await get_tree().process_frame
	refresh()


func _on_case_finished(_verdict: Dictionary) -> void:
	var step := step_data()
	if not step.is_empty() and bool(step.get("after_verdict", false)):
		_verdict_arrived = true
