extends "res://tests/test_case.gd"
## What the generated cases say: clues fit the crime, and witnesses have a voice of their own.

const GeneratorScript := preload("res://scripts/cases/case_generator.gd")
const GameDataScript := preload("res://scripts/cases/game_data.gd")
const CaseBookScript := preload("res://scripts/ui/case_book_screen.gd")

## Words that only make sense for some crimes: crime id -> clue words that must never appear.
const NEVER_IN := {
	"assault": ["pawn ticket", "claim check", "crowbar", "pry marks", "easy money"],
	"burglary": ["handkerchief", "settle things", "claim check"],
	"larceny": ["handkerchief", "settle things", "crowbar", "pry marks"],
}
const SEEDS := 300


func test_every_template_names_real_crimes() -> void:
	var known := {}
	for crime in GameDataScript.load_json("crimes"):
		known[crime["id"]] = true
	var templates: Dictionary = GameDataScript.load_json("clue_templates")
	for group in templates:
		for t in templates[group]:
			for crime_id in t.get("crimes", []):
				check(known.has(crime_id), "template '%s' names the unknown crime %s" % [String(t["text"]).left(30), crime_id])


func test_every_crime_has_enough_clues_in_every_group() -> void:
	var templates: Dictionary = GameDataScript.load_json("clue_templates")
	var needed := {"key_clean": 2, "key_curable": 1, "alibi": 1, "herring": 1, "trap": 2}
	for crime in GameDataScript.load_json("crimes"):
		for group in needed:
			var fits := 0
			for t in templates[group]:
				if not t.has("crimes") or t["crimes"].has(crime["id"]):
					fits += 1
			check(fits >= needed[group], "%s has %d %s clues, needs %d" % [crime["id"], fits, group, needed[group]])


func test_clues_always_fit_the_crime() -> void:
	var seen := {}
	for seed_value in SEEDS:
		var c: Dictionary = GeneratorScript.generate(seed_value)
		var crime_id: String = c["crime"]["id"]
		seen[crime_id] = int(seen.get(crime_id, 0)) + 1
		for clue in c["clues"]:
			for word in NEVER_IN[crime_id]:
				check(not String(clue["text"]).contains(word), "seed %d (%s) has a clue with '%s': %s" % [seed_value, crime_id, word, clue["text"]])
				check(not String(clue["quote"]).contains(word), "seed %d (%s) has a quote with '%s'" % [seed_value, crime_id, word])
	check(seen.size() == 3, "all three crimes come up in %d seeds" % SEEDS)


func test_no_shooting_clues_in_a_case_without_a_shooting() -> void:
	for seed_value in 100:
		for clue in GeneratorScript.generate(seed_value)["clues"]:
			check(not String(clue["text"]).contains("shell casing") and not String(clue["text"]).contains("revolver"), "seed %d mentions a gun" % seed_value)


func test_witness_statements_are_their_own() -> void:
	for seed_value in 100:
		var c: Dictionary = GeneratorScript.generate(seed_value)
		for w in c["witnesses"]:
			var statement := String(w["statement"])
			check(statement != "", "seed %d: %s has a statement" % [seed_value, w["name"]])
			for clue in c["clues"]:
				check(statement != String(clue["text"]), "seed %d: statement repeats an exhibit word for word" % seed_value)
			check(not statement.contains(w["name"] + " saw") and not statement.contains(w["name"] + " says"), "seed %d: statement is not third person" % seed_value)
			check(String(w["background"]) != "", "seed %d: %s has a background" % [seed_value, w["name"]])


func test_witness_statement_matches_what_they_know() -> void:
	for seed_value in 100:
		var c: Dictionary = GeneratorScript.generate(seed_value)
		for w in c["witnesses"]:
			for clue_id in w["clue_ids"]:
				for clue in c["clues"]:
					if clue["id"] == clue_id:
						check(String(w["statement"]).contains(String(clue["quote"])), "seed %d: statement includes the quote for %s" % [seed_value, clue_id])
						check(String(clue["quote"]) != "", "seed %d: a witness clue has a first-person quote" % seed_value)


func test_witnesses_with_testimony_have_a_bias() -> void:
	for seed_value in 100:
		var c: Dictionary = GeneratorScript.generate(seed_value)
		for w in c["witnesses"]:
			if w["clue_ids"].is_empty():
				check(String(w["bias"]) == "", "seed %d: a witness with nothing to say has no bias" % seed_value)
			else:
				check(String(w["bias"]) != "", "seed %d: %s has something to cross-examine" % [seed_value, w["name"]])


func test_unreliable_witnesses_have_a_weakness() -> void:
	var shaky := 0
	for seed_value in SEEDS:
		for w in GeneratorScript.generate(seed_value)["witnesses"]:
			if float(w["reliability"]) < 0.55:
				shaky += 1
				check(String(w["impairment"]) != "", "seed %d: a shaky witness has a weakness" % seed_value)
			if float(w["reliability"]) >= 0.75:
				check(String(w["impairment"]) == "", "seed %d: a solid witness has no weakness" % seed_value)
	check(shaky > 20, "shaky witnesses do come up (%d)" % shaky)


func test_cases_are_still_valid_and_replayable() -> void:
	for seed_value in SEEDS:
		var a: Dictionary = GeneratorScript.generate(seed_value)
		check(not a.is_empty(), "seed %d gives a case" % seed_value)
		check(JSON.stringify(a) == JSON.stringify(GeneratorScript.generate(seed_value)), "seed %d replays identically" % seed_value)


func test_witness_page_shows_statement_background_and_bias() -> void:
	var c: Dictionary = GeneratorScript.generate(7)
	var book: Control = CaseBookScript.new()
	var all: Array = []
	for clue in c["clues"]:
		all.append(clue["id"])
	book.configure({"case": c, "collected": all, "reputation": 0, "money": 0, "closed_cases": [], "saves": []}, "witnesses")
	var text: String = book.visible_text()
	var w: Dictionary = c["witnesses"][0]
	check(text.contains("STATEMENT"), "the page has a statement")
	check(text.contains(String(w["background"])), "the page shows the background")
	if String(w["bias"]) != "":
		check(text.contains("WORTH KNOWING") and text.contains(String(w["bias"])), "the page shows what is worth knowing")
	book.free()
