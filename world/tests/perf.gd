extends SceneTree
## godot --windowed --resolution 1920x1080 --disable-vsync --script res://world/tests/perf.gd -- --seed=1234

const DURATION_US := 60_000_000
const LIMIT_US := 16_700
const FULL_HD := Vector2i(1920, 1080)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("La mesure nécessite le rendu fenêtré.")
		quit(1)
		return
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = FULL_HD
	var world: Node = load("res://world/World.tscn").instantiate()
	root.add_child(world)
	var camera := root.get_camera_3d()
	if not camera:
		camera = world.start_demo()
	await create_timer(2.0).timeout
	if root.size != FULL_HD or root.get_texture().get_size() != Vector2(FULL_HD) or root.mode != Window.MODE_WINDOWED:
		push_error("Cible requise en 1920 × 1080 fenêtré.")
		quit(1)
		return
	camera.seek(0)
	await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var prev := start
	var frames := PackedInt64Array()
	while prev - start < DURATION_US:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frames.append(now - prev)
		prev = now
	var stats := measure(frames)
	print("Fenêtre ", root.size, " · rendu ", root.get_texture().get_size(), " · ", RenderingServer.get_video_adapter_name())
	print("%.3f s · %d images · p95 %.3f ms · %.2f %% en 16,7 ms ou moins" %
			[(prev - start) / 1e6, frames.size(), stats.p95 / 1000.0, stats.fraction * 100])
	quit(0 if stats.fraction >= 0.95 else 1)


static func measure(frames: PackedInt64Array) -> Dictionary:
	var ordered := frames.duplicate()
	ordered.sort()
	var fast := ordered.bsearch(LIMIT_US, false)
	return {
		"fraction": float(fast) / ordered.size(),
		"p95": ordered[ceili(0.95 * ordered.size()) - 1]
	}
