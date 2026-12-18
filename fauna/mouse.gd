extends CharacterBody3D

enum State { EAT, LISTEN, FLEE, HIDE, RETURN, CARRIED, FALL }

const Carry := preload("res://fauna/carry.gd")
const Face := preload("res://fauna/mouse_face.gd")
const Route := preload("res://fauna/mouse_route.gd")
const COATS := {&"rousse": Color("c15c32"), &"grise": Color("80818b"), &"creme": Color("f5d6a5")}
const RUN := &"RatArmature|Rat_Run"
const WALK := &"RatArmature|Rat_Walk"
const IDLE := &"RatArmature|Rat_Idle"
const EXIT_CHANCE := 0.18
const FLEE_SPEED := 3.5
const BED_SLIDE := 0.3
const BED_TIMEOUT := 8.0

var state := State.EAT:
	set(value):
		state = value
		if state != State.LISTEN:
			_listener = null
		if state != State.FLEE:
			_under_bed = false
var route: Route
var _rng: RandomNumberGenerator
var _food: Marker3D
var _place: Vector3
var _places: Dictionary[StringName, Vector3]
var _blocked: Array[Marker3D] = []
var _retry := State.HIDE
var _burrows: Array[Node]
var _occupancy: Dictionary
var _shelter: Marker3D
var _timer := 0.0
var _danger := Vector3.INF
var _listening := false
var _resume_meal := false
var _listener: CharacterBody3D
var _initial_distance := 0.0
var _quiet_time := 0.0
var _first_scare := false
var _under_bed := false
var _bed_elapsed := 0.0
var _bed_start_y := 0.0
var _bed_floor_y := 0.0
var _fears: Array[Array] = []
var _carrier: Node3D
@onready var _player: AnimationPlayer = $Model/AnimationPlayer


func _ready() -> void:
	for clip: StringName in [RUN, WALK, IDLE]:
		_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_player.play(IDLE)


func populate(rng: RandomNumberGenerator, food: Marker3D, burrows: Array[Node],
		occupancy: Dictionary, places: Dictionary[StringName, Vector3]) -> void:
	_rng = rng
	_places = places
	_burrows = burrows
	_occupancy = occupancy
	route = Route.new(self, food.get_meta(&"nav_point"))
	var coat := StandardMaterial3D.new()
	coat.albedo_color = COATS[name]
	coat.roughness = 0.95
	$Model/RootNode/RatArmature/Skeleton3D/Rat.set_surface_override_material(0, coat)
	Face.new().attach($Model, COATS[name])
	_set_food(food)
	global_position = _place
	_eat()


func resume_morning(pos: Vector3) -> void:
	global_position = pos
	route.rejoin()
	_return_to_food()


func _set_food(food: Marker3D) -> void:
	_food = food
	_places.erase(name)
	var angle := _rng.randf_range(-PI, PI)
	if food.is_in_group(&"nest_mouse") or food.name == &"nest_mouse" or food.has_meta(&"gap"):
		# Dos à la portée, côté cour comme dans la paille.
		angle = PI + angle * 0.12
	# Trois positions de repli espacées de 88 cm, pour deux voisines au maximum.
	for i in 4:
		var radius := 0.09 if i == 0 else 0.51
		var offset := Vector3.BACK.rotated(Vector3.UP, angle) * radius
		_place = route.project(food.global_position + offset)
		if not _places.values().any(func(p: Vector3) -> bool: return p.distance_to(_place) < 0.4):
			break
		angle += TAU / 3.0
	_places[name] = _place


func _exit_tree() -> void:
	_vacate()
	for edge in _fears:
		if not Nav.path(edge[0], edge[1], Nav.Species.MOUSE, name).is_empty():
			Nav.set_extra_cost(name, edge[0], edge[1], 0.0)


func _eat() -> void:
	var center := _food.global_position
	center.y = global_position.y
	look_at(center)
	state = State.EAT
	_blocked.clear()
	_first_scare = false
	_player.speed_scale = 1.0
	_timer = _rng.randf_range(3.0, 7.0)
	_player.play(IDLE, 0.1)
	_set_costs(0.0)
	_fears.clear()


func can_be_targeted_by(cat: Node) -> bool:
	# La prise peut précéder le signal de réception du même bond.
	return can_be_caught() or _carrier == cat


func remember_pounce() -> void:
	if route.segment.is_empty():
		# Au tout premier repas le premier tronçon n'est pas encore choisi.
		_first_scare = true
	elif not _fears.has(route.segment):
		_fears.append(route.segment.duplicate())
		_set_costs(20.0)


func _set_costs(cost: float) -> void:
	for edge in _fears:
		Nav.set_extra_cost(name, edge[0], edge[1], cost)


func hear(pos: Vector3, radius: float, kind: StringName) -> void:
	if kind == &"squeak" or _under_bed or not can_be_caught() or not route or radius <= 0.0:
		return
	var distance := global_position.distance_to(pos)
	if distance > minf(radius, 7.0):
		return
	if kind == &"stalk_step" or kind == &"step":
		_listening = true
	else:
		_danger = pos


