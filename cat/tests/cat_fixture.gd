extends Node

const SCENE := preload("res://cat/tests/CatPlayground.tscn")
const PLAYGROUND := preload("res://cat/tests/playground.gd")
const CAT := preload("res://cat/cat.gd")
const PREY := preload("res://cat/tests/prey.gd")
const TOY := preload("res://cat/tests/toy.gd")

var yard: PLAYGROUND = SCENE.instantiate()
var cat: CAT = yard.get_node("Cat")
var mouse: PREY = yard.get_node("Prey")
var toy: TOY = yard.get_node("Toy")
var noises: Dictionary[StringName, float] = {}
var caught: Node
var released: Node
var landings: Array[StringName] = []
var apex := 0.0
var _pressed: Array[StringName] = []
var _seed := Seed.game_seed
var _age := Life.age


func _ready() -> void:
	Seed.game_seed = 1234
	add_child(yard)
	Events.noise_emitted.connect(_record)
	Events.prey_caught.connect(func(prey: Node) -> void:
		if prey == mouse:
			assert(not caught and cat.carried == mouse and mouse.caught_by == cat)
			caught = prey)
	Events.prey_released.connect(func(prey: Node, pos: Vector3) -> void:
		if prey == mouse:
			assert(caught == mouse and not released and not cat.carried)
			assert(mouse.can_be_caught() and mouse.global_position.is_equal_approx(pos))
			released = prey)


func _record(_pos: Vector3, radius: float, kind: StringName, source: Node) -> void:
	if source == cat:
		noises[kind] = radius
		if kind in [&"land", &"pounce_land"]:
			landings.append(kind)


func _exit_tree() -> void:
	Life.age = _age
	Seed.game_seed = _seed
	for action in _pressed:
		if Input.is_action_pressed(action):
			Input.action_release(action)


func _press(action: StringName) -> void:
	Input.action_press(action)
	if not _pressed.has(action):
		_pressed.append(action)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _start(pos := Vector3(0, 0.002, 8.5)) -> void:
	cat.position = pos
	await _ticks(5)
	assert(cat.is_on_floor())


func _hold(action: StringName, ticks: int) -> void:
	_press(action)
	await _ticks(ticks)
	Input.action_release(action)


func _jump(ticks := 27) -> void:
	await _hold(&"jump", ticks)
	await _ticks(1)
	assert(not cat.is_on_floor())
	apex = cat.position.y
	for i in 90:
		await _ticks(1)
		apex = maxf(apex, cat.position.y)
		if cat.is_on_floor():
			return
	assert(false, "Réception absente")
