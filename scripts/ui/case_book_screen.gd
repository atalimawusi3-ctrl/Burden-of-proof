extends "res://scripts/ui/book_view.gd"
## The case book on the lawyer's desk.
##   Docket    : take a case (random or by seed), see the open case, closed cases
##   Case      : the charge, the places to search, the people to question
##   Evidence  : the exhibits collected so far
##   Witnesses : what each witness has said
##   Save      : autosave and manual slots
## It only asks for things (signals); the case manager does them and reopens the book.

signal take_case_requested(seed_value: int)
signal investigate_requested
signal question_requested(person_id: String)
signal drop_case_requested
signal save_requested(slot: String)
signal load_requested(slot: String)
signal play_scene_requested(scene_id: String)

const GameDataScript := preload("res://scripts/cases/game_data.gd")
const CLUES_PER_PAGE := 2
const LEDGER_PER_PAGE := 7
const COVER := Color("#24412f")

var _ctx: Dictionary = {}
var _drop_armed := false


## ctx: {case, collected, reputation, money, closed_cases, saves}
func configure(ctx: Dictionary, start_tab := "") -> void:
	_ctx = ctx
	var has_case: bool = not ctx["case"].is_empty()
	var tabs: Array = [{"id": "docket", "label": "Docket", "color": Color("#8c2b22")}]
	var spreads: Array = [
		{"tab": "docket", "build": _build_docket},
		{"tab": "docket", "build": _build_ledger},
	]
	if has_case:
		tabs.append({"id": "case", "label": "Case", "color": Color("#2f5d8a")})
		tabs.append({"id": "evidence", "label": "Evidence", "color": Color("#b07a1e")})
		tabs.append({"id": "witnesses", "label": "Witnesses", "color": Color("#4a6b3a")})
		spreads.append({"tab": "case", "build": _build_case_file})
		var pages := maxi(1, ceili(float(ctx["collected"].size()) / CLUES_PER_PAGE))
		for spread_number in range(ceili(pages / 2.0)):
			spreads.append({"tab": "evidence", "build": _build_evidence.bind(spread_number)})
		spreads.append({"tab": "witnesses", "build": _build_witnesses})
	if not ctx.get("scenes", []).is_empty():
		tabs.append({"id": "story", "label": "Story", "color": Color("#7a4a2a")})
		spreads.append({"tab": "story", "build": _build_story})
	tabs.append({"id": "save", "label": "Save", "color": Color("#5a4a6b")})
	spreads.append({"tab": "save", "build": _build_saves})
	set_content(COVER, tabs, spreads, start_tab)


## A number is the seed. Other text becomes a stable seed. Empty means a random one.
static func seed_from_text(text: String) -> int:
	var t := text.strip_edges()
	if t.is_empty():
		return randi() % 1000000
	return t.to_int() if t.is_valid_int() else absi(hash(t)) % 1000000


# ---- docket --------------------------------------------------------------

