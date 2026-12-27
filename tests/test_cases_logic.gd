extends "res://tests/test_case.gd"
## Case generator, solvability validator and courtroom rules (no scenes needed).

const GeneratorScript := preload("res://scripts/cases/case_generator.gd")
const ValidatorScript := preload("res://scripts/cases/case_validator.gd")
const CourtroomScript := preload("res://scripts/cases/courtroom_state.gd")
const GameDataScript := preload("res://scripts/cases/game_data.gd")


func _trap_id(c: Dictionary) -> String:
	for clue in c["clues"]:
		if clue["role"] == "trap":
			return clue["id"]
	return ""


func test_many_seeds_give_valid_solvable_cases() -> void:
	var bad := 0
	for s in range(150):
		var c: Dictionary = GeneratorScript.generate(s)
		if c.is_empty() or not ValidatorScript.validate(c)["ok"]:
			bad += 1
	check(bad == 0, "%d of 150 seeds gave an invalid case" % bad)


func test_same_seed_rebuilds_the_same_case() -> void:
	var a: Dictionary = GeneratorScript.generate(42)
	var b: Dictionary = GeneratorScript.generate(42)
	check(JSON.stringify(a) == JSON.stringify(b), "same seed, identical case")
	check(JSON.stringify(a) != JSON.stringify(GeneratorScript.generate(43)), "different seeds differ")


func test_perfect_play_always_wins() -> void:
	var losses := 0
	for s in range(100):
		if not ValidatorScript.perfect_play(GeneratorScript.generate(s))["won"]:
			losses += 1
	check(losses == 0, "perfect play lost %d of 100 cases" % losses)


func test_trap_is_sustained_even_with_the_right_counter() -> void:
	var c: Dictionary = GeneratorScript.generate(7)
	var state := CourtroomScript.new(c)
	var r: Dictionary = state.present(_trap_id(c))
	check(r["event"] == "objection", "trap draws an objection")
	var r2: Dictionary = state.answer_objection(GameDataScript.correct_counter_id(r["objection_id"]))
	check(r2["event"] == "sustained", "trap sustained regardless")
	check(state.patience < 100, "sustained objection costs judge patience")
	check(state.present(_trap_id(c))["event"] == "invalid", "cannot present the same evidence twice")


func test_unknown_counter_is_rejected_without_changing_state() -> void:
	var c: Dictionary = GeneratorScript.generate(7)
	var state := CourtroomScript.new(c)
	state.present(_trap_id(c))
	var before := state.turns_left
	check(state.answer_objection("nonsense")["event"] == "invalid", "unknown counter rejected")
	check(state.turns_left == before and state.phase == "await_counter", "state unchanged")


func test_empty_judge_patience_limits_remaining_turns() -> void:
	var c: Dictionary = GeneratorScript.generate(9)
	var state := CourtroomScript.new(c)
	state.patience = 1
	var r: Dictionary = state.present(_trap_id(c))
	state.answer_objection(r["counters"][0]["id"])
	check(state.limited, "judge limits the player at zero patience")
	check(state.turns_left <= 3, "at most 3 turns remain")


func test_running_out_of_turns_loses() -> void:
	var c: Dictionary = GeneratorScript.generate(11)
	var state := CourtroomScript.new(c)
	state.turns_left = 1
	var r: Dictionary = state.present(_trap_id(c))
	state.answer_objection(r["counters"][0]["id"])
	check(state.over and not state.won, "trial lost when turns run out")
	check(state.verdict()["reputation_delta"] < 0, "a loss costs reputation")
