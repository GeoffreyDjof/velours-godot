extends Node

const WORLD := preload("res://world/World.tscn")
const Ground := preload("res://world/terrain.gd")
const Layout := preload("res://world/layout.gd")
const WALLS := [
	[Vector2(8, -15), Vector2(8, -10.98)],
	[Vector2(8, 12.98), Vector2(8, 18)],
	[Vector2(-38, 8), Vector2(-32, 8)],
]
var original_seed := Seed.game_seed


func _exit_tree() -> void:
	Seed.game_seed = original_seed
	Nav.clear()


func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _wall_index(a: Vector3, b: Vector3) -> int:
	for i in WALLS.size():
		var wall: Array = WALLS[i]
		if Geometry2D.segment_intersects_segment(_xz(a), _xz(b), wall[0], wall[1]) != null:
			return i
	return -1


func _check_jumps(world: Node3D, plan: Layout) -> void:
	var crossed := [false, false, false]
	for link in plan.links:
		var a := plan.points[link.a]
		var b := plan.points[link.b]
		var index := _wall_index(a, b)
		if index < 0:
			continue
		assert(_xz(a).distance_to(_xz(b)) <= 2.4)
		assert(Nav.path(link.a, link.b, Nav.Species.CAT, &"test").size() == 2)
		assert(Nav.path(link.a, link.b, Nav.Species.MOUSE, &"test").size() != 2)
		assert(Nav.path(link.a, link.b, Layout.MOTHER, &"test").size() != 2)
		assert(not Nav.path(&"verger", link.a, Nav.Species.CAT, &"test").is_empty())
		assert(not Nav.path(link.b, &"lit", Nav.Species.CAT, &"test").is_empty())
		var cat := _capsule(Nav.Species.CAT)
		assert(not _clear(world, a, b, cat))
		assert(_clear(world, a, b, cat, true))
		crossed[index] = true
	assert(not crossed.has(false))


func _capsule(species: int) -> CapsuleShape3D:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.12 if species == Nav.Species.CAT else 0.04
	shape.height = 0.34 if species == Nav.Species.CAT else 0.12
	if species == Layout.KITTEN:
		shape.radius = 0.05
	return shape


func _clear(world: Node3D, a: Vector3, b: Vector3, capsule: CapsuleShape3D, jump := false, loft := false) -> bool:
	var space := world.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 1
	query.exclude = [world.get_node("Terrain/Sol").get_rid()]
	query.shape = capsule
	# Au contact du plan incliné, le bas de la capsule effleure le bois.
	var lift := Vector3.UP * (capsule.height * 0.5 + (0.02 if loft else 0.0))
	query.transform = Transform3D(Basis.IDENTITY, a + lift)
	if not space.intersect_shape(query, 1).is_empty():
		return false
	var steps := 36 if jump else ceili(a.distance_to(b) * 4)
	for step in range(1, steps + 1):
		var t := float(step) / steps
		var p := a.lerp(b, t)
		var next := p + Vector3.UP * 4.0 * 1.1 * t * (1 - t) if jump else Ground.at(p.x, p.z)
		if loft:
			next = p
		next += lift
		query.motion = next - query.transform.origin
		if space.cast_motion(query)[0] < 1:
			return false
		query.transform.origin = next
	return true


# Chaque intervalle libre entre un muret et la haie doit contenir sa liaison.
func _check_gaps(world: Node3D, plan: Layout) -> void:
	for species: int in [Nav.Species.CAT, Nav.Species.MOUSE]:
		var capsule := _capsule(species)
		var passages := 0
		var start := INF
		for i in range(-27 * 25, 27 * 25 + 1):
			var z := i / 25.0
			if _clear(world, Ground.at(7, z), Ground.at(9, z), capsule):
				start = minf(start, z)
			elif start != INF:
				assert(_has_route(plan, species, start, z), "Trouée à z = %.2f – %.2f" % [start, z])
				passages += 1
				start = INF
		assert(passages == (2 if species == Nav.Species.CAT else 6))


func _has_route(plan: Layout, species: int, start: float, end: float) -> bool:
	for link in plan.links:
		var a := plan.points[link.a]
		var b := plan.points[link.b]
		if a.z != b.z or a.z < start or a.z >= end:
			continue
		if minf(a.x, b.x) < 8 and maxf(a.x, b.x) > 8:
			return Nav.path(link.a, link.b, species, &"test").size() == 2
	return false


func test_three_wall_jumps_and_free_gaps_match_routes() -> void:
	Seed.game_seed = 1234
	var world: Node3D = WORLD.instantiate()
	add_child(world)
	await get_tree().physics_frame
	_check_jumps(world, world.layout)
	_check_gaps(world, world.layout)


func test_direct_routes_clear_physical_obstacles() -> bool:
	var checked := 0
	for number in 20:
		Seed.game_seed = 1234 + number
		var world: Node3D = WORLD.instantiate()
		add_child(world)
		var board: Node3D = world.get_node("Planche")
		var pusher := Node3D.new()
		world.add_child(pusher)
		pusher.position = Vector3(2, 0, 0.3)
		board.interact(pusher)
		board._physics_process(0.6)
		await get_tree().physics_frame
		var plan: Layout = world.layout
		_check_patrol(world, plan)
		for species: int in [Nav.Species.CAT, Nav.Species.MOUSE, Layout.KITTEN]:
			var capsule := _capsule(species)
			for link in plan.links:
				if (link.species & species) == 0:
					continue
				var a := plan.points[link.a]
				var b := plan.points[link.b]
				assert(Nav.path(link.a, link.b, species, &"test").size() == 2)
				if _wall_index(a, b) >= 0:
					continue
				var jump := link.id == &"lucarne"
				if jump:
					assert(not _clear(world, a, b, capsule))
				var loft := link.a == &"palier" or link.b == &"palier" or link.b == &"rampe"
				if not _clear(world, a, b, capsule, jump, loft):
					print("Obstacle · ", Seed.game_seed, " · ", species, " · ", a, " → ", b)
					return false
				checked += 1
		world.free()
	print("Balayages · %d liaisons et gabarits sur 20 graines" % checked)
	return checked > 0


func test_offset_post_blocks_cat_only() -> void:
	Seed.game_seed = 1234
	var world: Node3D = WORLD.instantiate()
	add_child(world)
	var start := Ground.at(-30, -4)
	var finish := Ground.at(-24, -4)
	world.get_node("Bocage").solid(Vector3(-27, 0.2, -3.90), Vector3(0.06, 0.4, 0.04))
	await get_tree().physics_frame
	assert(_clear(world, start, finish, _capsule(Nav.Species.MOUSE)))
	assert(not _clear(world, start, finish, _capsule(Nav.Species.CAT)))


func _check_patrol(world: Node3D, plan: Layout) -> void:
	var fox := CapsuleShape3D.new()
	fox.radius = 0.16
	fox.height = 0.40
	for i in range(1, plan.sites.fox.size()):
		var a := plan.points[plan.sites.fox[i - 1]]
		var b := plan.points[plan.sites.fox[i]]
		assert(_clear(world, a, b, fox), str("Renard · ", Seed.game_seed, a, b))
