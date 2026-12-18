extends CharacterBody3D

signal action_started(action: StringName)
signal action_succeeded(action: StringName)

const WALK := 2.0
const RUN := 6.0
const MEAL_BONUS := 2.0
const MEAL_TIME := 2.0
const BOWL_RANGE := 0.6
const BOWL_STANCE := 0.33
const SLEEP_HOLD := 1.5
const RECOVERY_TIME := 3.0
const STALK := 0.8
const BRANCH_SPEED := 1.5
const STEP_HEIGHT := 0.12
const GRAVITY := 18.0
const SHORT_UNTIL := 0.30
const PIVOT_ANNOUNCE := deg_to_rad(10.0)
const COYOTE := 0.10
const FORK_CONE := 25.0
const FORK_CLEARANCE := 0.22
const LEGACY_NEXT_GRIP := {&"Fourche1": &"Fourche2", &"Fourche2": &"Fourche3"}
const SHORT_APEX := 0.82
const APEX := 1.15
const EPS := 0.00001
const FIRST_USE := {
	&"stalk": "Mes pas se font plus légers.",
	&"climb_chain": "D'une branche à l'autre, sans m'arrêter.",
	&"charge_pivot": "Je tourne en prenant mon élan.",
}
const CAMERA := preload("res://cat/cat_camera.gd")
const VISUAL := preload("res://cat/cat_animation.gd")
const Plank := preload("res://world/plank.gd")

@export var model_scene: PackedScene

var is_stalking := false
var carried: Node3D
var grip: Marker3D

var _profile: Dictionary
var _sprint := 0.0
var _sprint_limit := 0.0
var _exhausted := false
var _next_chime := 3.0 * 60.0
var _eating := 0.0
var _meal_position := Vector3.ZERO
var _sleep_hold := -1.0
var _sleeping := false
var _pushing: Plank
var _carry_time := 0.0
# Une clé par gain acquis. Sa valeur indique si sa première utilisation a été annoncée.
var _skills: Dictionary[StringName, bool] = {}
var _climbed := false
var _chain_buffer := 0.0
var _queued_fork: Marker3D
var _step_distance := 0.0
var _last_step: StringName
var _grace := 0.0
var _charge := 0.0
var _pivot_angle := 0.0
var _peak_y := 0.0
var _stalk_jump := false
var _pouncing := false
var _jump_heading := Vector3.ZERO
var _aimed_bed: Node3D
var _step_hit := KinematicCollision3D.new()

@onready var camera: CAMERA = $CatCamera
@onready var visual: VISUAL = $Visual
@onready var paws: ShapeCast3D = $Paws
@onready var grass: Area3D = $Grass
@onready var mouth: Marker3D = $Mouth


func _ready() -> void:
	_apply_age(Life.age)
	Events.age_changed.connect(_apply_age)
	_peak_y = global_position.y
	visual.setup(model_scene, mouth)
	Events.noise_emitted.connect(_hear)
	Events.skill_learned.connect(_learn)
	Events.prey_released.connect(_on_prey_released)
	Events.passage_opened.connect(_passage_opened)


func _apply_age(_age: StringName) -> void:
	_profile = Life.profile()
	camera.pivot_height = _profile.camera_height
	_sprint_limit = _profile.sprint_base
	_sprint = _sprint_limit
	_exhausted = false
	_sleep_hold = -1.0
	_sleeping = false
	_charge = 0.0
	_chain_buffer = 0.0
	_queued_fork = null


func carry_anchor() -> Node3D:
	if is_instance_valid(carried) and carried.is_in_group(&"butterfly"):
		return $PawHold
	return mouth


func is_busy() -> bool:
	return _sleeping or _eating > 0.0


