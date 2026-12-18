extends "res://progress/tests/fixture.gd"

const WORLD := preload("../World.tscn")
const Layout := preload("../layout.gd")
const Places := preload("../places.gd")
const Ground := preload("../terrain.gd")
const HOMES := {&"home_barn": &"straw", &"home_lucien": &"wool",
		&"home_loft": &"straw", &"home_shelter": &"earth"}


func _marker(group: StringName) -> Marker3D:
	var markers := get_tree().get_nodes_in_group(group)
	assert(markers.size() == 1 and markers[0] is Marker3D, str(Seed.game_seed, " · ", group))
	return markers[0] as Marker3D


func test_nest_crawl_litter_and_camera_cut() -> void:
	add_child(WORLD.instantiate())
	var spawn := _marker(&"nest_spawn").global_position
	var belly := _marker(&"nest_belly").global_position
	assert(is_equal_approx(spawn.distance_to(belly), 0.15))
	assert(_marker(&"nest_mother").global_position.distance_to(belly) < 0.15)
	var litter := get_tree().get_nodes_in_group(&"nest_kitten")
	assert(litter.size() == 4)
	var positions: Array[Vector3] = [spawn]
	for sibling: Marker3D in litter:
		for p in positions:
			assert(p.distance_to(sibling.position) >= 0.11)
		positions.append(sibling.position)
	var mouse := _marker(&"nest_mouse")
	assert(mouse.position.distance_to(belly) < 1.0)
	assert(Nav.point_position(mouse.get_meta(&"nav_point")) == mouse.position)
	var camera := _marker(&"nest_camera")
	assert(camera.position.y < 0.25 and camera.get_meta(&"near") <= 0.01)
	assert(-camera.basis.z.dot(camera.position.direction_to(belly)) > 0.94)
	var cut := camera.global_transform
	get_child(0).free()
	add_child(WORLD.instantiate())
	assert(_marker(&"nest_camera").global_transform == cut)


func test_four_sleep_spots_have_a_floor_and_three_materials_at_night() -> void:
	var world := WORLD.instantiate()
	add_child(world)
	Clock.advance(Clock.DAY_SECONDS + Clock.DUSK_SECONDS)
	await get_tree().physics_frame
	assert(Clock.phase == Clock.NIGHT)
	assert(get_tree().get_nodes_in_group(&"sleep_spot").size() == 4)
	for group: StringName in HOMES:
		var marker := _marker(group)
		assert(marker.is_in_group(&"sleep_spot") and marker.get_meta(&"sleep_material") == HOMES[group])
		var p := marker.global_position
		var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.07, p - Vector3.UP * 0.07, 1)
		var hit := marker.get_world_3d().direct_space_state.intersect_ray(ray)
		assert(not hit.is_empty() and hit.position.distance_to(p) < 0.01, str(group, hit))
		var id: StringName = marker.get_meta(&"nav_point")
		var path := Nav.path(&"verger", id, Layout.cat_mask(Life.PROFILES.young), &"young")
		assert(path.size() > 1 and path.back() == id, str(group))
	assert(_marker(&"home_shelter").position.z > 0)
	assert(_marker(&"home_loft").position.y > 2.0)


func test_door_and_waypoints_follow_raised_ground() -> void:
	# La cour actuelle est plane à y = 0. Un dénivelé révèle les poses figées.
	var original := Ground.heights
	Ground.heights = PackedFloat32Array()
	Ground.heights.resize(Ground.STRIDE * (Ground.HALF_Z * 2 + 1))
	Ground.heights.fill(0.13)
	var plan := Layout.new()
	plan.generate()
	var barn := preload("../Barn.tscn").instantiate()
	barn.position = Places.BARN
	add_child(barn)
	Ground.heights = original
	var door := get_tree().get_first_node_in_group(&"barn_door") as StaticBody3D
	var box: BoxShape3D = door.get_child(0).shape
	assert(is_equal_approx(door.global_position.y - box.size.y / 2, 0.13 + Places.OPENING))
	# Les traverses doivent laisser le même jour sous les battants que la collision.
	var bottom := INF
	for part in barn.get_children():
		if not part is MeshInstance3D:
			continue
		for vertex: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var p: Vector3 = part.global_transform * vertex
			if absf(p.x - Places.DOOR.x) < 1.4 and absf(p.z - Places.DOOR.z) < 0.2:
				bottom = minf(bottom, p.y)
	assert(is_equal_approx(bottom, 0.13 + Places.OPENING), str(bottom))
	for id: StringName in [&"seuil", &"entree", &"fenil", &"cour_haute"]:
		assert(is_equal_approx(Nav.point_position(id).y, 0.13), str(id))


func _route(from: StringName, to: StringName, mask: int) -> Array[StringName]:
	return Nav.path(from, to, mask, &"test_lieux")


func test_fox_is_confined_to_patrol_even_with_open_plank() -> void:
	var world := WORLD.instantiate()
	add_child(world)
	Nav.open_link(&"planche")
	var entry: StringName = _marker(&"fox_entry").get_meta(&"nav_point")
	var circuit: Array = world.layout.sites.fox
	for id: StringName in [&"lit", &"nid"]:
		assert(_route(entry, id, Layout.FOX).is_empty(), str(id))
	assert(_route(entry, circuit.back(), Layout.FOX) == circuit)
	for group: StringName in HOMES:
		var id: StringName = _marker(group).get_meta(&"nav_point")
		assert(_route(entry, id, Layout.FOX).is_empty(), str(group))
	for id: StringName in world.layout.points:
		if id not in circuit:
			assert(_route(entry, id, Layout.FOX).is_empty(), str(id))


