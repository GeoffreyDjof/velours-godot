extends SceneTree
## godot --windowed --resolution 1920x1080 --disable-vsync --script res://game/tests/perf_ages.gd -- --seed=1234 --age=young

const Stats := preload("res://world/tests/perf.gd")
const FULL_HD := Vector2i(1920, 1080)
const LIMIT_US := 12_000

var _cat: CharacterBody3D
var _distance := 0.0
var _age: StringName
var _route: Array[Vector2] = []
var _index := 0
var _last: Vector3


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless" or root.get_node("Seed").game_seed != 1234 \
			or root.get_node("Legacy").title_pending:
		push_error("Parcours fenêtré avec -- --seed=1234 et --age=…")
		quit(1)
		return
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = FULL_HD
	_age = root.get_node("Life").age
	var error := change_scene_to_file("res://game/Main.tscn")
	assert(error == OK)
	await scene_changed
	_cat = current_scene.get_node("Cat")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var clock := root.get_node("Clock")
	if _age == &"young":
		clock.advance(1195)
	clock.time_scale = 0.0
	await create_timer(2.0).timeout
	print("Fenêtre ", root.size, " · rendu ", root.get_texture().get_size())
	if root.get_texture().get_size() != Vector2(FULL_HD):
		push_error("La cible de rendu doit être en 1920 × 1080.")
		quit(1)
		return
	clock.time_scale = 1.0
	_plan()
	_last = _cat.position
	physics_frame.connect(_drive)
	Input.action_press("move_forward")
	if _age != &"nest":
		Input.action_press("run")
	await _measure(13 if _age == &"nest" else 60)


func _plan() -> void:
	if _age == &"nest":
		return
	if _age == &"kitten":
		_route.assign([Vector2(-4, -14.5), Vector2(-4, -12.7), Vector2(-10, -10),
			Vector2(-17, -4), Vector2(-10, -4), Vector2(-4, -10), Vector2(-4, -12.7),
			Vector2(-4, -14.5), Vector2(-5.6, -20.77)])
		return
	var x: int = current_scene.get_node("World").layout.sites.breaches[0]
	_route.assign([Vector2(-17, -4), Vector2(x, -4), Vector2(x, 4), Vector2(x, 12),
		Vector2(14, 12), Vector2(14, 4), Vector2(22, 3.8), Vector2(30, 4),
		Vector2(46, 22), Vector2(30, 22), Vector2(30, 4), Vector2(22, 3.8),
		Vector2(14, 4), Vector2(14, 12), Vector2(x, 12), Vector2(x, 4), Vector2(x, -4)])


func _drive() -> void:
	var pos := _cat.position
	_distance += pos.distance_to(_last)
	_last = pos
	if _route.is_empty():
		return
	var offset := _route[_index] - Vector2(pos.x, pos.z)
	if offset.length() <= 0.16:
		_index = (_index + 1) % _route.size()
	else:
		_cat.camera.rotation.y = atan2(-offset.x, -offset.y)


func _measure(seconds: int) -> void:
	var start := Time.get_ticks_usec()
	var prev := start
	var frames := PackedInt64Array()
	while prev - start < seconds * 1_000_000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frames.append(now - prev)
		prev = now
	physics_frame.disconnect(_drive)
	var p95: int = Stats.measure(frames).p95
	print("%s · %s · %s · %d s · %.3f m · %d images · p95 %.3f ms" % [
		_age, RenderingServer.get_video_adapter_name(), root.get_texture().get_size(), seconds, _distance, frames.size(), p95 / 1000.0])
	var moved := _distance > (0.149 if _age == &"nest" else 90.0)
	if not moved:
		push_error("Trajet bloqué en %s au point %d" % [_cat.position, _index])
	await process_frame
	unload_current_scene()
	await create_timer(0.35).timeout
	quit(0 if p95 <= LIMIT_US and moved else 1)
