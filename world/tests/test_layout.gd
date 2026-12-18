extends Node

const Layout := preload("res://world/layout.gd")
var original_seed := Seed.game_seed


func _exit_tree() -> void:
	Seed.game_seed = original_seed
	Nav.clear()


func test_replay_and_access_on_100_seeds() -> bool:
	for number in 100:
		Seed.game_seed = number
		var plan := Layout.new()
		plan.generate()
		var replay := Layout.new()
		replay.generate()
		assert(plan.sites == replay.sites and plan.nap_minute == replay.nap_minute)
		assert(plan.nap_minute in [12, 13, 14, 15, 16, 17, 24, 25, 26, 27, 28, 29])
		assert(plan.sites.breaches.size() == 2 and plan.sites.pear.size() == 2)
		assert(plan.sites.food_spot.size() in [2, 3])
		for group: StringName in [&"flower_patch", &"tall_grass", &"burrow", &"ronce_spot"]:
			assert(plan.sites[group].size() == 3)
		var nearby := false
		for group: StringName in [&"food_spot", &"flower_patch", &"burrow", &"ronce_spot",
				&"cat_bed", &"bowl", &"pear", &"tall_grass"]:
			for id: StringName in plan.sites[group]:
				for species: int in [Nav.Species.CAT, Nav.Species.MOUSE]:
					assert(not Nav.path(&"lit", id, species, &"test").is_empty(), str(id))
				if group in [&"food_spot", &"flower_patch"]:
					nearby = nearby or Nav.point_position(id).distance_to(plan.SPAWN) < 12.0
		assert(nearby)
	return true


class NoGaps extends Layout:
	var attempts := 0

	func _draw(pool: Array, rng: RandomNumberGenerator, count: int) -> Array:
		if pool == GAPS:
			attempts += 1
			return []
		return super._draw(pool, rng, count)


func test_no_return_via_permanent_bypasses_and_fallback() -> void:
	Seed.game_seed = 1234
	var plan := NoGaps.new()
	plan.generate()
	assert(plan.attempts == 8)
	assert(plan.sites.breaches == [-30, -17] and plan.nap_minute == 14)
	assert(plan.sites.food_spot.size() == 2)
	assert(plan.point(-30, -4) in plan.sites.food_spot and plan.point(-17, -4) in plan.sites.food_spot)
	assert(plan._two_returns())
	for x: int in plan.sites.breaches:
		assert(Nav.path(plan.point(x, -4), plan.point(x, 4), Nav.Species.CAT, &"test").size() == 2)


func test_return_requires_a_reachable_crossing_on_both_sides() -> void:
	Seed.game_seed = 1234
	var plan := Layout.new()
	plan.generate()
	plan.sites.breaches = [-30]
	plan._make_links()
	assert(plan._two_returns()) # Une brèche et la planche.
	var complete := plan.links.duplicate()
	for cut: StringName in [plan.point(-30, 4), plan.point(-30, -4), &"lit", &"verger"]:
		plan.links = complete.filter(func(link: Layout.Link) -> bool:
			return link.a != cut and link.b != cut)
		assert(not plan._two_returns())
	plan.links = complete.filter(func(link: Layout.Link) -> bool: return link.id != &"planche")
	assert(not plan._two_returns())


func _draw_sites(plan: Layout, rng: RandomNumberGenerator) -> Dictionary:
	Seed.game_seed = rng.randi()
	plan.generate()
	# Les poiriers forment un ensemble, les étapes de Ronce un circuit ordonné.
	plan.sites.pear.sort()
	return plan.sites


func test_divergence_on_three_sets_of_50_pairs() -> bool:
	var plan := Layout.new()
	var ok := true
	for sample: int in [1234, 5678, 9012]:
		var rng := RandomNumberGenerator.new()
		rng.seed = sample
		var count := 0
		var combined := 0
		var changes := [0, 0, 0, 0]
		var keys := [&"breaches", &"food_spot", &"pear", &"ronce_spot"]
		for pair in 50:
			var first := _draw_sites(plan, rng)
			var second := _draw_sites(plan, rng)
			for i in keys.size():
				if first[keys[i]] != second[keys[i]]:
					changes[i] += 1
			if first.breaches != second.breaches or first.food_spot != second.food_spot:
				count += 1
				if first.pear != second.pear or first.ronce_spot != second.ronce_spot:
					combined += 1
		print("Série %d · %d/50 · avec poiriers ou circuit différents %d/50 · " % [sample, count, combined],
				"brèches, réserves, poiriers, Ronce ", changes)
		ok = ok and count >= 45 and combined >= 45 and changes.min() > 0
	return ok


func test_cat_has_two_returns_without_plank() -> bool:
	var plan := Layout.new()
	for number in 100:
		Seed.game_seed = number
		plan.generate()
		for x: int in plan.sites.breaches:
			var south := plan.point(x, 4)
			var north := plan.point(x, -4)
			var approach := Nav.path(&"verger", south, Nav.Species.CAT, &"test")
			var home := Nav.path(north, &"lit", Nav.Species.CAT, &"test")
			assert(not approach.is_empty() and not home.is_empty())
			assert(Nav.path(south, north, Nav.Species.CAT, &"test").size() == 2)
			for id in approach:
				assert(Nav.point_position(id).z > 0)
			for id in home:
				assert(Nav.point_position(id).z < 0)
	return true


func test_hedge_passages_match_species() -> bool:
	Seed.game_seed = 1234
	var plan := Layout.new()
	plan.generate()
	var open := 0
	for x: int in [-30, -24, -17, -10]:
		var a: StringName = plan.point(x, -4)
		var b: StringName = plan.point(x, 4)
		assert(Nav.path(a, b, Nav.Species.MOUSE, &"test").size() == 2)
		if Nav.path(a, b, Nav.Species.CAT, &"test").size() == 2:
			open += 1
			assert(x in plan.sites.breaches)
	return open == 2


func test_pantries_are_sorted_by_text_before_assigning_mice() -> void:
	for value in 20:
		Seed.game_seed = value
		var plan := Layout.new()
		plan.generate()
		var pantries: Array = plan.sites.food_spot
		for i in range(1, pantries.size()):
			assert(String(pantries[i - 1]) < String(pantries[i]), str(value, " ", pantries))
