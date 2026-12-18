extends RefCounted

enum Travel { MOVING, ARRIVED, BLOCKED }

const EYE := Vector3.UP * 0.045
const WORLD := 1
const GRAVITY := 18.0
const BLOCKED_COST := 1000.0

var points: Array[StringName] = []
var segment: Array[StringName] = []
var _body: CharacterBody3D
var _point: StringName
var _index := 0
var _end: Vector3
var _best := INF
var _blocked := 0.0
var _side := 0.0
var _attempts: Dictionary[Array, int] = {}


func _init(body: CharacterBody3D, origin: StringName) -> void:
	_body = body
	_point = origin


func path_to(marker: Marker3D) -> Array[StringName]:
	return Nav.path(_point, marker.get_meta(&"nav_point"), Nav.Species.MOUSE, _body.name)


func escape_to(hole: Marker3D) -> Array[StringName]:
	var path := path_to(hole)
	# Surprise en plein retour, elle peut rejoindre l'un ou l'autre bout du tronçon.
	if _index > 0 and _index < points.size():
		var other := Nav.path(points[_index], hole.get_meta(&"nav_point"),
			Nav.Species.MOUSE, _body.name)
		var distance := length(path, hole.global_position)
		if not other.is_empty() and length(other, hole.global_position) < distance:
			return other
	return path


func length(path: Array[StringName], end: Vector3) -> float:
	var distance := 0.0
	var last := _body.global_position
	for id in path:
		var pos := Nav.point_position(id)
		distance += last.distance_to(pos)
		last = pos
	return distance + last.distance_to(end)


func rejoin() -> void:
	# Nav n'expose pas la liste des points. Une liaison ouverte suffit, même sans repère.
	var graph := Nav._graph
	var nearest := INF
	_point = &""
	for edge in graph.masks:
		if (graph.masks[edge] & Nav.Species.MOUSE) == 0:
			continue
		if not graph.are_points_connected(edge.x, edge.y):
			continue
		for index: int in [edge.x, edge.y]:
			var id := Nav._names[index]
			var distance := _body.global_position.distance_squared_to(Nav.point_position(id))
			if distance < nearest:
				nearest = distance
				_point = id
	points.clear()
	segment.clear()
	_index = 0


func follow(path: Array[StringName], end: Vector3) -> void:
	_attempts.clear()
	_end = project(end)
	_start_path(path)


func _start_path(path: Array[StringName]) -> void:
	points = path
	_index = 0
	_reset_progress()


func _reset_progress() -> void:
	_blocked = 0.0
	_best = INF
	_side = 0.0


func _replan() -> bool:
	# Seul le trajet du dernier point Nav au repère est hors graphe.
	if _index >= points.size():
		return false
	var next := points[_index]
	var edge := [_point, next]
	_attempts[edge] = _attempts.get(edge, 0) + 1
	if _attempts[edge] >= 3:
		return false
	if _index == 0:
		_reset_progress()
		return true

	# Écarter brièvement l'obstacle du calcul sans écraser une frayeur existante.
	var cost := Nav.extra_cost(_body.name, _point, next)
	Nav.set_extra_cost(_body.name, _point, next, BLOCKED_COST)
	var detour := Nav.path(_point, points.back(), Nav.Species.MOUSE, _body.name)
	Nav.set_extra_cost(_body.name, _point, next, cost)
	if detour.is_empty() or detour == edge:
		return false
	_start_path(detour)
	return true


func advance(delta: float, speed: float) -> Travel:
	var target := _end if _index == points.size() else Nav.point_position(points[_index])
	var offset := target - _body.global_position
	var flat := Vector3(offset.x, 0, offset.z)
	if flat.length() < 0.012:
		if _index == points.size():
			# Un repère initialement hors de portée de la sonde ne doit pas relever la souris.
			_body.global_position = project(_body.global_position + flat)
			return Travel.ARRIVED
		_attempts.erase([_point, points[_index]])
		_point = points[_index]
		_index += 1
		if _index < points.size():
			segment = [_point, points[_index]]
		elif _end_inside_wall():
			return Travel.BLOCKED
		_reset_progress()
		return advance(delta, speed)

	if _stalled(flat.length(), delta):
		return Travel.MOVING if _replan() else Travel.BLOCKED
	var direction := _avoid(flat.normalized(), flat.length())
	_body.look_at(_body.global_position + direction)
	var step := direction * minf(speed * delta, flat.length())
	var ground := _ground(_body.global_position + step)
	if ground >= _body.global_position.y - 0.12:
		step.y = ground - _body.global_position.y
	# Dans le chemin creux, le nez de la capsule peut toucher le relief avant
	# son centre. Finir le pas sur la pente, sans franchir les murs.
	var hit := _body.move_and_collide(step, false, 0.0005)
	if hit and hit.get_normal().y > 0.65:
		_body.move_and_collide(hit.get_remainder().slide(hit.get_normal()), false, 0.0005)
	return Travel.MOVING


func _end_inside_wall() -> bool:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = _end + EYE
	query.collision_mask = WORLD
	return not _body.get_world_3d().direct_space_state.intersect_point(query, 1).is_empty()


func _stalled(distance: float, delta: float) -> bool:
	if distance < _best - 0.01:
		_best = distance
		_blocked = 0.0
	else:
		_blocked += delta
	return _blocked >= 1.0


func project(pos: Vector3) -> Vector3:
	var floor_y := _ground(pos)
	if is_finite(floor_y):
		pos.y = floor_y
	return pos


func falling(delta: float) -> bool:
	var floor_y := _ground(_body.global_position)
	var height := _body.global_position.y - floor_y
	if height > 0.001:
		_body.velocity.y -= GRAVITY * delta
		_body.global_position.y = maxf(floor_y, _body.global_position.y + _body.velocity.y * delta)
		if _body.global_position.y > floor_y:
			return true
	_body.velocity.y = 0.0
	return false


func _ground(pos: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.12,
		pos + Vector3.DOWN * 3.0, WORLD)
	var hit := _body.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return -INF
	return hit.position.y


func _avoid(forward: Vector3, distance: float) -> Vector3:
	var right := forward.cross(Vector3.UP)
	var origin := _body.global_position + EYE
	var tip := origin + forward * minf(0.18, distance)
	var left_hit := _obstacle(origin, tip - right * 0.045)
	var right_hit := _obstacle(origin, tip + right * 0.045)
	if not left_hit and not right_hit:
		_side = 0.0
		return forward
	if _side == 0.0:
		_side = 1.0 if left_hit else -1.0
	return (forward * 0.25 + right * _side).normalized()


func _obstacle(origin: Vector3, tip: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(origin, tip, WORLD)
	var hit := _body.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.normal.y < 0.7


# Un affût n'a de sens que sur la partie de la fuite qui reste à parcourir.
func passes(pos: Vector3, radius := 0.8) -> bool:
	var start := _body.global_position
	for i in range(_index, points.size() + 1):
		var end := _end if i == points.size() else Nav.point_position(points[i])
		if not start.is_equal_approx(end):
			var near := Geometry3D.get_closest_point_to_segment(pos, start, end)
			if pos.distance_to(near) < radius:
				return true
		start = end
	return false
