extends RefCounted
## Courtroom v0: pure game logic with no UI, so it can be tested headlessly.
##
## Flow: present(clue_id) -> maybe an objection -> answer_objection(counter_id).
## Win: jury confidence reaches the threshold. Lose: turns run out.
## Judge patience at zero "limits your options": remaining turns drop to 3 at most.

const GameData = preload("res://scripts/cases/game_data.gd")

var case_data: Dictionary
var jury: float = 35.0
var patience: int = 100
var turns_left: int = 8
var turns_used: int = 0
var max_turns: int = 8
var threshold: float = 70.0
var momentum: int = 3          # prosecutor momentum; correct counters reduce it
var limited: bool = false
var over: bool = false
var won: bool = false
var phase: String = "idle"     # "idle" | "await_counter" | "await_link" | "over"
var pending: Dictionary = {}
var presented: Dictionary = {}
var skills: Dictionary = {"persuasion": 0, "logic": 0, "perception": 0, "legal": 0}
var transcript: Array[String] = []

var _rng := RandomNumberGenerator.new()
var _clues: Dictionary = {}
var _prosecutor_name: String = ""
var _weak_chance: float = 0.2


func _init(c: Dictionary, skill_levels: Dictionary = {}) -> void:
	case_data = c
	var t: Dictionary = c["trial"]
	jury = float(t["start_jury"])
	threshold = float(t["threshold"])
	patience = int(t["patience"])
	max_turns = int(t["max_turns"])
	turns_left = max_turns
	for clue in c["clues"]:
		_clues[clue["id"]] = clue
	for k in skill_levels:
		skills[k] = int(skill_levels[k])
	_prosecutor_name = String(c["prosecutor"]["name"])
	_weak_chance = float(c["prosecutor"]["weak_objection_chance"])
	_rng.seed = (int(c["seed"]) ^ 0x5DEECE66D) * 6364136223846793005 + 1442695040888963407


func is_over() -> bool:
	return over


func present(clue_id: String) -> Dictionary:
	if over:
		return {"event": "invalid", "text": "The trial is over."}
	if phase != "idle":
		return {"event": "invalid", "text": "Answer the objection first."}
	if not _clues.has(clue_id) or presented.has(clue_id):
		return {"event": "invalid", "text": "That evidence is not available."}
	presented[clue_id] = true
	var clue: Dictionary = _clues[clue_id]
	var objection_id := ""
	if String(clue["flaw"]) != "":
		objection_id = String(clue["flaw"])
	elif momentum > 0 and _rng.randf() < _weak_chance:
		objection_id = "relevance"   # a weak, answerable objection
	if objection_id == "":
		return _admit(clue, false)
	var obj: Dictionary = GameData.objection(objection_id)
	var options: Array = obj["counters"].duplicate(true)
	_shuffle(options)
	pending = {"clue": clue, "objection_id": objection_id, "options": options}
	phase = "await_counter"
	var shown: Array = []
	for o in options:
		shown.append({"id": o["id"], "label": o["label"]})
	var line := "%s: \"%s\"" % [_prosecutor_name, obj["line"]]
	transcript.append(line)
	return {"event": "objection", "objection_id": objection_id, "label": obj["label"],
			"text": line, "counters": shown}


func answer_objection(counter_id: String) -> Dictionary:
	if phase != "await_counter":
		return {"event": "invalid", "text": "There is no objection to answer."}
	var clue: Dictionary = pending["clue"]
	var found := false
	var correct := false
	for o in pending["options"]:
		if o["id"] == counter_id:
			found = true
			correct = o.get("correct", false)
	if not found:
		return {"event": "invalid", "text": "That is not one of your options."}
	phase = "idle"
	pending = {}
	if correct and bool(clue["curable"]):
		return _admit(clue, true)
	return _sustain(clue, correct)


func verdict() -> Dictionary:
	if not over:
		return {}
	var text := ""
	if won:
		text = "Not guilty. The jury acquits %s." % case_data["client"]["name"]
	else:
		text = "Partial verdict: the jury is not convinced. The story goes on, but your reputation takes a hit."
	# Reputation and money values are placeholders for tuning.
	return {"result": "won" if won else "lost", "text": text, "jury": snappedf(jury, 0.1),
			"turns_used": turns_used, "reputation_delta": 10 if won else -5,
			"money_delta": 150 if won else -50}


