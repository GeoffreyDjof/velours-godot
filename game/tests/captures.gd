extends "pilot.gd"
## godot --windowed --resolution 1920x1080 --disable-vsync --fixed-fps 60 res://game/tests/Captures.tscn -- --seed=1234 --out=res://build/journee

var _out := "res://build/journee"
var _camera: Camera3D


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out.path_join("nuit"))
	var tree := get_tree()
	Clock.reset()
	game = MAIN.instantiate()
	tree.root.add_child(game)
	tree.current_scene = game
	bind_main()
	_setup_camera()
	await ticks(6)
	await _neighbors()
	await _baker()
	await _pear()
	await _night()
	await _ending()
	tree.unload_current_scene()
	await tree.create_timer(0.5).timeout
	tree.quit()


func _setup_camera() -> void:
	game.get_node("HUD/Help").hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_camera = Camera3D.new()
	game.add_child(_camera)
	_camera.near = 0.03
	_camera.make_current()


func _frame(eye: Vector3, target: Vector3, fov := 40.0) -> void:
	_camera.fov = fov
	_camera.global_position = eye
	_camera.look_at(target)


func _save(id: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var file := _out.path_join(id + ".png")
	if image.get_size() != Vector2i(1920, 1080) or image.save_png(file) != OK:
		push_error(file)
		get_tree().quit(1)
	print(id, " · ", Clock.phase, " · ", ronce.state, " · ", lucien.state)


func _neighbors() -> void:
	Clock.time_scale = 0.0
	var p := Ground.at(-22.8, -6.75)
	var red := fauna.mice[0]
	ronce.position = p
	ronce.rotation.y = -1.35
	red.position = p + Vector3(1.34, 0, 0.02)
	red.rotation.y = -1.65
	_frame(p + Vector3(1.2, 0.41, 2.15), p + Vector3(0.58, 0.16, 0), 32)
	await ticks(25)
	hud.subtitles.clear()
	await _save("02-affut")
	p = Ground.at(-20.0, -4.5)
	ronce.position = p
	red.position = red._place
	ronce.rotation.y = -2.35
	cat.position = p + Vector3(0.62, 0.01, 0.05)
	cat.rotation.y = 2.58
	await ticks(4)
	ronce.advance(4.2)
	_frame(p + Vector3(1.1, 0.46, 1.65), p + Vector3(0.34, 0.21, 0.04), 33)
	await ticks(52)
	await _save("01-voisines")
	Clock.time_scale = 1.0


func _baker() -> void:
	cat.position = bed + Vector3(0.06, 0.01, 0.31)
	cat.rotation.y = -1.45
	_frame(bed + Vector3(-0.74, 1.14, 2.19), bed + Vector3.UP * 0.12, 35)
	await ticks(6)
	await hold(&"meow", 2)
	Clock.advance(3.1)
	await ticks(4)
	await hold(&"meow", 2)
	Clock.advance(3.0)
	await ticks(48)
	await _save("03-caresse")
	_frame(bed + Vector3(-1.25, 1.32, 3.1), bed + Vector3.UP * 0.34)
	Clock.advance(3.3)
	await ticks(17)
	await _save("04-pantoufle")
	await ticks(110)
	Clock.advance(365.0 - Clock.elapsed_seconds)
	var pane: Vector3 = world.get_node("Ferme/Fenetre").global_position
	_frame(pane + Vector3(-2.5, 0.5, 5.2), pane)
	await ticks(5)
	hud.subtitles.clear()
	await hold(&"meow", 2)
	await ticks(25)
	await _save("07-fenetre")
	await ticks(160)


func _pear() -> void:
	var pear := first_tree()
	var low: Marker3D = pear.get_node("Fourche1")
	var p := low.global_position
	cat.position = Ground.at(p.x - 1.8, p.z) + Vector3.UP * 0.01
	await ticks(5)
	await climb(pear)
	p = cat.position
	_frame(p + Vector3(2.15, 0.57, 2.2), p + Vector3(0, 0.19, 0))
	await ticks(28)
	await _save("05-poirier")
	await jump_to(p + Vector3.BACK)
	Clock.advance(730.0 - Clock.elapsed_seconds)
	cat.position = Ground.at(2, 0.9) + Vector3.UP * 0.01
	await ticks(5)
	await hold(&"interact", 2)
	await ticks(44)
	assert(world.get_node("Planche/Trace").visible)


func _night() -> void:
	Clock.advance(1921.0 - Clock.elapsed_seconds)
	Clock.time_scale = 0.0
	var p := NIGHT_CAT
	cat.position = p + Vector3(0.68, 0.01, 0.05)
	cat.rotation.y = 2.58
	ronce.position = p
	ronce.rotation.y = -2.94
	ronce._change(&"hunt")
	ronce._at_spot = true
	ronce.velocity = Vector3.ZERO
	ronce._animate()
	var eye := p + CAT_VIEW.normalized() * 13.0
	_frame(eye, p + Vector3.UP * 0.2, 54)
	assert(is_equal_approx(eye.distance_to(p), 13.0))
	cat.hide()
	cat.set_physics_process(false)
	hud.subtitles.clear()
	await ticks(40)
	await _save("nuit/tapie-13m")
	ronce._sit(false)
	ronce._animate()
	await ticks(50)
	await _save("nuit/assise-13m")
	cat.show()
	cat.set_physics_process(true)
	ronce.rotation.y = -1.9
	_frame(p + Vector3(1.6, 0.6, 2.35), p + Vector3(0.29, 0.20, 0))
	await hold(&"meow", 2)
	ronce.advance(0.55)
	await ticks(17)
	await _save("06-appel")
	cat.position = Ground.at(-28, -6)
	ronce.position = Ground.at(-14, -4)
	var red := fauna.mice[0]
	red.position = NIGHT_MOUSE
	red.route.rejoin()
	red._flee(red.position + Vector3.RIGHT)
	for tick in 6:
		red.advance(STEP)
	assert(red.state == Mouse.State.FLEE)
	p = red.position
	_frame(p + MOUSE_VIEW.normalized() * 5.0, p + Vector3.UP * 0.05, 54)
	assert(is_equal_approx(_camera.position.distance_to(p), 5.0))
	hud.subtitles.clear()
	await ticks(10)
	await _save("nuit/fuite-5m")
	Clock.time_scale = 1.0


func _ending() -> void:
	cat.position = Ground.at(-21.8, -6.1) + Vector3.UP * 0.01
	cat.rotation.y = -2.2
	var p := cat.position
	_frame(p + Vector3(1.35, 0.48, 1.55), p + Vector3.UP * 0.16, 33)
	await ticks(20)
	await hold(&"interact", 95)
	await ticks(460)
	await _save("08-souvenir")
	await ticks(650)
	await _save("09-fin")
	assert(hud.menu.visible)
	hud.morning.pressed.emit()
	await get_tree().scene_changed
	game = get_tree().current_scene
	bind_main()
	_setup_camera()
	p = world.get_node("Planche").global_position
	_frame(p + Vector3(-1.25, 1.6, -3.4), p + Vector3(0, 0.12, -0.72))
	await ticks(14)
	assert(world.get_node("Planche/Trace").visible)
	hud.subtitles.clear()
	await _save("10-matin")
