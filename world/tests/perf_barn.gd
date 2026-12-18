extends SceneTree
## godot --windowed --resolution 1920x1080 --disable-vsync --script res://world/tests/perf_barn.gd -- --seed=1234
## Ajouter --photos pour les deux vues de la remise, sans chronométrage.

const Stats := preload("perf.gd")
const FULL_HD := Vector2i(1920, 1080)
const OUT := "res://build/grange/"
var camera := Camera3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	root.borderless = true
	root.size = FULL_HD
	var main: Node = load("res://game/Main.tscn").instantiate()
	root.add_child(main)
	main.get_node("HUD").hide()
	main.get_node("Hud").hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	root.get_node("Clock").time_scale = 0.0
	root.add_child(camera)
	camera.near = 0.01
	camera.make_current()
	if "--photos" in OS.get_cmdline_user_args():
		await _shelter(main)
	else:
		await _measure("Charpente", Vector3(-6.34, 1.04, -14.86), Vector3(-2.27, 1.17, -18.08), 65)
		await _measure("Lucarne", Vector3(-3.43, 0.86, -19.21), Vector3(-6.43, 1.25, -16.22), 66)
		await _measure("Grenier", Vector3(-0.85, 3.12, -18.44), Vector3(-2.89, 2.55, -20.76), 61)
	quit()


func _shelter(main: Node) -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var p: Vector3 = main.get_node("World/Remise").global_position
	camera.look_at_from_position(p + Vector3(-1.66, 0.88, -4.13), p + Vector3.UP * 0.9)
	camera.fov = 39
	var clock := root.get_node("Clock")
	for phase: StringName in [clock.DAY, clock.NIGHT]:
		main.get_node("World/Lumiere").set_phase(phase)
		for i in 30:
			await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		assert(frame.get_size() == FULL_HD)
		assert(frame.save_jpg(OUT + "abri-" + phase + ".jpg", 0.95) == OK)


func _measure(label: String, eye: Vector3, target: Vector3, fov: float) -> void:
	camera.look_at_from_position(eye, target)
	camera.fov = fov
	await create_timer(2.0).timeout
	assert(root.get_texture().get_size() == Vector2(FULL_HD) and root.get_camera_3d() == camera)
	var calls := PackedInt64Array()
	var frames := PackedInt64Array()
	await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var prev := start
	while prev - start < 15_000_000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frames.append(now - prev)
		prev = now
		calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	calls.sort()
	print("%s · %d images · médiane %d appels · p95 %.3f ms" % [
			label, frames.size(), calls[calls.size() >> 1], Stats.measure(frames).p95 / 1000.0])