func _build_docket() -> Array:
	var case_data: Dictionary = _ctx["case"]
	var left := BookKit.page_column()
	var lc: VBoxContainer = left[1]
	lc.add_child(BookKit.heading("DOCKET"))
	lc.add_child(BookKit.typed("Reputation   %d" % _ctx["reputation"]))
	lc.add_child(BookKit.typed("Cash on hand $%d" % _ctx["money"]))
	lc.add_child(BookKit.rule())
	if case_data.is_empty():
		lc.add_child(BookKit.body("No case is open on your desk."))
		lc.add_child(BookKit.note("Every case has a number. Ask the clerk for the same number and you get the same case again, down to the last clue."))
	else:
		lc.add_child(BookKit.body("Open case"))
		lc.add_child(BookKit.typed(String(case_data["summary"])))
		lc.add_child(BookKit.typed("Case number %d" % case_data["seed"]))
		if String(_ctx.get("day_text", "")) != "":
			lc.add_child(BookKit.typed(String(_ctx["day_text"])))

	var right := BookKit.page_column()
	var rc: VBoxContainer = right[1]
	if case_data.is_empty():
		rc.add_child(BookKit.heading("Take a case"))
		rc.add_child(BookKit.body("Let the clerk send over whatever came in next."))
		var random_button := BookKit.ink_button("Random case")
		random_button.pressed.connect(func(): take_case_requested.emit(randi() % 1000000))
		rc.add_child(random_button)
		rc.add_child(BookKit.rule())
		rc.add_child(BookKit.body("Or ask for a case by its number:"))
		var seed_field := BookKit.seed_field("Case number")
		rc.add_child(seed_field)
		var seed_button := BookKit.ink_button("Open this case")
		seed_button.pressed.connect(func(): take_case_requested.emit(seed_from_text(seed_field.text)))
		rc.add_child(seed_button)
	else:
		rc.add_child(BookKit.heading("On your desk"))
		rc.add_child(BookKit.body("Prosecutor: %s" % case_data["prosecutor"]["name"]))
		rc.add_child(BookKit.body("Evidence gathered: %d of %d" % [_ctx["collected"].size(), case_data["clues"].size()]))
		rc.add_child(BookKit.note("When you are ready to argue it, walk to the County Courthouse."))
		rc.add_child(BookKit.rule())
		var drop := BookKit.ink_button("Drop this case", true)
		drop.pressed.connect(func():
			if _drop_armed:
				drop_case_requested.emit()
			else:
				_drop_armed = true
				drop.text = "Tap again to drop it for good")
		rc.add_child(drop)
	return [left[0], right[0]]


func _build_ledger() -> Array:
	var closed: Array = _ctx["closed_cases"]
	var newest_first: Array = closed.duplicate()
	newest_first.reverse()
	var left := BookKit.page_column()
	var right := BookKit.page_column()
	left[1].add_child(BookKit.heading("CLOSED CASES"))
	if newest_first.is_empty():
		left[1].add_child(BookKit.body("Nothing here yet. Every case you finish is written down in this ledger."))
		return [left[0], BookKit.blank_page()]
	for i in range(mini(newest_first.size(), LEDGER_PER_PAGE * 2)):
		var target: VBoxContainer = left[1] if i < LEDGER_PER_PAGE else right[1]
		target.add_child(_ledger_row(newest_first[i]))
	var won := 0
	var lost := 0
	for entry in closed:
		if entry["result"] == "won":
			won += 1
		elif entry["result"] == "lost":
			lost += 1
	right[1].add_child(BookKit.gap(8))
	right[1].add_child(BookKit.rule())
	right[1].add_child(BookKit.typed("Won %d   Lost %d   Settled %d" % [won, lost, closed.size() - won - lost]))
	return [left[0], right[0]]


func _ledger_row(entry: Dictionary) -> Control:
	var won: bool = entry["result"] == "won"
	var settled: bool = entry["result"] == "plea" or entry["result"] == "withdrawn"
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.add_child(BookKit.typed("No. %s  %s" % [entry["seed"], entry["crime"]]))
	var verdict_word := "ACQUITTED" if won else "LOST"
	if entry["result"] == "plea":
		verdict_word = "PLEA DEAL"
	elif entry["result"] == "withdrawn":
		verdict_word = "WITHDRAWN"
	var verdict := BookKit.note(verdict_word)
	verdict.add_theme_color_override("font_color", BookKit.INK if (won or settled) else BookKit.STAMP_RED)
	row.add_child(verdict)
	return row


# ---- the open case -------------------------------------------------------

