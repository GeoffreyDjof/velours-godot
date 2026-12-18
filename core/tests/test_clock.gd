extends RefCounted

const GameClock := preload("res://core/clock.gd")


func test_phase_at_each_boundary() -> void:
	var clock := GameClock.new()
	var transitions: Array[StringName] = []
	clock.phase_changed.connect(func(phase: StringName) -> void: transitions.append(phase))
	clock.advance(359)
	assert(clock.phase == &"day")
	clock.advance(1)
	assert(clock.phase == &"dusk")
	clock.advance(119)
	assert(clock.phase == &"dusk")
	clock.advance(1)
	assert(clock.phase == &"night")
	clock.advance(239)
	assert(clock.phase == &"night")
	clock.advance(1)
	assert(clock.cycle == 2 and clock.phase == &"day")
	clock.free()
	assert(transitions == [&"dusk", &"night", &"day"])


func test_three_cycles_in_one_step() -> void:
	var clock := GameClock.new()
	var times: Array[int] = []
	var cycles: Array[int] = []
	clock.phase_changed.connect(func(_phase: StringName) -> void: times.append(int(clock.elapsed_seconds)))
	clock.cycle_changed.connect(func(n: int) -> void: cycles.append(n))
	clock.time_scale = 60.0
	clock.advance(36.0)
	clock.advance(10.0)
	assert(clock.cycle == 3 and clock.phase == &"night" and clock.elapsed_seconds == 2160.0)
	clock.free()
	assert(times == [360, 480, 720, 1080, 1200, 1440, 1800, 1920])
	assert(cycles == [2, 3])


func test_pause_and_physics_ticks() -> void:
	var clock := GameClock.new()
	clock.time_scale = 0.0
	clock.advance(450.0)
	assert(clock.elapsed_seconds == 0.0)
	clock.time_scale = 1.0
	for tick in 360 * 60:
		clock.advance(1.0 / 60.0)
	assert(clock.phase == &"dusk")
	clock.free()


func test_second_dusk_waits_for_the_hedge_and_the_night_waits_for_a_home() -> void:
	var clock := GameClock.new()
	clock.limit = 1200
	clock.advance(1800)
	assert(clock.phase == clock.DUSK and clock.cycle == 2 and clock.elapsed_seconds == 1200)
	clock.limit = 1440
	clock.advance(0.1)
	assert(clock.phase == clock.NIGHT)
	clock.advance(1000)
	assert(clock.phase == clock.NIGHT and clock.cycle == 2 and clock.elapsed_seconds == 1440)
	clock.reset()
	clock.advance(1450)
	assert(clock.cycle == 3 and clock.phase == clock.DAY)
	clock.free()