func _physics_process(delta: float) -> void:
	var grounded := is_on_floor()
	_peak_y = global_position.y if grounded else maxf(_peak_y, global_position.y)
	var was_stalking := is_stalking
	is_stalking = Input.is_action_pressed("stalk")
	var activity := _actions(delta)
	var running := _move_input(grounded, delta, activity)
	if is_stalking and not was_stalking and grounded:
		action_succeeded.emit(&"stalk")
	if not _jump_heading.is_zero_approx():
		_face(_jump_heading, delta)
	if grounded and velocity.y == 0.0 and not velocity.is_zero_approx():
		_step_up(velocity * delta)
	move_and_slide()
	var motion := get_position_delta()
	var speed := motion.length() / delta
	if _pouncing:
		_catch_at_paws(motion)
	if not is_on_floor():
		grip = null
	elif not grounded:
		_land()
	else:
		_stamina(running, speed > 0.05, delta)
		if speed > 0.05:
			_steps(speed, running, delta)
		else:
			_last_step = &""

	camera.follow(global_position, is_stalking, grip != null, delta)
	# Une impulsion anticipée conserve le clip de grimpe au contact.
	visual.update_pose(delta, speed, is_on_floor() and not _queued_fork, is_stalking, _power(_charge),
			grip != null, is_instance_valid(carried), activity)


func _step_up(motion: Vector3) -> void:
	# Le fond plat garde l'appui jusqu'au bord. Tester tout le passage avant de lever le chat.
	if not test_move(global_transform, motion, _step_hit):
		return
	if _step_hit.get_normal().y >= cos(floor_max_angle):
		return
	var lift := Vector3.UP * (STEP_HEIGHT + 2.0 * safe_margin)
	var raised := global_transform.translated(lift)
	if test_move(global_transform, lift) or test_move(raised, motion):
		return
	if not test_move(raised.translated(motion), -lift, _step_hit):
		return
	var rise := lift.y + _step_hit.get_travel().y
	if _step_hit.get_normal().y >= cos(floor_max_angle) and rise <= STEP_HEIGHT + safe_margin:
		global_position.y += rise


func _actions(delta: float) -> StringName:
	if _sleeping:
		if Input.is_action_just_pressed("interact"):
			_sleeping = false
			return &""
		_sleeping = can_sleep() and not Input.is_action_just_pressed("meow")
		if _sleeping:
			return &"lie"
	if _eating <= 0.0:
		_listen_for_bowl()
		_commands(delta)
	if _eating > 0.0:
		_eat(delta)
		return &"eat"
	if _sleep_hold >= 0.0:
		_try_sleep(delta)
	return &"lie" if _sleeping else &""


func _commands(delta: float) -> void:
	if Input.is_action_just_pressed("meow"):
		_noise(&"meow", 15.0)
		visual.call_out()
		action_succeeded.emit(&"meow")
	if is_instance_valid(carried):
		_carry_time += delta
		var limit := 1.0 if carried.is_in_group(&"butterfly") else 45.0
		if _carry_time + EPS >= limit or Input.is_action_just_pressed("interact"):
			_release()
	elif Input.is_action_just_pressed("interact"):
		_interact()


func _interact() -> void:
	_catch_at_paws(Vector3.ZERO)
	if carried:
		return
	var nearest := nearest_interaction()
	if nearest and nearest.is_in_group(&"bowl"):
		start_meal(nearest)
	elif nearest is Plank:
		if nearest.interact(self):
			_pushing = nearest
			action_started.emit(&"push")
	elif nearest:
		nearest.interact(self)
	elif can_sleep():
		_sleep_hold = 0.0


func _passage_opened(id: StringName) -> void:
	if id == &"planche" and is_instance_valid(_pushing) and _pushing.is_open():
		_pushing = null
		action_succeeded.emit(&"push")


func start_meal(bowl: Node3D) -> void:
	if _eating > 0.0 or _sleeping or is_instance_valid(carried) or not is_on_floor():
		return
	if not is_instance_valid(bowl) or not bowl.is_in_group(&"bowl") \
			or global_position.distance_to(bowl.global_position) >= BOWL_RANGE:
		return
	_queued_fork = null
	_sleep_hold = -1.0
	var offset := (bowl.global_position - global_position).slide(Vector3.UP)
	if not offset.is_zero_approx():
		look_at(global_position + offset)
	_meal_position = bowl.global_position + global_basis.z * BOWL_STANCE
	_eating = MEAL_TIME


