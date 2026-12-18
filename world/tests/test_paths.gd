extends "res://progress/tests/fixture.gd"

const Paths := preload("../worn_paths.gd")
const Ground := preload("../terrain.gd")
const Places := preload("../places.gd")
const WORLD := preload("../World.tscn")


func test_new_life_keeps_a_path_only_on_the_same_farm() -> void:
	var first := WORLD.instantiate()
	add_child(first)
	var paths: Paths = first.get_node("Prairie").paths
	var p := Ground.at(-10, 15)
	var cell := paths._cell(p)
	_cross(paths, p)
	var level := paths._field.get_pixelv(cell).r
	assert(level > 0)
	first.free()
	Legacy.start_life(1234, true)
	var next := WORLD.instantiate()
	add_child(next)
	var restored: Paths = next.get_node("Prairie").paths
	assert(restored._field.get_pixelv(cell).r == level)
	_cross(restored, p)
	assert(restored._field.get_pixelv(cell).r > level)
	next.free()
	Legacy.start_life(1235, true)
	assert(Paths.new()._field.get_pixelv(cell).r == 0)


func _cross(paths: Paths, p: Vector3) -> void:
	for i in range(-10, 11):
		paths.step(Ground.at(p.x + i * 0.1, p.z))


func test_progressive_wear_restored_on_the_whole_map() -> void:
	var paths := Paths.new()
	for p: Vector3 in [Ground.at(-43, -30), Ground.at(44, 16), Ground.at(-17, 4)]:
		var cell := paths._cell(p)
		var last := 0.0
		for i in Paths.FULL:
			_cross(paths, p)
			var level := paths._field.get_pixelv(cell).r
			assert(level > last)
			last = level
		assert(last == 1 and paths._field.get_pixelv(cell + Vector2i(0, 2)).r == 0)
	var saved := JSON.stringify(Legacy.snapshot())
	assert(not Legacy.world.worn_paths.is_empty())
	Legacy.start_life(1235, false)
	assert(Paths.new()._field.get_data() != paths._field.get_data())
	Legacy.start_morning(JSON.parse_string(saved), 1234)
	var replay := Paths.new()
	assert(paths._field.get_data() == replay._field.get_data())


func test_steps_after_restore_write_to_current_world() -> void:
	var paths := Paths.new()
	_cross(paths, Ground.at(-10, 15))
	var old := Legacy.world
	var saved := Legacy.snapshot()
	Legacy.start_morning(saved, 1234)
	_cross(paths, Ground.at(-12, 12))
	assert(Legacy.world.worn_paths.size() > old.worn_paths.size())
	assert(old.worn_paths == saved.worn_paths)
	Legacy.start_morning(Legacy.snapshot(), 1234)
	assert(Paths.new()._field.get_data() == paths._field.get_data())


func test_texture_uploads_are_spaced_and_final_step_reaches_texture() -> void:
	var world := WORLD.instantiate()
	add_child(world)
	var paths: Paths = world.get_node("Prairie").paths
	var updates: Array[int] = []
	paths.texture.changed.connect(func() -> void: updates.append(Engine.get_process_frames()))
	for i in 15:
		paths.step(Ground.at(-10.1 + i * 0.2, 15))
		await get_tree().process_frame
	var last_step := Engine.get_process_frames() - 1
	for i in 11:
		await get_tree().process_frame
	assert(updates.size() >= 2, str(updates))
	assert(updates.back() >= last_step, str(updates))
	for i in range(1, updates.size()):
		assert(updates[i] - updates[i - 1] >= 10, str(updates))


func test_shelter_wear_fades_before_roof_corners_and_keeps_grass() -> void:
	var paths := Paths.new()
	var center := paths._cell(Places.shelter())
	var level := paths._field.get_pixelv(center).r
	assert(level > 0.65 and level <= 0.801, str(level))
	var edge := paths._field.get_pixelv(center + Vector2i(4, 0)).r
	assert(edge > 0.0 and edge < level)
	for y in range(-6, 6):
		for x in range(-7, 7):
			var value := paths._field.get_pixelv(center + Vector2i(x, y)).r
			assert(value <= 0.801)
			if Vector2((x + 0.5) / 6.85, (y + 0.5) / 5.4).length() > 1.0:
				assert(is_zero_approx(value))


func test_barn_wear_stops_at_walls() -> void:
	var paths := Paths.new()
	var area := paths._field.get_region(Rect2i(paths._cell(Places.BARN) - Vector2i(25, 25), Vector2i(50, 50)))
	var bare := 0
	for pixel in area.get_data():
		if pixel == 255:
			bare += 1
	assert(bare == 39 * 44, str(bare))


func test_shelter_has_a_dense_bed_of_leaves() -> void:
	var world := WORLD.instantiate()
	add_child(world)
	var count := 0
	for node in world.get_node("Remise").get_children():
		if node is MultiMeshInstance3D:
			count += node.multimesh.instance_count
		elif node is MeshInstance3D and node.scale.y < 0.05:
			count += 1
	assert(count >= 180 and count <= 220, str(count))


func test_damp_soil_is_centered_on_the_shelter() -> void:
	var world := WORLD.instantiate()
	add_child(world)
	var soil: ShaderMaterial = world.get_node("Terrain").material_override
	var area: Variant = soil.get_shader_parameter("shelter")
	assert(area is Vector4)
	assert(Vector2(area.x, area.y) == Places.SHELTER)
	assert(area.z > 1 and area.z < 1.38 and area.w > 0.8 and area.w <= 1.08)


func test_rest_jumps_and_relocation_leave_no_trail() -> void:
	var paths := Paths.new()
	for i in 100:
		paths.step(Vector3(-12, 0, -18))
	paths.step(Vector3(-10, 0, -18))
	paths.step(Vector3(-9.8, 1, -18))
	assert(Legacy.world.is_empty())


func test_only_grounded_player_marks_grass_and_terrain() -> void:
	var world := WORLD.instantiate()
	add_child(world)
	var meadow := world.get_node("Prairie")
	var texture: ImageTexture = meadow.paths.texture
	var soil: ShaderMaterial = world.get_node("Terrain").material_override
	assert(soil.get_shader_parameter("wear") == texture)
	var grass := get_tree().get_nodes_in_group(&"tall_grass")
	assert(grass.size() > 0)
	for area: Node3D in grass:
		assert(area.get_node("Brins").material_override.get_shader_parameter("wear") == texture)
	var walker := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = 0.10
	shape.position.y = 0.1
	walker.add_child(shape)
	walker.position = Vector3(-12, 0.03, -18)
	add_child(walker)
	await get_tree().physics_frame
	for i in 15:
		if i == 5:
			assert(Legacy.world.is_empty())
			walker.add_to_group(&"player_cat")
		walker.velocity = Vector3(5, -3, 0)
		walker.move_and_slide()
		await get_tree().physics_frame
	assert(not Legacy.world.worn_paths.is_empty())
