extends "res://game/tests/pilot.gd"
## godot --windowed --resolution 1920x1080 --disable-vsync --fixed-fps 60 res://world/tests/Adulte.tscn -- --seed=1234

const OUT := "res://build/adulte"
var camera := Camera3D.new()


func _ready() -> void:
	_capture.call_deferred()


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	start(1234)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.get_node("HUD").hide()
	hud.hide()
	await ticks(10)
	await _save("03-crete-depuis-la-cour")
	camera.near = 0.03
	add_child(camera)
	camera.make_current()
	await _arrival()
	await _invitation()
	await _evening()
	get_tree().quit()


func _frame(eye: Vector3, target: Vector3, fov: float) -> void:
	camera.fov = fov
	camera.position = eye
	camera.look_at(target)


func _save(id: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var file := OUT.path_join(id + ".png")
	if image.get_size() != Vector2i(1920, 1080) or image.save_png(file) != OK:
		push_error(file)
		get_tree().quit(1)
	print(id, " · ", Clock.phase, " · ", ronce.state, " · ", lucien.state)


func _arrival() -> void:
	var box := world.ronce_spawn.get_parent() as Node3D
	_frame(box.to_global(Vector3(1.52, 1.26, 1.88)), box.to_global(Vector3(0.06, 0.21, 0)), 31)
	await ticks(25)
	await _save("01-carton-de-ronce")
	_frame(box.to_global(Vector3(1.67, 1.04, 1.55)), box.to_global(Vector3(0.32, 0.20, 0)), 28)
	ronce.advance(ronce._stay)
	while ronce.position.distance_to(box.position) < 0.64 and Clock.elapsed_seconds < 4.0:
		await ticks(1)
	await _save("02-ronce-sort-du-carton")


func _invitation() -> void:
	ronce.set_physics_process(false)
	ronce.position = bed + Vector3(0.14, -0.54, 0.83)
	ronce.rotation.y = 0.0
	ronce._sit(false)
	ronce._animate()
	ronce._noise(&"meow", 15.0)
	for seconds: float in [3.1, 3.1, 4.0, 11.1]:
		Clock.advance(seconds)
		await ticks(3)
		if lucien.points == 2:
			ronce._noise(&"meow", 15.0)
	assert(lucien.voices == ["ronce"] and lucien.state == &"asleep")
	_frame(bed + Vector3(-1.24, 0.72, 2.34), bed + Vector3(0.10, -0.02, 0.36), 38)
	ronce._noise(&"meow", 15.0)
	await ticks(38)
	assert(lucien.baker.pose.reach == 1.0)
	await _save("05-lucien-invite-ronce")


func _evening() -> void:
	Clock.advance(Clock.DAY_SECONDS)
	cat.position = Ground.at(44, -4) + Vector3.UP * 0.01
	face(Vector3(-21, 0, -5))
	_frame(cat.position + Vector3(1.37, 0.52, 0.6), cat.position + Vector3(-0.2, 0.26, 0.18), 34)
	await ticks(108)
	assert(cat.visual._playback.get_current_node() == &"sit")
	await _save("04-miso-au-crepuscule")
