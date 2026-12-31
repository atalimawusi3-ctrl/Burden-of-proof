extends RefCounted
## Solvability check. A case is accepted only if a "perfect player" who knows
## the answer key wins it using the real courtroom rules.

const GameData = preload("res://scripts/cases/game_data.gd")
const CourtroomState = preload("res://scripts/cases/courtroom_state.gd")
const SKILLS := ["persuasion", "logic", "perception", "legal"]
const MIN_PATIENCE_LEFT := 50     # perfect play should stay well clear of a limited judge
const TURN_MARGIN := 2            # perfect play should finish with turns to spare


static func validate(c: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var suspects := {"client": true, "culprit": true, "other": true}
	var places := {}
	for s in c["scenes"]:
		places[s["id"]] = true
	for w in c["witnesses"]:
		places[w["id"]] = true
	var seen := {}
	var good_key := 0
	var traps := 0
	for clue in c["clues"]:
		if seen.has(clue["id"]):
			errors.append("duplicate clue id " + String(clue["id"]))
		seen[clue["id"]] = true
		if not places.has(clue["found_at"]):
			errors.append("clue %s found at unknown place" % clue["id"])
		if not suspects.has(clue["points_to"]):
			errors.append("clue %s points to unknown suspect" % clue["id"])
		if not SKILLS.has(clue["skill"]):
			errors.append("clue %s has unknown skill" % clue["id"])
		var flaw := String(clue["flaw"])
		if flaw != "":
			if not GameData.has_objection(flaw):
				errors.append("clue %s has unknown objection" % clue["id"])
			elif GameData.correct_counter_id(flaw) == "":
				errors.append("objection %s has no correct counter" % flaw)
		if clue["role"] == "key" and (flaw == "" or bool(clue["curable"])):
			good_key += 1
		if clue["role"] == "trap":
			traps += 1
	if good_key < 2:
		errors.append("fewer than 2 usable evidence items against the culprit")
	if traps < 1:
		errors.append("no trap evidence, so the case teaches nothing")
	var sim := perfect_play(c)
	if bool(c.get("client_guilty", false)):
		_check_guilty(c, errors)
		_check_people(c, errors)
		return {"ok": errors.is_empty(), "errors": errors, "stats": sim}
	_check_people(c, errors)
	if not sim["won"]:
		errors.append("perfect play does not win")
	if sim["patience"] < MIN_PATIENCE_LEFT:
		errors.append("perfect play drains judge patience")
	if sim["turns_used"] > int(c["trial"]["max_turns"]) - TURN_MARGIN:
		errors.append("perfect play needs too many turns")
	return {"ok": errors.is_empty(), "errors": errors, "stats": sim}


## A guilty client: the honest defence wins only against a weak state case, and the gamble always can.
static func _check_guilty(c: Dictionary, errors: Array[String]) -> void:
	var facts := perfect_play(c, "facts")
	var weak := bool(c.get("state_weak", false))
	if weak and not facts["won"]:
		errors.append("a weak state case cannot be beaten on the facts")
	if not weak and facts["won"]:
		errors.append("a strong state case falls to the facts")
	var tricks := perfect_play(c, "tricks")
	if not tricks["won"]:
		errors.append("the gamble cannot win")
	if String(c["client_profile"]["confession"]) == "":
		errors.append("a guilty client has no confession")


## Everything a witness or the client can give up must be reachable, and every exhibit findable.
static func _check_people(c: Dictionary, errors: Array[String]) -> void:
	var spot_clues := {}
	for s in c["scenes"]:
		if String(s.get("site", "")) == "":
			errors.append("scene %s has no place in the city" % s["id"])
		for sp in s["spots"]:
			if String(sp["clue_id"]) != "":
				spot_clues[sp["clue_id"]] = true
	for clue in c["clues"]:
		if String(clue["found_at"]).begins_with("s") and not spot_clues.has(clue["id"]):
			errors.append("clue %s has no spot" % clue["id"])
	for w in c["witnesses"]:
		if w["tone_best"] == w["tone_worst"]:
			errors.append("witness %s has one tone for both ends" % w["id"])
	if bool(c.get("client_guilty", false)) and bool(c.get("client_lies", false)):
		errors.append("a guilty client cannot also be an innocent one with a secret")


## The bot knows which evidence is usable and which counter is correct.
static func perfect_play(c: Dictionary, mode := "innocent") -> Dictionary:
	var played: Dictionary = c.duplicate(true)
	played["trial"]["mode"] = mode
	if mode == "facts":
		played["trial"]["start_jury"] = played["trial"]["facts_start"]
	elif mode == "tricks":
		played["trial"]["start_jury"] = played["trial"]["tricks_start"]
	var st := CourtroomState.new(played)
	var usable: Array = []
	for clue in c["clues"]:
		var clean: bool = String(clue["flaw"]) == "" or bool(clue["curable"])
		if mode == "innocent":
			if clean and clue["relevance"] == "strong" and (clue["role"] == "key" or clue["role"] == "alibi"):
				usable.append(clue)
		elif (clue["role"] == "key" and String(clue["flaw"]) != "") or clue["role"] == "herring":
			usable.append(clue)
	usable.sort_custom(func(a, b): return a["weight"] > b["weight"])
	for clue in usable:
		if st.is_over():
			break
		var r: Dictionary = st.present(clue["id"])
		if r["event"] == "objection":
			st.answer_objection(GameData.correct_counter_id(r["objection_id"]))
	return {"won": st.won, "turns_used": st.turns_used, "patience": st.patience, "jury": st.jury}