func _build_case_file() -> Array:
	var c: Dictionary = _ctx["case"]
	var left := BookKit.page_column()
	var lc: VBoxContainer = left[1]
	lc.add_child(BookKit.heading("THE PEOPLE v. %s" % String(c["client"]["name"]).to_upper()))
	lc.add_child(BookKit.rule())
	lc.add_child(BookKit.body(String(c["summary"])))
	lc.add_child(BookKit.body("Prosecutor: %s" % c["prosecutor"]["name"]))
	if bool(_ctx.get("client_known_guilty", false)):
		lc.add_child(BookKit.note("Case number %d. Your client did it. You have to decide what to do about that." % c["seed"]))
	else:
		lc.add_child(BookKit.note("Case number %d. Your client says they are innocent. Find out whether that is true." % c["seed"]))
	if String(_ctx.get("day_text", "")) != "":
		lc.add_child(BookKit.typed(String(_ctx["day_text"])))
	var ask_client := BookKit.ink_button("Question your client")
	ask_client.pressed.connect(func(): question_requested.emit("client"))
	lc.add_child(ask_client)

	var right := BookKit.page_column()
	var rc: VBoxContainer = right[1]
	rc.add_child(BookKit.heading("Places to search"))
	for scene in c["scenes"]:
		rc.add_child(BookKit.body("- %s (go there to search)" % String(scene["name"])))
	rc.add_child(BookKit.gap(6))
	rc.add_child(BookKit.heading("People to question"))
	for w in c["witnesses"]:
		rc.add_child(BookKit.body("- %s (%s)" % [w["name"], _reliability_word(float(w["reliability"]))]))
	return [left[0], right[0]]


func _build_evidence(spread_number: int) -> Array:
	var c: Dictionary = _ctx["case"]
	var collected: Array = _ctx["collected"]
	if collected.is_empty():
		var empty := BookKit.page_column()
		var ec: VBoxContainer = empty[1]
		ec.add_child(BookKit.heading("EXHIBITS"))
		ec.add_child(BookKit.body("Nothing gathered yet."))
		ec.add_child(BookKit.note("Go to the places listed under Case and search the marked spots. Question the witnesses and your client from here. Mind the trial date."))
		return [empty[0], BookKit.blank_page()]
	var pages: Array = []
	for page_number in range(2):
		var first := (spread_number * 2 + page_number) * CLUES_PER_PAGE
		var page := BookKit.page_column()
		var pc: VBoxContainer = page[1]
		if first == 0:
			pc.add_child(BookKit.heading("EXHIBITS"))
		for i in range(first, mini(first + CLUES_PER_PAGE, collected.size())):
			pc.add_child(_exhibit(i + 1, _clue(c, collected[i]), c))
		pages.append(page[0] if first < collected.size() else BookKit.blank_page())
	return pages


