extends Node3D
## tools/shots.sh --capture=res://cat/tests/CatOrchard.tscn --seed=1234 --orchard-demo --frames=25,90,185,217,339,390,550

const Ground := preload("res://world/terrain.gd")
const Cat := preload("res://cat/cat.gd")
const Fauna := preload("res://fauna/fauna.gd")

var _frame := 0
var _fauna: Fauna
@onready var cat: Cat = $Cat


func _ready() -> void:
	set_physics_process("--orchard-demo" in OS.get_cmdline_user_args())


func _physics_process(_delta: float) -> void:
	_frame += 1
	match _frame:
		1:
			cat.rotation.y = -0.32
			cat.camera.rotation.y = 1.25
		10:
			Clock.advance(180.0)
		38, 169, 433:
			Input.action_press("interact")
		40, 171, 530:
			Input.action_release("interact")
		165:
			# Mettre un vrai monarque au contact. La caméra reprend sa pose par défaut.
			_place(Vector3(-22.0, 0, -5.3), 0.0, 0.0)
			_fauna = preload("res://fauna/Fauna.tscn").instantiate()
			add_child(_fauna)
		168:
			_fauna.butterflies[0].global_position = cat.paws.global_position
		185, 217:
			assert(cat.carried and cat.carried.is_in_group(&"butterfly"))
		195:
			Input.action_press("stalk")
		240:
			Input.action_release("stalk")
			var pear := get_tree().get_first_node_in_group(&"pear_tree")
			var first: Marker3D = pear.get_node("Fourche1")
			_place(first.global_position + Vector3.LEFT * 1.8, -PI / 2.0, -0.4)
			Events.skill_learned.emit(&"climb_chain")
		260, 320:
			Input.action_press("jump")
		287, 321, 350:
			Input.action_release("jump")
		349:
			cat.camera.rotation.y = -0.83
			Input.action_press("move_forward")
			Input.action_press("jump")
		357:
			Input.action_release("move_forward")
			cat.camera.rotation.y = 0.62
		390:
			assert(cat.grip and cat.grip.name == &"Fourche3")
		400:
			Clock.advance(1920.0 - Clock.elapsed_seconds)
			_place(Vector3(-22.5, 0, -5.4), -1.1, 0.18)
		550:
			assert(cat.visual._state == &"lie")
			set_physics_process(false)


func _place(point: Vector3, yaw: float, view: float) -> void:
	cat.grip = null
	cat.global_position = Ground.at(point.x, point.z) + Vector3.UP * 0.01
	cat.rotation.y = yaw
	cat.camera.rotation.y = view
