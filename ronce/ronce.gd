extends CharacterBody3D

const Cat := preload("res://cat/cat.gd")
const World := preload("res://world/world.gd")
const Layout := preload("res://world/layout.gd")
const Motion := preload("motion.gd")
const Route := preload("route.gd")
const Visual := preload("visual.gd")
const WALK := 2.0
const RUN := 6.0
const STALK := 0.8
# Miso traverse un muret à environ 3,35 m/s pendant un saut chargé.
const RUN_THRESHOLD := (WALK + RUN) * 0.5
const THINK_TICKS := 6
const CALL_TICKS := 30
const HOLD_TICKS := 60

var state: StringName
var circuit: Array[StringName] = []
var found_bed := false
var shared_breach: StringName
var route: Route
var motion := Motion.new(self)
var _bed: Marker3D
var _timing := Seed.rng_for(&"ronce", &"durees")
var _dice := Seed.rng_for(&"ronce", &"bonds")
var _leg := 0
var _stay := 0.0
var _destination: StringName
var _at_spot := false
var _next_bed := false
var _night := false
var _time := 0.0
var _ticks := 0
var _steps := 0.0
var _calm := 0
var _sit_decisions := 0
var _absent := 0
var _call_ticks := 0
var _greet_next := false
var _separated := false
var _danger := Vector3.INF
var _escape := Vector3.ZERO
var _flee_ticks := 0
var _turns := 0
var _last_cat: Vector3
var _last_self: Vector3
var _cat_passage: Layout.Link
var _jumped_together := false
var _breach_age: StringName
var _waiting_at_box := false
var _target: Node3D
var _caught: Node3D
var _hold := 0
var _pounce := false
var _success := false
@onready var visual: Visual = $Visual


func _ready() -> void:
	var spots := get_tree().get_nodes_in_group(&"ronce_spot")
	if spots.size() != 3:
		push_error("Ronce attend les trois repères du circuit du monde.")
		while spots.size() != 3:
			await get_tree().process_frame
			spots = get_tree().get_nodes_in_group(&"ronce_spot")
	for spot: Marker3D in spots:
		circuit.append(spot.get_meta(&"nav_point"))
	var world := spots[0].get_parent() as World
	_bed = get_tree().get_first_node_in_group(&"cat_bed")
	route = Route.new(motion, world.layout if world else null)
	Events.noise_emitted.connect(_hear)
	Events.passage_opened.connect(_opened)
	if world and world.ronce_spawn:
		global_transform = world.ronce_spawn.global_transform
	else:
		global_position = Nav.point_position(circuit[2])
	_restore_breach()
	# Laisser à Miso le temps de venir voir la nouvelle arrivée.
	_visit(2)
	_at_spot = true
	_change(&"hunt")


func _restore_breach() -> void:
	if shared_breach:
		return
	var saved: StringName = Legacy.life.get("ronce_breach_shared", "")
	for link in route.passages:
		if link.id == saved and route.is_open_breach(link):
			shared_breach = saved
			route.preferred = link
			_waiting_at_box = false
			break


func resume_morning(knows_bed: bool, xyz: Array) -> void:
	found_bed = knows_bed
	_next_bed = knows_bed
	_waiting_at_box = not knows_bed and not shared_breach and "planche" in Legacy.world.get("passages", [])
	if xyz.size() == 3:
		global_position = Vector3(xyz[0], xyz[1], xyz[2])
	if _waiting_at_box:
		_visit(2)
	elif xyz.size() == 3:
		_head_to_destination()


func _opened(id: StringName) -> void:
	route.refresh_junctions()
	_restore_breach()
	if id == &"planche" and not shared_breach and not found_bed:
		_waiting_at_box = true
	if _waiting_at_box and state != &"follow":
		if _leg == 2 and _at_spot and global_position.distance_to(Nav.point_position(circuit[2])) < 1.0:
			_change(&"nap")
		else:
			_visit(2)
	elif not route.points.is_empty():
		route.go_to(route.points.back(), state != &"follow")


func carry_anchor() -> Node3D:
	return $Mouth


func _physics_process(delta: float) -> void:
	advance(delta * Clock.time_scale)


