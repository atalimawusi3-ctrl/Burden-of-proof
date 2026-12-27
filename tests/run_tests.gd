extends SceneTree
## Headless test runner:
##   godot --headless --path . --script res://tests/run_tests.gd
## Exits with code 1 if any test fails.


func _initialize() -> void:
	# Wait one frame so the root node is inside the tree and physics is ready.
	await process_frame
	var total := 0
	var failed := 0
	for file in _suite_files():
		var script = load("res://tests/" + file)
		if script == null:
			failed += 1
			total += 1
			print("FAIL  %s could not be loaded (see the error above)" % file)
			continue
		var suite = script.new()
		suite.tree = self
		for method in suite.get_method_list():
			var test_name: String = method["name"]
			if not test_name.begins_with("test_"):
				continue
			total += 1
			suite.errors.clear()
			await suite.call(test_name)  # lets tests wait for physics frames
			if suite.errors.is_empty():
				print("PASS  %s::%s" % [file, test_name])
			else:
				failed += 1
				print("FAIL  %s::%s" % [file, test_name])
				for error in suite.errors:
					print("        - " + error)
	print("\n%d tests, %d failed" % [total, failed])
	quit(1 if failed > 0 else 0)


func _suite_files() -> Array[String]:
	var files: Array[String] = []
	for file in DirAccess.get_files_at("res://tests"):
		if file.begins_with("test_") and file.ends_with(".gd") and file != "test_case.gd":
			files.append(file)
	files.sort()
	return files
