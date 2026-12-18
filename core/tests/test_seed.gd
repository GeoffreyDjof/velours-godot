extends RefCounted

const SeedService := preload("res://core/seed.gd")


func test_same_seed_replays_sequence() -> void:
	var first := SeedService.new()
	var second := SeedService.new()
	first.game_seed = 1234
	second.game_seed = 1234
	var a := first.rng_for(&"fauna", &"rouille")
	var b := second.rng_for(&"fauna", &"rouille")
	first.free()
	second.free()
	for i in 32:
		assert(a.randi() == b.randi())


func test_other_system_does_not_shift_stream() -> void:
	var expected := Seed.rng_for(&"fauna", &"rouille")
	var mouse := Seed.rng_for(&"fauna", &"rouille")
	var flowers := Seed.rng_for(&"flowers", &"rouille")
	assert(mouse.seed != flowers.seed)
	for i in 32:
		flowers.randi()
		assert(mouse.randi() == expected.randi())


func test_seed_and_stable_id_both_matter() -> void:
	var service := SeedService.new()
	service.game_seed = 0
	var a := service.rng_for(&"fauna", &"rouille")
	var b := service.rng_for(&"fauna", &"grise")
	service.game_seed = 1
	var c := service.rng_for(&"fauna", &"rouille")
	service.free()
	assert(a.seed != b.seed and a.seed != c.seed)
