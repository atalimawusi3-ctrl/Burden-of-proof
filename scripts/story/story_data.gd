extends RefCounted
## Story chapters live in res://data/story/<chapter>.json: scenes made of lines, cues, pauses,
## choices and objectives, plus a map from each spoken line to its recorded clips.
## A line with no entry in "clips" has no verified recording and plays as text only.

static var _cache: Dictionary = {}


static func load_chapter(name: String) -> Dictionary:
	if _cache.has(name):
		return _cache[name]
	var f := FileAccess.open("res://data/story/%s.json" % name, FileAccess.READ)
	if f == null:
		push_error("Missing story file: " + name)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		push_error("Bad story JSON in " + name)
		return {}
	_cache[name] = parsed
	return parsed


static func scene_list(chapter: Dictionary) -> Array:
	return chapter.get("scenes", [])


static func find_scene(chapter: Dictionary, scene_id: String) -> Dictionary:
	for s in scene_list(chapter):
		if String(s["id"]) == scene_id:
			return s
	return {}


static func speaker_name(chapter: Dictionary, code: String) -> String:
	return String(chapter.get("speakers", {}).get(code, {}).get("name", code.capitalize()))


## "CH01_ELIAS_004" -> res://audio/voice/CH01/elias_vale/CH01_ELIAS_004.mp3
static func clip_path(chapter: Dictionary, clip_id: String) -> String:
	var parts := clip_id.split("_")
	if parts.size() < 3:
		return ""
	var folder := String(chapter.get("speakers", {}).get(parts[1], {}).get("folder", ""))
	if folder.is_empty():
		return ""
	return "%s/%s/%s.mp3" % [chapter.get("voice_folder", ""), folder, clip_id]


## The playable clip paths for a line (empty when it has no verified recording or the file is absent).
static func line_clips(chapter: Dictionary, line_id: String) -> Array:
	var out: Array = []
	for clip_id in chapter.get("clips", {}).get(line_id, []):
		var path := clip_path(chapter, String(clip_id))
		if path != "" and ResourceLoader.exists(path):
			out.append(path)
	return out


static func all_lines(chapter: Dictionary) -> Array:
	var out: Array = []
	for s in scene_list(chapter):
		for n in s["nodes"]:
			if n["t"] == "line":
				out.append(n)
	return out


## Which scenes the player has already seen, kept between runs so the opening plays once.
const PROGRESS_PATH := "user://story_progress.json"


static func _read_progress() -> Dictionary:
	if not FileAccess.file_exists(PROGRESS_PATH):
		return {}
	var f := FileAccess.open(PROGRESS_PATH, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text()) if f != null else null
	return parsed if parsed is Dictionary else {}


static func _write_progress(data: Dictionary) -> void:
	var f := FileAccess.open(PROGRESS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))


static func seen_scenes() -> Array:
	return _read_progress().get("seen", [])


static func travel_stage() -> int:
	return int(_read_progress().get("travel_stage", 0))


static func set_travel_stage(stage: int) -> void:
	var data := _read_progress()
	data["travel_stage"] = maxi(0, stage)
	_write_progress(data)


static func case_file_examined() -> bool:
	return bool(_read_progress().get("case_file_examined", false))


static func set_case_file_examined(examined: bool) -> void:
	var data := _read_progress()
	data["case_file_examined"] = examined
	_write_progress(data)


static func mark_seen(scene_id: String) -> void:
	var data := _read_progress()
	var seen: Array = data.get("seen", [])
	if scene_id in seen:
		return
	seen.append(scene_id)
	data["seen"] = seen
	_write_progress(data)
