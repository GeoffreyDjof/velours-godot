extends "res://game/tests/pilot.gd"
## Traversées physiques de la grange dans Main.

const Places := preload("../places.gd")


func _fit_body(age: StringName, adult: CylinderShape3D) -> void:
	# Life donne la hauteur du pivot. Conserver les proportions du corps de Cat.
	var ratio: float = Life.PROFILES[age].camera_height / Life.PROFILES.adult.camera_height
	var shape := CylinderShape3D.new()
	shape.height = adult.height * ratio
	shape.radius = adult.radius * ratio
	shape.margin = adult.margin
	var body: CollisionShape3D = cat.get_node("Body")
	body.shape = shape
	body.position.y = shape.height / 2


func _place_on_floor(move: Vector3) -> void:
	var p := Places.DOOR - move / 2
	cat.rotation = Vector3.ZERO
	cat.position = Ground.at(p.x, p.z) + Vector3.UP * 0.02
	var floor_hit := cat.move_and_collide(Vector3.DOWN * 0.04)
	assert(floor_hit and floor_hit.get_collider() == world.get_node("Terrain/Sol"))


func test_low_door_both_directions_for_each_profile_and_fox() -> void:
	start()
	await ticks(3)
	var door := get_tree().get_first_node_in_group(&"barn_door") as StaticBody3D
	assert(door.get_meta(&"clearance") == Places.OPENING)
	var body: CollisionShape3D = cat.get_node("Body")
	var adult: CylinderShape3D = body.shape
	for move: Vector3 in [Vector3.FORWARD, Vector3.BACK]:
		for age: StringName in Life.AGES:
			_fit_body(age, adult)
			_place_on_floor(move)
			var hit := cat.move_and_collide(move)
			assert((hit == null) == Life.PROFILES[age].fits_barn_door, str(age, move))
			if hit:
				assert(hit.get_collider() == door)
		var fox := CylinderShape3D.new()
		fox.height = 0.40
		fox.radius = 0.16
		body.shape = fox
		body.position.y = fox.height / 2
		_place_on_floor(move)
		var blocked := cat.move_and_collide(move)
		assert(blocked and blocked.get_collider() == door)


func test_young_head_passes_but_shoulders_hit_the_door() -> void:
	start()
	await ticks(3)
	var shoulders: CollisionShape3D = cat.get_node("Body")
	_fit_body(&"young", shoulders.shape)
	var head := CollisionShape3D.new()
	head.shape = SphereShape3D.new()
	head.shape.radius = 0.07
	cat.add_child(head)
	var door := get_tree().get_first_node_in_group(&"barn_door") as StaticBody3D
	for move: Vector3 in [Vector3.FORWARD, Vector3.BACK]:
		head.position = move * 0.18 + Vector3.UP * 0.095
		_place_on_floor(move)
		var hit := cat.move_and_collide(move)
		assert(hit and hit.get_collider() == door and hit.get_local_shape() == shoulders)
		assert((head.global_position - door.global_position).dot(move) > 0.0)
		assert((shoulders.global_position - door.global_position).dot(move) < 0.0)


func test_ronce_follows_miso_into_the_barn_and_back() -> void:
	start(1234)
	var takeoff := Nav.point_position(&"cour_haute")
	ronce.position = takeoff + Vector3.LEFT * 2.5
	cat.position = ronce.position + Vector3.RIGHT * 0.65 + Vector3.UP * 0.01
	await ticks(252)
	assert(ronce.state == &"sit")
	assert(await walk(takeoff.x, takeoff.z))
	assert(ronce.state == &"follow")
	for landing: Vector3 in [Nav.point_position(&"fenil"), takeoff]:
		await jump_to(landing)
		assert(cat.position.distance_to(landing) < 0.25, str(cat.position))
		var peak := 0.0
		for i in 100:
			peak = maxf(peak, ronce.position.y)
			await ticks(1)
		assert(peak > 0.64, str(ronce.position))
		assert(ronce.state == &"follow" and not ronce.motion.airborne)
		assert(ronce.position.distance_to(landing) < 0.2, str(ronce.position))
		assert(ronce.route.preferred == world.layout.hatch_jump)
		assert(not ronce.shared_breach and not Legacy.life.has("ronce_breach_shared"))


func test_young_cat_can_get_home_and_back_through_the_hatch() -> void:
	start(1234)
	_fit_body(&"young", cat.get_node("Body").shape)
	cat.position = Nav.point_position(&"cour_haute") + Vector3.UP * 0.01
	await ticks(6)
	await jump_to(Nav.point_position(&"fenil"))
	assert(cat.position.x > Places.HATCH.x)
	assert(await _walk_to(&"entree"))
	assert(await _walk_to(&"approche"))
	assert(await _walk_to(&"palier"))
	assert(await _walk_to(&"grenier"))
	assert(cat.position.distance_to(Places.BED) < 0.16 and cat.is_on_floor())
	assert(await _walk_to(&"palier"))
	assert(await _walk_to(&"approche"))
	assert(await _walk_to(&"entree"))
	assert(await _walk_to(&"nid"))
	assert(await _walk_to(&"fenil"))
	await jump_to(Nav.point_position(&"cour_haute"))
	assert(cat.position.x < Places.HATCH.x)


func _walk_to(id: StringName) -> bool:
	var target := Nav.point_position(id)
	return await walk(target.x, target.z)
