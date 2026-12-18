extends RefCounted

const Places := preload("res://family/places.gd")
const Litter := preload("res://family/litter.gd")
const Mouse := preload("res://fauna/mouse.gd")
const Tomcat := preload("res://fauna/tomcat.gd")
enum Passage { HOME, VISIT, FACING, DETOUR, LEAVE, GONE }

var passage := Passage.HOME
var visit_time := Seed.rng_for(&"family", &"brother").randf_range(6.0, 32.0)
var shown := false
var took_place := false
var chasing: Mouse
var _cat: Node3D
var _places: Places
var _litter: Litter
var _rng := Seed.rng_for(&"family", &"sister")
var _rest := 0.0
var _cycle := 0
var _returning := false
var _side := 0.0


func _init(cat: Node3D, places: Places, litter: Litter) -> void:
	_cat = cat
	_places = places
	_litter = litter


func advance(delta: float, mice: Array[Mouse], tom: Tomcat) -> void:
	_hunt(delta, mice)
	if not tom:
		return
	_show_plank()
	_pass(delta, tom)
	tom.advance(delta, _litter.brother if passage in [Passage.VISIT, Passage.FACING] else null)


func _hunt(delta: float, mice: Array[Mouse]) -> void:
	var sister := _litter.sister
	_rest -= delta
	if chasing and (chasing.state != Mouse.State.FLEE or _rest <= 0.0):
		chasing = null
		_rest = _rng.randf_range(4.0, 12.0)
	if not chasing and _rest <= 0.0:
		for mouse in mice:
			if mouse.state == Mouse.State.FLEE and sister.global_position.distance_to(mouse.global_position) < 14.0:
				chasing = mouse
				_rest = _rng.randf_range(3.0, 6.0)
				break
	if not chasing:
		var spot := _places.yard[0]
		if Nav._ids.has(_places.ambush) and Clock.phase == Clock.DAY:
			spot = Nav.point_position(_places.ambush) + Vector3.FORWARD * 1.5
		if sister.travel(spot, delta, 1.4, &"walk", 0.4):
			sister.pose(&"sit")
		return
	if sister.travel(chasing.global_position, delta, 3.3, &"run", 0.32):
		sister.pose(&"pounce_ready")
	var gap := _places.gap
	if gap.is_finite() and _cat.global_position.distance_to(gap) < 0.75 and chasing.route.passes(gap):
		if not took_place:
			took_place = true
			Events.memory_recorded.emit(&"took_mother_place", {"prey": chasing.name})
		if chasing.global_position.distance_to(gap) < 0.55:
			chasing.cut_off()


func _show_plank() -> void:
	if shown or passage in [Passage.LEAVE, Passage.GONE]:
		return
	var plank := _places.plank()
	if not plank.is_finite() or _cat.global_position.distance_to(plank) > 2.0:
		_side = 0.0
		return
	var brother := _litter.brother
	if brother.global_position.distance_to(plank) <= 4.0 and brother.clear_to(_cat.global_position, 0.2):
		var side := signf(_cat.global_position.z - plank.z)
		if side != 0.0:
			shown = _side * side < 0.0
			_side = side
	else:
		_side = 0.0


func _pass(delta: float, tom: Tomcat) -> void:
	var brother := _litter.brother
	match passage:
		Passage.HOME:
			var now := fmod(Clock.elapsed_seconds, Clock.CYCLE_SECONDS)
			if Clock.phase == Clock.DUSK and now >= Clock.DAY_SECONDS + visit_time and Clock.cycle != _cycle:
				_cycle = Clock.cycle
				passage = Passage.DETOUR if Legacy.life.get("brother_relation") == "kept" else Passage.VISIT
			elif _cat.global_position.distance_to(brother.global_position) < 5.0 and not shown:
				if brother.travel(_cat.global_position, delta, 2.0, &"walk", 0.85):
					brother.pose(&"idle")
			else:
				brother.pose(&"sit")
		Passage.VISIT:
			if brother.travel(tom.gap, delta, 1.8, &"walk", 0.85):
				brother.pose(&"idle")
				if tom.state == Tomcat.State.THREAT and tom.opponent == brother:
					passage = Passage.FACING
		Passage.FACING:
			brother.face(tom.gap, delta)
			if tom.state != Tomcat.State.THREAT:
				_evicted()
		Passage.DETOUR: _detour(delta)
		Passage.LEAVE:
			if not _places.ridge.is_finite() or brother.travel(_places.ridge, delta, 4.5, &"run"):
				brother.hide()
				passage = Passage.GONE


func _evicted() -> void:
	if shown:
		Legacy.life.brother_relation = "kept"
		passage = Passage.DETOUR
		Events.memory_recorded.emit(&"brother_kept", {"name": _litter.brother.name})
	else:
		Legacy.life.brother_relation = "gone"
		passage = Passage.LEAVE
		Events.memory_recorded.emit(&"brother_left", {"name": _litter.brother.name})


func _detour(delta: float) -> void:
	var plank := _places.plank()
	if not plank.is_finite():
		return
	var dest := _places.yard[0] if _returning else plank + Vector3.BACK
	if _litter.brother.travel(dest, delta, 3.8, &"run"):
		if _returning:
			passage = Passage.HOME
		_returning = not _returning
