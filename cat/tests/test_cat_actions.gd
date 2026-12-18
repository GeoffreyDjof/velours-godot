extends "res://cat/tests/cat_fixture.gd"


class Grass extends Area3D:
	var disturbed := false

	func disturb(_pos: Vector3, strength: float) -> void:
		disturbed = strength > 0.0


func test_noise_radii() -> void:
	await _start()
	await _hold(&"meow", 2)
	assert(noises[&"meow"] == 15.0)
	_press(&"move_forward")
	await _ticks(5)
	assert(noises[&"step"] == 0.0)
	await _hold(&"run", 5)
	assert(noises[&"run"] == 7.0)
	_press(&"stalk")
	await _ticks(5)
	assert(noises[&"stalk_step"] == 1.6)
	Events.skill_learned.emit(&"stalk")
	await _ticks(25)
	assert(noises[&"stalk_step"] == 0.8)
	await _jump()
	assert(noises[&"land"] == 3.0)


func test_grass_step() -> void:
	var grass := Grass.new()
	grass.add_to_group(&"tall_grass")
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	grass.add_child(collider)
	grass.position = cat.position
	add_child(grass)
	await _start()
	await _hold(&"move_forward", 5)
	assert(grass.disturbed and noises[&"step"] == 0.5)


func _pounce() -> void:
	mouse.position = Vector3(0.55, 0, 6.45)
	await _start()
	_press(&"stalk")
	await _hold(&"jump", 27)
	await _ticks(2)
	Input.action_release("stalk")
	for i in 60:
		await _ticks(1)
		if cat.carried:
			return
	assert(false, "La proie n'a pas été prise")


func test_carry_and_release_before_interaction() -> void:
	await _pounce()
	var start := mouse.global_position
	await _hold(&"move_forward", 30)
	assert(caught == mouse and mouse.caught_by == cat)
	assert(start.distance_to(mouse.global_position) > 0.8)
	assert(cat.carry_anchor().global_position.distance_to(mouse.global_position) < 0.1)
	toy.position = cat.position + Vector3.RIGHT * 0.3
	await _hold(&"interact", 2)
	assert(released == mouse and not cat.carried and mouse.can_be_caught())
	assert(toy.touches == 0)
	await _ticks(1)
	await _hold(&"interact", 2)
	assert(toy.touches == 1)


func test_escape_at_first_sprint() -> void:
	await _pounce()
	await _ticks(5)
	_press(&"run")
	assert(cat.carried == mouse)
	await _hold(&"move_forward", 1)
	assert(not cat.carried and released == mouse)


func test_escape_at_45_seconds() -> void:
	await _pounce()
	await _ticks(2699)
	assert(cat.carried == mouse and not released)
	await _ticks(1)
	assert(not cat.carried and released == mouse)


func test_butterfly_at_paws_for_one_second() -> void:
	mouse.add_to_group(&"butterfly")
	await _pounce()
	await _ticks(59)
	assert(mouse.get_parent() == cat.get_node("PawHold"))
	await _ticks(1)
	assert(not cat.carried and released == mouse)


func test_pounce_needs_contact_and_does_not_home() -> void:
	mouse.position = Vector3(0.4, 0, 6.5)
	await _start()
	_press(&"stalk")
	await _hold(&"jump", 27)
	await _ticks(3)
	mouse.position.x = -1.0
	await _ticks(50)
	assert(not caught and not cat.carried and cat.position.x > 0.35)


func test_closest_interaction_in_range() -> void:
	var other := TOY.new()
	other.add_to_group(&"interactable")
	other.position = cat.position + Vector3.LEFT * 0.3
	add_child(other)
	await _start()
	await _hold(&"interact", 2)
	assert(other.touches == 1 and toy.touches == 0)
	await _hold(&"move_forward", 45)
	await _hold(&"interact", 2)
	assert(other.touches == 1 and toy.touches == 0)


func test_pounce_outside_cone_or_range() -> void:
	await _start()
	_press(&"stalk")
	mouse.position = cat.position + Vector3(0.85, 0, -2.0)
	await _jump()
	assert(not caught and absf(cat.position.x) < 0.01)
	mouse.position = cat.position + Vector3(0.55, 0, -2.5)
	await _jump()
	assert(not caught and absf(cat.position.x) < 0.01)


func test_hidden_prey_does_not_redirect_jump() -> void:
	await _start(Vector3(3.2, 0.002, 3.2))
	mouse.position = Vector3(3.65, 0, 1.0)
	_press(&"stalk")
	await _jump()
	assert(absf(cat.position.x - 3.2) < 0.01 and not caught)