func nearest_interaction() -> Node3D:
	var nearest: Node3D
	var best := INF
	for item: Node3D in get_tree().get_nodes_in_group(&"interactable"):
		if item.is_in_group(&"bowl") or (item is Plank and item.is_open()):
			continue
		var distance := global_position.distance_to(item.global_position)
		if distance < best and distance <= item.interact_range():
			nearest = item
			best = distance
	if is_on_floor():
		for bowl: Node3D in get_tree().get_nodes_in_group(&"bowl"):
			var distance := global_position.distance_to(bowl.global_position)
			if distance < minf(BOWL_RANGE, best):
				nearest = bowl
				best = distance
	return nearest


func _listen_for_bowl() -> void:
	if Clock.elapsed_seconds + EPS < _next_chime:
		return
	var bowl := get_tree().get_first_node_in_group(&"bowl") as Node3D
	if bowl and global_position.distance_to(bowl.global_position) < 20.0:
		_next_chime = Clock.elapsed_seconds + 60.0
		visual.listen(to_local(bowl.global_position).x, true)
		Events.subtitle.emit("Tintement de la gamelle", bowl, 2.0)


func _eat(delta: float) -> void:
	_eating -= delta
	if _eating > EPS:
		return
	_eating = 0.0
	_next_chime = Clock.elapsed_seconds + 8.0 * 60.0
	_sprint_limit = Life.sprint_limit(MEAL_BONUS)
	_sprint = _sprint_limit
	_exhausted = false
	Events.cat_fed.emit(self)


func can_sleep() -> bool:
	if Clock.elapsed_seconds < _profile.sleep_after_s or not is_on_floor() \
			or not camera.movement().is_zero_approx() or Input.is_action_pressed("jump") or _charge != 0.0:
		return false
	if Life.age != &"kitten":
		return true
	var family := get_tree().get_first_node_in_group(&"family")
	return not family or family.can_sleep_at_nest(self)


func _try_sleep(delta: float) -> void:
	if not Input.is_action_pressed("interact") or not can_sleep() \
			or is_instance_valid(carried) or nearest_interaction():
		_sleep_hold = -1.0
		return
	_sleep_hold += delta
	if _sleep_hold + EPS >= SLEEP_HOLD:
		_sleep_hold = -1.0
		_sleeping = true
		action_succeeded.emit(&"sleep")
		Events.sleep_requested.emit(self)


func _move_input(grounded: bool, delta: float, activity: StringName) -> bool:
	if activity:
		is_stalking = false
		_charge = 0.0
		_queued_fork = null
		velocity = Vector3.ZERO
		if activity == &"eat":
			# Avancer ou reculer d'un pas pour que le museau arrive au bord du bol.
			velocity = ((_meal_position - global_position).slide(Vector3.UP) / delta).limit_length(WALK)
		return false
	if grounded:
		_grace = COYOTE
	if _jump_input(delta):
		return false
	if not grounded:
		_grace -= delta
		velocity.y -= GRAVITY * delta
		return false
	var direction := camera.movement() if _charge == 0.0 else Vector3.ZERO
	if not direction.is_zero_approx():
		_face(direction, delta)
	var running := Input.is_action_pressed("run") and not direction.is_zero_approx() \
			and not grip and not is_stalking and not _exhausted and _sprint_limit > 0.0
	var speed := RUN if running else (STALK if is_stalking else WALK)
	velocity = direction * speed
	if grip:
		_balance()
	return running


func _jump_input(delta: float) -> bool:
	if _profile.jump_short_m == 0.0:
		return false
	if _queued_fork:
		_jump(0.0, delta)
		_queued_fork = null
		return true
	# Les 100 ms bornent le début de l'appui. Une charge engagée peut finir en vol.
	if _grace <= EPS and (_charge == 0.0 or _grace + _profile.charge_long_s <= EPS):
		_charge = 0.0
		_chain_buffer = maxf(0.0, _chain_buffer - delta)
		if velocity.y < 0.0 and _skills.has(&"climb_chain") and Input.is_action_just_released("jump"):
			_chain_buffer = COYOTE
		return false
	if Input.is_action_pressed("jump"):
		if _charge == 0.0:
			action_started.emit(&"jump")
			_pivot_angle = 0.0
		_charge = minf(_charge + delta, _profile.charge_long_s)
		if _skills.has(&"charge_pivot"):
			_pivot(delta)
	elif _charge > 0.0 or Input.is_action_just_pressed("jump"):
		# Un appui bref, y compris entre deux ticks, donne la portée minimale.
		_jump(0.0 if _charge <= delta else _power(_charge), delta)
		return true
	return false


