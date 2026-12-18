extends Node

const PerformanceRun := preload("perf.gd")

const WORLD := preload("res://world/World.tscn")
const TREE := preload("res://world/PearTree.tscn")
const BOARD := preload("res://world/Plank.tscn")
var noises: Array[StringName] = []
var opened: Array[StringName] = []
var original_seed := Seed.game_seed


func _enter_tree() -> void:
	Seed.game_seed = 1234


func _exit_tree() -> void:
	Seed.game_seed = original_seed
	Nav.clear()


func _check_triangles(world: Node3D) -> void:
	var ground: MeshInstance3D = world.get_node("Terrain")
	var shape: ConcavePolygonShape3D = world.get_node("Terrain/Sol/Collision").shape
	var faces := ground.mesh.get_faces()
	assert(faces.size() == 120 * 80 * 6 and faces == shape.get_faces())
	assert(ground.mesh.get_aabb().size.y > 3.0)
	for v in faces:
		if absf(v.x + 22) <= 5 and absf(v.z + 12) <= 6:
			assert(is_zero_approx(v.y))


func test_ground_triangles_and_height_at_500_points() -> void:
	var world: Node3D = WORLD.instantiate()
	add_child(world)
	_check_triangles(world)
	await get_tree().physics_frame
	var space := world.get_world_3d().direct_space_state
	var sol: StaticBody3D = world.get_node("Terrain/Sol")
	var excluded: Array[RID] = []
	for body: PhysicsBody3D in world.find_children("*", "PhysicsBody3D", true, false):
		if body != sol:
			excluded.append(body.get_rid())
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var error := 0.0
	for i in 500:
		var x := rng.randf_range(-60, 60)
		var z := rng.randf_range(-40, 40)
		var query := PhysicsRayQueryParameters3D.create(Vector3(x, 10, z), Vector3(x, -10, z), 1, excluded)
		var hit := space.intersect_ray(query)
		assert(not hit.is_empty() and hit.collider == sol)
		error = maxf(error, absf(hit.position.y - world.layout.Ground.height(x, z)))
	print("Relief · écart maximal sur 500 points · %.6f m" % error)
	assert(error <= 0.02)


func _check_reentry(world: Node3D) -> void:
	var n := world.get_child_count()
	var a: StringName = world.layout.point(2, 4)
	var b: StringName = world.layout.point(2, -4)
	Nav.set_extra_cost(&"rousse", a, b, 20.0)
	var tiles: int = world.get_node("Prairie").get_child_count()
	remove_child(world)
	world.request_ready()
	add_child(world)
	assert(world.get_node("Prairie").get_child_count() == tiles)
	assert(world.get_child_count() == n)
	assert(Nav.path(a, b, Nav.Species.CAT, &"test").size() == 2)
	assert(Nav.extra_cost(&"rousse", a, b) == 20.0)


func _check_meadow_ranges_and_flower_tiles(world: Node3D) -> void:
	# Ombre de la maison, à mi-rayon de son centre.
	var shade: Image = world.get_node("Bocage")._shade
	var mid := shade.get_pixel(82, 52).r
	assert(mid > 0.1 and mid < 0.9, str(mid))
	var flowers := 0
	var grass := 0
	for batch: MultiMeshInstance3D in world.get_node("Prairie").find_children("*", "MultiMeshInstance3D", true, false):
		assert(batch.multimesh.instance_count > 0)
		var wind: ShaderMaterial = batch.multimesh.mesh.surface_get_material(0)
		assert(wind.get_shader_parameter("fade_end") == batch.visibility_range_end)
		if batch.multimesh.use_colors:
			grass += 1
			assert(batch.visibility_range_end == 26.0)
		else:
			flowers += 1
			assert(batch.visibility_range_end == 40.0)
			assert(fposmod(batch.position.x + 52, 16) == 0)
			assert(fposmod(batch.position.z + 32, 16) == 0)
	assert(flowers > 3 and grass == 43)


