extends Node3D

# Les modèles des animaux regardent vers +Z. Les poses restent à l'échelle du modèle.
const RATES := {&"walk": 2.0, &"run": 6.0, &"carry_mouse": 0.99, &"trot": 3.22, &"flee": 8.12}
static var layout_script: Script = preload("res://world/layout.gd")
const FLAT := Vector3(1, 0, 1)
const JUMP_SECONDS := 0.70
var player: AnimationPlayer
var species: int = Nav.Species.CAT
var height := 0.34
var blocked := false
var _target := Vector3.INF
var _path: Array[StringName] = []
var _from: StringName
var _jump := 0.0
var _launch: Vector3
var _landing: Vector3


func dress(scene: PackedScene, size := 1.0) -> void:
	var model: Node3D = scene.instantiate()
	add_child(model)
	model.scale *= size
	player = model.get_node("AnimationPlayer")
	pose(&"idle")


func pose(clip: StringName, rate := 1.0) -> void:
	if player.current_animation != clip:
		var carry := clip == &"carry_mouse" or player.current_animation == &"carry_mouse"
		player.play(clip, 0.0 if carry else 0.10)
	player.speed_scale = rate


func face(pos: Vector3, delta: float) -> void:
	var diff := pos - global_position
	if not is_zero_approx(diff.x) or not is_zero_approx(diff.z):
		rotation.y = rotate_toward(rotation.y, atan2(diff.x, diff.z), delta * 7.0)


func clear_to(pos: Vector3, eye: float) -> bool:
	return _clear_between(global_position, pos, eye)


func _clear_between(origin: Vector3, dest: Vector3, eye: float) -> bool:
	var up := Vector3.UP * eye
	var ray := PhysicsRayQueryParameters3D.create(origin + up, dest + up, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _nearest(pos: Vector3) -> StringName:
	var nearest := INF
	var id: StringName
	for edge in Nav._graph.masks:
		if (Nav._graph.masks[edge] & species) == 0 or not Nav._graph.are_points_connected(edge.x, edge.y):
			continue
		for i: int in [edge.x, edge.y]:
			var point := Nav._graph.get_point_position(i)
			var distance := pos.distance_squared_to(point)
			if distance < nearest and _clear_between(pos, point, height * 0.82):
				nearest = distance
				id = Nav._names[i]
	return id


func _waypoint(dest: Vector3) -> Vector3:
	if dest.distance_squared_to(_target) > 0.25:
		_target = dest
		_path.clear()
		_from = &""
		if not clear_to(dest, height * 0.82):
			_path = Nav.path(_nearest(global_position), _nearest(dest), species, name)
	while not _path.is_empty():
		var point := Nav.point_position(_path[0])
		if ((point - global_position) * FLAT).length_squared() > 0.0064:
			if (_from == &"cour_haute" and _path[0] == &"fenil") \
					or (_from == &"fenil" and _path[0] == &"cour_haute"):
				_launch = global_position
				_landing = point
				_jump = JUMP_SECONDS
			return point
		_from = _path.pop_front()
	return dest


func _vault(delta: float, clip: StringName) -> void:
	_jump = maxf(_jump - delta, 0.0)
	var t := 1.0 - _jump / JUMP_SECONDS
	face(_landing, delta)
	global_position = _launch.lerp(_landing, t) + Vector3.UP * (4.4 * t * (1.0 - t))
	# Le transport garde la forme Souris du museau pendant la traversée.
	if clip == &"carry_mouse":
		pose(clip, 0.0)
	else:
		pose(&"jump", 0.90 / JUMP_SECONDS)


func travel(dest: Vector3, delta: float, speed: float, clip := &"walk", stop := 0.04) -> bool:
	blocked = false
	if _jump > 0.0:
		_vault(delta, clip)
		return false
	if ((dest - global_position) * FLAT).length() <= stop and clear_to(dest, height * 0.82):
		return true
	var next := _waypoint(dest)
	if _jump > 0.0:
		_vault(delta, clip)
		return false
	if not next.is_finite():
		blocked = true
		return false
	var step := global_position.move_toward(next, delta * speed)
	var horizontal := global_position + (step - global_position) * FLAT
	if not clear_to(horizontal, height * 0.82):
		blocked = true
		_target = Vector3.INF
		return false
	face(next, delta)
	var ray := PhysicsRayQueryParameters3D.create(step + Vector3.UP * 0.15, step + Vector3.DOWN, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and hit.normal.y > 0.6:
		step.y = hit.position.y
	global_position = step
	var reference: float = RATES[clip]
	if clip in [&"walk", &"run"]:
		reference = 1.67 if height == 0.4 else reference * height / 0.34
	pose(clip, speed / reference)
	return false
