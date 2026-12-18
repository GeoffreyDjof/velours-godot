extends "res://game/tests/pilot.gd"


func test_full_charge_aims_at_mattress_even_slightly_off_axis() -> void:
	start(1234)
	cat.position = bed + Vector3(0.08, -0.53, 1.88)
	await ticks(5)
	await jump_to(bed + Vector3.RIGHT * 0.6)
	assert(cat.position.distance_to(bed) < 0.02, str(cat.position))
	assert(not cat.grip)


func test_short_jump_stops_before_mattress_at_188_cm() -> void:
	start(1234)
	cat.position = bed + Vector3(0.08, -0.53, 1.88)
	await ticks(5)
	var start_z := cat.position.z
	await jump_to(bed + Vector3.RIGHT * 0.08, 18)
	assert(cat.is_on_floor() and cat.position.y < bed.y - 0.5)
	assert(absf(start_z - cat.position.z - 1.20) < 0.001)


func test_longer_charge_reaches_lucien_and_wakes_him_in_main() -> void:
	start(1234)
	cat.position = bed + Vector3(0.08, -0.53, 1.88)
	face(bed + Vector3.RIGHT * 0.08)
	await ticks(5)
	assert(lucien.points == 0)
	var began := Clock.elapsed_seconds
	await hold(&"meow", 1)
	await ticks(2)
	assert(lucien.state == &"stirring")
	await ticks(265)
	assert(lucien.state == &"eye_open")
	await hold(&"jump", 24)
	await ticks(92)
	assert(cat.is_on_floor() and absf(cat.position.y - bed.y) < 0.01, str(cat.position))
	assert(lucien.state == &"petting", str(lucien.points))
	await ticks(288)
	assert(lucien.state == &"petting")
	await hold(&"meow", 1)
	await ticks(2)
	var elapsed := Clock.elapsed_seconds - began
	print("Miso · réveil dans Main en %.2f s" % elapsed)
	assert(lucien.state == &"startled" and elapsed >= 10.0 and elapsed <= 20.0)