func test_stalk_lowers_head_from_standstill() -> void:
	await _start()
	var height := cat.mouth.position.y
	var start := cat.position
	_press(&"stalk")
	await _ticks(20)
	assert(cat.mouth.position.y < height * 0.85)
	assert(cat.position.distance_to(start) < 0.01)


func test_pounce_land_after_catch_and_normal_jump() -> void:
	await _pounce()
	await _ticks(5)
	assert(caught == mouse and cat.is_on_floor())
	assert(landings == [&"land", &"pounce_land"] and noises[&"pounce_land"] == 1.0)
	landings.clear()
	await _jump()
	assert(landings == [&"land"])


func test_pounce_land_after_miss() -> void:
	await _start()
	_press(&"stalk")
	await _jump(1)
	assert(not caught and landings == [&"land", &"pounce_land"])
	assert(noises[&"pounce_land"] == 1.0)


func test_pounce_land_already_carrying() -> void:
	await _pounce()
	await _ticks(5)
	landings.clear()
	_press(&"stalk")
	await _jump()
	assert(cat.carried == mouse and landings == [&"land", &"pounce_land"])
	assert(noises[&"pounce_land"] == 1.0)


func test_carry_anchor_follows_jaw() -> void:
	await _pounce()
	var anchor := cat.carry_anchor() as Marker3D
	assert(anchor and mouse.get_parent() == anchor)
	# Le haut du dos de la doublure touche la gueule sans recouvrir les yeux.
	var body := mouse.get_node("Shape") as CollisionShape3D
	var top := body.global_position.y + (body.shape as SphereShape3D).radius
	assert(top >= anchor.global_position.y and top <= anchor.global_position.y + 0.03)
	var rig := cat.visual.find_child("Skeleton3D", true, false) as Skeleton3D
	var jaw := rig.find_bone("Jaw")
	assert(jaw >= 0)
	var start := anchor.position
	var errors: Array[float] = []
	rig.skeleton_updated.connect(func() -> void:
		var pose := rig.global_transform * rig.get_bone_global_pose(jaw)
		var tip := pose.origin + pose.basis.y.normalized() * 0.05
		errors.append(anchor.global_position.distance_to(tip))
	)
	_press(&"meow")
	await _ticks(25)
	assert(errors.size() >= 25 and errors.max() < 0.001)
	assert(anchor.position.distance_to(start) > 0.01)


func test_capture_ascending() -> void:
	await _start()
	_press(&"stalk")
	await _hold(&"jump", 27)
	await _ticks(5)
	mouse.position = cat.paws.global_position
	await _ticks(2)
	assert(cat.velocity.y > 0.0 and caught == mouse and cat.carried == mouse)


func test_short_jump_ignores_distant_prey() -> void:
	await _start()
	mouse.position = cat.position + Vector3(0.45, 0, -2.0)
	_press(&"stalk")
	await _jump(1)
	assert(not caught and absf(cat.position.x) < 0.01 and absf(cat.position.z - 7.5) < 0.05)


func test_short_jump_ignores_high_prey() -> void:
	await _start()
	mouse.position = cat.position + Vector3(0.25, 0.70, -1.0)
	_press(&"stalk")
	await _jump(1)
	assert(absf(cat.position.x) < 0.01)


func test_near_prey_cannot_extend_minimum_charge() -> void:
	await _start()
	var start := cat.position
	mouse.position = start + Vector3(0.2, 0, -1.25)
	_press(&"stalk")
	await _jump(1)
	assert(start.distance_to(cat.position) < 1.05)
	assert(absf(cat.position.x - start.x) < 0.01 and not caught and not cat.carried)


func test_minimum_charge_catches_prey_in_reach_at_paws() -> void:
	await _start()
	mouse.position = cat.position + Vector3(0.3, 0, -0.95)
	_press(&"stalk")
	await _jump(1)
	assert(caught == mouse and cat.carried == mouse)


func test_butterfly_shows_wing_profile_beside_cat_in_default_view() -> void:
	mouse.add_to_group(&"butterfly")
	await _start()
	mouse.position = cat.paws.global_position
	await _hold(&"interact", 3)
	assert(cat.carried == mouse)
	var camera := get_viewport().get_camera_3d()
	var hold := cat.carry_anchor()
	var offset := camera.unproject_position(hold.global_position).x - camera.unproject_position(cat.position).x
	# Au moins 32 px de décalage en 1080p. Le monarque replie ses ailes dans le plan YZ.
	assert(absf(offset) > get_viewport().get_visible_rect().size.y * 0.03)
	assert(absf(hold.global_basis.x.dot(camera.global_basis.z)) > 0.9)
