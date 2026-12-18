extends "pilot.gd"

# Du carton à la cour, puis le tour de la haie par l'ouest, le verger et le pré.
# La trajectoire reste identique même quand une brèche change de côté.
const TOUR := [Vector2(-21, -4), Vector2(-10, -4), Vector2(-40, -4), Vector2(-40, 4),
	Vector2(14, 4), Vector2(30, 4), Vector2(30, 22), Vector2(-30, 22),
	Vector2(-30, 12), Vector2(2, 12), Vector2(-30, 12)]


var _frames := 0
var _clear := 0
var _clear_without_mask := 0
var _leaves: Array[MeshInstance3D] = []
var _surface := TriangleMesh.new()
var _facts: Array[String] = []
var _learned: Array[StringName] = []
var _openings := 0
var _pounces := 0


func test_divergence_over_50_pairs_of_two_minutes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var gaps := 0
	var meetings := 0
	var both := 0
	for pair in 50:
		var a := _replay(rng.randi())
		var b := _replay(rng.randi())
		assert(a.seen.size() == 3 and b.seen.size() == 3, str(pair, " ", a, b))
		gaps += int(a.gaps != b.gaps)
		meetings += int(a.seen != b.seen)
		both += int(a.gaps != b.gaps and a.seen != b.seen)
	print("Divergence · brèches %d · rencontres %d · les deux %d/50" % [gaps, meetings, both])
	assert(both >= 40)


func _replay(value: int) -> Dictionary:
	start(value)
	var animals: Array[Node] = get_tree().get_nodes_in_group(&"prey")
	animals.append(ronce)
	var seen: Array[String] = []
	var met: Array[Node] = []
	var pos := Vector2(cat.position.x, cat.position.z)
	var next := 0
	for tick in 1200:
		pos = pos.move_toward(TOUR[next], 0.2)
		if pos == TOUR[next]:
			next += 1
		var point := Ground.at(pos.x, pos.y)
		cat.velocity = (point - cat.position) * 10.0
		cat.position = point
		Clock.advance(0.1)
		fauna.advance(0.1)
		ronce.advance(0.1)
		if seen.size() == 3:
			continue
		_note_encounters(animals, met, seen, point)
	return {"gaps": world.layout.sites.breaches, "seen": seen}


# Une entrée par individu à moins de 8 m. Secteurs carrés de 8 m de côté.
func _note_encounters(animals: Array[Node], met: Array[Node], seen: Array[String], point: Vector3) -> void:
	for animal: Node3D in animals:
		if animal in met or point.distance_squared_to(animal.position) > 64.0:
			continue
		if animal is Mouse and not animal.can_be_caught():
			continue
		var species := "Ronce" if animal == ronce else ("souris" if animal is Mouse else "papillon")
		var sector := Vector2(animal.position.x, animal.position.z) / 8.0
		seen.append(species + str(sector.floor()))
		met.append(animal)
		if seen.size() == 3:
			break


func test_navigation_through_a_gap_on_100_seeds() -> void:
	for value in 100:
		start(value)
		var plan := world.layout
		var replay := World.Layout.new()
		replay.generate()
		assert(plan.sites == replay.sites and plan.nap_minute == replay.nap_minute)
		for point in plan.points:
			for species: int in [Nav.Species.MOUSE, Nav.Species.CAT]:
				assert(not Nav.path(&"lit", point, species, &"test").is_empty(), str(value, point))
		_patrol_gap(plan.sites.breaches[0], value)
	print("Navigation · 100 graines rejouées · 1 000 allers-retours")


func _count_pounces(_pos: Vector3, _radius: float, kind: StringName, source: Node) -> void:
	if source == ronce and kind == &"pounce_land":
		_pounces += 1


func test_navigation_with_active_mice_and_free_hunting_on_20_seeds() -> void:
	Events.noise_emitted.connect(_count_pounces)
	for value in 20:
		start(value)
		_patrol_gap(world.layout.sites.breaches[0], value, true)
		assert(fauna._tick > 0 and fauna.mice.size() == 3)
	assert(_pounces > 0)
	print("Chasse libre · 20 graines · 200 allers-retours · %d bonds" % _pounces)


