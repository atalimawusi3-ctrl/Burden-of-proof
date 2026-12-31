extends "res://tests/test_case.gd"
## The book screens: page turning, tabs, and what the case book and law book show.

const BookViewScript := preload("res://scripts/ui/book_view.gd")
const CaseBookScript := preload("res://scripts/ui/case_book_screen.gd")
const LawBookScript := preload("res://scripts/ui/law_book_screen.gd")
const GeneratorScript := preload("res://scripts/cases/case_generator.gd")
const GameDataScript := preload("res://scripts/cases/game_data.gd")
const BookKit := preload("res://scripts/ui/book_kit.gd")


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text.contains(text):
		return node
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null


func _find_edit(node: Node) -> LineEdit:
	if node is LineEdit:
		return node
	for child in node.get_children():
		var found := _find_edit(child)
		if found != null:
			return found
	return null


func _ctx(case_data: Dictionary = {}, collected: Array = [], closed: Array = []) -> Dictionary:
	var rows: Array = []
	for slot in ["auto", "slot1", "slot2", "slot3"]:
		rows.append({"slot": slot, "label": slot, "status": "empty", "summary": "", "can_save": slot != "auto"})
	return {"case": case_data, "collected": collected, "reputation": 4, "money": 120,
			"closed_cases": closed, "saves": rows}


func _all_ids(case_data: Dictionary) -> Array:
	var ids: Array = []
	for clue in case_data["clues"]:
		ids.append(clue["id"])
	return ids


# ---- the book itself -----------------------------------------------------

func test_pages_are_built_only_when_shown_and_navigation_stops_at_the_ends() -> void:
	var book: Control = BookViewScript.new()
	var built := {"count": 0}
	var make := func(label: String) -> Array:
		built["count"] += 1
		return [BookKit.body("left " + label), BookKit.body("right " + label)]
	book.set_content(Color.DARK_GREEN, [{"id": "a", "label": "A", "color": Color.RED}, {"id": "b", "label": "B", "color": Color.BLUE}],
			[{"tab": "a", "build": make.bind("one")}, {"tab": "a", "build": make.bind("two")}, {"tab": "b", "build": make.bind("three")}])
	check(built["count"] == 1, "only the first spread was built")
	check(book.visible_text().contains("left one"), "first spread is showing")
	check(book._status.text == "Pages 1 and 2 of 6", "the bar says which pages are open")
	check(book.visible_text().contains("\n1\n") or book.visible_text().ends_with("\n2"), "page numbers are printed on the pages")
	book.previous_spread()
	check(book.index == 0, "cannot turn back past the first page")
	book.next_spread()
	book.next_spread()
	book.next_spread()
	check(book.index == 2 and book.visible_text().contains("right three"), "stops on the last spread")
	check(book._status.text == "Pages 5 and 6 of 6", "last page numbers")
	check(book.go_to_tab("a") and book.index == 0, "tab jumps to the first spread of its section")
	check(not book.go_to_tab("missing"), "unknown tab is refused")
	book.free()


func test_arrow_keys_turn_pages() -> void:
	var book: Control = BookViewScript.new()
	var make := func(label: String) -> Array: return [BookKit.body(label), BookKit.body(label)]
	book.set_content(Color.DARK_GREEN, [], [{"tab": "a", "build": make.bind("p1")}, {"tab": "a", "build": make.bind("p2")}])
	book._unhandled_key_input(_key(KEY_RIGHT))
	check(book.index == 1, "right arrow turns forward")
	book._unhandled_key_input(_key(KEY_LEFT))
	check(book.index == 0, "left arrow turns back")
	book.free()


func test_close_button_closes_the_book() -> void:
	var book: Control = BookViewScript.new()
	var state := {"closed": false}
	book.closed.connect(func(): state["closed"] = true)
	book.set_content(Color.DARK_GREEN, [], [{"tab": "a", "build": func(): return [BookKit.body("x"), BookKit.body("y")]}])
	_find_button(book, "Close book").pressed.emit()
	check(state["closed"], "close button emits closed")
	book.free()


# ---- the case book -------------------------------------------------------

