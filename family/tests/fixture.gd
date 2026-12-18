extends Node3D

const Garden := preload("res://fauna/tests/garden.gd")
const Cat := preload("res://fauna/tests/fake_cat.gd")
const Fauna := preload("res://fauna/fauna.gd")
const Mouse := preload("res://fauna/mouse.gd")
const Family := preload("res://family/family.gd")
const Mother := preload("res://family/mother.gd")
const Young := preload("res://family/young.gd")
const Tom := preload("res://fauna/tomcat.gd")
const Fox := preload("res://fauna/fox.gd")
const NEST := Vector3(0, 0, -3)
const DOOR := Vector3(0, 0, -2)
const GAP := Vector3(3, 0, 0)
const PLANK := Vector3(1, 0, -1)

var garden: Garden
var cat: CharacterBody3D
var fauna: Fauna
var family: Family
var mother: Mother
var mouse: Mouse
var fox: Fox
var tom: Tom
var young: Young
var _seed := Seed.game_seed
var _age := Life.age
var _legacy := Legacy.data
var _journal := Legacy.journal
var _multi_age := Legacy.multi_age
var _clock := [Clock.elapsed_seconds, Clock.phase, Clock.cycle, Clock._next_transition, Clock.time_scale]


func _exit_tree() -> void:
	Nav.clear()
	Seed.game_seed = _seed
	Legacy.data = _legacy
	Legacy.journal = _journal
	Legacy.multi_age = _multi_age
	Life.age = _age
	Clock.elapsed_seconds = _clock[0]
	Clock.phase = _clock[1]
	Clock.cycle = _clock[2]
	Clock._next_transition = _clock[3]
	Clock.time_scale = _clock[4]


func _make_cat() -> CharacterBody3D:
	var player := Cat.new()
	player.add_to_group(&"player_cat")
	return player


func start(age := &"kitten", value := 1234, progress_first := false) -> void:
	if garden:
		garden.free()
	Legacy.start_life(value, false)
	Legacy.start_age(age)
	garden = Garden.new()
	add_child(garden)
	_marker(&"nest", NEST)
	_marker(&"barn_door", DOOR)
	_marker(&"home_barn", NEST)
	_marker(&"home_bed", Vector3(-3, 0, -1))
	_fox_route()
	_marker(&"ridge_view", Vector3(10, 0, 0))
	_mark_gaps()
	Nav.add_point(&"nord", PLANK + Vector3.FORWARD)
	Nav.add_point(&"sud", PLANK + Vector3.BACK)
	Nav.add_link(&"planche", &"nord", &"sud", Nav.Species.ALL, false)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(80, 0.2, 80)
	floor_body.add_child(shape)
	floor_body.position.y = -0.10
	garden.add_child(floor_body)
	cat = _make_cat()
	cat.position = NEST
	garden.add_child(cat)
	if progress_first:
		garden.add_child(preload("res://progress/Progress.tscn").instantiate())
	fauna = preload("res://fauna/Fauna.tscn").instantiate()
	garden.add_child(fauna)
	fauna.set_physics_process(false)
	family = fauna.family
	mother = family.mother
	tom = family.tom
	young = family.young
	fox = family.fox
	mouse = fauna.mice[0]
	for other in fauna.mice.slice(1):
		other._hide()
		other._timer = 600.0
	if not progress_first:
		garden.add_child(preload("res://progress/Progress.tscn").instantiate())


func _marker(id: StringName, pos: Vector3) -> Marker3D:
	var marker := Marker3D.new()
	marker.name = id
	marker.position = pos
	garden.add_child(marker)
	return marker


func _fox_route() -> void:
	var mask: int = Fox.layout_script.get_script_constant_map().get("FOX", 8)
	Nav.add_point(&"lisiere", Vector3.BACK)
	for id: StringName in [&"fox_a", &"fox_b"]:
		var marker := _marker(id, Vector3(-6 if id == &"fox_a" else 6, 0, 1))
		Nav.add_point(id, marker.position)
		Nav.add_link(id, id, &"lisiere", mask)
	Nav.add_point(&"devant", DOOR + Vector3.BACK * 0.55)
	Nav.add_link(&"approche", &"lisiere", &"devant", mask)


func _mark_gaps() -> void:
	_marker(&"passage", GAP).add_to_group(&"tomcat_gap")


func fact(id: StringName) -> bool:
	return Legacy.journal.any(func(entry: Dictionary) -> bool: return entry.id == id)


func steps(seconds: float) -> void:
	for i in roundi(60 * seconds):
		Clock.advance(Fauna.STEP)
		fauna.advance(Fauna.STEP)


func meal(carry: bool, observer := Vector3(0.38, 0, 0.72)) -> void:
	start()
	mother._carry_first = carry
	mouse.rotation.y = 0.0
	mouse.position = Vector3.BACK * 0.01
	# Derrière le rongeur, loin de son cône de vision.
	mother.position = Vector3(0, 0, 0.62)
	cat.position = observer
	steps(0.1)


func release_mouse() -> void:
	meal(true)
	assert(until(func() -> bool: return mother.state == Mother.State.CARRY))
	assert(not mouse.can_be_caught() and not mouse.get_node("Model").visible)
	assert(mother.player.current_animation == &"carry_mouse")
	cat.position = NEST + Vector3.RIGHT * 0.5
	assert(until(func() -> bool: return mother.state == Mother.State.DROP))


func until(condition: Callable, seconds := 10.0) -> bool:
	for i in roundi(60 * seconds):
		if condition.call():
			return true
		steps(Fauna.STEP)
	return false
