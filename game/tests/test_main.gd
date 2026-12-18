extends Node

const MAIN := "res://game/Main.tscn"
const Cat := preload("res://cat/cat.gd")
const Mouse := preload("res://fauna/mouse.gd")
const Butterfly := preload("res://fauna/butterfly.gd")
const Population := preload("res://fauna/fauna.gd")
const Ground := preload("res://world/terrain.gd")

var game: Node3D
var cat: Cat
var fauna: Population
var _seed := Seed.game_seed
var _elapsed := Clock.elapsed_seconds
var _transition := Clock._next_transition
var _cycle := Clock.cycle
var _phase := Clock.phase
var _pressed: Array[StringName] = []
var _releases: Array[Node] = []


func _ready() -> void:
	Seed.game_seed = 1234
	Clock.elapsed_seconds = 0.0
	Clock._next_transition = Clock.DAY_SECONDS
	Clock.cycle = 1
	Clock.phase = Clock.DAY
	game = load(MAIN).instantiate()
	add_child(game)
	cat = game.get_node("Cat")
	fauna = game.get_node("Fauna")


func _exit_tree() -> void:
	for action in _pressed:
		Input.action_release(action)
	Seed.game_seed = _seed
	Clock.elapsed_seconds = _elapsed
	Clock._next_transition = _transition
	Clock.cycle = _cycle
	Clock.phase = _phase
	Nav.clear()


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _press(action: StringName) -> void:
	Input.action_press(action)
	_pressed.append(action)


func _hold(action: StringName, frames: int) -> void:
	_press(action)
	await _ticks(frames)
	Input.action_release(action)


func _place(point: Vector3, target: Vector3) -> void:
	cat.global_position = Ground.at(point.x, point.z) + Vector3.UP * 0.01
	cat.look_at(Vector3(target.x, cat.position.y, target.z))
	await _ticks(5)
	assert(cat.is_on_floor())


func test_start_in_countryside() -> void:
	assert(ProjectSettings.get_setting("application/run/main_scene") == MAIN)
	await _ticks(8)
	var spawn: Marker3D = get_tree().get_first_node_in_group(&"cat_spawn")
	assert(cat.is_on_floor() and cat.global_position.distance_to(spawn.global_position) < 0.5)
	assert(cat.model_scene.resource_path == "res://assets/chats/miso/miso.glb")
	assert(get_viewport().get_camera_3d() == cat.get_node("CatCamera/Arm/Camera3D"))
	var prey := get_tree().get_nodes_in_group(&"prey")
	assert(prey.filter(func(p: Node) -> bool: return p is Mouse).size() == 3)
	assert(prey.filter(func(p: Node) -> bool: return p is Butterfly).size() == 6)


func _nearest_mouse(origin: Vector3) -> Mouse:
	var nearest: Mouse
	var best := INF
	for mouse in fauna.mice:
		var distance := origin.distance_squared_to(mouse.global_position)
		if mouse.can_be_caught() and distance < best:
			nearest = mouse
			best = distance
	return nearest


func test_chase_for_sixty_seconds() -> void:
	await _ticks(8)
	var first := _nearest_mouse(cat.global_position)
	var start := first.position
	var escaped := false
	var sprint := false
	_press(&"run")
	_press(&"move_forward")
	for tick in 3600:
		var target := _nearest_mouse(cat.global_position)
		if target:
			var offset := target.global_position - cat.global_position
			cat.camera.rotation.y = atan2(-offset.x, -offset.z)
		await get_tree().physics_frame
		if tick < 120:
			sprint = sprint or cat.get_real_velocity().length() > 5.0
			if first.state == Mouse.State.FLEE and first.position.distance_to(start) > 1.0:
				escaped = true
	assert(sprint and escaped)


func test_missed_pounce_penalizes_the_actual_mouse_route() -> void:
	var mouse := fauna.mice[0]
	await _place(mouse.position + Vector3.LEFT * 1.6, mouse.position)
	_press(&"stalk")
	await _hold(&"jump", 1)
	for i in 45:
		await get_tree().physics_frame
		if not mouse.route.segment.is_empty():
			break
	assert(cat.is_on_floor() and not cat.carried and mouse.state == Mouse.State.FLEE)
	var edge := mouse.route.segment
	assert(edge.size() == 2 and Nav.extra_cost(mouse.name, edge[0], edge[1]) == 20.0)
	assert(Nav.extra_cost(fauna.mice[1].name, edge[0], edge[1]) == 0.0)


func test_jump_to_a_real_pear_tree() -> void:
	var trees := get_tree().get_nodes_in_group(&"pear_tree")
	assert(trees.size() == 2)
	for tree: Node3D in trees:
		var grip: Marker3D = tree.get_node("Fourche1")
		var pos := grip.global_position
		await _place(pos + Vector3.LEFT * 1.8, pos)
		await _hold(&"jump", 27)
		await _ticks(48)
		assert(cat.grip == grip and cat.is_on_floor(), str(cat.global_position))
		cat.rotation.y = PI / 2
		await _hold(&"jump", 27)
		await _ticks(60)
		assert(not cat.grip and cat.is_on_floor())