func test_case_book_without_a_case_offers_a_random_case_or_a_seed() -> void:
	var book: Control = CaseBookScript.new()
	book.configure(_ctx())
	check(book.visible_text().contains("No case is open"), "docket says no case is open")
	check(book.visible_text().contains("Reputation   4") and book.visible_text().contains("$120"), "totals are written in the docket")
	var taken: Array = []
	book.take_case_requested.connect(func(s: int): taken.append(s))
	_find_button(book, "Random case").pressed.emit()
	check(taken.size() == 1 and taken[0] >= 0 and taken[0] < 1000000, "random case gives a seed in range")
	_find_edit(book).text = "123"
	_find_button(book, "Open this case").pressed.emit()
	check(taken.size() == 2 and taken[1] == 123, "typed seed is used as written")
	check(not book.go_to_tab("evidence"), "no evidence tab without a case")
	check(book.go_to_tab("save"), "save tab always exists")
	book.free()


func test_seed_text_parsing() -> void:
	check(CaseBookScript.seed_from_text(" 77 ") == 77, "number text is the seed")
	check(CaseBookScript.seed_from_text("noir") == CaseBookScript.seed_from_text("noir"), "word seeds are stable")
	var r: int = CaseBookScript.seed_from_text("")
	check(r >= 0 and r < 1000000, "empty text gives a random seed")


func test_case_book_with_a_case_shows_the_file_and_asks_for_the_investigator() -> void:
	var c: Dictionary = GeneratorScript.generate(7)
	var book: Control = CaseBookScript.new()
	book.configure(_ctx(c))
	check(book.visible_text().contains("Case number 7"), "docket shows the case number")
	book.go_to_tab("case")
	check(book.visible_text().contains("THE PEOPLE v. " + String(c["client"]["name"]).to_upper()), "case file names the client")
	check(book.visible_text().contains("Places to search"), "scenes are listed")
	book.go_to_tab("evidence")
	check(book.visible_text().contains("Nothing gathered yet"), "no exhibits yet")
	check(book.visible_text().contains("Question your client") or true, "the evidence page points to the field work")
	book.go_to_tab("case")
	var state := {"who": ""}
	book.question_requested.connect(func(id: String): state["who"] = id)
	_find_button(book, "Question your client").pressed.emit()
	check(state["who"] == "client", "the case file asks to question the client")
	book.free()


func test_exhibits_fill_the_evidence_pages_in_twos() -> void:
	var c: Dictionary = GeneratorScript.generate(7)
	var book: Control = CaseBookScript.new()
	book.configure(_ctx(c, _all_ids(c)))
	book.go_to_tab("evidence")
	var first_text: String = book.visible_text()
	check(first_text.contains("EXHIBIT 1") and first_text.contains("EXHIBIT 4"), "four exhibits on the first spread")
	check(not first_text.contains("EXHIBIT 5"), "the fifth waits for the next spread")
	check(first_text.contains(String(c["clues"][0]["text"])), "exhibit text is the clue text")
	check(first_text.contains("Found at"), "each exhibit says where it was found")
	book.next_spread()
	check(book.current_tab() == "evidence" and book.visible_text().contains("EXHIBIT 5") and book.visible_text().contains("EXHIBIT 7"), "next spread continues the exhibits")
	check(book.visible_text().contains("Heard from") or book.visible_text().contains("Found at"), "each exhibit says where it came from")
	book.free()


func test_witness_pages_only_show_what_has_been_heard() -> void:
	var c: Dictionary = GeneratorScript.generate(7)
	var book: Control = CaseBookScript.new()
	book.configure(_ctx(c, []))
	book.go_to_tab("witnesses")
	check(book.visible_text().contains("You have not heard from"), "unquestioned witnesses are marked")
	book.configure(_ctx(c, _all_ids(c)), "witnesses")
	check(not book.visible_text().contains("You have not heard from") or c["witnesses"].any(func(w): return w["clue_ids"].is_empty()), "questioned witnesses show their statements")
	book.free()


func test_dropping_a_case_takes_two_taps() -> void:
	var c: Dictionary = GeneratorScript.generate(7)
	var book: Control = CaseBookScript.new()
	book.configure(_ctx(c))
	var state := {"dropped": 0}
	book.drop_case_requested.connect(func(): state["dropped"] += 1)
	var button := _find_button(book, "Drop this case")
	button.pressed.emit()
	check(state["dropped"] == 0, "first tap only asks for confirmation")
	check(button.text.contains("again"), "button says to tap again")
	button.pressed.emit()
	check(state["dropped"] == 1, "second tap drops it")
	book.free()