func test_meadow_tiles_markers_and_grass_on_two_seeds() -> void:
	var counts: Array[int] = []
	for number: int in [1234, 18]:
		Seed.game_seed = number
		var world: Node3D = WORLD.instantiate()
		add_child(world)
		await get_tree().physics_frame
		_check_meadow_ranges_and_flower_tiles(world)
		_check_markers_and_grass(world)
		_check_tall_grass_slope(world)
		var tiles: Array[int] = []
		for child in world.get_node("Prairie").get_children():
			if child is MultiMeshInstance3D and child.multimesh.use_colors:
				tiles.append(child.multimesh.instance_count)
		assert(tiles.size() == 40 and tiles.min() > 0)
		if not counts.is_empty():
			assert(tiles == counts)
		counts = tiles
		world.free()


func _check_markers_and_grass(world: Node3D) -> void:
	assert(world.get_node("cat_spawn") is Marker3D)
	assert(get_tree().get_first_node_in_group(&"cat_spawn") == world.get_node("cat_spawn"))
	assert(world.lucien_nap_minute >= 12)
	for group: StringName in [&"food_spot", &"flower_patch", &"burrow", &"ronce_spot", &"cat_bed", &"bowl"]:
		var spots := get_tree().get_nodes_in_group(group)
		assert(not spots.is_empty())
		for marker in spots:
			assert(marker is Marker3D and typeof(marker.get_meta(&"nav_point")) == TYPE_STRING_NAME)
			var id: StringName = marker.get_meta(&"nav_point")
			assert(marker.global_position.distance_to(Nav.point_position(id)) < 1.0)
	assert(get_tree().get_nodes_in_group(&"climb_grip").size() == 10)
	var grass := get_tree().get_nodes_in_group(&"tall_grass")
	assert(grass.size() == 3)
	for area: Area3D in grass:
		assert(area.collision_mask & 6 == 6)
		area.disturb(area.global_position, 1.0)
		var mat: ShaderMaterial = area.get_node("Brins").material_override
		assert(mat.get_shader_parameter("ripples")[0].w > 0.0)
		area._process(0.61)
		assert(mat.get_shader_parameter("ripples")[0].w <= 0.0)


func test_grips_rest_on_branches_and_are_reachable() -> bool:
	var tree: Node3D = TREE.instantiate()
	add_child(tree)
	await get_tree().physics_frame
	var space := tree.get_world_3d().direct_space_state
	var grips := get_tree().get_nodes_in_group(&"climb_grip")
	assert(grips.size() == 5)
	var previous := Vector3.ZERO
	for index in grips.size():
		var marker: Marker3D = grips[index]
		var p := marker.global_position
		var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.05, p - Vector3.UP * 0.05, 8)
		var hit := space.intersect_ray(ray)
		assert(not hit.is_empty() and hit.collider is StaticBody3D)
		assert(absf(hit.position.y - p.y) < 0.01)
		assert(marker.get_meta(&"grip_radius") > 0.15)
		assert(Vector2(p.x - previous.x, p.z - previous.z).length() <= 2.4)
		assert(p.y - previous.y <= 1.15)
		if index < 3:
			assert(is_equal_approx(p.y, [0.55, 1.20, 2.0][index]))
			previous = p
	return true


func _on_noise(_pos: Vector3, radius: float, kind: StringName, source: Node) -> void:
	if not is_instance_valid(source) or source.name != &"Planche":
		return
	assert(is_equal_approx(radius, 6.0) and source.is_in_group(&"interactable"))
	noises.append(kind)


func test_only_named_plank_contributes_wood_noise() -> void:
	var board := BOARD.instantiate()
	add_child(board)
	Events.noise_emitted.connect(_on_noise)
	board.name = "Autre"
	Events.noise_emitted.emit(Vector3.ZERO, 7.0, &"run", board)
	var replacement := BOARD.instantiate()
	add_child(replacement)
	Events.noise_emitted.emit(Vector3.ZERO, 6.0, &"wood", replacement)
	assert(noises == [&"wood"])


