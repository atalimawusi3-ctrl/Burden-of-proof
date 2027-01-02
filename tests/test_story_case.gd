extends "res://tests/test_case.gd"
const SITE_RADIUS_SLACK := 2.0

const Gen = preload("res://scripts/cases/case_generator.gd")
const Validator = preload("res://scripts/cases/case_validator.gd")


func test_chapter_one_case_is_valid() -> void:
	var seed_value: int = Gen.story_seed("ch01")
	check(seed_value != 0, "chapter one has a reserved case seed")
	var c: Dictionary = Gen.generate(seed_value)
	check(c.get("client", {}).get("name", "") == "Samuel Whitmore", "story case is Whitmore's")
	var report: Dictionary = Validator.validate(c)
	check(report["ok"], "story case is solvable: " + str(report["errors"]))
	check(not bool(c["client_guilty"]), "Whitmore is innocent")
	check(c["witnesses"].size() == 3 and c["scenes"].size() == 2, "three witnesses, two scenes")


func test_the_manager_takes_grants_and_reports_the_story_case() -> void:
	var manager: Node = load("res://scripts/cases/case_manager.gd").new()
	check(not manager.has_story_case("ch01"), "nothing filed yet")
	check(manager.take_story_case("ch01"), "the story case can be filed")
	check(manager.has_story_case("ch01"), "and is recognised as the story case")
	manager.grant_clue("c1")
	manager.grant_clue("c1")
	check(manager.collected == ["c1"], "the envelope is granted once")
	check(not manager.story_case_closed("ch01"), "not closed before a verdict")
	manager.closed_cases.append({"seed": str(Gen.story_seed("ch01")), "crime": "murder", "result": "won"})
	check(manager.story_case_closed("ch01"), "closed once the ledger has it")
	manager.free()


func test_the_caldwell_site_is_reachable_from_the_street() -> void:
	var city_script := load("res://scripts/world/city.gd")
	var spot: Vector3 = city_script.SITE_MOVES["CrimeScene"]
	# Block (-40, 0) is 28 m wide: anything within 14 m of its centre on both axes is inside the building.
	check(absf(spot.x + 40.0) >= 14.0 - SITE_RADIUS_SLACK or absf(spot.z) >= 14.0 - SITE_RADIUS_SLACK, "the site sits on the block's street face")
