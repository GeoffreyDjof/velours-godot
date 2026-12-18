extends Node

const CAT := preload("res://cat/cat.gd")
# Image, azimut et inclinaison en degrés. Le bras reste celui du joueur.
const SHOTS := [
	Vector3(0, 126, -6), Vector3(60, 126, -6), Vector3(96, 108, -10),
	Vector3(150, 124, -13), Vector3(205, 264, -12), Vector3(225, 264, -12),
	Vector3(298, 380, -12), Vector3(480, 380, -12), Vector3(548, 495, 1),
	Vector3(570, 495, 1), Vector3(640, 385, -12), Vector3(695, 385, -12),
	Vector3(774, 504, -9), Vector3(810, 504, -9),
]

var frame := 0
var shot := 0

@onready var cat: CAT = $"../Cat"


func _ready() -> void:
	process_physics_priority = -1


func _physics_process(_delta: float) -> void:
	frame += 1
	match frame:
		71:
			Input.action_press("run")
		105:
			Input.action_release("run")
			Input.action_press("stalk")
		165:
			Input.action_release("stalk")
			Input.action_press("jump")
		300, 380, 460, 570:
			Input.action_press("jump")
		670:
			Input.action_press("stalk")
			Input.action_press("jump")
		192, 327, 407, 487, 597, 697:
			Input.action_release("jump")
		750:
			Input.action_release("stalk")
		810:
			set_physics_process(false)
	var moving := frame >= 5 and frame < 165 or frame >= 240 and frame < 290 \
			or frame >= 750 and frame < 810
	_drive(moving)


func _drive(moving: bool) -> void:
	if frame > SHOTS[shot + 1].x:
		shot += 1
	var a: Vector3 = SHOTS[shot]
	var b: Vector3 = SHOTS[shot + 1]
	var view := a.lerp(b, smoothstep(a.x, b.x, frame))
	cat.camera.rotation.y = deg_to_rad(view.y)
	cat.camera.pitch = deg_to_rad(view.z)
	for action in [&"move_forward", &"move_back", &"move_left", &"move_right"]:
		Input.action_release(action)
	if moving:
		# Compenser la rotation de la caméra pour suivre l'allée vers -Z.
		var stick := cat.camera.global_basis.inverse() * Vector3.FORWARD
		Input.action_press("move_right" if stick.x > 0 else "move_left", absf(stick.x))
		Input.action_press("move_back" if stick.z > 0 else "move_forward", absf(stick.z))
