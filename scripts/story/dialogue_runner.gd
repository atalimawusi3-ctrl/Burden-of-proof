extends RefCounted
## Walks one story scene and hands back "beats" for a screen to present:
##   line      {id, spk, name, text, clips, cues, pause}
##   choice    {options: [text]}   answer with choose(i); the chosen words then come back as a line
##   title     {text}
##   objective {text}
##   interaction {text}
##   end       {failed}
## Stage cues (sound effects) and pauses are attached to the next line they lead into.

const StoryDataScript := preload("res://scripts/story/story_data.gd")

var chapter: Dictionary = {}
var scene: Dictionary = {}
var flags: Dictionary = {}
var objectives: Array = []
## Until the skill system can decide a persuasion check, it passes.
var persuasion_passes := true

var _nodes: Array = []
var _pos := 0
var _pending_cues: Array = []
var _pending_pause := 0.0
var _queued: Dictionary = {}
var _finished := false


func start(chapter_data: Dictionary, scene_id: String) -> bool:
	chapter = chapter_data
	scene = StoryDataScript.find_scene(chapter, scene_id)
	if scene.is_empty():
		return false
	_nodes = scene["nodes"]
	_pos = 0
	_finished = false
	flags = {}
	objectives = []
	_pending_cues = []
	_pending_pause = 0.0
	_queued = {}
	return true


func is_finished() -> bool:
	return _finished


func next_beat() -> Dictionary:
	if not _queued.is_empty():
		var beat := _queued
		_queued = {}
		return beat
	while _pos < _nodes.size():
		var node: Dictionary = _nodes[_pos]
		_pos += 1
		match String(node["t"]):
			"cue":
				_pending_cues.append(String(node["text"]))
			"pause":
				_pending_pause += float(node["s"])
			"line":
				return _line_beat(node)
			"choice":
				var texts: Array = []
				for o in node["options"]:
					texts.append(String(o["text"]))
				return {"kind": "choice", "options": texts}
			"check":
				if not persuasion_passes:
					flags["failed_check"] = true
					return _end(true)
			"title":
				return {"kind": "title", "text": String(node["text"])}
			"objective":
				objectives.append(String(node["text"]))
				return {"kind": "objective", "text": String(node["text"])}
			"interaction":
				return {"kind": "interaction", "text": String(node["text"])}
			"end":
				return _end(false)
	return _end(false)


## The player's pick. Their words come back from next_beat() as Arthur's line (no recording exists for choices).
func choose(index: int, options: Array) -> void:
	flags["choice"] = index
	var text := String(options[clampi(index, 0, options.size() - 1)])
	var protagonist := String(chapter.get("protagonist", "ARTHUR"))
	_queued = {"kind": "line", "id": "", "spk": protagonist,
			"name": StoryDataScript.speaker_name(chapter, protagonist), "text": text,
			"clips": [], "cues": [], "pause": 0.0}


func _line_beat(node: Dictionary) -> Dictionary:
	var beat := {"kind": "line", "id": String(node["id"]), "spk": String(node["spk"]),
			"name": StoryDataScript.speaker_name(chapter, String(node["spk"])),
			"text": String(node["text"]),
			"clips": StoryDataScript.line_clips(chapter, String(node["id"])),
			"cues": _pending_cues, "pause": _pending_pause}
	_pending_cues = []
	_pending_pause = 0.0
	return beat


func _end(failed: bool) -> Dictionary:
	_finished = true
	return {"kind": "end", "failed": failed}
