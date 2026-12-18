extends Node3D

const World := preload("res://world/world.gd")
const Cat := preload("res://cat/cat.gd")
const Ronce := preload("../ronce.gd")
const Fauna := preload("res://fauna/fauna.gd")
const Mouse := preload("res://fauna/mouse.gd")
const Butterfly := preload("res://fauna/butterfly.gd")
const STEP := 1.0 / 60.0
var world: World
var cat: Cat
var ronce: Ronce
var fauna: Fauna
var bed: Marker3D
var states: Array[StringName] = []
var memories: Array[StringName] = []
var noises: Array[StringName] = []
var radii: Dictionary[StringName, float] = {}
var original_seed := Seed.game_seed
var original_time := Clock.elapsed_seconds
var original_cycle := Clock.cycle
var original_phase := Clock.phase
var original_scale := Clock.time_scale


func _ready() -> void:
	Clock.time_scale = 0.0
	Clock.phase = Clock.DAY
	Events.ronce_changed.connect(func(id: StringName) -> void: states.append(id))
	Events.memory_recorded.connect(_memory)
	Events.noise_emitted.connect(_hear)
	_setup(1234)


func _setup(value: int) -> void:
	if world:
		ronce.free()
		cat.free()
		world.free()
	Seed.game_seed = value
	world = preload("res://world/World.tscn").instantiate()
	add_child(world)
	bed = get_tree().get_first_node_in_group(&"cat_bed")
	cat = preload("res://cat/Cat.tscn").instantiate()
	cat.position = world.get_node("cat_spawn").position
	add_child(cat)
	cat.set_physics_process(false)
	ronce = preload("../Ronce.tscn").instantiate()
	add_child(ronce)
	ronce.set_physics_process(false)


func _exit_tree() -> void:
	Clock.time_scale = original_scale
	Clock.elapsed_seconds = original_time
	Clock.cycle = original_cycle
	Clock.phase = original_phase
	Seed.game_seed = original_seed
	Nav.clear()


func _memory(id: StringName, data: Dictionary) -> void:
	assert(data.position is Vector3)
	memories.append(id)


func _hear(_pos: Vector3, radius: float, kind: StringName, source: Node) -> void:
	if source == ronce:
		noises.append(kind)
		radii[kind] = radius


func _populate() -> Mouse:
	if fauna:
		fauna.free()
	fauna = preload("res://fauna/Fauna.tscn").instantiate()
	add_child(fauna)
	fauna.set_physics_process(false)
	return fauna.get_node("rousse")


# Les essais de chasse et de poursuite commencent au premier affût, après la sortie.
func _first_hunt() -> void:
	ronce.position = Nav.point_position(ronce.circuit[0])
	ronce.rotation.y = 0.0
	ronce._visit(0)
	ronce._at_spot = true
	states.clear()
	ronce._change(&"hunt")


func _sit() -> void:
	cat.velocity = Vector3.ZERO
	cat.position = ronce.position + Vector3.RIGHT * 0.65
	ronce.advance(4.0)
	assert(ronce.state == &"sit")


func _open_board() -> void:
	cat.position = Vector3(2, 0, 0.5)
	var board := world.get_node("Planche")
	board.interact(cat)
	board._physics_process(0.6)
	cat.position = world.get_node("cat_spawn").position


func _walk_to(goal: Vector3) -> void:
	while cat.position.distance_to(goal) > 0.01:
		cat.velocity = cat.position.direction_to(goal) * 2.0
		cat.position = cat.position.move_toward(goal, 2.0 * STEP)
		ronce.advance(STEP)
	cat.velocity = Vector3.ZERO