func advance(seconds: float) -> void:
	if not route:
		return
	_time += seconds
	while _time + 1e-8 >= Motion.STEP:
		_time -= Motion.STEP
		_tick()


func _tick() -> void:
	if _hold > 0:
		_hold -= 1
		if _hold == 0:
			_release()
	var answering := _call_ticks > 0
	_ticks += 1
	if _ticks % THINK_TICKS == 0 and not motion.airborne:
		_think()
	# Une fuite décidée à cet instant a encore priorité sur la réponse.
	if answering and _call_ticks > 0:
		_answer()
	var flying := motion.airborne
	if motion.advance() > 0.25 + 1e-5:
		_noise(&"land", 3.0)
	if flying and not motion.airborne:
		if _pounce:
			_land_on_prey()
		elif state == &"travel" and _at_spot and _leg == 2:
			_change(&"nap")
	_animate()


func _answer() -> void:
	_call_ticks -= 1
	if _call_ticks == 0:
		visual.greeting.voice = 1.0
		_noise(&"meow", 15.0)
		_record(&"ronce_called")


func _change(next: StringName) -> void:
	if state == next:
		return
	state = next
	_steps = 0.0
	_calm = 0
	_absent = 0
	_call_ticks = 0
	route.clear()
	motion.stop()
	# Le trajet reste interne. Seules les poses atteintes sont annoncées.
	if state != &"travel":
		Events.ronce_changed.emit(state)


func _record(id: StringName) -> void:
	Events.memory_recorded.emit(id, {&"position": global_position})


func _noise(kind: StringName, radius: float) -> void:
	Events.noise_emitted.emit(global_position, radius, kind, self)


func _hear(pos: Vector3, radius: float, kind: StringName, source: Node) -> void:
	if not is_instance_valid(source) or not source.is_in_group(&"player_cat"):
		return
	var distance := global_position.distance_to(pos)
	if distance > radius:
		return
	if kind == &"run" and distance < 3.0 and state != &"flee":
		_danger = pos
		_call_ticks = 0
	elif kind == &"meow" and distance < 15.0 and not _danger.is_finite():
		visual.listen(to_local(pos).x)
		if state == &"sit" and _sit_decisions > 0 and _call_ticks == 0:
			_call_ticks = CALL_TICKS


func _think() -> void:
	motion.stop()
	var cat := get_tree().get_first_node_in_group(&"player_cat") as Cat
	if _danger.is_finite():
		_flee(_danger)
		_danger = Vector3.INF
		return
	if state == &"flee":
		_escape_step()
		return
	if state == &"sit":
		_sit_decisions -= 1
		# Laisser finir le dernier appel sans relancer une assise.
		if _sit_decisions <= 0 and _call_ticks == 0:
			_resume()
			return
		if not cat:
			return
	if cat and _react(cat):
		return
	if state == &"follow":
		_resume()
	if _night != (Clock.phase == Clock.NIGHT):
		_night = Clock.phase == Clock.NIGHT
		_visit(2 if _night or _waiting_at_box else 0)
	if _hold == 0:
		_patrol()


func _react(cat: Cat) -> bool:
	var gap := cat.global_position - global_position
	var speed := cat.velocity.slide(Vector3.UP).length()
	var distance := gap.length()
	if speed > RUN_THRESHOLD and distance < 3.0:
		_flee(cat.global_position)
		return true
	if state == &"follow":
		_follow(cat, distance, speed)
		return true
	# L'arrêt qui met fin à l'escorte ne doit pas relancer une assise sur place.
	if _waiting_at_box and state == &"travel":
		return false
	if _greet_next and distance > 5.0:
		_separated = true
	if _greet_next and _separated and distance < 4.0:
		_sit(true)
		return true
	if state == &"sit":
		_seated(cat, gap, speed)
		return true
	if distance < 1.0 and speed < 0.1 and absf(cat.velocity.y) < 0.1:
		_calm += 1
		if _calm >= 40:
			_sit(false)
		return true
	_calm = 0
	return false


