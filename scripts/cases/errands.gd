extends RefCounted
## City errands: pick something up at one place, carry it to another. Text only, no mini-game; the walk
## is the work. Jobs live in data/sidequests/errands.json. Both ends keep opening hours.

const DATA_PATH := "res://data/sidequests/errands.json"

static var _cache: Dictionary = {}


static func data() -> Dictionary:
	if _cache.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_cache = parsed if parsed is Dictionary else {}
	return _cache


static func site_name(site_id: String) -> String:
	return String(data().get("sites", {}).get(site_id, {}).get("name", site_id))


static func job_by_id(job_id: String) -> Dictionary:
	for job: Dictionary in data().get("jobs", []):
		if job["id"] == job_id:
			return job
	return {}


## The next errand handed out at this place that is not done yet, or an empty dictionary.
static func next_job(site_id: String, done: Array) -> Dictionary:
	for job: Dictionary in data().get("jobs", []):
		if job["from"] == site_id and not done.has(job["id"]):
			return job
	return {}


static func is_open(site_id: String, hour: float) -> bool:
	var s: Dictionary = data().get("sites", {}).get(site_id, {})
	return not s.is_empty() and hour >= float(s["opens"]) and hour < float(s["closes"])


static func closed_text(site_id: String) -> String:
	var s: Dictionary = data().get("sites", {}).get(site_id, {})
	return "%s is shut. Open %s to %s." % [site_name(site_id), _hour_text(float(s["opens"])), _hour_text(float(s["closes"]))]


static func _hour_text(hour: float) -> String:
	var h := int(floor(hour)) % 24
	var m := int(round((hour - floor(hour)) * 60.0))
	var shown := h % 12
	if shown == 0:
		shown = 12
	return "%d:%02d %s" % [shown, m, "AM" if h < 12 else "PM"]


## "" when the data is well formed, otherwise the first problem found.
static func validate(d: Dictionary) -> String:
	var sites: Dictionary = d.get("sites", {})
	for site_id in sites:
		var s: Dictionary = sites[site_id]
		if not (s.get("opens") is float or s.get("opens") is int) or not (s.get("closes") is float or s.get("closes") is int):
			return "%s has no opening hours" % site_id
		if float(s["opens"]) >= float(s["closes"]):
			return "%s closes before it opens" % site_id
	var ids := {}
	for job: Dictionary in d.get("jobs", []):
		var id := String(job.get("id", ""))
		if id == "" or ids.has(id):
			return "errand id missing or repeated: %s" % id
		ids[id] = true
		if not sites.has(job.get("from", "")) or not sites.has(job.get("to", "")):
			return "%s uses an unknown place" % id
		if job["from"] == job["to"]:
			return "%s starts and ends in the same place" % id
		for key in ["title", "item", "brief", "delivery"]:
			if String(job.get(key, "")) == "":
				return "%s has no %s" % [id, key]
		var reward: Dictionary = job.get("reward", {})
		if int(reward.get("money", -1)) < 0 or int(reward.get("reputation", -1)) < 0:
			return "%s has a bad reward" % id
	return ""
