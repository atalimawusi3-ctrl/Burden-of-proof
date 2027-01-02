extends "res://tests/test_case.gd"
## The end credits: data, the rolling screen, and credit lines for every model in the game.

const CreditsScript := preload("res://scripts/ui/credits_screen.gd")
const Library := preload("res://scripts/world/character_library.gd")


func test_every_credit_line_is_complete() -> void:
	var data: Dictionary = CreditsScript.load_data()
	check(data.has("lines") and data["lines"].size() > 5, "the credits have content")
	for line in data.get("lines", []):
		if line["t"] == "credit":
			for key in ["what", "title", "by", "licence", "where"]:
				check(String(line.get(key, "")) != "", "credit for %s has %s" % [line.get("what", "?"), key])


func test_every_model_in_the_library_is_credited() -> void:
	var text := JSON.stringify(CreditsScript.load_data())
	var needles := {"reed": "Thomas Reed", "whitaker": "Judge Whitaker", "mercer": "Frank Mercer", "receptionist": "hotel receptionist", "elias": "Elias Vale", "sloane": "Boss Mafia", "officer": "Police Officer", "whitmore": "Samuel Whitmore"}
	for role in Library.ROLES:
		check(needles.has(role), "%s has a credit check in this test (add one when adding a role)" % role)
		if needles.has(role):
			check(needles[role] in text, "%s is credited" % role)
	check("Judge's Gavel" in text, "the gavel is credited")


func test_the_screen_rolls_up_and_ends() -> void:
	var screen: Control = CreditsScript.new()
	screen.size = Vector2(1280, 720)
	tree.root.add_child(screen)
	var started: float = screen.offset
	screen._process(1.0)
	check(screen.offset > started, "the text rises")
	var ended := []
	screen.finished.connect(func(): ended.append(true))
	screen._fast = true
	for i in 3000:
		screen._process(1.0)
	check(screen.done and ended.size() == 1, "it ends once the last line has gone, and only once")
	screen.free()


func test_the_manager_plays_credits_as_an_overlay() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	var manager: Node = main.get_node("Cases")
	manager.transitions_enabled = false
	check(manager.play_credits(), "credits start")
	check(manager.has_overlay(), "they sit over the game")
	manager.current_screen().end()
	check(not manager.has_overlay(), "they close when they end")
	main.free()