func _sit(greeting: bool) -> void:
	if state != &"sit":
		_release()
		_change(&"sit")
		_sit_decisions = _timing.randi_range(200, 400) # 20 à 40 s à 10 Hz.
		_record(&"ronce_sat")
	_greet_next = not greeting
	_separated = false
	if greeting and _call_ticks == 0:
		_call_ticks = CALL_TICKS


func _seated(cat: Cat, gap: Vector3, speed: float) -> void:
	var distance := gap.length()
	var walking_away := speed > 0.1 and speed <= WALK + 0.1 and gap.dot(cat.velocity) > 0.0
	if distance < 4.0 and walking_away and not cat.is_stalking:
		_change(&"follow")
		_separated = false
		_turns = 0
		_last_cat = cat.global_position
		_last_self = global_position
		_cat_passage = null
		_jumped_together = false
		_record(&"ronce_followed")
		_follow(cat, distance, speed)


func _track_walk(cat: Cat) -> void:
	_turns += route.junctions_entered(_last_self, global_position)
	var crossed := route.crossing(_last_cat, cat.global_position)
	if crossed:
		_cat_passage = crossed
	if _cat_passage and route.crossing(_last_self, global_position) == _cat_passage:
		if route.is_open_breach(_cat_passage) and cat.global_position.z * global_position.z >= 0.0:
			_share_breach(_cat_passage)
		elif route.is_wall(_cat_passage):
			route.preferred = _cat_passage
			_jumped_together = true
		_cat_passage = null
	_last_cat = cat.global_position
	_last_self = global_position


func _share_breach(link: Layout.Link) -> void:
	route.preferred = link
	if _breach_age == Life.age:
		return
	_breach_age = Life.age
	_waiting_at_box = false
	shared_breach = link.id
	Events.memory_recorded.emit(&"ronce_breach_shared", {
		&"position": global_position, &"passage": shared_breach})


func _follow(cat: Cat, distance: float, speed: float) -> void:
	_track_walk(cat)
	if (shared_breach or _jumped_together) and not found_bed and _bed \
			and global_position.distance_to(_bed.global_position) < 4.0:
		_waiting_at_box = false
		found_bed = true
		_next_bed = true
		_record(&"ronce_found_bed")
	_absent = _absent + 1 if speed < 0.1 else 0
	if _turns >= 2 or distance > 6.0 or speed > RUN_THRESHOLD or _absent >= 40 or cat.is_stalking:
		_resume()
		return
	if motion.clear_line(cat.global_position):
		route.clear()
		if distance >= 0.75:
			motion.approach(cat.global_position, WALK)
		return
	if route.points.is_empty():
		var goal := route.nearest(cat.global_position)
		if goal:
			route.go_to(goal, false)
	_travel()


func _flee(source: Vector3) -> void:
	_release()
	_change(&"flee")
	_flee_ticks = 15
	_escape = (global_position - source).slide(Vector3.UP).normalized()
	if _escape.is_zero_approx():
		_escape = -global_basis.z
	_noise(&"run", 7.0)
	_escape_step()


func _escape_step() -> void:
	if _flee_ticks == 0:
		_resume()
		return
	_flee_ticks -= 1
	motion.approach(global_position + _escape * 2.0, RUN)


func _resume() -> void:
	if _waiting_at_box:
		_visit(2)
	else:
		_head_to_destination()


func _head_to_destination() -> void:
	_change(&"travel")
	_at_spot = false
	if _destination:
		route.go_to(_destination)


func _visit(index: int) -> void:
	_leg = index
	_destination = circuit[index]
	if index == 2 and found_bed:
		if _next_bed:
			_destination = _bed.get_meta(&"nav_point")
		_next_bed = not _next_bed
	_stay = _timing.randf_range(18.0, 34.0) if index == 2 else _timing.randf_range(12.0, 24.0)
	_head_to_destination()