func test_plank_opens_once_only_after_600_ms() -> bool:
	Nav.clear()
	Nav.add_point(&"nord", Vector3.FORWARD)
	Nav.add_point(&"sud", Vector3.BACK)
	Nav.add_link(&"planche", &"nord", &"sud", Nav.Species.ALL, false)
	var board: Node3D = BOARD.instantiate()
	var cat := Node3D.new()
	add_child(cat)
	add_child(board)
	Events.passage_opened.connect(_on_open)
	Events.noise_emitted.connect(_on_noise)
	cat.position.z = 0.3
	assert(board.interact_range() >= 1.8)
	assert(Nav.path(&"nord", &"sud", Nav.Species.CAT, &"test").is_empty())
	board.interact(cat)
	board._physics_process(0.3)
	board.interact(cat)
	board._physics_process(0.299)
	assert(opened.is_empty() and Nav.path(&"nord", &"sud", Nav.Species.MOUSE, &"test").is_empty())
	board._physics_process(0.001)
	assert(opened == [&"planche"])
	assert(board.get_node("Trace").visible)
	board.interact(cat)
	board._physics_process(1.0)
	return opened == [&"planche"] and noises == [&"wood"]


func _cat(z: float) -> CharacterBody3D:
	var cat := CharacterBody3D.new()
	cat.collision_layer = 2
	cat.position.z = z
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.12
	shape.height = 0.34
	collision.shape = shape
	collision.position.y = 0.17
	cat.add_child(collision)
	add_child(cat)
	return cat


func test_plank_falls_away_from_either_side() -> void:
	for side: int in [-1, 1]:
		var board: Node3D = BOARD.instantiate()
		add_child(board)
		var cat := _cat(side * 0.165)
		var wood: CollisionShape3D = board.get_node("Bascule/Collision")
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = wood.shape
		query.collision_mask = 2
		await get_tree().physics_frame
		var space := board.get_world_3d().direct_space_state
		board.interact(cat)
		for tick in 35:
			board._physics_process(1.0 / 60)
			assert(wood.global_position.z * side < 0)
			query.transform = wood.global_transform
			assert(space.intersect_shape(query, 1).is_empty())
		board.free()
		cat.free()


func test_plank_waits_for_a_free_landing() -> void:
	var board: Node3D = BOARD.instantiate()
	add_child(board)
	var cat := _cat(0.3)
	var other := _cat(-1.6)
	await get_tree().physics_frame
	board.interact(cat)
	board._physics_process(0.5)
	assert(is_zero_approx(board.get_node("Bascule").rotation.x))
	other.position.z = -3.0
	await get_tree().physics_frame
	board.interact(cat)
	board.set_physics_process(false)
	board._physics_process(0.3)
	var before: float = board.get_node("Bascule").rotation.x
	assert(before < 0)
	other.position.z = -1.4
	await get_tree().physics_frame
	board._physics_process(0.2)
	assert(is_equal_approx(board.get_node("Bascule").rotation.x, before))
	other.position.z = -3.0
	await get_tree().physics_frame
	board._physics_process(0.1)
	assert(board.get_node("Bascule").rotation.x < before)


func _on_open(id: StringName) -> void:
	opened.append(id)
	assert(Nav.path(&"nord", &"sud", Nav.Species.CAT, &"test") == [&"nord", &"sud"])


func _check_dusk_and_blue_night(world: Node3D) -> void:
	var sun: DirectionalLight3D = world.get_node("Lumiere/Soleil")
	var pane: StandardMaterial3D = world.get_node("Ferme/Fenetre").material_override
	assert(sun.shadow_enabled and sun.directional_shadow_max_distance == 35.0)
	Clock.phase_changed.emit(Clock.DUSK)
	assert(is_equal_approx(sun.rotation_degrees.x, -18.0))
	assert(not pane.emission_enabled)
	Clock.phase_changed.emit(Clock.NIGHT)
	assert(pane.emission_enabled and sun.light_color.b > sun.light_color.r)
	Clock.phase_changed.emit(Clock.DAY)
	assert(not pane.emission_enabled)