func _start_patrol(orchard: StringName, yard: StringName, hunting: bool) -> void:
	cat.position = bed
	if not hunting:
		for mouse in fauna.mice:
			mouse._hide()
	ronce.position = Nav.point_position(orchard)
	ronce.circuit.assign([yard, orchard, orchard])
	ronce._visit(0)


func _patrol_gap(x: int, value: int, hunting := false) -> void:
	var orchard := world.layout.point(x, 4)
	var yard := world.layout.point(x, -4)
	_start_patrol(orchard, yard, hunting)
	var trips := 0
	var next := Nav.point_position(yard)
	var stalled := 0
	for tick in 11000:
		if hunting:
			fauna.advance(0.1)
		var last := ronce.position
		ronce.advance(0.1)
		stalled = stalled + 1 if not ronce._at_spot and last.distance_to(ronce.position) < 0.01 else 0
		assert(stalled <= 30, str(value, " ", trips, " ", ronce.position))
		if absf(ronce.position.z) < 0.5:
			assert(absf(ronce.position.x - x) < 0.9, str(value, " ", x, " ", ronce.position))
		if ronce.position.distance_to(next) < 0.1:
			trips += 1
			next = Nav.point_position(orchard if trips % 2 else yard)
			if trips == 20:
				break
	assert(trips == 20, str(value, " ", trips, " ", ronce.position))


func test_only_red_remembers_a_miss_at_the_north_wall() -> void:
	var control := await _routes_after_jump(false)
	var miss := await _routes_after_jump(true)
	print("Muret · témoin ", control, " · bond raté ", miss)
	assert(control.size() == 3 and miss.size() == 3)
	assert(control.rousse != miss.rousse)
	assert(control.grise == miss.grise and control.creme == miss.creme)


func _routes_after_jump(stalking: bool) -> Dictionary:
	# La rousse longe le muret nord entre la réserve (2, -10) et le pré.
	start(16)
	var red := fauna.mice[0]
	assert(red.position.distance_to(Ground.at(2, -10)) < 0.6)
	cat.position = Vector3(7.45, 0.01, -8.38)
	face(Vector3(7.45, 0, -10))
	await ticks(5)
	red.hear(red.position + Vector3.LEFT, 2.0, &"run")
	for tick in 150:
		if red.position.x > 5.85:
			break
		await get_tree().physics_frame
	if stalking:
		Input.action_press(&"stalk")
	await jump_to(Vector3(7.45, 0, -10), 1)
	Input.action_release(&"stalk")
	var gap := red.position.distance_to(cat.position)
	print("Réception ", cat.position, " rousse ", red.position, " écart ", gap)
	assert(not cat.carried and gap < 1.0 and red.state == Mouse.State.FLEE)
	cat.position = world.get_node("cat_spawn").position
	var paths := {}
	for tick in 900:
		fauna.advance(0.1)
		for mouse in fauna.mice:
			if mouse.state == Mouse.State.RETURN and not paths.has(mouse.name):
				paths[mouse.name] = mouse.route.points.duplicate()
		if paths.size() == 3:
			break
	return paths


func test_lucien_breathes_on_the_first_frame() -> void:
	start()
	# Lucien diffère l'annonce de sa première sieste jusqu'à la fin du chargement.
	await get_tree().process_frame
	_check_first_nap()


func _check_first_nap() -> void:
	var breath: AudioStreamPlayer3D = game.get_node("Soundscape/Souffle")
	var caption: Label = hud.get_node("Subtitles/Top")
	assert(lucien.state == &"asleep" and breath.playing)
	assert(breath.global_position.is_equal_approx(lucien.global_position))
	assert(caption.visible and caption.text.begins_with("[Lucien respire"))
	assert(progress.journal.is_empty())