func _face(direction: Vector3, delta: float) -> void:
	var yaw := atan2(-direction.x, -direction.z)
	global_rotation.y = rotate_toward(global_rotation.y, yaw, 12.0 * delta)


func _pivot(delta: float) -> void:
	var direction := camera.movement()
	if direction.is_zero_approx():
		direction = -camera.global_basis.z
	var yaw := atan2(-direction.x, -direction.z)
	var before := global_rotation.y
	global_rotation.y = rotate_toward(before, yaw, PI * delta)
	_pivot_angle += absf(angle_difference(before, global_rotation.y))
	if _pivot_angle + EPS >= PIVOT_ANNOUNCE:
		_announce(&"charge_pivot")


func _balance() -> void:
	var axis := -grip.global_basis.z.slide(Vector3.UP).normalized()
	var lateral := (global_position - grip.global_position).slide(Vector3.UP).slide(axis)
	velocity = (axis * velocity.dot(axis) - lateral * 5.0).limit_length(BRANCH_SPEED)


# La même courbe pilote le geste, la portée et la hauteur. 1 = bond court, 2 = long.
func _power(seconds: float) -> float:
	if seconds + EPS < _profile.charge_short_s:
		return seconds / _profile.charge_short_s
	if _profile.jump_long_m == 0.0 or seconds <= SHORT_UNTIL:
		return 1.0
	if seconds + EPS >= _profile.charge_long_s:
		return 2.0
	return 1.0 + inverse_lerp(SHORT_UNTIL, _profile.charge_long_s, seconds)


func _reach(power: float) -> float:
	if power <= 1.0:
		return lerpf(1.0, _profile.jump_short_m, power)
	return lerpf(_profile.jump_short_m, _profile.jump_long_m, power - 1.0)


func _height(power: float) -> float:
	if power <= 1.0:
		return lerpf(0.45, SHORT_APEX, power)
	return lerpf(SHORT_APEX, APEX, power - 1.0)


func _jump(power: float, delta: float) -> void:
	# Une impulsion anticipée ou un appui entre deux pas n'a pas démarré de charge.
	if _charge == 0.0:
		action_started.emit(&"jump")
	_stalk_jump = is_stalking
	_pouncing = _stalk_jump and not is_instance_valid(carried)
	var reach := _reach(power)
	var height := _height(power)
	var prey := _aim(&"prey", 20.0, reach, height) if _pouncing and not _queued_fork else null
	var target: Node3D = _queued_fork
	if not target and not prey:
		target = _next_fork(-global_basis.z, power)
	if target:
		height = maxf(height, target.global_position.y - global_position.y + FORK_CLEARANCE)
		_announce(&"climb_chain")
	elif not prey:
		target = _aim_landing(reach, height)
	_aimed_bed = target if target and target.is_in_group(&"cat_bed") else null
	var travel := -global_basis.z * reach
	if target:
		travel = target.global_position - global_position
	elif prey:
		travel = (prey.global_position - global_position).slide(Vector3.UP).limit_length(reach)

	_launch(travel, height, target != null and target.is_in_group(&"climb_grip"), delta)


func _launch(travel: Vector3, height: float, climbing: bool, delta: float) -> void:
	# Intersection descendante de y(t) = v*t - g*t²/2 avec le plan de réception.
	var up := sqrt(2.0 * GRAVITY * height)
	var duration := (up + sqrt(maxf(0.0, up * up - 2.0 * GRAVITY * travel.y))) / GRAVITY
	# Répartir le trajet sur les pas entiers pour ne pas dépasser la portée au dernier pas.
	_jump_heading = travel.slide(Vector3.UP)
	velocity = _jump_heading / (ceilf(duration / delta) * delta)
	# Vitesse moyenne du premier pas. Les pas suivants retirent g*delta.
	velocity.y = up - GRAVITY * delta * 0.5
	visual.take_off(duration, _pouncing, climbing)
	_charge = 0.0
	_grace = 0.0
	grip = null


