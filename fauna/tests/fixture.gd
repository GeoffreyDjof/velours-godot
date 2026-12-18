extends Node

const Garden := preload("res://fauna/tests/garden.gd")
const Cat := preload("res://fauna/tests/fake_cat.gd")
const Population := preload("res://fauna/Fauna.tscn")
var original_seed := Seed.game_seed
var original_phase := Clock.phase
var original_scale := Clock.time_scale
var garden: Node3D
var cat: CharacterBody3D
var fauna: Node3D
var red: CharacterBody3D


func _ready() -> void:
	Clock.phase = Clock.DAY
	_setup(1234)


func _exit_tree() -> void:
	Seed.game_seed = original_seed
	Clock.phase = original_phase
	Clock.time_scale = original_scale


func _setup(value: int) -> void:
	if garden:
		garden.free()
	Seed.game_seed = value
	garden = Garden.new()
	add_child(garden)
	_wall(Vector3(0, -0.1, 0), Vector3(30, 0.2, 30))
	cat = Cat.new()
	cat.add_to_group(&"player_cat")
	garden.add_child(cat)
	cat.position = Vector3(-20, 0, 0)
	_spawn()


func _spawn() -> void:
	if is_instance_valid(fauna):
		fauna.free()
	fauna = Population.instantiate()
	garden.add_child(fauna)
	fauna.set_physics_process(false)
	red = fauna.get_node("rousse")


func _until(mouse: CharacterBody3D, wanted: int) -> void:
	for i in 600:
		if mouse.state == wanted:
			return
		fauna.advance(0.1)
	assert(false, "État %d inaccessible" % wanted)


func _wall(pos: Vector3, size: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.add_child(shape)
	wall.position = pos
	garden.add_child(wall)
	return wall
