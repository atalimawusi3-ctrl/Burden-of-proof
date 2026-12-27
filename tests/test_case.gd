extends RefCounted
## Minimal test base. Suites extend this and define methods named test_*.

var tree: SceneTree
var errors: Array[String] = []


func check(condition: bool, message: String) -> void:
	if not condition:
		errors.append(message)


func check_near(actual: float, expected: float, message: String, eps := 0.001) -> void:
	if absf(actual - expected) > eps:
		errors.append("%s (expected %s, got %s)" % [message, expected, actual])
