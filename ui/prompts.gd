extends CenterContainer

const Cat := preload("res://cat/cat.gd")
const Mouse := preload("res://fauna/mouse.gd")
const Plank := preload("res://world/plank.gd")
const SUCCESSES := 3
const CHOICE_PERIOD := 0.1
const EXIT_MARGIN := 0.5

var _cat: Cat
var _help: Label
var _remind := false
var _counts: Dictionary = {}
var _pending: Dictionary[StringName, bool] = {}
var _seen_mouse := false
var _stalk_time := 0.0
var _until_choice := 0.0
var _jump_target: Node3D
var _current: Label


func _ready() -> void:
	_cat = get_tree().get_first_node_in_group(&"player_cat") as Cat
	if not _cat:
		set_physics_process(false)
		return
	_cat.action_started.connect(_begin)
	_cat.action_succeeded.connect(_record)
	_counts = Legacy.life.get("prompts", {}).duplicate()
	_help = get_node_or_null("../../HUD/Help")
	if _help:
		_help.visibility_changed.connect(_toggle_help)


func _toggle_help() -> void:
	# La présentation automatique des 20 premières secondes ne réactive pas les rappels.
	_remind = _help.visible


func _shown(action: StringName) -> bool:
	if not _current or not _current.is_visible_in_tree():
		return false
	return _current.name == action or (action == &"jump" and _current == $jump_long)


func _begin(action: StringName) -> void:
	# À la réception ou à l'ouverture du passage, l'invite a déjà disparu.
	_pending[action] = _shown(action)


func _record(action: StringName) -> void:
	if _pending.get(action, _shown(action)):
		_counts[action] = mini(SUCCESSES, _counts.get(action, 0) + 1)
	_pending.erase(action)
	if action == &"sleep" or Legacy.multi_age:
		Legacy.life["prompts"] = _counts.duplicate()


func _available(action: StringName) -> bool:
	return _remind or _counts.get(action, 0) < SUCCESSES


func _physics_process(delta: float) -> void:
	if _shown(&"stalk"):
		_stalk_time += delta
		if _stalk_time >= 1.0:
			_seen_mouse = true
	else:
		_stalk_time = 0.0
	_until_choice -= delta
	if _until_choice <= 0.00001:
		_until_choice = CHOICE_PERIOD
		_display(_choose() if is_instance_valid(_cat) else null)
	# La charge peut devenir suffisante entre deux recherches de cible.
	if _shown(&"jump") and not _needs_charge():
		_display(null)


func _needs_charge() -> bool:
	return is_instance_valid(_cat) and is_instance_valid(_jump_target) \
			and _cat.is_on_floor() and not _cat.jump_ready(_jump_target)


func _display(next: Label) -> void:
	if next == _current:
		return
	if _current:
		_current.hide()
	_current = next
	if _current:
		_current.show()


func _choose() -> Label:
	if _cat.is_busy():
		return null
	var free := not is_instance_valid(_cat.carried)
	var prey := _cat.prey_at_paws() if free else null
	var target := _cat.nearest_interaction() if free and not prey else null
	if prey and _available(&"catch"):
		return $catch
	if target is Plank and _available(&"push") and _can_push(target):
		return $push
	if _available(&"jump"):
		_jump_target = _cat.jump_target()
		if _jump_target:
			if _cat.jump_ready(_jump_target):
				return null
			return $jump if _cat.jump_ready(_jump_target, true) else $jump_long
	if _available(&"meow") and _near(&"cat_bed", 3.0):
		return $meow
	if Life.age in [&"kitten", &"adult"] and free and not prey and not target \
			and _available(&"sleep") and _cat.can_sleep():
		return $sleep
	if free and not _cat.is_stalking and _cat.is_on_floor() and _suggest_stalk():
		return $stalk
	if _available(&"meow") and _near(&"ronce", 8.0):
		return $meow
	return null


func _near(group: StringName, meters: float) -> bool:
	var neighbor := get_tree().get_first_node_in_group(group) as Node3D
	if _current == $meow:
		meters += EXIT_MARGIN
	return neighbor and _cat.global_position.distance_squared_to(neighbor.global_position) < meters * meters


func _can_push(plank: Plank) -> bool:
	var toward := (plank.global_position - _cat.global_position).slide(Vector3.UP)
	return -_cat.global_basis.z.dot(toward.normalized()) >= 0.5 and plank.can_push(_cat)


func _suggest_stalk() -> bool:
	if not _available(&"stalk") or (_seen_mouse and _current != $stalk and not _remind):
		return false
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return false
	var meters := 6.0 + (EXIT_MARGIN if _current == $stalk else 0.0)
	for prey: Node3D in get_tree().get_nodes_in_group(&"prey"):
		if not prey is Mouse or not prey.can_be_caught() or not prey.is_visible_in_tree():
			continue
		if _cat.global_position.distance_squared_to(prey.global_position) >= meters * meters:
			continue
		var point := prey.global_position + Vector3.UP * 0.04
		if not camera.is_position_in_frustum(point):
			continue
		var ray := PhysicsRayQueryParameters3D.create(camera.global_position, point, _cat.collision_mask)
		if _cat.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return true
	return false
