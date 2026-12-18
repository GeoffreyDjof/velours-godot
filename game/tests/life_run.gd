extends SceneTree
## godot --windowed --resolution 1920x1080 --disable-vsync --fixed-fps 60 --script res://game/tests/life_run.gd -- --seed=1234

const Runner := preload("res://qa/run.gd")
var errors := Runner.Errors.new()


func _initialize() -> void:
	OS.add_logger(errors)
	_run.call_deferred()


func _run() -> void:
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	var pilot: Node = load("res://game/tests/life_pilot.gd").new()
	root.add_child(pilot)
	await pilot.run(DisplayServer.get_name() != "headless")
	pilot.finish()
	pilot.free()
	OS.delay_msec(300)
	await process_frame
	OS.remove_logger(errors)
	quit(1 if errors.count else 0)