func _exhibit(number: int, clue: Dictionary, c: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.add_child(BookKit.typed("EXHIBIT %d" % number))
	box.add_child(BookKit.body(String(clue["text"])))
	var weak := "Looks solid: no weak point you can see."
	if String(clue["flaw"]) != "":
		weak = "Weak point: %s. %s" % [GameDataScript.objection(clue["flaw"])["label"], GameDataScript.flaw_note(clue)]
	var source := "Found at %s." % _place_name(c, clue["found_at"])
	if String(clue["found_at"]).begins_with("w"):
		source = "Heard from %s." % _place_name(c, clue["found_at"])
	box.add_child(BookKit.note("%s Skill: %s. %s" % [source, String(clue["skill"]).capitalize(), weak]))
	box.add_child(BookKit.rule())
	return box


func _build_witnesses() -> Array:
	var c: Dictionary = _ctx["case"]
	var pages: Array = []
	for w in c["witnesses"]:
		var page := BookKit.page_column()
		var pc: VBoxContainer = page[1]
		pc.add_child(BookKit.heading(String(w["name"])))
		pc.add_child(BookKit.note("%s. %s" % [_reliability_word(float(w["reliability"])).capitalize(), String(w.get("background", ""))]))
		pc.add_child(BookKit.rule())
		# A witness with nothing to tell still gives a statement once the investigator has been.
		var heard: bool = _ctx.get("interviewed", []).has(w["id"])
		var told: PackedStringArray = []
		for clue in c["clues"]:
			if clue["found_at"] == w["id"] and _ctx["collected"].has(clue["id"]):
				told.append(String(clue["quote"]))
				heard = true
		if heard:
			pc.add_child(BookKit.typed("STATEMENT"))
			pc.add_child(BookKit.body("\"%s\"" % String(w["first_version"])))
			if not told.is_empty():
				pc.add_child(BookKit.typed("THEN THEY ADDED"))
				pc.add_child(BookKit.body("\"%s\"" % " ".join(told)))
			var worth: Array = []
			if String(w.get("bias", "")) != "":
				worth.append(String(w["bias"]))
			if String(w.get("impairment", "")) != "":
				worth.append(String(w["impairment"]))
			if not worth.is_empty():
				pc.add_child(BookKit.rule())
				pc.add_child(BookKit.typed("WORTH KNOWING"))
				for line in worth:
					pc.add_child(BookKit.body("- " + String(line)))
		else:
			pc.add_child(BookKit.body("You have not heard from %s yet." % w["name"]))
		pc.add_child(BookKit.note("Manner: %s" % String(w["demeanour"])))
		var ask_witness := BookKit.ink_button("Question %s" % w["name"])
		var who := String(w["id"])
		ask_witness.pressed.connect(func(): question_requested.emit(who))
		pc.add_child(ask_witness)
		pages.append(page[0])
	while pages.size() < 2:
		pages.append(BookKit.blank_page())
	return pages


# ---- saves ---------------------------------------------------------------

## The story so far: each scene of the chapter can be played from here until missions exist.
func _build_story() -> Array:
	var scenes: Array = _ctx.get("scenes", [])
	var left := BookKit.page_column()
	var right := BookKit.page_column()
	left[1].add_child(BookKit.heading("THE LAST WITNESS"))
	left[1].add_child(BookKit.note(String(_ctx.get("story_title", ""))))
	left[1].add_child(BookKit.rule())
	for i in scenes.size():
		var target: VBoxContainer = left[1] if i < 4 else right[1]
		var row: Dictionary = scenes[i]
		var b := BookKit.ink_button(String(row["label"]))
		b.pressed.connect(func(): play_scene_requested.emit(String(row["id"])))
		target.add_child(b)
		target.add_child(BookKit.gap(4))
	right[1].add_child(BookKit.note("Scenes play in order as missions arrive. Until then you can play any of them from here."))
	return [left[0], right[0]]


func _build_saves() -> Array:
	var rows: Array = _ctx["saves"]
	var left := BookKit.page_column()
	var right := BookKit.page_column()
	left[1].add_child(BookKit.heading("SAVE AND LOAD"))
	for i in rows.size():
		var target: VBoxContainer = left[1] if i < 2 else right[1]
		target.add_child(_save_block(rows[i]))
	right[1].add_child(BookKit.note("A trial in progress is not saved. If you leave court, you start that trial again."))
	return [left[0], right[0]]


func _save_block(row: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(BookKit.body(String(row["label"])))
	var detail := "Empty"
	if row["status"] == "ok":
		detail = String(row["summary"])
	elif row["status"] == "damaged":
		detail = "Damaged save file. It cannot be loaded."
	box.add_child(BookKit.note(detail))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	if row["can_save"]:
		var save := BookKit.ink_button("Save here")
		save.pressed.connect(func(): save_requested.emit(row["slot"]))
		buttons.add_child(save)
	var load_button := BookKit.ink_button("Load")
	load_button.disabled = row["status"] != "ok"
	load_button.pressed.connect(func(): load_requested.emit(row["slot"]))
	buttons.add_child(load_button)
	box.add_child(buttons)
	box.add_child(BookKit.rule())
	return box


# ---- helpers -------------------------------------------------------------

func _clue(c: Dictionary, clue_id: String) -> Dictionary:
	for clue in c["clues"]:
		if clue["id"] == clue_id:
			return clue
	return {}


func _place_name(c: Dictionary, place_id: String) -> String:
	for s in c["scenes"]:
		if s["id"] == place_id:
			return String(s["name"])
	for w in c["witnesses"]:
		if w["id"] == place_id:
			return String(w["name"])
	return place_id


func _reliability_word(r: float) -> String:
	if r >= 0.8:
		return "solid witness"
	if r >= 0.6:
		return "steady witness"
	return "shaky witness"