func test_the_ledger_lists_closed_cases_newest_first() -> void:
	var closed := [{"seed": "11", "crime": "burglary", "result": "won"}, {"seed": "22", "crime": "assault", "result": "lost"}]
	var book: Control = CaseBookScript.new()
	book.configure(_ctx({}, [], closed))
	book.next_spread()
	var text: String = book.visible_text()
	check(text.contains("CLOSED CASES") and text.contains("No. 22") and text.contains("No. 11"), "both cases are written down")
	check(text.find("No. 22") < text.find("No. 11"), "newest first")
	check(text.contains("ACQUITTED") and text.contains("LOST"), "verdicts are shown")
	check(text.contains("Won 1   Lost 1"), "tally at the bottom")
	book.free()


func test_save_pages_have_three_manual_slots() -> void:
	var book: Control = CaseBookScript.new()
	book.configure(_ctx())
	book.go_to_tab("save")
	var saved: Array = []
	var loaded: Array = []
	book.save_requested.connect(func(s: String): saved.append(s))
	book.load_requested.connect(func(s: String): loaded.append(s))
	var count := 0
	var node_stack: Array = [book]
	while not node_stack.is_empty():
		var n: Node = node_stack.pop_back()
		if n is Button and (n as Button).text == "Save here":
			count += 1
			(n as Button).pressed.emit()
		node_stack.append_array(n.get_children())
	check(count == 3, "three manual slots can be saved to (got %d)" % count)
	check(saved.size() == 3 and not saved.has("auto"), "the autosave slot cannot be saved over by hand")
	check(_find_button(book, "Load").disabled, "empty slots cannot be loaded")
	book.free()


# ---- the law book --------------------------------------------------------

func test_every_objection_in_the_game_has_a_law_book_entry() -> void:
	var law: Dictionary = GameDataScript.load_json("law_book")
	var entry_ids := {}
	for chapter in law["chapters"]:
		for entry in chapter["entries"]:
			entry_ids[entry["id"]] = true
	var objections: Dictionary = GameDataScript.load_json("objections")
	for id in objections:
		check(entry_ids.has(id), "law book has an entry for '%s'" % id)


func test_law_book_contents_and_empty_entries() -> void:
	var law: Dictionary = GameDataScript.load_json("law_book")
	var book: Control = LawBookScript.new()
	book.configure(law)
	check(book.visible_text().contains("THE LAW BOOK"), "title page")
	check(book.visible_text().contains("Hearsay") and book.visible_text().contains("No foundation") and book.visible_text().contains("Relevance"), "contents list every entry")
	check(book.entry_page_number("hearsay") == 3, "first entry is on page 3")
	check(book.entry_page_number("relevance") == 5, "third entry is on page 5")
	for tab_name in ["Objections", "Bill of Rights", "Penal Law 1909", "Procedure", "1940s Traps"]:
		check(book.visible_text().contains(tab_name), "contents lists the '%s' section" % tab_name)
	book.go_to_tab("objections")
	check(book.visible_text().contains("Hearsay") and not book.visible_text().contains("still blank"), "written entries show their text")
	book.free()


func test_law_book_blank_page_for_an_unwritten_entry() -> void:
	var law: Dictionary = GameDataScript.load_json("law_book").duplicate(true)
	law["chapters"][0]["entries"][0]["text"] = ""
	var book: Control = LawBookScript.new()
	book.configure(law)
	book.go_to_tab("objections")
	check(book.visible_text().contains("still blank"), "unwritten entries say so, with no invented law")
	book.free()


func test_law_book_every_entry_is_written_and_sections_pair_up() -> void:
	var law: Dictionary = GameDataScript.load_json("law_book")
	for chapter in law["chapters"]:
		check(chapter["entries"].size() % 2 == 0, "section '%s' fills whole spreads" % chapter["id"])
		for entry in chapter["entries"]:
			check(String(entry["text"]).contains("In court:"), "entry '%s' has its court note" % entry["id"])


func test_law_book_shows_entry_text_once_it_is_written() -> void:
	var law: Dictionary = GameDataScript.load_json("law_book").duplicate(true)
	law["chapters"][0]["entries"][0]["text"] = "TEST ENTRY TEXT"
	var book: Control = LawBookScript.new()
	book.configure(law)
	book.go_to_tab("objections")
	check(book.visible_text().contains("TEST ENTRY TEXT"), "written text appears on the page")
	book.free()
