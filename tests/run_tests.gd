extends SceneTree
## Lance toutes les méthodes `test_*` des fichiers `tests/test_*.gd`.
## godot --headless --path . --script res://tests/run_tests.gd


func _initialize() -> void:
	var failures: int = 0
	var count: int = 0
	for file: String in DirAccess.get_files_at("res://tests"):
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var script: GDScript = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			printerr("ÉCHEC %s : le script ne se charge pas" % file)
			failures += 1
			continue
		var suite: TestSuite = script.new()
		for method: Dictionary in script.get_script_method_list():
			var test: String = method["name"]
			if not test.begins_with("test_"):
				continue
			count += 1
			suite.errors.clear()
			suite.checks = 0
			suite.call(test)
			if suite.checks == 0:
				suite.errors.append("aucune vérification exécutée")
			if suite.errors.is_empty():
				print("ok    %s %s" % [file, test])
			else:
				failures += 1
				printerr("ÉCHEC %s %s : %s" % [file, test, " ; ".join(suite.errors)])
	print("%d tests, %d échecs" % [count, failures])
	quit(1 if failures > 0 or count == 0 else 0)
