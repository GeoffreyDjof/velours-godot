extends "res://game/tests/captures.gd"
## Même scène, pilote et enregistrement 1080p que les contrôles de nuit.
## godot --windowed --resolution 1920x1080 --disable-vsync --fixed-fps 60 res://look/tests/Campagne.tscn -- --seed=1234 --out=build/campagne


func _run() -> void:
	_out = "build/campagne"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	start(Seed.game_seed)
	_setup_camera()
	await ticks(12)
	await _view("01-cour", Vector3(-19.4, 0.84, -2.6), Vector3(-22.8, 1.8, -9.8), 49)
	cat.position = bed + Vector3(0.06, 0.01, 0.31)
	cat.rotation.y = -1.45
	await _view("04-lucien", bed + Vector3(-0.88, 0.92, 2.44), bed + Vector3.UP * 0.23, 36)
	Clock.advance(180.0 - Clock.elapsed_seconds)
	var x: float = world.layout.sites.breaches[0]
	cat.position = Ground.at(x, -0.65) + Vector3.UP * 0.01
	cat.rotation.y = PI
	await _view("02-breche", Vector3(x + 0.82, 0.53, -3.2), Vector3(x - 0.35, 0.78, 0), 52)
	Clock.advance(380.0 - Clock.elapsed_seconds)
	var pear := first_tree()
	var low: Marker3D = pear.get_node("Fourche1")
	var p := low.global_position
	cat.position = Ground.at(p.x - 1.8, p.z) + Vector3.UP * 0.01
	await ticks(5)
	var climbed := await climb(pear)
	assert(climbed)
	p = cat.position
	await _view("03-poirier", p + Vector3(1.7, 0.39, 2.35), p + Vector3(0, 0.19, 0), 42)
	await _view("05-crete", Ground.at(32, 22.8) + Vector3.UP * 1.2, Vector3(51, 6.62, 13), 46)
	Clock.advance(550.0 - Clock.elapsed_seconds)
	cat.position = Ground.at(-21.7, -6.5) + Vector3.UP * 0.01
	await _view("06-nuit", Vector3(-17.96, 0.65, -2.91), Vector3(-21.65, 1.59, -10.35), 47)
	game.queue_free()
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()


func _view(id: String, eye: Vector3, target: Vector3, angle: float) -> void:
	_frame(eye, target, angle)
	await ticks(24)
	hud.subtitles.clear()
	await _save(id)