func _sees(cat: Node3D) -> bool:
	var to_cat := cat.global_position - global_position
	if to_cat.length_squared() > 16.0 or -global_basis.z.dot(to_cat.normalized()) < 0.5:
		return false
	var ray := PhysicsRayQueryParameters3D.create(global_position + Route.EYE,
		cat.global_position + Vector3.UP * 0.14, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func think(delta: float, cats: Array[Node]) -> void:
	if _under_bed or state in [State.CARRIED, State.FALL] or velocity.y < 0.0:
		return
	if not _listener:
		_timer -= delta
	if state == State.HIDE:
		if _timer <= 1e-6:
			_try_exit()
		return
	for cat: Node3D in cats:
		if cat != _listener and _sees(cat):
			_danger = cat.global_position
			break
	if _danger.is_finite():
		_flee(_danger)
	elif _listening and state == State.EAT:
		_listen(true)
	elif _timer <= 0.0:
		if state == State.EAT:
			_listen()
		elif state == State.LISTEN:
			if _resume_meal:
				_eat()
			else:
				_flee(Vector3.INF)
	_listening = false


func _try_exit() -> void:
	_timer = 1.0
	if _retry == State.FLEE:
		_flee(Vector3.INF)
	elif _retry == State.RETURN:
		_return_to_food()
	else:
		var chance := EXIT_CHANCE * 2.0 if Clock.phase == Clock.DUSK else EXIT_CHANCE
		if _rng.randf() < chance:
			_return_to_food()


func _listen(resume_meal := false) -> void:
	state = State.LISTEN
	_resume_meal = resume_meal
	_timer = _rng.randf_range(0.7, 1.6)
	_player.speed_scale = 0.4


func _choose_refuge(danger: Vector3) -> Array[StringName]:
	var best_rank := 4
	var shortest := INF
	var escape: Array[StringName] = []
	for hole: Marker3D in _burrows:
		if hole in _blocked:
			continue
		var path := route.escape_to(hole)
		if path.is_empty():
			continue
		var rank := 2 if _occupancy.get(hole, 0) > 0 else 0
		if danger.is_finite():
			var safe_distance := global_position.distance_squared_to(danger)
			if hole.global_position.distance_squared_to(danger) <= safe_distance:
				rank += 1
		if _food.has_meta(&"gap") and path.size() > 1 and path[0] == _food.get_meta(&"nav_point"):
			var gap: Vector3 = _food.get_meta(&"gap")
			var nearest := Geometry3D.get_closest_point_to_segment(gap,
					Nav.point_position(path[0]), Nav.point_position(path[1]))
			if nearest.distance_to(gap) < 0.8:
				rank -= 2
		var distance := route.length(path, hole.global_position)
		if rank < best_rank or (rank == best_rank and distance < shortest):
			_shelter = hole
			best_rank = rank
			shortest = distance
			escape = path
	return escape


func _flee(danger: Vector3) -> void:
	_danger = Vector3.INF
	if state != State.FLEE:
		_blocked.clear()
	var previous := _shelter
	_vacate()
	var escape := _escape_path(danger)
	if _shelter:
		_occupancy[_shelter] = _occupancy.get(_shelter, 0) + 1
		# Une alerte répétée ne remet pas à zéro la progression vers le même abri.
		if previous == _shelter:
			return
		route.follow(escape, _shelter.global_position)
	elif not _blocked.is_empty():
		_hide(State.FLEE)
		return
	elif state == State.FLEE and not previous:
		return
	else:
		_run_straight(danger)
	_start_flight()


func _start_flight() -> void:
	var starting := state != State.FLEE
	state = State.FLEE
	if starting:
		Events.noise_emitted.emit(global_position, 4.0, &"squeak", self)
	$Model.show()
	collision_layer = 4
	_player.speed_scale = 1.0
	_player.play(RUN, 0.05, 2.5)


func refuge_under_bed(pos: Vector3) -> void:
	_vacate()
	_bed_elapsed = 0.0
	_bed_start_y = global_position.y
	_bed_floor_y = pos.y
	velocity = Vector3.ZERO
	_danger = Vector3.INF
	_under_bed = true
	route.rejoin()
	route.follow([], pos)
	_start_flight()


# Glisser sous la toile avant de confier le trajet au sol à la navigation.
func _slide_under_bed(delta: float) -> bool:
	var sliding := _bed_elapsed + 1e-8 < BED_SLIDE
	_bed_elapsed += delta
	_under_bed = _bed_elapsed + 1e-8 < BED_TIMEOUT
	if not sliding:
		return false
	global_position.y = lerpf(_bed_start_y, _bed_floor_y, minf(_bed_elapsed / BED_SLIDE, 1.0))
	return true


func _escape_path(danger: Vector3) -> Array[StringName]:
	# Une frayeur concerne le retour, pas le choix du refuge à l'aller.
	_set_costs(0.0)
	var escape := _choose_refuge(danger)
	if _first_scare and escape.size() >= 2:
		_fears.append(escape.slice(0, 2))
		_first_scare = false
	_set_costs(20.0)
	return escape


func _run_straight(danger: Vector3) -> void:
	var away := global_position - danger if danger.is_finite() else -global_basis.z
	away.y = 0.0
	if away.is_zero_approx():
		away = -global_basis.z
	route.follow([], global_position + away.normalized() * 3.0)


func _vacate() -> void:
	if _shelter:
		_occupancy[_shelter] -= 1
		_shelter = null


func _food_path() -> Array[StringName]:
	if _food not in _blocked:
		var home := route.path_to(_food)
		if not home.is_empty():
			return home
	for spot: Marker3D in get_tree().get_nodes_in_group(&"food_spot"):
		if spot == _food or spot in _blocked:
			continue
		var path := route.path_to(spot)
		if not path.is_empty():
			_set_food(spot)
			return path
	return []


func _return_to_food() -> void:
	var path := _food_path()
	_vacate()
	if path.is_empty():
		_hide(State.RETURN)
		return
	route.follow(path, _place)
	state = State.RETURN
	$Model.show()
	collision_layer = 4
	_player.play(WALK, 0.05, 2.4)


func _hide(retry := State.HIDE) -> void:
	state = State.HIDE
	_retry = retry
	_blocked.clear()
	_timer = _rng.randf_range(1.0, 3.0) if retry == State.HIDE else 5.0
	$Model.hide()
	collision_layer = 0


func _change_destination() -> void:
	if state == State.RETURN:
		_blocked.append(_food)
		_return_to_food()
	elif _shelter:
		_blocked.append(_shelter)
		_flee(Vector3.INF)
	else:
		_hide(State.FLEE)


func advance(delta: float) -> void:
	$Trail.advance(delta)
	if _listener:
		_wait_for_quiet(delta)
	if _under_bed and _slide_under_bed(delta):
		return
	if state == State.CARRIED:
		_follow_mouth()
	elif route.falling(delta):
		return
	elif state == State.FALL:
		_land()
	elif state == State.FLEE or state == State.RETURN:
		var result := route.advance(delta, FLEE_SPEED if state == State.FLEE else 1.1)
		$Trail.disturb(self)
		if result == Route.Travel.BLOCKED:
			_change_destination()
		elif result == Route.Travel.ARRIVED:
			if state == State.FLEE:
				_hide()
			else:
				_eat()


func can_be_caught() -> bool:
	return state != State.CARRIED and state != State.HIDE


func on_caught(by: Node3D) -> void:
	if not can_be_caught():
		return
	_vacate()
	# Seul pounce_land de Miso ajoute une frayeur. Elle dure jusqu’au repas.
	state = State.CARRIED
	velocity = Vector3.ZERO
	_carrier = by
	collision_layer = 0
	_player.play(IDLE, 0.05)
	_follow_mouth()


func _follow_mouth() -> void:
	if not is_instance_valid(_carrier):
		on_released(global_position)
		return
	global_transform = Carry.pose(_carrier)
	rotate_object_local(Vector3.UP, PI * 0.5)
	$Model.position.y = -0.055


func on_released(pos: Vector3) -> void:
	$Model.show()
	_danger = _carrier.global_position if is_instance_valid(_carrier) else pos
	_carrier = null
	collision_layer = 4
	$Model.position = Vector3.ZERO
	global_position = pos
	state = State.FALL
	if not route.falling(0.0):
		_land()


func _land() -> void:
	route.rejoin()
	_flee(_danger)


func pause_meal(cat: CharacterBody3D) -> void:
	if state == State.EAT:
		_listen(true)
		_listener = cat
		_initial_distance = global_position.distance_to(cat.global_position)
		_quiet_time = _timer


func end_lesson() -> void:
	if _listener:
		_flee(_listener.global_position)


# Mesurer le silence au pas de la simulation, même si la patte se lève entre
# deux perceptions. Un nouveau pas recommence l'attente, une course la brise.
func _wait_for_quiet(delta: float) -> void:
	var speed := _listener.velocity.length()
	var distance := _listener.global_position.distance_to(global_position)
	if _danger.is_finite() or speed > 2.5 or distance < 0.6 \
			or (_initial_distance - distance > 0.3 and _sees(_listener)):
		_flee(_danger if _danger.is_finite() else _listener.global_position)
	elif distance > 6.0:
		_listener = null
	elif speed > 0.08:
		_timer = _quiet_time
	else:
		_timer -= delta
		if _timer <= 0.0:
			_eat()


func carry_by_mother(mother: Node3D) -> void:
	on_caught(mother)
	# Le clip carry_mouse possède sa propre forme animée dans la mâchoire.
	$Model.hide()


func cut_off() -> void:
	if state == State.FLEE and _shelter:
		_change_destination()
