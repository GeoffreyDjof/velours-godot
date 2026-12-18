extends RefCounted
## Coordonnées en mètres partagées entre le décor, les points de Nav et les poses.

const Ground := preload("terrain.gd")
const BARN := Vector3(-4, 0, -18)
const DOOR := BARN + Vector3(0, 0, 4.4)
const OPENING := 0.19
const HATCH := BARN + Vector3(-3.9, 0, 0.6)
const NEST := BARN + Vector3(-1.6, 0, -2.85)
const FOOT := BARN + Vector3(1.98, 0, 3.6)
const STEP := Vector3(0, 0.56, -1.32)
const LOFT := FOOT + STEP * 4
const RAMP_START := FOOT + Vector3.RIGHT * 1.25
const RAMP_END := RAMP_START + Vector3(0, LOFT.y, STEP.z * 3.5)
const BED := BARN + Vector3(1.42, LOFT.y, -3.32)
const SHELTER := Vector2(-13.6, 15.6)


static func shelter() -> Vector3:
	return Ground.at(SHELTER.x, SHELTER.y)


static func _marker(parent: Node3D, group: StringName, p: Vector3, id := &"") -> Marker3D:
	var marker := Marker3D.new()
	marker.name = group
	marker.position = p
	marker.add_to_group(group)
	if id:
		marker.set_meta(&"nav_point", id)
	parent.add_child(marker, true)
	return marker


static func _home(world: Node3D, group: StringName, p: Vector3, id: StringName, fabric: StringName) -> void:
	var bed := _marker(world, group, p, id)
	bed.add_to_group(&"sleep_spot")
	bed.set_meta(&"sleep_material", fabric)


static func mark(world: Node3D, points: Dictionary, sites: Dictionary) -> void:
	_home(world, &"home_barn", NEST, &"nid", &"straw")
	_home(world, &"home_lucien", points.lit + Vector3(-0.49, 0.54, -0.65), &"lit", &"wool")
	_home(world, &"home_loft", BED, &"grenier", &"straw")
	_home(world, &"home_shelter", shelter(), &"abri", &"earth")
	_nursery(world)
	_marker(world, &"nest_mouse", points.souris_nid, &"souris_nid")
	var gap := _marker(world, &"tomcat_gap", Ground.at(sites.tomcat, 0), sites.ambush)
	gap.set_meta(&"phase", Clock.DUSK)
	for i in sites.fox.size():
		var id: StringName = sites.fox[i]
		var marker := _marker(world, &"fox_patrol", points[id], id)
		marker.set_meta(&"order", i)
		if i == 0:
			marker.add_to_group(&"fox_entry")
		elif i == sites.fox.size() - 1:
			marker.add_to_group(&"fox_exit")


static func _nursery(world: Node3D) -> void:
	var belly := NEST + Vector3.FORWARD * 0.07
	_marker(world, &"nest_mother", belly + Vector3.FORWARD * 0.11).rotation.y = PI / 2
	_marker(world, &"nest_belly", belly)
	_marker(world, &"nest_spawn", belly + Vector3.BACK * 0.15)
	for x: float in [-0.12, 0.12, -0.24, 0.24]:
		_marker(world, &"nest_kitten", belly + Vector3(x, 0, 0.09))
	var camera := _marker(world, &"nest_camera", NEST + Vector3(-0.25, 0.225, 0.47))
	camera.look_at_from_position(camera.position, NEST + Vector3.UP * 0.06)
	camera.set_meta(&"fov", 43.0)
	camera.set_meta(&"near", 0.01)
