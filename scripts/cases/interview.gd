extends RefCounted
## Questioning a witness or the client. Pure logic, no screens.
## Every person has a temper: one tone opens them up, one shuts them down, the third gets nothing.
## The log (kept by the case manager and saved) is {person_id: {"revealed": [], "clam_day": -1,
## "tells": false, "confessed": false, "lie_caught": false}}.

const GameData = preload("res://scripts/cases/game_data.gd")
const TONES := ["push", "press", "gentle"]
const CLIENT := "client"


static func tone_label(tone: String) -> String:
	return String(GameData.load_json("interviews")["tones"][tone]["label"])


static func tone_hint(tone: String) -> String:
	return String(GameData.load_json("interviews")["tones"][tone]["hint"])


## The person as a dictionary with name, demeanour and tones (the client is built from the case).
static func person(c: Dictionary, person_id: String) -> Dictionary:
	if person_id == CLIENT:
		var p: Dictionary = c["client_profile"].duplicate()
		p["id"] = CLIENT
		p["name"] = c["client"]["name"]
		return p
	for w in c["witnesses"]:
		if w["id"] == person_id:
			return w
	return {}


static func entry(log: Dictionary, person_id: String) -> Dictionary:
	if not log.has(person_id):
		log[person_id] = {"revealed": [], "clam_day": -1, "tells": false, "confessed": false, "lie_caught": false}
	return log[person_id]


static func is_clammed(log: Dictionary, person_id: String, day: int) -> bool:
	return log.has(person_id) and int(log[person_id]["clam_day"]) >= day


## What the person says before you ask anything.
static func opening(c: Dictionary, person_id: String) -> String:
	var p := person(c, person_id)
	if person_id == CLIENT:
		return String(p["opening"])
	return "\"%s\"" % String(p["first_version"])


## One question. Returns {event, text, clue_id}. Events: clam, hedge, story, nothing_more, confession, lie, closed.
static func ask(c: Dictionary, person_id: String, tone: String, log: Dictionary, day: int) -> Dictionary:
	var p := person(c, person_id)
	if p.is_empty() or not TONES.has(tone):
		return {"event": "closed", "text": "Nobody answers.", "clue_id": ""}
	var I: Dictionary = GameData.load_json("interviews")
	var e := entry(log, person_id)
	var name := String(p["name"])
	if int(e["clam_day"]) >= day:
		return {"event": "closed", "text": "%s will not talk to you again today." % name, "clue_id": ""}
	if tone == String(p["tone_worst"]):
		e["clam_day"] = day
		return {"event": "clam", "text": String(I["clam_lines"][tone]).format({"name": name}), "clue_id": ""}
	if tone != String(p["tone_best"]):
		var hedge := String(I["hedge_lines"][tone]).format({"name": name})
		if person_id == CLIENT:
			hedge = String(_nth(I["client_hedges"], c)).format({"name": name})
		return {"event": "hedge", "text": hedge, "clue_id": ""}
	return _break_open(c, p, I, e, name)


static func _break_open(c: Dictionary, p: Dictionary, I: Dictionary, e: Dictionary, name: String) -> Dictionary:
	if String(p["id"]) == CLIENT:
		if bool(c["client_guilty"]) and not e["confessed"]:
			e["confessed"] = true
			return {"event": "confession", "text": String(c["client_profile"]["confession"]), "clue_id": ""}
		if String(c["client_profile"]["lie"]) != "" and not e["lie_caught"]:
			e["lie_caught"] = true
			return {"event": "lie", "text": String(c["client_profile"]["lie"]), "clue_id": ""}
		return {"event": "nothing_more", "text": String(I["client_nothing_more"]).format({"name": name}), "clue_id": ""}
	for clue in c["clues"]:
		if clue["found_at"] == p["id"] and not e["revealed"].has(clue["id"]):
			e["revealed"].append(clue["id"])
			var lead := String(_nth(I["break_lines"], c)).format({"name": name})
			return {"event": "story", "text": "%s\n\"%s\"" % [lead, String(clue["quote"])], "clue_id": String(clue["id"])}
	return {"event": "nothing_more", "text": String(I["witness_nothing_more"]).format({"name": name}), "clue_id": ""}


static func _nth(options: Array, c: Dictionary) -> Variant:
	return options[int(c["seed"]) % options.size()]


## Has the client's guilt come out? Either they said it, or the state's evidence says it for them.
static func knows_guilt(c: Dictionary, log: Dictionary, collected: Array) -> bool:
	if not bool(c.get("client_guilty", false)):
		return false
	if log.has(CLIENT) and bool(log[CLIENT]["confessed"]):
		return true
	var strong := 0
	for clue in c["clues"]:
		if clue["role"] == "key" and collected.has(clue["id"]):
			strong += 1
	return strong >= 2


static func lie_caught(log: Dictionary) -> bool:
	return log.has(CLIENT) and bool(log[CLIENT]["lie_caught"])
