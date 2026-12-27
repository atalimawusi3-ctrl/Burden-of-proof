extends RefCounted
## Seeded case generator v0. The same seed always rebuilds the same case.
## Invalid candidates are rejected and the next attempt is derived from
## (seed, attempt), so replay stays deterministic.
## Clue templates can name the crimes they fit ("crimes": [...]); without that key they
## fit every crime, so an assault never gets a pawn ticket and a burglary never a handkerchief.
## v0 limits: one client who is always innocent; more crime types and a
## guilty-client option come later.

const GameData = preload("res://scripts/cases/game_data.gd")
const Validator = preload("res://scripts/cases/case_validator.gd")
const MAX_ATTEMPTS := 25


static func generate(seed_value: int) -> Dictionary:
	for attempt in range(MAX_ATTEMPTS):
		var c: Dictionary = _build(seed_value, attempt)
		var report: Dictionary = Validator.validate(c)
		if report["ok"]:
			return c
	push_error("No valid case for seed %d" % seed_value)
	return {}


static func _mix(x: int) -> int:
	# splitmix-style scramble so neighbouring seeds give unrelated cases
	x = (x ^ (x >> 30)) * -4658895280553007687
	x = (x ^ (x >> 27)) * -7723592293110705685
	return x ^ (x >> 31)


static func _build(seed_value: int, attempt: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = _mix(seed_value * 1000003 + attempt * 7919 + 17)

	var crimes: Array = GameData.load_json("crimes")
	var crime: Dictionary = _pick(crimes, rng)
	var names: Dictionary = GameData.load_json("names")
	var people: Array = _take(names["people"], 5, rng)
	var client := {"id": "client", "name": people[0]}
	var culprit := {"id": "culprit", "name": people[1]}
	var other := {"id": "other", "name": people[2]}
	var witnesses: Array = []
	for i in range(2):
		witnesses.append({"id": "w%d" % (i + 1), "name": people[3 + i],
				"reliability": snappedf(rng.randf_range(0.4, 0.95), 0.01),
				"statement": "", "clue_ids": []})
	var scenes: Array = []
	var scene_names: Array = _take(crime["scenes"], 2, rng)
	for i in scene_names.size():
		scenes.append({"id": "s%d" % (i + 1), "name": scene_names[i]})
	var prosecutor: Dictionary = _pick(GameData.load_json("prosecutors"), rng)

	var T: Dictionary = GameData.load_json("clue_templates")
	var plan: Array = []
	for t in _take(_for_crime(T["key_clean"], crime["id"]), 2, rng):
		plan.append(["key", t])
	for t in _take(_for_crime(T["key_curable"], crime["id"]), 1, rng):
		plan.append(["key", t])
	for t in _take(_for_crime(T["alibi"], crime["id"]), 1, rng):
		plan.append(["alibi", t])
	for t in _take(_for_crime(T["herring"], crime["id"]), 1, rng):
		plan.append(["herring", t])
	for t in _take(_for_crime(T["trap"], crime["id"]), 2, rng):
		plan.append(["trap", t])
	plan = _shuffled(plan, rng)

	var ctx := {"client": client, "culprit": culprit, "other": other,
			"scenes": scenes, "witnesses": witnesses}
	var clues: Array = []
	for i in plan.size():
		clues.append(_make_clue("c%d" % (i + 1), plan[i][0], plan[i][1], rng, ctx))

	var W: Dictionary = GameData.load_json("witnesses")
	for w in witnesses:
		_give_witness_a_voice(w, clues, crime, ctx, W, rng)

	return {
		"seed": seed_value,
		"attempt": attempt,
		"crime": {"id": crime["id"], "label": crime["label"]},
		"summary": "%s stands accused of %s: %s." % [client["name"], crime["label"], crime["summary"]],
		"client": client, "culprit": culprit, "other": other,
		"prosecutor": prosecutor,
		"scenes": scenes, "witnesses": witnesses, "clues": clues,
		"trial": {"threshold": 70, "start_jury": 35, "max_turns": 8, "patience": 100},
	}


## A witness speaks in the first person, has a background, usually a bias toward one side, and
## the less reliable they are the more likely they have something that weakens their memory.
## Only the exhibit text decides what is true; this is what you can cross-examine.
static func _give_witness_a_voice(w: Dictionary, clues: Array, crime: Dictionary, ctx: Dictionary, W: Dictionary, rng: RandomNumberGenerator) -> void:
	var quotes: PackedStringArray = []
	var points_to := ""
	for clue in clues:
		if clue["found_at"] == w["id"]:
			w["clue_ids"].append(clue["id"])
			quotes.append(String(clue["quote"]))
			if points_to == "":
				points_to = String(clue["points_to"])
	var fill := {"client": ctx["client"]["name"], "culprit": ctx["culprit"]["name"],
			"other": ctx["other"]["name"], "scene": ctx["scenes"][0]["name"]}
	w["background"] = String(_pick(W["backgrounds"][crime["id"]], rng))
	if quotes.size() > 0:
		w["statement"] = " ".join(quotes)
		w["bias"] = String(_pick(W["biases"][points_to], rng)).format(fill)
	else:
		w["statement"] = String(_pick(W["nothing_seen"], rng)).format(fill)
		w["bias"] = ""
	var reliability: float = w["reliability"]
	var chance := 1.0 if reliability < 0.55 else (0.5 if reliability < 0.75 else 0.0)
	w["impairment"] = ""
	if rng.randf() < chance:
		w["impairment"] = String(_pick(W["impairments"], rng)["note"])


static func _for_crime(templates: Array, crime_id: String) -> Array:
	return templates.filter(func(t): return not t.has("crimes") or t["crimes"].has(crime_id))


static func _make_clue(clue_id: String, role: String, t: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary) -> Dictionary:
	var weight := rng.randi_range(int(t["weight"][0]), int(t["weight"][1]))
	var scene: Dictionary = _pick(ctx["scenes"], rng)
	var found_at: String = scene["id"]
	var witness_name := ""
	if t["source"] == "witness":
		var w: Dictionary = _pick(ctx["witnesses"], rng)
		found_at = w["id"]
		witness_name = w["name"]
		weight = int(round(weight * (0.7 + 0.3 * float(w["reliability"]))))
	var text: String = String(t["text"]).format({
		"client": ctx["client"]["name"], "culprit": ctx["culprit"]["name"],
		"other": ctx["other"]["name"], "scene": scene["name"], "witness": witness_name})
	var quote := ""
	if t.has("quote"):
		quote = String(t["quote"]).format({
			"client": ctx["client"]["name"], "culprit": ctx["culprit"]["name"],
			"other": ctx["other"]["name"], "scene": scene["name"]})
	var points := {"key": "culprit", "alibi": "client", "herring": "other", "trap": "culprit"}
	return {
		"id": clue_id, "role": role, "text": text, "quote": quote, "type": t["type"], "skill": t["skill"],
		"found_at": found_at, "points_to": points[role], "weight": weight,
		"relevance": t.get("relevance", "strong"), "flaw": t.get("flaw", ""),
		"curable": t.get("curable", true), "reason": t.get("reason", ""),
	}


static func _pick(arr: Array, rng: RandomNumberGenerator) -> Variant:
	return arr[rng.randi_range(0, arr.size() - 1)]


static func _shuffled(arr: Array, rng: RandomNumberGenerator) -> Array:
	var a: Array = arr.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp
	return a


static func _take(arr: Array, n: int, rng: RandomNumberGenerator) -> Array:
	return _shuffled(arr, rng).slice(0, n)
