extends SceneTree
## godot --headless --script res://world/tests/instantiation.gd -- --seed=1234


func _initialize() -> void:
	_measure.call_deferred()


func _measure() -> void:
	var before_load := Time.get_ticks_usec()
	var scene := load("res://world/World.tscn") as PackedScene
	var start := Time.get_ticks_usec()
	var world := scene.instantiate()
	root.add_child(world)
	var elapsed := Time.get_ticks_usec() - start
	var total := start - before_load + elapsed
	print("World · instantiate + add_child · %.6f s · avec load · %.6f s" % [elapsed / 1e6, total / 1e6])
	quit(0 if world.get_node("Prairie").get_child_count() > 0 and elapsed < 1_500_000 else 1)
