extends RefCounted
## Seeded case generator v0. The same seed always rebuilds the same case.
## Invalid candidates are rejected and the next attempt is derived from
## (seed, attempt), so replay stays deterministic.
## Clue templates can name the crimes they fit ("crimes": [...]); without that key they
## fit every crime, so an assault never gets a pawn ticket and a burglary never a handkerchief.
## About one case in four has a guilty client. Some innocent clients hide something, and every
## person worth questioning has a temper (push, press or gentle) that opens them up or shuts them down.

const GameData = preload("res://scripts/cases/game_data.gd")
const Validator = preload("res://scripts/cases/case_validator.gd")
const MAX_ATTEMPTS := 25
const GUILTY_CHANCE := 0.25
const LYING_CHANCE := 0.4
const TOLD_APART_TONES := ["push", "press", "gentle"]
const SPOTS_PER_SCENE := 4
const SLOW_SPOT_CHANCE := 0.3
## What the jury already believes when the defence only argues the facts of a guilty client's case.
const FACTS_START_WEAK_STATE := 38
const FACTS_START_STRONG_STATE := 15
## A planted rumour gives the jury a head start in a trial won by tricks.
const TRICKS_START := 47


## Hand-written story cases live in data/story and are keyed by a reserved seed, so
## saving and loading (which rebuild a case from its seed) work for them unchanged.
const STORY_CASES := {1947001: "res://data/story/ch01_case.json"}
const KEEP_FLOAT := ["cost", "reliability", "weak_objection_chance"]


static func story_seed(story_id: String) -> int:
	for k in STORY_CASES:
		if String(STORY_CASES[k]).contains("/%s_case" % story_id):
			return int(k)
	return 0


static func load_story_case(seed_value: int) -> Dictionary:
	var f := FileAccess.open(String(STORY_CASES[seed_value]), FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return _ints(parsed, "") as Dictionary


static func _ints(v: Variant, key: String) -> Variant:
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = _ints(v[k], String(k))
		return out
	if v is Array:
		var arr: Array = []
		for e in v:
			arr.append(_ints(e, key))
		return arr
	if v is float and not KEEP_FLOAT.has(key) and is_equal_approx(v, round(v)):
		return int(v)
	return v


static func generate(seed_value: int) -> Dictionary:
	if STORY_CASES.has(seed_value):
		return load_story_case(seed_value)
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
	var guilty := rng.randf() < GUILTY_CHANCE
	var state_weak := rng.randf() < 0.5
	var lies := (not guilty) and rng.randf() < LYING_CHANCE
	var names: Dictionary = GameData.load_json("names")
	var people: Array = _take(names["people"], 5, rng)
	var client := {"id": "client", "name": people[0]}
	var culprit := {"id": "culprit", "name": people[0] if guilty else people[1]}
	var other := {"id": "other", "name": people[2]}
	var witnesses: Array = []
	for i in range(2):
		witnesses.append({"id": "w%d" % (i + 1), "name": people[3 + i],
				"reliability": snappedf(rng.randf_range(0.4, 0.95), 0.01),
				"statement": "", "clue_ids": []})
	var scenes: Array = []
	var scene_picks: Array = _take(crime["scenes"], 2, rng)
	for i in scene_picks.size():
		scenes.append({"id": "s%d" % (i + 1), "name": scene_picks[i]["name"], "site": scene_picks[i]["site"], "spots": []})
	var prosecutor: Dictionary = _pick(GameData.load_json("prosecutors"), rng)

	var T: Dictionary = GameData.load_json("clue_templates")
	var plan: Array = []
	for t in _take(_for_crime(T["key_clean"], crime["id"]), 2, rng):
		plan.append(["key", t])
	var weak_keys := 2 if (guilty and state_weak) else 1
	for t in _take(_for_crime(T["key_curable"], crime["id"]), weak_keys, rng):
		plan.append(["key", t])
	if not guilty:   ## a guilty client has no honest alibi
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
	var I: Dictionary = GameData.load_json("interviews")
	for w in witnesses:
		_give_temper(w, I, rng)
		w["first_version"] = String(_pick(I["first_versions"], rng))
	var client_profile := _make_client_profile(client, guilty, lies, I, rng)
	for scene in scenes:
		scene["spots"] = _make_spots(scene, clues, I, rng)

	var facts_start := FACTS_START_WEAK_STATE if state_weak else FACTS_START_STRONG_STATE
	return {
		"seed": seed_value,
		"attempt": attempt,
		"crime": {"id": crime["id"], "label": crime["label"]},
		"summary": "%s stands accused of %s: %s." % [client["name"], crime["label"], crime["summary"]],
		"client": client, "culprit": culprit, "other": other,
		"prosecutor": prosecutor,
		"scenes": scenes, "witnesses": witnesses, "clues": clues,
		"trial": {"threshold": 70, "start_jury": 35, "max_turns": 8, "patience": 100,
				"facts_start": facts_start, "tricks_start": TRICKS_START},
		"client_guilty": guilty,
		"state_weak": guilty and state_weak,
		"client_lies": lies,
		"client_profile": client_profile,
		"trial_days": rng.randi_range(3, 5),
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


## Each witness has one tone that opens them up and one that shuts them down. The third gets nothing.
static func _give_temper(person: Dictionary, I: Dictionary, rng: RandomNumberGenerator) -> void:
	var tones: Array = _shuffled(TOLD_APART_TONES, rng)
	person["tone_best"] = tones[0]
	person["tone_worst"] = tones[1]
	person["demeanour"] = String(_pick(I["demeanours"][tones[0]], rng))


static func _make_client_profile(client: Dictionary, guilty: bool, lies: bool, I: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var profile := {"opening": String(_pick(I["client_opening"], rng)), "confession": "", "lie": ""}
	_give_temper(profile, I, rng)
	if guilty:
		profile["confession"] = String(_pick(I["client_confessions"], rng))
	if lies:
		profile["lie"] = String(_pick(I["client_lies"], rng))
	return profile


## Four marked spots in a scene: one for each exhibit found there, the rest hold nothing useful.
static func _make_spots(scene: Dictionary, clues: Array, I: Dictionary, rng: RandomNumberGenerator) -> Array:
	var labels: Array = _shuffled(I["spots"], rng)
	var spots: Array = []
	var clue_ids: Array = []
	for clue in clues:
		if clue["found_at"] == scene["id"]:
			clue_ids.append(clue["id"])
	var total := maxi(SPOTS_PER_SCENE, clue_ids.size() + 1)
	var kinds: Array = []
	for id in clue_ids:
		kinds.append(id)
	while kinds.size() < total:
		kinds.append("")
	kinds = _shuffled(kinds, rng)
	for i in total:
		var label: Dictionary = labels[i]
		spots.append({
			"id": "%sp%d" % [scene["id"], i + 1], "label": String(label["label"]),
			"empty": String(label["empty"]), "clue_id": String(kinds[i]),
			"cost": 1.0 if rng.randf() < SLOW_SPOT_CHANCE else 0.0,
		})
	return spots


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
