extends RefCounted

const Layout := preload("res://world/layout.gd")
const Motion := preload("motion.gd")
const AGENT := &"ronce"
const JUNCTION_RADIUS := 0.9

var points: Array[StringName] = []
var passages: Array[Layout.Link] = []
var preferred: Layout.Link
var _junctions: Dictionary[StringName, int] = {}
var _layout: Layout
var _motion: Motion
var _from: StringName
var _rejected: Dictionary[StringName, bool] = {}
var _patrol := true
var _best := INF
var _blocked := 0


func _init(motion: Motion, layout: Layout) -> void:
	_motion = motion
	_layout = layout
	if not layout:
		return
	for link in layout.links:
		if link.id == &"planche" or is_wall(link) or _is_hedge_gap(link):
			passages.append(link)
	refresh_junctions()


func is_wall(link: Layout.Link) -> bool:
	return link.species == Nav.Species.CAT and link.id.begins_with("muret_")


func is_open_breach(link: Layout.Link) -> bool:
	return _is_hedge_gap(link) or (link.id == &"planche" and _path(link.a, link.b).size() == 2)


func _is_hedge_gap(link: Layout.Link) -> bool:
	# Comme dans Layout._two_returns, écarter les contournements de la haie.
	var a := _layout.points[link.a]
	var b := _layout.points[link.b]
	return a.z * b.z < 0.0 and a.x == b.x and int(a.x) in _layout.sites.breaches


func refresh_junctions() -> void:
	if not _layout:
		return
	_junctions.clear()
	for link in _layout.links:
		if (link.species & Nav.Species.CAT) == 0:
			continue
		if link.id == &"planche" and _path(link.a, link.b).size() != 2:
			continue
		for id: StringName in [link.a, link.b]:
			_junctions[id] = _junctions.get(id, 0) + 1


func nearest(pos: Vector3, visible_start := false) -> StringName:
	var closest: StringName
	var best := INF
	for id in _junctions:
		var point := _layout.points[id]
		var distance := pos.distance_squared_to(point)
		if distance >= best:
			continue
		if visible_start and (id in _rejected or not _motion.clear_line(point)):
			continue
		closest = id
		best = distance
	return closest


func junctions_entered(start: Vector3, finish: Vector3) -> int:
	var count := 0
	var a := start.slide(Vector3.UP)
	var b := finish.slide(Vector3.UP)
	if a.is_equal_approx(b):
		return 0
	for id in _junctions:
		if _junctions[id] < 3:
			continue
		var center := _layout.points[id].slide(Vector3.UP)
		# Une entrée par traversée, même si les deux extrémités sont dehors.
		if a.distance_to(center) < JUNCTION_RADIUS:
			continue
		var contact := Geometry3D.get_closest_point_to_segment(center, a, b)
		if contact.distance_to(center) < JUNCTION_RADIUS:
			count += 1
	return count


func _path(start: StringName, end: StringName) -> Array[StringName]:
	return Nav.path(start, end, Nav.Species.CAT, AGENT)


func _length(path: Array[StringName]) -> float:
	var distance := 0.0
	for i in range(1, path.size()):
		distance += Nav.point_position(path[i - 1]).distance_to(Nav.point_position(path[i]))
	return distance


func _uses_edge(path: Array[StringName], a: StringName, b: StringName) -> bool:
	for i in range(1, path.size()):
		if (path[i - 1] == a and path[i] == b) or (path[i - 1] == b and path[i] == a):
			return true
	return false


# Nav n'accepte que des coûts positifs. Tolérer huit mètres de détour pour
# repasser par la dernière brèche commune, sans changer le graphe des souris.
func path_to(start: StringName, end: StringName, blocked_next := &"") -> Array[StringName]:
	var direct := _path(start, end)
	if not preferred or direct.size() < 2:
		return direct
	for pair: Array in [[preferred.a, preferred.b], [preferred.b, preferred.a]]:
		var before := _path(start, pair[0])
		var after := _path(pair[1], end)
		if before.is_empty() or after.is_empty() or pair[1] in before or pair[0] in after:
			continue
		var via := before + after
		# La jonction entre les deux chemins échappe au surcoût de Nav.
		if blocked_next and _uses_edge(via, start, blocked_next):
			continue
		if _length(via) <= _length(direct) + 8.0:
			return via
	return direct


func clear() -> void:
	points.clear()
	_rejected.clear()
	_from = &""
	_reset()


func _reset() -> void:
	_best = INF
	_blocked = 0


func go_to(id: StringName, patrol := true) -> void:
	clear()
	_patrol = patrol
	_join(id)


func _join(id: StringName) -> void:
	_from = &""
	var start := nearest(_motion.body.global_position, true)
	if start:
		points = path_to(start, id) if _patrol else _path(start, id)
	else:
		# Hors de vue du graphe, avancer par évitement local avant le prochain essai.
		points.assign([id])


func _replan() -> void:
	var next := points[0]
	var goal: StringName = points.back()
	if _from and _from != next:
		var old := Nav.extra_cost(AGENT, _from, next)
		Nav.set_extra_cost(AGENT, _from, next, 1000.0)
		points = path_to(_from, goal, next) if _patrol else _path(_from, goal)
		Nav.set_extra_cost(AGENT, _from, next, old)
	else:
		_rejected[next] = true
		_join(goal)
	_reset()


func _jump_link(next: StringName) -> bool:
	for link in passages:
		if is_wall(link) and _from in [link.a, link.b] and next in [link.a, link.b]:
			return _from != next
	return false


# Retourne la durée du bond si l'étape est une liaison de muret.
func steer(pace: float) -> float:
	while not points.is_empty():
		var target := Nav.point_position(points[0])
		var distance := _motion.body.global_position.distance_to(target)
		if distance < 0.10:
			_from = points.pop_front()
			_reset()
			continue
		if distance < _best - 0.02:
			_best = distance
			_blocked = 0
		else:
			_blocked += 1
			if _blocked >= 10:
				_replan()
				return 0.0
		if _jump_link(points[0]):
			return _motion.jump(target, 1.15)
		_motion.approach(target, pace)
		break
	return 0.0


func crossing(start: Vector3, finish: Vector3) -> Layout.Link:
	for link in passages:
		var a := _layout.points[link.a]
		var b := _layout.points[link.b]
		var middle := (a + b) * 0.5
		var axis := (b - a).slide(Vector3.UP).normalized()
		var side := (start - middle).dot(axis)
		var other := (finish - middle).dot(axis)
		if (side < 0.0) == (other < 0.0):
			continue
		var contact := start.lerp(finish, side / (side - other))
		if (contact - middle).slide(Vector3.UP).length() < 0.8:
			return link
	return null
