extends RefCounted

const Mouse := preload("res://fauna/mouse.gd")
const PERCEPTION := 0.1 # Les souris décident toutes les six étapes de 1/60 s.

var trees: Dictionary[Node, bool] = {}
var approached: Dictionary[Mouse, bool] = {}
var pounces := 0
var _blocked: Dictionary[Mouse, bool] = {}
var _near: Dictionary[Mouse, float] = {}
var _previous: Dictionary[Mouse, float] = {}


func reached(grip: Node3D) -> bool:
	if not grip or not grip.is_in_group(&"climb_grip"):
		return false
	var tree := grip.get_parent()
	while tree and not tree.is_in_group(&"pear_tree"):
		tree = tree.get_parent()
	if not tree:
		return false
	trees[tree] = true
	return trees.size() >= 2


func observe(cat: Node3D, delta: float) -> bool:
	if not cat or not cat.get(&"is_stalking"):
		_blocked.clear()
		_near.clear()
		_previous.clear()
		return false
	for prey in cat.get_tree().get_nodes_in_group(&"prey"):
		if prey is Mouse and not approached.has(prey):
			_approach(cat.global_position, prey, delta)
	return approached.size() >= 2


func _approach(pos: Vector3, mouse: Mouse, delta: float) -> void:
	var distance := pos.distance_squared_to(mouse.global_position)
	var previous: float = _previous.get(mouse, distance)
	_previous[mouse] = distance
	# Sortir du champ de perception, ou relâcher la traque, finit la tentative.
	if distance > 16.0:
		_blocked.erase(mouse)
		_near.erase(mouse)
		return
	if mouse.state not in [Mouse.State.EAT, Mouse.State.RETURN]:
		_blocked[mouse] = true
	if _blocked.has(mouse) or distance >= 4.0:
		_near.erase(mouse)
		return
	if not _near.has(mouse):
		# La souris peut elle-même se rapprocher d'un chat immobile.
		if previous > distance:
			_near[mouse] = 0.0
		return
	_near[mouse] += delta
	if _near[mouse] + 1e-7 >= PERCEPTION:
		approached[mouse] = true


# Comme Fauna, viser la souris la plus proche. Un papillon suffit aussi au gain.
func land(pos: Vector3, cat: Node, caught: Node) -> Mouse:
	var nearest := 1.0
	var target: Mouse
	var close := false
	for prey: Node3D in cat.get_tree().get_nodes_in_group(&"prey"):
		var distance := pos.distance_squared_to(prey.global_position)
		if distance >= 1.0:
			continue
		if prey == cat.get(&"carried"):
			if prey != caught:
				continue
		elif not prey.can_be_caught():
			continue
		close = true
		if prey is Mouse and distance < nearest:
			nearest = distance
			target = prey
	if close:
		pounces += 1
	return target
