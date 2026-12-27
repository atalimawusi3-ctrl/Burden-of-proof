extends RefCounted
## Loads JSON data files from res://data and caches them.
## Cases, clues, objections and prosecutors are data, not hard-coded.

static var _cache: Dictionary = {}


static func load_json(file_name: String) -> Variant:
	if _cache.has(file_name):
		return _cache[file_name]
	var path := "res://data/cases/%s.json" % file_name
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Missing data file: " + path)
		return null
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed == null:
		push_error("Bad JSON in " + path)
		return null
	_cache[file_name] = parsed
	return parsed


static func has_objection(objection_id: String) -> bool:
	var all: Dictionary = load_json("objections")
	return all.has(objection_id)


static func objection(objection_id: String) -> Dictionary:
	var all: Dictionary = load_json("objections")
	return all[objection_id]


static func correct_counter_id(objection_id: String) -> String:
	for c in objection(objection_id)["counters"]:
		if c.get("correct", false):
			return String(c["id"])
	return ""


static func correct_link_id() -> String:
	for o in load_json("alibi_links")["options"]:
		if o.get("correct", false):
			return String(o["id"])
	return ""


## One line saying whether an exhibit's weak point can be repaired in court, and why.
## Empty when the exhibit has no weak point.
static func flaw_note(clue: Dictionary) -> String:
	if String(clue.get("flaw", "")) == "":
		return ""
	if bool(clue.get("curable", true)):
		return "Can be fixed in court with the right answer."
	var reason := String(clue.get("reason", ""))
	return "Cannot be fixed in court. " + reason if reason != "" else "Cannot be fixed in court."
