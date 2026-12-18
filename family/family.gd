extends Node3D

# L'intégration des ellipses se charge du carton et du changement de scène.
signal kitten_finished

const Mouse := preload("res://fauna/mouse.gd")
const Places := preload("places.gd")
const Litter := preload("litter.gd")
const Mother := preload("mother.gd")
const Young := preload("young.gd")
const Fox := preload("res://fauna/fox.gd")
const Tomcat := preload("res://fauna/tomcat.gd")

var places: Places
var litter := Litter.new()
var mother: Mother
var fox: Fox
var tom: Tomcat
var young: Young
var finished := false
var _cat: CharacterBody3D
var mice: Array[Mouse] = []


func _ready() -> void:
	_cat = get_tree().get_first_node_in_group(&"player_cat") as CharacterBody3D
	if not places:
		places = Places.new(get_tree())
	if mice.is_empty():
		for node in get_tree().get_nodes_in_group(&"prey"):
			if node is Mouse:
				mice.append(node)
	if not _cat:
		set_physics_process(false)
		return
	Events.age_changed.connect(_change_age)
	_spawn()


func _change_age(_age: StringName) -> void:
	if not is_inside_tree():
		return
	if Events.sleep_requested.is_connected(_sleep):
		Events.sleep_requested.disconnect(_sleep)
	for child in get_children():
		child.free()
	litter = Litter.new()
	young = null
	mother = null
	tom = null
	fox = null
	finished = false
	_spawn()


func _spawn() -> void:
	if Life.age in [&"nest", &"kitten", &"young"] and places.nest.is_finite():
		litter.spawn(self, places.yard[0] if Life.age == &"young" else places.nest, places.beds)
		if Life.age == &"young":
			young = Young.new(_cat, places, litter)
		else:
			_spawn_mother()
	if Life.age in [&"young", &"adult"] and places.gap.is_finite():
		tom = Tomcat.new()
		tom.name = "Matou"
		add_child(tom)
		tom.setup(_cat, places.gap)


func _spawn_mother() -> void:
	mother = Mother.new()
	mother.name = "Mere"
	add_child(mother)
	mother.setup(_cat, places)
	if Life.age == &"kitten":
		Events.sleep_requested.connect(_sleep)
		if not places.circuit.is_empty():
			fox = Fox.new()
			fox.name = "Renard"
			add_child(fox)
			fox.setup(_cat, places)


func _physics_process(delta: float) -> void:
	advance(delta * Clock.time_scale)


func advance(delta: float) -> void:
	if finished or not _cat or delta <= 0.0:
		return
	if young:
		young.advance(delta, mice, tom)
	elif tom:
		tom.advance(delta, null)
	elif mother and Life.age == &"nest":
		litter.nudge(_cat)
	elif mother and Life.age == &"kitten":
		_kitten(delta)


func _kitten(delta: float) -> void:
	if Clock.elapsed_seconds >= Clock.CYCLE_SECONDS:
		_finish()
		return
	if fox:
		fox.advance(delta, litter.siblings)
		mother.rescue(fox.cornered.global_position if fox.cornered else Vector3.INF)
	mother.advance(delta, mice)
	if fox and fox.state in [Fox.State.HUNT, Fox.State.DOOR, Fox.State.CORNER]:
		_shelter(delta)
	else:
		litter.follow(mother.global_position, places.nest, delta, Clock.phase != Clock.DAY)


func _shelter(delta: float) -> void:
	for i in litter.siblings.size():
		var child := litter.siblings[i]
		var dest := places.door - places.outside * 0.28
		if places.inside(child.global_position):
			dest = places.nest + litter.members[i + 1].place
		if child == fox.cornered or child.travel(dest, delta, 2.8, &"run"):
			child.pose(&"lie")


func can_sleep_at_nest(cat: Node) -> bool:
	return cat == _cat and mother and mother.seen.size() >= 2 \
			and _cat.global_position.distance_to(places.nest) < 0.65


func _sleep(cat: Node) -> void:
	if can_sleep_at_nest(cat):
		_finish()


func _finish() -> void:
	if not finished:
		finished = true
		Events.age_finished.emit(Life.age)
		kitten_finished.emit()
