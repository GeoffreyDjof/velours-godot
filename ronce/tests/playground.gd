extends Node3D
## tools/shots.sh --seed=1234 --capture=res://ronce/tests/RoncePlayground.tscn \
##   --frames=30,60,90,100,120,150 --out=res://build/ronce/

const Ronce := preload("../ronce.gd")
const Cat := preload("res://cat/cat.gd")
const Stalk := preload("stalk.gd")
var _frame := 0
@onready var ronce: Ronce = $Ronce
@onready var cat: Cat = $Cat
@onready var camera: Camera3D = $Camera


func _ready() -> void:
	if not Array(OS.get_cmdline_user_args()).any(_capture):
		cat.position = ronce.position + Vector3.BACK * 2.5
		cat.camera.follow(cat.position, false, false, 0.0)
		add_child(preload("res://fauna/Fauna.tscn").instantiate())
		set_process(false)
		return
	Clock.time_scale = 1.0
	cat.set_physics_process(false)
	ronce.set_physics_process(false)
	cat.hide()
	camera.make_current()
	ronce.position = Vector3(-22.50, 0, -6.45)
	ronce.rotation.y = -0.36
	camera.position = ronce.position + Vector3(12.9, 1.24, 2.90).normalized() * 13.0
	camera.look_at(ronce.position + Vector3.UP * 0.23)
	cat.position = ronce.position + Vector3.RIGHT * 0.65


func _capture(arg: String) -> bool:
	return arg.begins_with("--capture=")


func _process(_delta: float) -> void:
	_frame += 1
	match _frame:
		35:
			ronce.advance(4.0)
			Stalk.away(cat, ronce, 13.0)
			assert(ronce.state == &"sit")
		65:
			Clock.advance(Clock.DAY_SECONDS + Clock.DUSK_SECONDS)
		92:
			Stalk.away(cat, ronce, 14.0)
			cat._noise(&"meow", 15.0)
			ronce.advance(0.25)
			assert(ronce.visual.greeting.curl > 0.95)
		102:
			ronce.advance(0.25)
			ronce._change(&"hunt")
			for tick in 12:
				ronce._animate()
		125:
			Clock.advance(Clock.NIGHT_SECONDS)
			cat.show()
			ronce.position = Vector3(-22.15, 0, -5.55)
			ronce.rotation.y = -2.18
			cat.position = ronce.position + Vector3(0.70, 0.0, 0.06)
			cat.rotation.y = 2.62
			cat.velocity = Vector3.ZERO
			cat.is_stalking = false
			ronce.advance(4.25)
			assert(ronce.state == &"sit")
			camera.position = ronce.position + Vector3(0.62, 0.47, 1.46)
			camera.look_at(ronce.position + Vector3(0.35, 0.22, 0.04))
