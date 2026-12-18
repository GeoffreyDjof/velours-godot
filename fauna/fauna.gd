extends Node3D

const Family := preload("res://family/family.gd")
const FAMILY := preload("res://family/Family.tscn")
const Mouse := preload("res://fauna/mouse.gd")
const Butterfly := preload("res://fauna/butterfly.gd")
const MOUSE_SCENE := preload("res://fauna/Mouse.tscn")
const BUTTERFLY_SCENE := preload("res://fauna/Butterfly.tscn")
const STEP := 1.0 / 60.0
const THINK_EVERY := 6

var family: Family
var mice: Array[Mouse] = []
var butterflies: Array[Butterfly] = []
var _wave: Array[Vector3] = []
var _time := 0.0
var _tick := 0
var _gap_meal: Marker3D


func _ready() -> void:
	Events.noise_emitted.connect(_on_noise)
	var burrows := _markers(&"burrow")
	var food := _reachable_food(_markers(&"food_spot"), burrows)
	var flowers := _markers(&"flower_patch")
	var places := Family.Places.new(get_tree())
	if not food.is_empty():
		_spawn_mice(food, burrows, _meals(places, burrows))
	if not flowers.is_empty():
		_spawn_butterflies(flowers)
	if places.nest.is_finite() or places.gap.is_finite():
		family = FAMILY.instantiate()
		family.places = places
		family.mice = mice
		add_child(family)
		# Même pas fixe que la souris, y compris en accéléré.
		family.set_physics_process(false)
		Events.age_changed.connect(_change_age)


func _change_age(_age: StringName) -> void:
	if not is_inside_tree():
		return
	var burrows := _markers(&"burrow")
	var food := _reachable_food(_markers(&"food_spot"), burrows)
	# Family conserve la même liste au fil des âges.
	for mouse in mice:
		mouse.free()
	mice.clear()
	if _gap_meal:
		_gap_meal.free()
	if not food.is_empty():
		_spawn_mice(food, burrows, _meals(family.places, burrows))


# Déplacer des repas, jamais ajouter une quatrième souris. La grange et la
# brèche restent fréquentées même si tous les garde-manger tirés sont au loin.
func _meals(places: Family.Places, burrows: Array[Node]) -> Array[Marker3D]:
	var meals: Array[Node] = []
	if Life.age == &"kitten" and places.pantry:
		meals.append(places.pantry)
	if Life.age in [&"kitten", &"young"] and Nav._ids.has(places.ambush):
		_gap_meal = Marker3D.new()
		_gap_meal.set_meta(&"nav_point", places.ambush)
		_gap_meal.set_meta(&"gap", places.gap)
		add_child(_gap_meal)
		_gap_meal.global_position = Nav.point_position(places.ambush)
		meals.append(_gap_meal)
	return _reachable_food(meals, burrows)


func _spawn_mice(food: Array[Marker3D], burrows: Array[Node], meals: Array[Marker3D]) -> void:
	var available := food.duplicate()
	var occupancy := {}
	var places: Dictionary[StringName, Vector3] = {}
	for id: StringName in [&"rousse", &"grise", &"creme"]:
		var rng := Seed.rng_for(&"fauna", id)
		var mouse: Mouse = MOUSE_SCENE.instantiate()
		mouse.name = id
		add_child(mouse)
		var spot: Marker3D
		if not meals.is_empty():
			spot = meals.pop_front()
			for other in available:
				if other.get_meta(&"nav_point") == spot.get_meta(&"nav_point"):
					available.erase(other)
					break
		else:
			if available.is_empty():
				available = food.duplicate()
			spot = available.pop_at(rng.randi_range(0, available.size() - 1))
		mouse.populate(rng, spot, burrows, occupancy, places)
		mice.append(mouse)


func _spawn_butterflies(flowers: Array[Node]) -> void:
	var blossoms := {}
	for i in 6:
		var insect: Butterfly = BUTTERFLY_SCENE.instantiate()
		insect.name = "monarque_%d" % i
		add_child(insect)
		insect.populate(Seed.rng_for(&"fauna", insect.name), flowers, blossoms)
		insect.lifted.connect(_on_lifted)
		butterflies.append(insect)


func _markers(group: StringName) -> Array[Node]:
	var markers := get_tree().get_nodes_in_group(group)
	if markers.is_empty():
		push_warning("Faune · aucun repère dans le groupe %s." % group)
	return markers


func _on_noise(pos: Vector3, radius: float, kind: StringName, source: Node) -> void:
	var target: Mouse
	var nearest := minf(radius, 1.0)
	var pounce := kind == &"pounce_land" and is_instance_valid(source) and source.is_in_group(&"player_cat")
	for mouse in mice:
		mouse.hear(pos, radius, kind)
		if not pounce or not mouse.can_be_targeted_by(source):
			continue
		var distance := mouse.global_position.distance_to(pos)
		if distance < nearest or (not target and distance == nearest):
			nearest = distance
			target = mouse
	if target:
		target.remember_pounce()


func _reachable_food(food: Array[Node], burrows: Array[Node]) -> Array[Marker3D]:
	var spots: Array[Marker3D] = []
	for spot: Marker3D in food:
		for hole: Marker3D in burrows:
			var path := Nav.path(spot.get_meta(&"nav_point"), hole.get_meta(&"nav_point"),
				Nav.Species.MOUSE, &"fauna")
			if not path.is_empty():
				spots.append(spot)
				break
	return spots


func _physics_process(delta: float) -> void:
	advance(delta * Clock.time_scale)


func advance(seconds: float) -> void:
	_time += seconds
	while _time + 1e-8 >= STEP:
		_time -= STEP
		if _tick % THINK_EVERY == 0:
			_think()
		_tick += 1
		for mouse in mice:
			mouse.advance(STEP)
		if family:
			family.advance(STEP)
		for butterfly in butterflies:
			butterfly.advance(STEP)


func _think() -> void:
	var cats := get_tree().get_nodes_in_group(&"player_cat")
	var triggers: Array[Vector3] = []
	for cat: Node3D in cats:
		triggers.append(cat.global_position)
	for mouse in mice:
		mouse.think(STEP * THINK_EVERY, cats)
		if mouse.can_be_caught():
			triggers.append(mouse.global_position)

	# Un maillon par perception, depuis les positions au décollage.
	var previous := _wave
	_wave = []
	for insect in butterflies:
		for origin in triggers:
			if insect.startled_by(origin, 1.0):
				break
		for origin in previous:
			if insect.startled_by(origin, 1.5):
				break
		# Ne choisir une fleur qu'après les alertes de cette perception.
		insect.think()


func _on_lifted(pos: Vector3) -> void:
	_wave.append(pos)