func test_return_alone_and_with_ronce_while_lucien_sleeps() -> void:
	for together: bool in [false, true]:
		start()
		await ticks(3)
		assert(lucien.state == &"asleep")
		await escort(together)
		assert(ronce.found_bed == together)
		assert(progress.legacy.ronce_found_bed == together)
		cat.position = Ground.at(2, 4)
		ronce.advance(12.0)
		assert(ronce.position.distance_to(bed) > 4)
		# La sieste doit revenir dans sa ronde ordinaire, en présence de Lucien.
		var visited := false
		for i in 2400:
			ronce.advance(0.1)
			if ronce.state == &"nap" and ronce.position.distance_to(bed) < 0.1:
				visited = true
				break
		assert(visited == together and lucien.visible, str(visited, " ", together))


func test_ten_round_trips_from_bed_to_top_and_back() -> void:
	start()
	await ticks(5)
	var tree := first_tree()
	var low: Marker3D = tree.get_node("Fourche1")
	for pear: Node3D in get_tree().get_nodes_in_group(&"pear_tree"):
		for mesh: MeshInstance3D in pear.find_children("*", "MeshInstance3D", true, false):
			# Les touffes et les feuilles des brindilles n'ont pas de collision.
			if mesh.material_override and mesh.material_override.albedo_color.to_html(false) in pear.LEAVES:
				_leaves.append(mesh)
	assert(not _leaves.is_empty())
	# Les touffes du poirier partagent le même maillage.
	_surface.create_from_faces(_leaves[0].mesh.get_faces())
	var foot := Nav.point_position(&"lit")
	assert(await walk(foot.x, foot.z))
	get_tree().physics_frame.connect(_sample_view)
	for lap in 10:
		assert(await walk(-24, -4, true))
		assert(await walk(-17, -4, true))
		assert(await walk(-17, 12, true))
		assert(await walk(low.global_position.x - 1.8, 12, true))
		assert(await walk(low.global_position.x - 1.8, low.global_position.z))
		assert(await climb(tree))
		await jump_to(cat.position + Vector3.BACK)
		assert(cat.is_on_floor() and not cat.grip)
		assert(await walk(-17, 15, true))
		assert(await walk(-17, -4, true))
		assert(await walk(-24, -4, true))
		assert(await walk(foot.x, foot.z, true))
		assert(cat.position.distance_to(foot) < 0.15)
	get_tree().physics_frame.disconnect(_sample_view)
	print("Caméra · fondu %d/%d (%.2f %%) · tout opaque %d/%d (%.2f %%)" % [
		_clear, _frames, 100.0 * _clear / _frames,
		_clear_without_mask, _frames, 100.0 * _clear_without_mask / _frames])
	assert(_frames > 0 and _clear >= 0.95 * _frames)
	assert(_clear_without_mask < _clear)


func _sample_view() -> void:
	_frames += 1
	var eye := get_viewport().get_camera_3d().global_position
	var back := cat.global_position + Vector3.UP * 0.19
	var ray := PhysicsRayQueryParameters3D.create(eye, back, 9)
	if not cat.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return
	var masked := false
	for leaf in _leaves:
		if leaf.global_position.distance_squared_to(back) > 25.0:
			continue
		var a := leaf.to_local(eye)
		var b := leaf.to_local(back)
		if leaf.get_aabb().intersects_segment(a, b) == null or _surface.intersect_segment(a, b).is_empty():
			continue
		# Même partiellement opaque, la touffe compte encore comme obstacle.
		if not is_zero_approx(leaf.material_override.albedo_color.a):
			return
		masked = true
	_clear += 1
	if not masked:
		_clear_without_mask += 1


# Les mesures fenêtrées de 120 s sont dans perf.gd. Captures.tscn utilise
# ces deux angles de nuit pour le contrôle visuel des silhouettes et du sens.
func test_night_sightlines_at_thirteen_and_five_metres() -> void:
	start()
	Clock.advance(Clock.DAY_SECONDS + Clock.DUSK_SECONDS)
	Clock.time_scale = 0.0
	cat.position = NIGHT_CAT + Vector3.RIGHT * 0.68
	ronce.position = NIGHT_CAT
	await ticks(5)
	ronce.advance(0.1)
	assert(ronce.state == &"hunt" and ronce.visual.player.current_animation == &"stalk")
	_check_view(ronce, CAT_VIEW, 13.0, 0.15)
	ronce.advance(4.0)
	assert(ronce.state == &"sit" and ronce.visual.player.current_animation == &"sit")
	_check_view(ronce, CAT_VIEW, 13.0, 0.30)
	var red := fauna.mice[0]
	red.position = NIGHT_MOUSE
	red.route.rejoin()
	red._flee(red.position + Vector3.RIGHT)
	for tick in 6:
		red.advance(STEP)
	assert(red.state == Mouse.State.FLEE and red.position.x < NIGHT_MOUSE.x)
	_check_view(red, MOUSE_VIEW, 5.0, 0.05)