## An alibi does not count until you say what it proves.
func _ask_what_it_proves(clue: Dictionary, after_counter: bool) -> Dictionary:
	var data: Dictionary = GameData.load_json("alibi_links")
	var names := {"client": case_data["client"]["name"], "culprit": case_data["culprit"]["name"]}
	var options: Array = []
	for o in data["options"]:
		options.append({"id": o["id"], "label": String(o["label"]).format(names), "correct": o.get("correct", false)})
	_shuffle(options)
	pending = {"clue": clue, "options": options, "after_counter": after_counter}
	phase = "await_link"
	var shown: Array = []
	for o in options:
		shown.append({"id": o["id"], "label": o["label"]})
	var text := String(data["prompt"])
	transcript.append(text)
	return {"event": "alibi_link", "text": text, "counters": shown}


func answer_link(option_id: String) -> Dictionary:
	if phase != "await_link":
		return {"event": "invalid", "text": "There is nothing to explain."}
	var clue: Dictionary = pending["clue"]
	var after_counter: bool = pending["after_counter"]
	var found := false
	var correct := false
	for o in pending["options"]:
		if o["id"] == option_id:
			found = true
			correct = o.get("correct", false)
	if not found:
		return {"event": "invalid", "text": "That is not one of your options."}
	phase = "idle"
	pending = {}
	if correct:
		return _finish_admit(clue, after_counter, 1.0, "")
	var wrong: String = String(GameData.load_json("alibi_links")["wrong_text"])
	patience -= 10
	return _finish_admit(clue, after_counter, 0.25, wrong)


func _admit(clue: Dictionary, after_counter: bool) -> Dictionary:
	if String(clue["role"]) == "alibi":
		return _ask_what_it_proves(clue, after_counter)
	return _finish_admit(clue, after_counter, 1.0, "")


func _finish_admit(clue: Dictionary, after_counter: bool, multiplier: float, prefix: String) -> Dictionary:
	var gain: float = float(clue["weight"])
	var patience_cost := 0
	var text := ""
	if String(clue["relevance"]) == "weak":
		gain *= 0.5
		patience_cost = 5
		text = "Admitted, but the jury shrugs and the judge frowns."
	else:
		text = "The evidence is admitted and the jury leans forward."
	gain *= 1.0 + 0.1 * float(skills["persuasion"])
	gain *= multiplier
	jury = minf(100.0, jury + gain)
	patience -= patience_cost
	if after_counter:
		momentum = maxi(0, momentum - 1)
		text = "Overruled. " + text
	turns_left -= 1
	turns_used += 1
	text += " (jury +%s)" % snappedf(gain, 0.1)
	if prefix != "":
		text = prefix + " " + text
	transcript.append(text)
	_check_end()
	return {"event": "admitted", "link_wrong": multiplier < 1.0, "clue_id": clue["id"], "gain": gain, "text": text}


func _sustain(clue: Dictionary, answered_correctly: bool) -> Dictionary:
	var penalty := maxi(5, 15 - 2 * int(skills["legal"]))
	patience -= penalty
	jury = maxf(0.0, jury - 3.0)
	turns_left -= 1
	turns_used += 1
	var text := "Sustained. "
	if not bool(clue["curable"]):
		text += String(clue["reason"])
		if answered_correctly:
			text += " Even the right answer could not save it."
	else:
		text += "Your answer did not hold up."
	text += " (judge patience -%d, jury -3)" % penalty
	transcript.append(text)
	_check_end()
	return {"event": "sustained", "clue_id": clue["id"], "text": text}


func _check_end() -> void:
	if patience <= 0 and not limited:
		limited = true
		turns_left = mini(turns_left, 3)
		transcript.append("The judge's patience is spent. You have at most 3 more moves.")
	if jury >= threshold:
		over = true
		won = true
		phase = "over"
	elif turns_left <= 0:
		over = true
		won = false
		phase = "over"


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