func _patrol() -> void:
	if not _at_spot:
		_travel()
		if motion.airborne or not route.points.is_empty():
			return
		_at_spot = true
		if _leg == 2:
			if _bed and _destination == _bed.get_meta(&"nav_point"):
				_jump(_bed.global_position, 0.78)
				return
			_change(&"nap")
		else:
			_change(&"hunt")
	if _night or _waiting_at_box:
		return
	# Au crépuscule le temps d'affût double et les siestes raccourcissent.
	var pace := 1.0
	if Clock.phase == Clock.DUSK:
		pace = 3.0 if _leg == 2 else 0.5
	_stay -= 0.1 * pace
	if _stay <= 0.0:
		_visit((_leg + 1) % 3)
	elif _leg != 2:
		_hunt()


func _travel() -> void:
	var duration := route.steer(WALK)
	if duration > 0.0:
		visual.play(&"jump", 0.9 / duration)


func _jump(goal: Vector3, height: float) -> void:
	var duration := motion.jump(goal, height)
	visual.play(&"attack" if _pounce else &"jump", (0.6 if _pounce else 0.9) / duration)


func _hunt() -> void:
	var prey := _nearest_mouse()
	if not prey:
		return
	var distance := global_position.distance_to(prey.global_position)
	if distance > 1.25:
		motion.approach(prey.global_position, STALK)
		return
	_target = prey
	_pounce = true
	_success = _dice.randi_range(0, 3) == 0
	_jump(prey.global_position, 0.45)


func _nearest_mouse() -> Node3D:
	var nearest: Node3D
	var best := 5.0
	var center := Nav.point_position(_destination)
	for prey: Node3D in get_tree().get_nodes_in_group(&"prey"):
		if prey.is_in_group(&"butterfly") or not prey.can_be_caught():
			continue
		var distance := global_position.distance_to(prey.global_position)
		if distance >= best or prey.global_position.distance_to(center) > 5.0:
			continue
		if motion.clear_line(prey.global_position):
			nearest = prey
			best = distance
	return nearest


func _land_on_prey() -> void:
	_pounce = false
	if _success and is_instance_valid(_target) and _target.can_be_caught() \
			and global_position.distance_to(_target.global_position) < 0.30:
		_caught = _target
		_hold = HOLD_TICKS
		_caught.on_caught(self)
	_target = null
	_noise(&"pounce_land", 1.0)


func _release() -> void:
	_hold = 0
	if is_instance_valid(_caught):
		_caught.on_released(global_position - global_basis.z * 0.22 + Vector3.UP * 0.06)
		_caught = null


func _animate() -> void:
	visual.update_greeting(Motion.STEP, state == &"sit", _call_ticks > 0)
	if motion.airborne:
		return
	var speed := velocity.slide(Vector3.UP).length()
	if speed > 0.05 and _ticks % THINK_TICKS == 0:
		_disturb_grass()
	if state == &"sit":
		visual.play(&"sit")
	elif state == &"nap":
		visual.play(&"sleep")
	elif state == &"flee":
		visual.play(&"run", speed / RUN)
		_footfall(&"run", 7.0, 0.65, speed)
	elif state == &"hunt" and _at_spot:
		visual.play(&"stalk", speed / STALK)
		_footfall(&"stalk_step", 1.6, 0.30, speed)
	elif speed > 0.05:
		visual.play(&"walk", speed / WALK)
		_footfall(&"step", 0.0, 0.30, speed)
	else:
		visual.play(&"idle")


func _disturb_grass() -> void:
	var strength := 0.6
	if state == &"hunt":
		strength = 0.3
	elif state == &"flee":
		strength = 1.0
	for area in _grass_at_paws():
		area.disturb(global_position, strength)


func _grass_at_paws() -> Array[Area3D]:
	var bands: Array[Area3D] = []
	var query := PhysicsPointQueryParameters3D.new()
	query.position = global_position + Vector3.UP * 0.04
	query.collide_with_bodies = false
	query.collide_with_areas = true
	for hit in get_world_3d().direct_space_state.intersect_point(query):
		var area: Area3D = hit.collider
		if area.is_in_group(&"tall_grass"):
			bands.append(area)
	return bands


func _footfall(kind: StringName, radius: float, stride: float, speed: float) -> void:
	_steps += speed * Motion.STEP
	if _steps >= stride:
		_steps -= stride
		if kind == &"step" and not _grass_at_paws().is_empty():
			radius = 0.5
		_noise(kind, radius)