func test_charged_jump_crosses_each_wall_in_both_directions() -> void:
	for wall: String in ["muret_nord", "muret_sud", "muret_verger"]:
		var a := Nav.point_position(wall + "_a")
		var b := Nav.point_position(wall + "_b")
		await _cross_wall(a, b)
		await _cross_wall(b, a)


func _cross_wall(start: Vector3, finish: Vector3) -> void:
	await _place(start, finish)
	await _hold(&"jump", 27)
	await _ticks(60)
	var axis := (finish - start).slide(Vector3.UP).normalized()
	var center := start.lerp(finish, 0.5)
	# Franchir la demi-épaisseur du mur et le rayon du chat avant de reprendre appui.
	assert(cat.is_on_floor() and (cat.position - center).dot(axis) > 0.24 + 0.12,
			"De %s vers %s, réception en %s" % [start, finish, cat.position])


func test_interaction_opens_plank_and_mouse_crosses() -> void:
	var board: Node3D = game.get_node("World/Planche")
	var layout: RefCounted = game.get_node("World").layout
	var yard: StringName = layout.point(2, -4)
	var field: StringName = layout.point(2, 4)
	var mouse := _nearest_mouse(board.global_position)
	assert(Nav.path(yard, field, Nav.Species.MOUSE, mouse.name).size() > 2)
	await _place(board.position + Vector3.BACK, board.position)
	await _hold(&"interact", 1)
	await _ticks(38)
	assert(Nav.path(yard, field, Nav.Species.MOUSE, mouse.name) == [yard, field])
	# Du garde-manger face à la planche, le terrier du champ est maintenant le plus proche.
	await _place(mouse.position + Vector3.FORWARD * 3, mouse.position)
	await _hold(&"meow", 1)
	for i in 300:
		await get_tree().physics_frame
		for animal in fauna.mice:
			if animal.route.segment == [yard, field] and animal.position.z > 1.0:
				return
	assert(false, "Aucune traversée de la planche")


func test_take_and_release_mouse_at_paws() -> void:
	var mouse := fauna.mice[0]
	await _place(mouse.position + Vector3.LEFT * 0.12, mouse.position)
	await _hold(&"interact", 2)
	assert(cat.carried == mouse and mouse.state == Mouse.State.CARRIED)
	assert(mouse.global_position.distance_to(cat.mouth.global_position) < 0.05)
	await _hold(&"interact", 2)
	assert(not cat.carried and mouse.state == Mouse.State.FLEE)


func test_butterfly_frees_both_paws_once() -> void:
	var insect := fauna.butterflies[3]
	await _place(insect.position + Vector3.BACK * 1.65, insect.position)
	Events.prey_released.connect(func(prey: Node, _pos: Vector3) -> void: _releases.append(prey))
	_press(&"stalk")
	await _hold(&"jump", 27)
	for i in 48:
		await get_tree().physics_frame
		if cat.carried:
			break
	assert(cat.carried == insect and insect.state == Butterfly.State.HELD)
	assert(insect.global_position.distance_to(cat.get_node("PawHold").global_position) < 0.01)
	await _ticks(59)
	assert(not cat.carried and insect.state == Butterfly.State.BURST)
	await _ticks(5)
	assert(_releases == [insect])


func test_dusk_then_night() -> void:
	var sun: DirectionalLight3D = game.get_node("World/Lumiere/Soleil")
	var sky: ProceduralSkyMaterial = game.get_node("World/Lumiere").environment.sky.sky_material
	var day := sun.light_color
	var blue := sky.sky_top_color
	Clock.advance(360.0)
	var evening := sun.light_color
	assert(Clock.phase == Clock.DUSK and evening != day and sky.sky_top_color != blue)
	Clock.advance(120.0)
	assert(Clock.phase == Clock.NIGHT and sun.light_color != evening and sun.light_energy > 0.0)
	assert(game.get_node("World/Ferme/Lueur").visible)


func _key(code: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = true
	return key


func test_keyboard_and_help() -> void:
	for key in [KEY_Z, KEY_W]:
		assert(_key(key).is_action_pressed("move_forward"))
	for key in [KEY_Q, KEY_A]:
		assert(_key(key).is_action_pressed("move_left"))
	assert(_key(KEY_C).is_action_pressed("stalk") and _key(KEY_M).is_action_pressed("meow"))
	var help: Label = game.get_node("HUD/Help")
	assert(help.visible and help.get_line_count() == 4)
	await _ticks(1140)
	assert(help.visible)
	get_viewport().push_input(_key(KEY_F1))
	assert(not help.visible)
	get_viewport().push_input(_key(KEY_F1))
	assert(help.visible)
	await _ticks(70)
	assert(not help.visible)
	get_viewport().push_input(_key(KEY_F1))
	assert(help.visible)