func _linked_grip() -> Marker3D:
	# next_grip désigne une prise, un chemin relatif à celle-ci ou le nom d'une sœur.
	# Seuls les poiriers sans cette clé utilisent les noms historiques.
	var link: Variant = grip.get_meta(&"next_grip", LEGACY_NEXT_GRIP.get(grip.name, &""))
	if link is NodePath:
		return grip.get_node_or_null(link) as Marker3D
	if (link is StringName or link is String) and link != &"":
		return grip.get_parent().get_node_or_null(NodePath(link)) as Marker3D
	return link if link is Marker3D else null


func _next_fork(direction: Vector3, power := 0.0) -> Marker3D:
	if not grip or not _skills.has(&"climb_chain") or _profile.jump_short_m == 0.0:
		return null
	var next := _linked_grip()
	if not next or next == grip or not next.is_in_group(&"climb_grip"):
		return null
	# L'enchaînement appris autorise une impulsion brève, jamais au-delà du profil.
	power = maxf(power, _power(_profile.charge_long_s))
	power = minf(power, 2.0 if _profile.jump_long_m > 0.0 else 1.0)
	if not _in_reach(next, _reach(power), _height(power)):
		return null
	var flat := (next.global_position - global_position).slide(Vector3.UP)
	return next if direction.normalized().dot(flat.normalized()) >= cos(deg_to_rad(FORK_CONE)) else null


func jump_target() -> Node3D:
	if not is_on_floor() or _queued_fork or _profile.jump_short_m == 0.0:
		return null
	var power := _power(_profile.charge_long_s)
	var reach := _reach(power)
	var height := _height(power)
	if is_stalking and not carried and _aim(&"prey", 20.0, reach, height):
		return null
	var chain := _next_fork(-global_basis.z)
	return chain if chain else _aim_landing(reach, height)


func jump_ready(target: Node3D, short_jump := false) -> bool:
	if not short_jump and _charge == 0.0:
		return false
	if grip and _skills.has(&"climb_chain") and target == _linked_grip():
		return true
	var power := 1.0 if short_jump else _power(_charge)
	return _in_reach(target, _reach(power), _height(power))


func _aim_landing(reach: float, height: float) -> Node3D:
	var fork := _aim(&"climb_grip", FORK_CONE, reach, height)
	return fork if fork else _aim(&"cat_bed", FORK_CONE, reach, height)


func _in_reach(candidate: Node3D, reach: float, height: float) -> bool:
	var offset := candidate.global_position - global_position
	if candidate.is_in_group(&"cat_bed") and offset.y <= STEP_HEIGHT:
		return false
	var clearance := FORK_CLEARANCE if candidate.is_in_group(&"climb_grip") else 0.0
	return offset.slide(Vector3.UP).length() <= reach + EPS and offset.y + clearance <= height


func _aim(group: StringName, degrees: float, reach: float, height: float) -> Node3D:
	var nearest: Node3D
	var best := INF
	for candidate: Node3D in get_tree().get_nodes_in_group(group):
		if candidate == grip or not _in_reach(candidate, reach, height):
			continue
		var offset := candidate.global_position - global_position
		var flat := offset.slide(Vector3.UP)
		if offset.length_squared() >= best:
			continue
		if -global_basis.z.dot(flat.normalized()) < cos(deg_to_rad(degrees)):
			continue
		if group == &"prey":
			if offset.length() > 2.5 or not candidate.can_be_caught() or not _visible(candidate):
				continue
		nearest = candidate
		best = offset.length_squared()
	return nearest