func _check_view(subject: Node3D, angle: Vector3, distance: float, height: float) -> void:
	var eye := subject.global_position + angle.normalized() * distance
	var target := subject.global_position + Vector3.UP * height
	var ray := PhysicsRayQueryParameters3D.create(eye, target, 9)
	assert(subject.get_world_3d().direct_space_state.intersect_ray(ray).is_empty())


func _record(id: StringName, _data: Dictionary) -> void:
	var key := "%d/%s" % [Clock.cycle, id]
	if key not in _facts:
		_facts.append(key)


func _observe_nap(state: StringName) -> void:
	if state == &"nap" and ronce.found_bed and ronce.position.distance_to(bed) < 0.1:
		_record(&"ronce_returned", {})


func _opened(id: StringName) -> void:
	if id == &"planche":
		_openings += 1
		_record(&"plank_pushed", {})


func _until(seconds: float) -> void:
	Clock.time_scale = 60.0
	for tick in Clock.TOTAL_SECONDS:
		if Clock.elapsed_seconds >= seconds:
			break
		await get_tree().physics_frame
	Clock.time_scale = 1.0
	assert(Clock.elapsed_seconds >= seconds)


func test_three_days_and_another_morning() -> void:
	var tree := get_tree()
	Seed.game_seed = 1234
	Legacy.data = {}
	Clock.reset()
	Events.memory_recorded.connect(_record)
	Events.passage_opened.connect(_opened)
	Events.ronce_changed.connect(_observe_nap)
	Events.skill_learned.connect(func(id: StringName) -> void: _learned.append(id))
	Legacy.start_morning({}, 1234)
	var error := tree.change_scene_to_packed(MAIN)
	assert(error == OK)
	await tree.scene_changed
	game = tree.current_scene
	bind_main()
	await ticks(5)
	var points := Nav._graph.get_point_count()
	var links := Nav._links.size()
	await _first_morning()
	await _until(725.0)
	await _open_board()
	await _until(1450.0)
	await _climb_both_trees()
	await _until(1920.0)
	await _sleep()
	var positions: Dictionary = progress.legacy.positions.duplicate(true)
	var skills := _learned.duplicate()
	_learned.clear()
	await _click_morning()
	_check_inheritance(points, links, positions)
	await get_tree().process_frame
	_check_first_nap()
	await ticks(3)
	assert(_learned == skills and cat._skills.has(&"climb_chain"))
	print("Matin · ", points, " points · ", links, " liaisons · positions ", positions, " · acquis ", skills)
	tree.unload_current_scene()


func _first_morning() -> void:
	assert(await walk(-24, -6))
	cat.position = bed + Vector3(0.06, 0.01, 0.31)
	await ticks(5)
	await hold(&"meow", 2)
	await ticks(215)
	await hold(&"meow", 2)
	await ticks(400)
	assert(lucien.state == &"startled" and progress.legacy.lucien_woken)
	await escort(true)
	assert(ronce.found_bed)


func _open_board() -> void:
	cat.position = Ground.at(2, 0.9) + Vector3.UP * 0.01
	await ticks(5)
	await hold(&"interact", 2)
	await ticks(40)
	assert(_openings == 1 and progress.legacy.passages == ["planche"])


