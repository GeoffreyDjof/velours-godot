extends RefCounted

# Dimensions intérieures de la grange, mesurées depuis la porte du pignon.
const BARN_WIDTH := 7.8
const BARN_DEPTH := 8.8
const BARN_HEIGHT := 5.72
const HOME_RADIUS := 1.5

var nest := Vector3.INF
var mother := Vector3.INF
var door := Vector3.INF
var straw := Vector3.INF
var gap := Vector3.INF
var pantry: Marker3D
var ambush: StringName
var ridge := Vector3.INF
var outside := Vector3.BACK
var circuit: Array[Vector3] = []
var homes: Array[Vector3] = []
var yard: Array[Vector3] = []
var beds: Array[Vector3] = []
var threshold := Vector3.INF
var door_radius := 0.65
var _patrol: Array[Marker3D] = []
var _beds: Array[Marker3D] = []
var _gaps: Array[Marker3D] = []


func _init(tree: SceneTree) -> void:
	for marker: Marker3D in tree.root.find_children("*", "Marker3D", true, false):
		_read(marker, marker.name)
		for group: StringName in marker.get_groups():
			_read(marker, group)
	if not _gaps.is_empty():
		var opening := _gaps[Seed.rng_for(&"family", &"gap").randi_range(0, _gaps.size() - 1)]
		gap = opening.global_position
		ambush = opening.get_meta(&"nav_point", &"")
	_patrol.sort_custom(_order)
	_beds.sort_custom(_order)
	# De jour, ne patrouiller qu'entre les deux points de lisière. Les autres
	# points du circuit servent aux trajets Nav vers le seuil, à la tombée du jour.
	var edge := false
	for marker in _patrol:
		if marker.is_in_group(&"fox_entry") or marker.is_in_group(&"fox_exit"):
			edge = true
			break
	for marker in _patrol:
		if marker.get_meta(&"nav_point", &"") == &"seuil":
			threshold = marker.global_position
		elif not edge or marker.is_in_group(&"fox_entry") or marker.is_in_group(&"fox_exit"):
			circuit.append(marker.global_position)
	for marker in _beds:
		beds.append(marker.global_position)
	if nest.is_finite():
		_barn(tree)


func _order(a: Marker3D, b: Marker3D) -> bool:
	return a.get_meta(&"order", 0) < b.get_meta(&"order", 0)


func _read(marker: Marker3D, key: StringName) -> void:
	var pos := marker.global_position
	match key:
		&"nest", &"nest_spawn": nest = pos
		&"nest_mother": mother = pos
		&"nest_kitten":
			if marker not in _beds:
				_beds.append(marker)
		&"barn_door": door = pos
		&"straw", &"nest_mouse":
			straw = pos
			if marker.has_meta(&"nav_point"):
				pantry = marker
		&"ridge", &"ridge_view": ridge = pos
		&"tomcat_gap":
			if marker not in _gaps:
				_gaps.append(marker)
		_:
			if key.begins_with("fox_") and marker not in _patrol:
				_patrol.append(marker)
			if key.begins_with("home_") and pos not in homes:
				homes.append(pos)
				if key == &"home_barn" and not nest.is_finite():
					nest = pos


func _barn(tree: SceneTree) -> void:
	if not mother.is_finite():
		mother = nest + Vector3.FORWARD * 0.34
	var gate := tree.get_first_node_in_group(&"barn_door") as Node3D
	if gate:
		door = gate.global_position
		door.y = nest.y
		var shape := gate.find_child("*", true, false) as CollisionShape3D
		if shape and shape.shape is BoxShape3D:
			door_radius = shape.shape.size.x * 0.5
	if not door.is_finite():
		door = nest + outside * 3.0
	if Nav._links.has(&"porte_basse"):
		var edge: Vector2i = Nav._links[&"porte_basse"]
		var a := Nav._graph.get_point_position(edge.x)
		var b := Nav._graph.get_point_position(edge.y)
		var offset := a - b if b.distance_to(nest) < a.distance_to(nest) else b - a
		outside = (offset * Vector3(1, 0, 1)).normalized()
		if not gate:
			door = a.lerp(b, 0.5)
	else:
		var offset := (door - nest) * Vector3(1, 0, 1)
		if not offset.is_zero_approx():
			outside = offset.normalized()
	if not threshold.is_finite():
		threshold = door + outside * 0.55
	if not straw.is_finite():
		straw = nest + outside * 0.8
	_route(tree)


func _route(tree: SceneTree) -> void:
	yard.append(door + outside * 2.0)
	var approach := Nav.point_position(ambush) if Nav._ids.has(ambush) else Vector3.INF
	for spot: Marker3D in tree.get_nodes_in_group(&"food_spot"):
		var pos := spot.global_position
		if pos != approach and pos.distance_to(door) < 15.0 and (pos - door).dot(outside) > 0.0:
			yard.append(pos)
	if approach.is_finite():
		# À côté de l'axe du passage, hors du cône de vue de la souris au retour.
		yard.append(approach + Vector3(3.0, 0, -1.25))
	yard.append(straw)
	if not ridge.is_finite() and Nav._ids.has(&"pre_42"):
		ridge = Nav.point_position(&"pre_42")


func plank() -> Vector3:
	if Nav._links.has(&"planche"):
		var edge: Vector2i = Nav._links[&"planche"]
		if Nav._graph.are_points_connected(edge.x, edge.y):
			return Nav._graph.get_point_position(edge.x).lerp(Nav._graph.get_point_position(edge.y), 0.5)
	return Vector3.INF


func inside(pos: Vector3) -> bool:
	var offset := pos - door
	var depth := -offset.dot(outside)
	var across := offset.dot(outside.cross(Vector3.UP))
	return depth > 0.0 and depth <= BARN_DEPTH and absf(across) <= BARN_WIDTH * 0.5 \
			and offset.y >= -0.1 and offset.y <= BARN_HEIGHT


func sheltered(pos: Vector3) -> bool:
	if inside(pos):
		return true
	for home in homes:
		if pos.distance_squared_to(home) <= HOME_RADIUS * HOME_RADIUS:
			return true
	return false
