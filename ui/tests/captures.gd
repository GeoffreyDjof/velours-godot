extends "res://game/tests/pilot.gd"
## godot --windowed --resolution 1920x1080 --fixed-fps 60 res://ui/tests/Captures.tscn -- --seed=1234

const OUT := "res://build/commandes"
var _view := Camera3D.new()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	start(1234)
	Clock.time_scale = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ronce.position = Ground.at(12, 12)
	for mouse in fauna.mice:
		mouse.position = Ground.at(14, 12)
	await ticks(20)
	await _save("01-aide")
	game.get_node("HUD/Help").hide()
	game.add_child(_view)
	_view.make_current()
	_view.near = 0.03
	await _charge()
	await _hunt()
	await _farm()
	await _night()
	game.queue_free()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()


func _save(id: String, prompt := "") -> void:
	hud.subtitles.clear()
	await RenderingServer.frame_post_draw
	var label: Label = hud.get_node("Prompts")._current
	var actual := label.text if label else ""
	if prompt != actual:
		push_error("%s · %s au lieu de %s" % [id, actual, prompt])
	var image := get_viewport().get_texture().get_image()
	if image.get_size() != Vector2i(1920, 1080) or image.save_png(OUT.path_join(id + ".png")) != OK:
		push_error(id)
		get_tree().quit(1)
	print(id, " · ", actual, " · charge ", cat._charge, " · queue ", cat.visual._expression.tremor)


func _frame(eye: Vector3, target: Vector3, fov := 40.0) -> void:
	_view.fov = fov
	_view.global_position = eye
	_view.look_at(target)


func _place(point: Vector3, direction: Vector3) -> void:
	cat.position = point + Vector3.UP * 0.01
	face(point + direction)
	await ticks(8)


func _charge() -> void:
	var p := Ground.at(-19, -4.5)
	await _place(p, Vector3.RIGHT)
	_frame(p + Vector3(-0.74, 0.68, 0.95), p + Vector3(-0.09, 0.16, 0), 26)
	await ticks(5)
	Input.action_press(&"jump")
	await ticks(10)
	await _save("02-queue-018")
	await _save("03-queue-020")
	await _save("04-queue-022")
	await _save("05-queue-023")
	await _save("06-queue-025")
	await ticks(12)
	await _save("07-bassin-045")
	Input.action_release(&"jump")
	await ticks(50)


func _hunt() -> void:
	var p := Ground.at(-19, -4.5)
	await _place(p, Vector3.RIGHT)
	var red := fauna.mice[0]
	red.position = p + Vector3.RIGHT * 1.5
	red.rotation.y = -1.5
	_frame(p + Vector3(-0.55, 0.65, 1.65), p + Vector3(0.53, 0.15, 0), 38)
	await ticks(10)
	await _save("08-tapir", "C · se tapir")
	red.position = p + Vector3(0.15, 0, 0.08)
	_frame(p + Vector3(0.71, 0.49, 1.06), p + Vector3(0.03, 0.22, 0), 34)
	await ticks(10)
	await _save("09-attraper", "E · attraper")
	red.position = Ground.at(14, 12)


func _farm() -> void:
	var p := Ground.at(2, 1.05)
	await _place(p, Vector3.FORWARD)
	_frame(p + Vector3(-1.5, 0.76, 1.65), p + Vector3(0, 0.54, -0.55), 44)
	await ticks(10)
	await _save("10-pousser", "E · pousser")
	var fork: Vector3 = first_tree().get_node("Fourche1").global_position
	p = Ground.at(fork.x - 1.8, fork.z)
	await _place(p, Vector3.RIGHT)
	_frame(p + Vector3(-0.76, 0.72, 2.40), p + Vector3(0.98, 0.55, 0), 42)
	await ticks(10)
	await _save("11-sauter", "Espace maintenu · sauter")
	await _place(Ground.at(fork.x - 1.15, fork.z), Vector3.RIGHT)
	await _save("11b-saut-court", "Espace · sauter")
	p = Ground.at(bed.x + 0.08, bed.z + 1.88)
	await _place(p, Vector3.FORWARD)
	_frame(p + Vector3(1.48, 0.76, 1.15), p + Vector3(0, 0.43, -1.05), 43)
	await ticks(8)
	await _save("14-matelas", "Espace maintenu · sauter")
	p = Ground.at(-20.0, -4.5)
	await _place(p, Vector3.LEFT)
	ronce.position = p + Vector3.LEFT
	ronce.rotation.y = -1.4
	ronce._sit(false)
	ronce._animate()
	_frame(p + Vector3(-0.31, 0.48, 1.65), p + Vector3(-0.45, 0.17, 0), 34)
	await ticks(35)
	await _save("12-miauler", "M · miauler")


func _night() -> void:
	Clock.time_scale = 1.0
	Clock.advance(1920.0)
	Clock.time_scale = 0.0
	ronce.position = Ground.at(12, 12)
	var p := Ground.at(-21.8, -6.1)
	await _place(p, Vector3(1, 0, 0.6))
	_frame(p + Vector3(1.35, 0.48, 1.55), p + Vector3.UP * 0.16, 33)
	await ticks(25)
	await _save("13-dormir", "E maintenu · dormir")