func _climb_both_trees() -> void:
	for pear: Node3D in get_tree().get_nodes_in_group(&"pear_tree"):
		var fork: Marker3D = pear.get_node("Fourche1")
		var pos := fork.global_position
		cat.position = Ground.at(pos.x - 1.8, pos.z) + Vector3.UP * 0.01
		await ticks(5)
		assert(await climb(pear))
		await jump_to(cat.position + Vector3.BACK)
	assert(_learned.has(&"climb_chain"))


func _sleep() -> void:
	var tree := get_tree()
	assert(Clock.cycle == 3 and Clock.phase == Clock.NIGHT)
	game.get_node("HUD/Help").show()
	await hold(&"interact", 95)
	assert(progress.ending and tree.paused and not game.get_node("HUD/Help").visible)
	await _watch_memories()


func _click_morning() -> void:
	var tree := get_tree()
	await tree.process_frame
	await tree.process_frame
	var click := InputEventMouseButton.new()
	click.position = hud.morning.get_global_rect().get_center()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	get_viewport().push_input(click, true)
	click.pressed = false
	get_viewport().push_input(click, true)
	assert(Clock.cycle == 1)
	await tree.scene_changed
	game = tree.current_scene
	bind_main()


func _check_inheritance(points: int, links: int, positions: Dictionary) -> void:
	assert(not get_tree().paused and Clock.cycle == 1 and Clock.phase == Clock.DAY)
	assert(Clock.time_scale == 1.0 and Clock.elapsed_seconds < 1.0 and Seed.game_seed == 1234)
	assert(points == Nav._graph.get_point_count() and links == Nav._links.size())
	assert(world.get_node("Planche/Bascule/Collision").disabled and world.get_node("Planche/Trace").visible)
	var plan := world.layout
	for species: int in [Nav.Species.MOUSE, Nav.Species.CAT]:
		assert(Nav.path(plan.point(2, 4), plan.point(2, -4), species, &"test").size() == 2)
	assert(progress.journal.is_empty() and not game.get_node("Soundscape")._plank)
	assert(lucien._woken and ronce.found_bed and ronce._next_bed)
	assert(positions.size() == 4)
	for animal: Node3D in [ronce, fauna.mice[0], fauna.mice[1], fauna.mice[2]]:
		var id := "ronce" if animal == ronce else String(animal.name)
		var xyz: Array = positions[id]
		assert(animal.global_position.is_equal_approx(Vector3(xyz[0], xyz[1], xyz[2])))


func _watch_memories() -> void:
	var ending := progress.ending
	var shown: Array[StringName] = []
	for frame in 1500:
		await get_tree().physics_frame
		if hud.menu.visible:
			break
		if not hud.memory.visible or hud.memory.modulate.a < 0.95:
			continue
		var fact := ending.memories[ending.index]
		if fact.id in shown:
			continue
		assert(fact.cycle == shown.size() + 1 and "%d/%s" % [fact.cycle, fact.id] in _facts)
		assert(hud.get_node("%Phrase").text == Progress.Memories.LINES[fact.id][0])
		shown.append(fact.id)
	print("Souvenirs · ", shown, " · faits ", _facts)
	assert(hud.menu.visible and shown.size() == 3)


func test_next_morning_restores_both_push_directions() -> void:
	for direction: int in [1, -1]:
		start()
		var board := world.get_node("Planche")
		cat.global_position = board.to_global(Vector3(0, 0, -direction * 0.9))
		board.interact(cat)
		board._physics_process(0.3)
		assert(progress.legacy.passages_dir.is_empty())
		board._physics_process(0.3)
		assert(progress.legacy.passages == ["planche"] and progress.journal.size() == 1)
		Legacy.start_morning(progress.legacy, Seed.game_seed)
		assert(Legacy.data.get("passages_dir") == {"planche": direction})
		game.free()
		game = MAIN.instantiate()
		add_child(game)
		bind_main()
		board = world.get_node("Planche")
		assert(is_equal_approx(board.get_node("Bascule").rotation.x, direction * PI * 0.5))
		assert(is_equal_approx(board.get_node("Trace").basis.z.z, -float(direction)))
		assert(board.get_node("Bascule/Collision").disabled and board.get_node("Trace").visible)
		assert(progress.journal.is_empty() and not game.get_node("Soundscape")._plank)
