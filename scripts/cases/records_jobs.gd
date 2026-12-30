extends RefCounted
## Records research sidequests. The City Clerk's Annex hands out quick lookups (one pick), the Hall of Records
## big research jobs (three picks in a row). Jobs live in data/sidequests/records.json. Both offices keep
## opening hours, and every pick costs game time, wrong ones included.

const DATA_PATH := "res://data/sidequests/records.json"
const WRONG_PICK_MONEY_CUT := 0.25   ## each wrong pick takes this share off the money reward
const MIN_MONEY_SHARE := 0.25

static var _cache: Dictionary = {}


static func data() -> Dictionary:
	if _cache.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_cache = parsed if parsed is Dictionary else {}
	return _cache


static func site_ids() -> Array:
	return data().get("sites", {}).keys()


static func is_records_site(site_id: String) -> bool:
	return data().get("sites", {}).has(site_id)


static func site_info(site_id: String) -> Dictionary:
	return data().get("sites", {}).get(site_id, {})


static func jobs_for(site_id: String) -> Array:
	var out: Array = []
	for job: Dictionary in data().get("jobs", []):
		if job["site"] == site_id:
			out.append(job)
	return out


## The next job at the office that has not been done yet, or an empty dictionary.
static func next_job(site_id: String, done: Array) -> Dictionary:
	for job: Dictionary in jobs_for(site_id):
		if not done.has(job["id"]):
			return job
	return {}


static func job_by_id(job_id: String) -> Dictionary:
	for job: Dictionary in data().get("jobs", []):
		if job["id"] == job_id:
			return job
	return {}


static func is_open(site_id: String, hour: float) -> bool:
	var info := site_info(site_id)
	return not info.is_empty() and hour >= float(info["opens"]) and hour < float(info["closes"])


## "8:30 AM" style text for an hour value.
static func hour_text(hour: float) -> String:
	var h := int(floor(hour)) % 24
	var m := int(round((hour - floor(hour)) * 60.0))
	if m == 60:
		m = 0
		h = (h + 1) % 24
	var suffix := "AM" if h < 12 else "PM"
	var shown := h % 12
	if shown == 0:
		shown = 12
	return "%d:%02d %s" % [shown, m, suffix]


## What the player is told when the office is shut.
static func closed_text(site_id: String) -> String:
	var info := site_info(site_id)
	return "Closed. Open %s to %s." % [hour_text(float(info["opens"])), hour_text(float(info["closes"]))]


static func is_correct(step: Dictionary, pick: int) -> bool:
	return pick == int(step["answer"])


## The pay for a finished job after `wrong` wrong picks: the money shrinks, the reputation is
## only paid for a clean run.
static func reward_for(job: Dictionary, wrong: int) -> Dictionary:
	var base: Dictionary = job["reward"]
	var share := maxf(MIN_MONEY_SHARE, 1.0 - WRONG_PICK_MONEY_CUT * wrong)
	return {
		"money": int(round(float(base["money"]) * share)),
		"reputation": int(base["reputation"]) if wrong == 0 else 0,
	}


## Game minutes a run costs: every pick, right or wrong, takes the office's time.
static func minutes_for(site_id: String, picks: int) -> int:
	return int(site_info(site_id).get("minutes_per_pick", 15)) * picks


## "" when every job and site in the data is well formed, otherwise the first problem found.
static func validate(d: Dictionary) -> String:
	var sites: Dictionary = d.get("sites", {})
	var ids := {}
	for site_id in sites:
		var s: Dictionary = sites[site_id]
		if not (s.get("opens") is float or s.get("opens") is int) or not (s.get("closes") is float or s.get("closes") is int):
			return "%s has no opening hours" % site_id
		if float(s["opens"]) >= float(s["closes"]):
			return "%s closes before it opens" % site_id
	for job: Dictionary in d.get("jobs", []):
		var id := String(job.get("id", ""))
		if id == "" or ids.has(id):
			return "job id missing or repeated: %s" % id
		ids[id] = true
		if not sites.has(job.get("site", "")):
			return "%s is at an unknown office" % id
		var steps: Array = job.get("steps", [])
		if steps.is_empty():
			return "%s has no steps" % id
		for step: Dictionary in steps:
			var options: Array = step.get("options", [])
			if options.size() < 2 or options.size() > 4:
				return "%s has a step with %d options" % [id, options.size()]
			var answer: int = int(step.get("answer", -1))
			if answer < 0 or answer >= options.size():
				return "%s has an answer outside its options" % id
			if String(step.get("question", "")) == "" or String(step.get("found", "")) == "":
				return "%s has a step without text" % id
		var reward: Dictionary = job.get("reward", {})
		if int(reward.get("money", -1)) < 0 or int(reward.get("reputation", -1)) < 0:
			return "%s has a bad reward" % id
	return ""
