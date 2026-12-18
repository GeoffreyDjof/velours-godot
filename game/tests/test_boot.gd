extends Node


func test_age_is_known_before_the_first_model_is_instantiated() -> void:
	var launches := {"nest": "Chaton.tscn", "kitten": "Chaton.tscn", "young": "Jeune.tscn",
		"adult": "miso.glb", "old": "Vieux.tscn"}
	for age: String in launches:
		var output: Array = []
		var args := PackedStringArray(["--headless", "--quit-after", "360", "--path",
			ProjectSettings.globalize_path("res://"), "res://game/tests/Boot.tscn",
			"--", "--seed=1234", "--age=" + age])
		var result := OS.execute(OS.get_executable_path(), args, output, true)
		var log := "\n".join(output)
		assert(result == OK and not "ERROR:" in log, log)
		assert("Départ · %s · " % age in log and "/%s · 1234" % launches[age] in log, log)