func _visible(prey: Node3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(mouth.global_position,
			prey.global_position + Vector3.UP * 0.04, collision_mask)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func prey_at_paws(motion := Vector3.ZERO) -> Node3D:
	# Balayer le dernier pas, même pour une petite proie entre deux images.
	paws.target_position = paws.global_basis.inverse() * -motion
	paws.force_shapecast_update()
	for i in paws.get_collision_count():
		var body := paws.get_collider(i) as Node
		while body and not body.is_in_group(&"prey"):
			body = body.get_parent()
		if body and body.can_be_caught():
			return body
	return null


func _catch_at_paws(motion: Vector3) -> void:
	carried = prey_at_paws(motion)
	if not carried:
		return
	_carry_time = 0.0
	_pouncing = false
	carried.on_caught(self)
	action_succeeded.emit(&"catch")
	Events.prey_caught.emit(carried)


func _release() -> void:
	var prey := carried
	carried = null
	var pos := global_position - global_basis.z * 0.35
	prey.on_released(pos)
	Events.prey_released.emit(prey, pos)


func _on_prey_released(prey: Node, _pos: Vector3) -> void:
	if carried == prey:
		carried = null


func _land() -> void:
	if _peak_y - global_position.y > 0.25 + EPS:
		_noise(&"land", 3.0)
	if _stalk_jump:
		_noise(&"pounce_land", 1.0)
		_stalk_jump = false
	var jumped := not _jump_heading.is_zero_approx()
	_jump_heading = Vector3.ZERO
	_pouncing = false
	_last_step = &""
	grip = _support()
	if _chain_buffer > EPS:
		# La trajectoire reste figée en vol. Lire la nouvelle direction à l'appui.
		var direction := camera.movement()
		_queued_fork = _next_fork(-global_basis.z if direction.is_zero_approx() else direction)
		_chain_buffer = 0.0
	var on_bed := is_instance_valid(_aimed_bed) and global_position.distance_to(_aimed_bed.global_position) < 0.05
	if jumped and (grip or on_bed):
		action_succeeded.emit(&"jump")
	_aimed_bed = null
	if grip:
		Events.grip_reached.emit(grip, self)
		if not _climbed:
			_climbed = true
			Events.memory_recorded.emit(&"first_climb", {"position": grip.global_position})


func _support() -> Marker3D:
	# En saut libre on peut aussi toucher la branche loin de son point de visée.
	var on_branch := false
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var body := hit.get_collider() as StaticBody3D
		if body and body.get_collision_layer_value(4) and hit.get_normal().y >= cos(floor_max_angle):
			on_branch = true
			break
	if not on_branch:
		return null
	var nearest: Marker3D
	var best := INF
	for marker: Marker3D in get_tree().get_nodes_in_group(&"climb_grip"):
		var offset := global_position - marker.global_position
		var axis := -marker.global_basis.z.normalized()
		var radius: float = marker.get_meta(&"grip_radius")
		if offset.slide(axis).length() <= radius and offset.length_squared() < best:
			nearest = marker
			best = offset.length_squared()
	return nearest


func _stamina(running: bool, moving: bool, delta: float) -> void:
	if running and moving:
		_sprint = maxf(0.0, _sprint - delta)
		_exhausted = _sprint <= EPS
		if _exhausted:
			_sprint_limit = _profile.sprint_base
		if is_instance_valid(carried):
			_release()
	elif _exhausted or (not grip and not is_stalking):
		_sprint = minf(_sprint_limit, _sprint + delta * _sprint_limit / RECOVERY_TIME)
		if _sprint >= _sprint_limit - EPS:
			_exhausted = false


func _steps(speed: float, running: bool, delta: float) -> void:
	var kind := &"step"
	var radius := 0.0
	if running:
		kind = &"run"
		radius = 7.0
	elif is_stalking:
		kind = &"stalk_step"
		radius = 0.8 if _skills.has(&"stalk") else 1.6
	for area in grass.get_overlapping_areas():
		if area.is_in_group(&"tall_grass"):
			area.disturb(global_position, speed / RUN)
			radius = maxf(radius, 0.5)
	_step_distance += speed * delta
	if _last_step != kind or _step_distance >= (0.65 if running else 0.30):
		if is_stalking:
			_announce(&"stalk")
		_noise(kind, radius)
		_last_step = kind
		_step_distance = 0.0


func _noise(kind: StringName, radius: float) -> void:
	Events.noise_emitted.emit(global_position, radius, kind, self)


func _learn(id: StringName) -> void:
	if FIRST_USE.has(id) and not _skills.has(id):
		_skills[id] = false


func _announce(id: StringName) -> void:
	if _skills.has(id) and not _skills[id]:
		_skills[id] = true
		Events.subtitle.emit(FIRST_USE[id], self, 2.5)


func _hear(pos: Vector3, radius: float, _kind: StringName, source: Node) -> void:
	if source != self and global_position.distance_to(pos) <= minf(radius, 15.0):
		visual.listen(to_local(pos).x)
