extends RefCounted

const STEP := 1.0 / 60.0
const UP := Vector3.UP
const GRAVITY := 18.0

var body: CharacterBody3D
var direction := Vector3.ZERO
var speed := 0.0
var airborne := false
var _side := 0.0
var _fall := 0.0
var _peak_y := 0.0
var _travel := Vector3.ZERO


func _init(cat: CharacterBody3D) -> void:
	body = cat


func clear_line(goal: Vector3) -> bool:
	var start := body.global_position + UP * 0.16
	return not _obstacle(start, goal + UP * 0.08)


func _obstacle(origin: Vector3, end: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(origin, end, body.collision_mask)
	var hit := body.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.normal.y < 0.7


func _avoid(heading: Vector3, distance: float) -> Vector3:
	var across := heading.cross(UP)
	var origin := body.global_position + UP * 0.16
	var tip := origin + heading * minf(distance, 0.40)
	var left := _obstacle(origin, tip - across * 0.15)
	var right := _obstacle(origin, tip + across * 0.15)
	if not left and not right:
		_side = 0.0
		return heading
	if _side == 0.0:
		_side = 1.0 if left else -1.0
	return (heading * 0.32 + across * _side).normalized()


func stop() -> void:
	direction = Vector3.ZERO
	speed = 0.0


func approach(goal: Vector3, pace: float) -> void:
	var offset := (goal - body.global_position).slide(UP)
	direction = _avoid(offset.normalized(), offset.length())
	speed = minf(pace, offset.length() / 0.1)


func jump(goal: Vector3, height: float) -> float:
	var offset := goal - body.global_position
	var launch := sqrt(2.0 * GRAVITY * height)
	var landing := sqrt(maxf(0.0, launch * launch - 2.0 * GRAVITY * offset.y))
	var flight := (launch + landing) / GRAVITY
	_travel = offset.slide(UP) / flight
	_peak_y = body.global_position.y
	_fall = launch - GRAVITY * STEP * 0.5
	airborne = true
	stop()
	return flight


# Hauteur perdue depuis le sommet, uniquement au contact du sol.
func advance() -> float:
	var before := body.global_position
	_peak_y = before.y if _fall == 0.0 else maxf(_peak_y, before.y)
	if airborne:
		_move(_travel, _fall)
	elif speed > 0.0 or _fall != 0.0:
		_move(direction * speed, minf(-1.5, _fall))
	body.velocity = (body.global_position - before) / STEP
	var flat := body.velocity.slide(UP)
	if flat.length_squared() > 0.0025:
		body.rotation.y = rotate_toward(body.rotation.y, atan2(-flat.x, -flat.z), STEP * 13.0)
	return _peak_y - body.global_position.y if _fall == 0.0 else 0.0


# Les simulations accélérées de la faune gardent le même pas physique de 1/60 s.
func _move(flat: Vector3, vertical: float) -> void:
	var motion := (flat + UP * vertical) * STEP
	_fall = vertical - GRAVITY * STEP
	for i in 3:
		var hit := body.move_and_collide(motion, false, 0.0005)
		if not hit:
			break
		var normal := hit.get_normal()
		if normal.y > 0.65 and vertical < 0.0:
			_fall = 0.0
			airborne = false
			# Projeter le pas sur le relief sans accélérer en descente.
			var remainder := hit.get_remainder().slide(UP)
			motion = remainder - UP * remainder.dot(normal) / normal.y
		else:
			motion = hit.get_remainder().slide(normal)
		if motion.is_zero_approx():
			break