func _access() -> void:
	for age: StringName in Life.AGES:
		var profile: Dictionary = Life.PROFILES[age]
		var mask := Layout.cat_mask(profile)
		var path := _route(&"seuil", &"entree", mask)
		assert(not path.is_empty() and (path.size() == 2) == profile.fits_barn_door)
		assert(not _route(&"lit", &"nid", mask).is_empty())
		if profile.fits_barn_door:
			assert(_route(&"nid", &"grenier", mask).is_empty())
			assert(_route(&"nid", &"abri", mask).is_empty())
		else:
			assert(&"fenil" in path and &"cour_haute" in path)
			assert(&"rampe" in _route(&"lit", &"grenier", mask))
			assert(not _route(&"abri", &"lit", mask).is_empty())
	assert(_route(&"seuil", &"nid", Layout.FOX).is_empty())
	assert(_route(&"seuil", &"entree", Nav.Species.MOUSE).size() == 2)
	assert(&"fenil" in _route(&"lit", &"nid", Layout.MOTHER))


func test_patrol_gap_homes_and_routes_repeat_on_twenty_seeds() -> void:
	var choices := {}
	var directions := {}
	for value in range(1234, 1254):
		Seed.game_seed = value
		var world := WORLD.instantiate()
		add_child(world)
		var plan: Layout = world.layout
		_access()
		var spawn := _marker(&"nest_spawn").global_position
		assert(is_equal_approx(spawn.distance_to(_marker(&"nest_belly").global_position), 0.15))
		var fox := get_tree().get_nodes_in_group(&"fox_patrol")
		assert(fox.size() == plan.sites.fox.size())
		assert(&"seuil" in plan.sites.fox)
		assert(fox.front() == _marker(&"fox_entry") and fox.back() == _marker(&"fox_exit"))
		assert(fox.front().position.z < -33.0 and fox.back().position.z < -33.0)
		directions[fox.front().position] = true
		for i in fox.size():
			assert(fox[i].get_meta(&"order") == i)
			assert(fox[i].get_meta(&"nav_point") == plan.sites.fox[i])
			if i:
				assert(_route(plan.sites.fox[i - 1], plan.sites.fox[i], Layout.FOX).size() == 2)
		_check_gap(plan)
		choices[plan.sites.tomcat] = true
		var replay := Layout.new()
		replay.generate()
		assert(plan.points == replay.points and plan.sites == replay.sites)
		world.free()
	assert(choices.size() > 1 and directions.size() == 2)


func _check_gap(plan: Layout) -> void:
	var gap := _marker(&"tomcat_gap")
	assert(gap.position.x == plan.sites.tomcat and gap.position.z == 0)
	assert(plan.sites.tomcat in plan.sites.breaches and gap.get_meta(&"phase") == Clock.DUSK)
	var south := plan.point(plan.sites.tomcat, 4)
	var north := plan.point(plan.sites.tomcat, -4)
	assert(gap.get_meta(&"nav_point") == north)
	assert(_route(south, north, Nav.Species.CAT).size() == 2)
	Nav.set_extra_cost(&"test_lieux", south, north, 1000)
	Nav.open_link(&"planche")
	var detour := _route(plan.point(2, 12), &"lit", Nav.Species.CAT)
	assert(plan.point(2, 4) in detour and plan.point(2, -4) in detour)
	assert(not (north in detour and south in detour))


func test_barn_light_tracks_sun_and_beds_go_dark_at_night() -> void:
	var world := WORLD.instantiate()
	add_child(world)
	var barn := world.get_node("Ferme/Grange")
	var light := world.get_node("Lumiere")
	light._light(0, 0, 0.0)
	assert(barn._shafts.visible)
	assert(barn._rays.get_shader_parameter("toward_sun") == light.sun.basis.z)
	for glow: OmniLight3D in barn._bounce:
		assert(glow.light_energy > 0.0)
	light._light(1, 1, 0.0)
	assert(not barn._shafts.visible)
	light.set_phase(Clock.NIGHT)
	for glow: OmniLight3D in barn._bounce:
		assert(is_zero_approx(glow.light_energy))


func test_sun_reaches_another_barn_and_tolerates_missing_shafts() -> void:
	var world := WORLD.instantiate()
	add_child(world)
	var other := preload("../Barn.tscn").instantiate()
	add_child(other)
	var light := world.get_node("Lumiere")
	light._light(1, 1, 0.0)
	assert(not other._shafts.visible)
	assert(other._rays.get_shader_parameter("toward_sun") == light.sun.basis.z)
	other._shafts.free()
	light._light(0, 0, 0.0)
	assert(world.get_node("Ferme/Grange")._shafts.visible)


func test_barn_batches_boards_and_tiles_by_material() -> void:
	var barn := preload("../Barn.tscn").instantiate()
	add_child(barn)
	var surfaces := {}
	var indices := 0
	for node in barn.get_children():
		if not node is MeshInstance3D or node == barn._shafts:
			continue
		for i in node.mesh.get_surface_count():
			var mat: Material = node.get_active_material(i)
			surfaces[mat] = surfaces.get(mat, 0) + 1
			indices += node.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()
	assert(indices > 30000 * 3 and surfaces.size() >= 10)
	assert(surfaces.values().max() == 1, str(surfaces.values().max(), " surfaces par teinte"))