func test_lighting_and_six_optional_demo_views() -> bool:
	var world: Node3D = WORLD.instantiate()
	add_child(world)
	_check_dusk_and_blue_night(world)
	assert(get_viewport().get_camera_3d() == null)
	var demo: Camera3D = world.start_demo()
	var views: Array[Vector3] = []
	for i in 6:
		demo.seek(i * 10.0 + 5.0)
		assert(demo.current and not views.has(demo.position))
		views.append(demo.position)
	return true


func test_plank_opens_for_both_species_and_survives_reentry() -> void:
	var world: Node3D = WORLD.instantiate()
	add_child(world)
	var board: Node3D = world.get_node("Planche")
	var south: StringName = world.layout.point(2, 4)
	var north: StringName = world.layout.point(2, -4)
	var ray := PhysicsRayQueryParameters3D.create(Vector3(2, 0.03, 1), Vector3(2, 0.03, -2), 1)
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	assert(not space.intersect_ray(ray).is_empty())
	var cat := _cat(0.3)
	cat.position.x = 2
	board.interact(cat)
	for tick in 37:
		await get_tree().physics_frame
	for species: int in [Nav.Species.MOUSE, Nav.Species.CAT]:
		assert(Nav.path(south, north, species, &"test").size() == 2)
	assert(space.intersect_ray(ray).is_empty())
	_check_reentry(world)
	assert(board.get_node("Bascule/Collision").disabled)


func test_frame_budget_includes_the_boundary() -> bool:
	var sample := PackedInt64Array()
	sample.resize(100)
	sample.fill(16700)
	for i in 5:
		sample[i] = 27000
	var stats: Dictionary = PerformanceRun.measure(sample)
	assert(stats.p95 == 16700 and stats.fraction == 0.95)
	sample[5] = 16701
	stats = PerformanceRun.measure(sample)
	return stats.p95 == 16701 and stats.fraction < 0.95


func _check_tall_grass_slope(world: Node3D) -> void:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var query := PhysicsPointQueryParameters3D.new()
	query.collision_mask = 32
	query.collide_with_areas = true
	query.collide_with_bodies = false
	for area: Area3D in get_tree().get_nodes_in_group(&"tall_grass"):
		for x: float in [-2.9, 0.0, 2.9]:
			for z: float in [-1.1, 0.0, 1.1]:
				var p := area.global_position + Vector3(x, 0, z)
				query.position = world.layout.Ground.at(p.x, p.z) + Vector3.UP * 0.07
				var hits := space.intersect_point(query)
				assert(not hits.is_empty() and hits[0].collider == area, str(query.position))


func test_pear_leaves_fade_both_ways_in_a_quarter_second() -> void:
	var pear := TREE.instantiate()
	add_child(pear)
	var leaf: MeshInstance3D = pear._leaves[0]
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	var cat := Node3D.new()
	cat.add_to_group(&"player_cat")
	add_child(cat)
	cat.position = leaf.position - Vector3.UP * 0.19 + Vector3.FORWARD
	camera.position = leaf.position + Vector3.BACK
	pear._process(0.125)
	assert(leaf.visible and is_equal_approx(leaf.material_override.albedo_color.a, 0.5))
	assert(leaf.material_override.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
	pear._process(0.125)
	assert(is_zero_approx(leaf.material_override.albedo_color.a))
	cat.position = Vector3.RIGHT * 10
	pear._process(0.125)
	assert(leaf.visible and is_equal_approx(leaf.material_override.albedo_color.a, 0.5))
	pear._process(0.125)
	assert(is_equal_approx(leaf.material_override.albedo_color.a, 1.0))
