extends RefCounted

const Sieste := preload("sieste.gd")


func test_capture_accepts_relative_and_resource_paths_only_for_sieste() -> void:
	var scene := preload("Sieste.tscn").resource_path
	assert(Sieste.capture_path(["--seed=1234", "--capture=master/tests/Sieste.tscn"]) == scene)
	assert(Sieste.capture_path(["--capture=res://master/tests/Sieste.tscn"]) == scene)
	assert(Sieste.capture_path(["--capture=./master/tests/../tests/Sieste.tscn"]) == scene)
	assert(Sieste.capture_path(["--capture=world/Sandbox.tscn"]) != scene)
	assert(Sieste.capture_path([]).is_empty())
