extends Node

enum Species { MOUSE = 1, CAT = 2, ALL = MOUSE | CAT }


class Graph extends AStar3D:
	var masks: Dictionary[Vector2i, int] = {}
	var costs: Dictionary[StringName, Dictionary] = {}
	var species: int
	var agent: StringName

	func _init() -> void:
		neighbor_filter_enabled = true

	# Une même liaison et une même frayeur dans les deux sens.
	static func edge(a: int, b: int) -> Vector2i:
		return Vector2i(mini(a, b), maxi(a, b))

	func _filter_neighbor(from_id: int, neighbor_id: int) -> bool:
		return (masks[edge(from_id, neighbor_id)] & species) == 0

	func penalty(agent_id: StringName, segment: Vector2i) -> float:
		if not costs.has(agent_id):
			return 0.0
		return costs[agent_id].get(segment, 0.0)

	func _compute_cost(from_id: int, to_id: int) -> float:
		var distance := get_point_position(from_id).distance_to(get_point_position(to_id))
		return distance + penalty(agent, edge(from_id, to_id))


var _graph := Graph.new()
var _names: Array[StringName] = []
var _ids: Dictionary[StringName, int] = {}
var _links: Dictionary[StringName, Vector2i] = {}


func clear() -> void:
	_graph = Graph.new()
	_names.clear()
	_ids.clear()
	_links.clear()


func add_point(id: StringName, pos: Vector3) -> void:
	if _ids.has(id):
		push_error("Point en double · %s" % id)
		return
	_ids[id] = _names.size()
	_names.append(id)
	_graph.add_point(_ids[id], pos)


func point_position(id: StringName) -> Vector3:
	return _graph.get_point_position(_ids[id])


func add_link(id: StringName, from: StringName, to: StringName,
		species: int = Species.ALL, is_open: bool = true) -> void:
	var segment := Graph.edge(_ids[from], _ids[to])
	if _links.has(id) or _graph.masks.has(segment) or from == to:
		push_error("Liaison invalide ou en double · %s" % id)
		return
	_links[id] = segment
	_graph.masks[segment] = species
	if is_open:
		_graph.connect_points(segment.x, segment.y)


func open_link(id: StringName) -> void:
	var segment := _links[id]
	if not _graph.are_points_connected(segment.x, segment.y):
		_graph.connect_points(segment.x, segment.y)
		Events.passage_opened.emit(id)


func set_extra_cost(agent_id: StringName, from: StringName, to: StringName, meters: float) -> void:
	var segment := Graph.edge(_ids[from], _ids[to])
	if meters > 0.0:
		_graph.costs.get_or_add(agent_id, {})[segment] = meters
	elif _graph.costs.has(agent_id):
		_graph.costs[agent_id].erase(segment)


func extra_cost(agent_id: StringName, from: StringName, to: StringName) -> float:
	return _graph.penalty(agent_id, Graph.edge(_ids[from], _ids[to]))


func path(from: StringName, to: StringName, species: int, agent_id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	if not _ids.has(from) or not _ids.has(to):
		return result
	# Recherche synchrone sur le fil principal. Chaque appel fixe ses propres filtres.
	_graph.species = species
	_graph.agent = agent_id
	for index in _graph.get_id_path(_ids[from], _ids[to]):
		result.append(_names[index])
	return result
