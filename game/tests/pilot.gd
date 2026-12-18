extends Node

const MAIN := preload("res://game/Main.tscn")
const Cat := preload("res://cat/cat.gd")
const Ronce := preload("res://ronce/ronce.gd")
const Mouse := preload("res://fauna/mouse.gd")
const Fauna := preload("res://fauna/fauna.gd")
const Ground := preload("res://world/terrain.gd")
const World := preload("res://world/world.gd")
const Progress := preload("res://progress/progress.gd")
const Hud := preload("res://ui/hud.gd")
const Lucien := preload("res://master/lucien.gd")
const STEP := 1.0 / 60.0
const NIGHT_CAT := Vector3(-22.0, 0, -6.75)
const NIGHT_MOUSE := Vector3(-21.2, 0, -7.65)
const CAT_VIEW := Vector3(1, 0.11, 0.33)
const MOUSE_VIEW := Vector3(0, 0.12, 1)

var game: Node3D
var cat: Cat
var ronce: Ronce
var fauna: Fauna
var world: World
var lucien: Lucien
var progress: Progress
var hud: Hud
var bed: Vector3
var _seed := Seed.game_seed
var _legacy := Legacy.data
var _clock := [Clock.elapsed_seconds, Clock.phase, Clock.cycle, Clock._next_transition, Clock.time_scale]
var _mode := Input.mouse_mode
var _volume := AudioServer.get_bus_volume_db(0)


func _exit_tree() -> void:
	for action: StringName in [&"move_forward", &"run", &"jump", &"stalk", &"interact", &"meow"]:
		Input.action_release(action)
	if game and game == get_tree().current_scene:
		get_tree().unload_current_scene()
	Seed.game_seed = _seed
	Legacy.data = _legacy
	Clock.elapsed_seconds = _clock[0]
	Clock.phase = _clock[1]
	Clock.cycle = _clock[2]
	Clock._next_transition = _clock[3]
	Clock.time_scale = _clock[4]
	Input.mouse_mode = _mode
	AudioServer.set_bus_volume_db(0, _volume)
	Nav.clear()


func start(value := 1234) -> void:
	if game:
		game.free()
	Seed.game_seed = value
	Legacy.data = {}
	Clock.reset()
	game = MAIN.instantiate()
	add_child(game)
	bind_main()


func bind_main() -> void:
	world = game.get_node("World")
	cat = game.get_node("Cat")
	fauna = game.get_node("Fauna")
	ronce = game.get_node("Ronce")
	lucien = game.get_node("Lucien")
	progress = game.get_node("Progress")
	hud = game.get_node("Hud")
	var marker: Marker3D = get_tree().get_first_node_in_group(&"cat_bed")
	bed = marker.global_position


func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func hold(action: StringName, frames: int) -> void:
	Input.action_press(action)
	await ticks(frames)
	Input.action_release(action)


func face(pos: Vector3) -> void:
	var direction := pos - cat.global_position
	cat.rotation.y = atan2(-direction.x, -direction.z)
	cat.camera.rotation.y = cat.rotation.y


func walk(x: float, z: float, sprint := false) -> bool:
	var target := Vector3(x, 0, z)
	if sprint:
		Input.action_press(&"run")
	Input.action_press(&"move_forward")
	var timeout := 180 + ceili(cat.position.distance_to(target) * 32)
	var arrived := false
	for i in timeout:
		var offset := target - cat.position
		if offset.slide(Vector3.UP).length() < 0.11:
			arrived = true
			break
		cat.camera.rotation.y = atan2(-offset.x, -offset.z)
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	await ticks(2)
	if not arrived:
		push_error("Trajet bloqué en %s vers %s" % [cat.position, target])
	return arrived


func jump_to(point: Vector3, frames := 27) -> void:
	face(point)
	await hold(&"jump", frames)
	await ticks(2)
	for i in 70:
		if cat.is_on_floor():
			return
		await get_tree().physics_frame
	push_error("Réception impossible vers %s en %s" % [point, cat.position])


func climb(tree: Node3D) -> bool:
	for i in range(1, 4):
		var fork := tree.get_node("Fourche%d" % i) as Marker3D
		if i > 1 and (not cat.grip or cat.grip.get_meta(&"next_grip") != fork):
			return false
		await jump_to(fork.global_position)
		if cat.grip != fork or not cat.is_on_floor():
			push_error("Fourche %d manquée en %s" % [i, cat.position])
			return false
	return true


func first_tree() -> Node3D:
	for tree: Node3D in get_tree().get_nodes_in_group(&"pear_tree"):
		if tree.position.x < 0:
			return tree
	return null


func escort(together: bool) -> void:
	var x: int = world.layout.sites.breaches[0]
	ronce.position = Nav.point_position(world.layout.point(x, 4))
	cat.position = ronce.position + Vector3.RIGHT * 0.65 + Vector3.UP * 0.01
	await ticks(5)
	if together:
		# L’assise n’a pas de touche dédiée. Pendant l’arrêt, le pilote choisit
		# cette pose au lieu de laisser le contrôleur lancer la toilette.
		assert(cat.is_on_floor() and cat.velocity.is_zero_approx())
		cat.set_physics_process(false)
		cat.visual.update_pose(STEP, 0.0, true, false, 0.0, false, false, &"sit")
		await ticks(246)
		cat.set_physics_process(true)
		assert(cat.visual._playback.get_current_node() == &"sit" and ronce.state == &"sit")
	await walk(x, -4)
	await walk(-25, -8.35)
	await ticks(8)
