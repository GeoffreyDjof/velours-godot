extends "res://fauna/tests/fixture.gd"


class Grass extends Area3D:
	var touches: Array[Vector3] = []

	func disturb(pos: Vector3, _strength: float) -> void:
		touches.append(pos)


func test_grass_disturbed_and_trail_lasts_six_tenths() -> void:
	for phase in fauna.THINK_EVERY:
		if phase > 0:
			_setup(1234)
		await _check_trail(phase)


func _check_trail(phase: int) -> void:
	var grass := Grass.new()
	grass.add_to_group(&"tall_grass")
	grass.collision_layer = 32
	var box := BoxShape3D.new()
	box.size = Vector3(2, 0.4, 2)
	var collider := CollisionShape3D.new()
	collider.shape = box
	grass.add_child(collider)
	garden.add_child(grass)
	await get_tree().physics_frame
	await get_tree().physics_frame
	fauna.advance(phase / 60.0)
	_until(red, red.State.FLEE)
	var trail: MultiMesh = red.get_node("Trail").multimesh
	var before := trail.visible_instance_count
	for tick in fauna.THINK_EVERY:
		grass.touches.clear()
		fauna.advance(1.0 / 60.0)
		if trail.visible_instance_count > before:
			break
	assert(trail.visible_instance_count > before)
	assert(red.global_position in grass.touches)
	cat.catch_prey(red)
	fauna.advance(35.0 / 60.0)
	assert(trail.visible_instance_count > 0)
	fauna.advance(1.0 / 60.0)
	assert(trail.visible_instance_count == 0)
