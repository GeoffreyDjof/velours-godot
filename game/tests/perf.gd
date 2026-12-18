extends SceneTree
## godot --windowed --resolution 1920x1080 --disable-vsync --script res://game/tests/perf.gd -- --seed=1234

const Stats := preload("res://world/tests/perf.gd")
const FULL_HD := Vector2i(1920, 1080)
const DURATION_US := 120_000_000

var cat: CharacterBody3D
var trees := 0
var distance := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless" or root.get_node("Seed").game_seed != 1234:
		push_error("Parcours en mode fenêtré avec -- --seed=1234.")
		quit(1)
		return
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = FULL_HD
	var main: Node = load("res://game/Main.tscn").instantiate()
	root.add_child(main)
	cat = main.get_node("Cat")
	var clock := root.get_node("Clock")
	if "--night" in OS.get_cmdline_user_args():
		clock.advance(clock.DAY_SECONDS + clock.DUSK_SECONDS)
	print("Phase du parcours · ", clock.phase)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await create_timer(2.0).timeout
	if root.size != FULL_HD or root.get_texture().get_size() != Vector2(FULL_HD) or root.mode != Window.MODE_WINDOWED:
		push_error("Cible requise en 1920 × 1080 fenêtré.")
		quit(1)
		return
	await RenderingServer.frame_post_draw
	_drive()
	var start := Time.get_ticks_usec()
	var prev := start
	var frames := PackedInt64Array()
	while prev - start < DURATION_US:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frames.append(now - prev)
		prev = now
	var stats := Stats.measure(frames)
	print("Fenêtre ", root.size, " · rendu ", root.get_texture().get_size(), " · ", RenderingServer.get_video_adapter_name())
	print("%.3f s · %.1f m · %d poiriers · %d images · p95 %.3f ms · %.2f %% en 16,7 ms ou moins" %
			[(prev - start) / 1e6, distance, trees, frames.size(), stats.p95 / 1000.0, stats.fraction * 100])
	quit(0 if stats.fraction >= 0.95 and trees == 2 and distance > 200.0 else 1)


# Coordonner la marche et la caméra, sans déplacer directement le personnage.
func _drive() -> void:
	Input.action_press("run")
	await _to(-17, -4)
	await _to(-17, 12)
	for x: float in [-23.64, 2.36]:
		await _to(x - 3.2, 12)
		await _to(x - 3.2, 14.2)
		await _to(x - 1.8, 14.2)
		await _jump()
		if cat.grip and cat.grip.name == &"Fourche1":
			trees += 1
		print("Fourche ", trees, " · ", cat.position)
		cat.camera.rotation.y = PI / 2.0
		Input.action_press("move_forward")
		await _steps(16)
		Input.action_release("move_forward")
		await _jump()
		await _to(x - 4.0, 12)
	while true:
		await _to(14, 12)
		await _to(14, 4)
		await _to(22, 3.8)
		await _to(30, 4)
		await _to(46, 22)
		await _to(30, 22)
		await _to(30, 4)
		await _to(22, 3.8)
		await _to(14, 4)
		await _to(14, 12)
		await _to(-24, 12)


func _to(x: float, z: float) -> void:
	var target := Vector3(x, 0, z)
	Input.action_press("move_forward")
	while (target - cat.position).slide(Vector3.UP).length() > 0.15:
		var offset := target - cat.position
		cat.camera.rotation.y = atan2(-offset.x, -offset.z)
		await physics_frame
		distance += cat.get_position_delta().length()
	Input.action_release("move_forward")


func _jump() -> void:
	Input.action_press("jump")
	await _steps(27)
	Input.action_release("jump")
	await _steps(60)


func _steps(count: int) -> void:
	for i in count:
		await physics_frame
