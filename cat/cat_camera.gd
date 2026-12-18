extends Node3D

const FAR := 2.60
const CLOSE := 1.70
const TRANSITION := 0.3

var pitch := deg_to_rad(-12.0)
var pivot_height: float
var _branch_tilt := 0.0

@onready var arm: SpringArm3D = $Arm


func _ready() -> void:
	var cat := get_parent() as CharacterBody3D
	arm.add_excluded_object(cat.get_rid())
	pivot_height = Life.profile().camera_height
	global_position = cat.global_position + Vector3.UP * pivot_height
	rotation.y = cat.global_rotation.y


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_orbit(event.screen_relative * 0.004)


func _orbit(motion: Vector2) -> void:
	rotation.y -= motion.x
	pitch = clampf(pitch - motion.y, -1.25, 0.32)


func movement() -> Vector3:
	var stick := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return global_basis * Vector3(stick.x, 0.0, stick.y)


func follow(pos: Vector3, stalking: bool, perched: bool, delta: float) -> void:
	global_position = pos + Vector3.UP * pivot_height
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	_orbit(stick * delta * 2.4)
	var target := CLOSE if stalking and not perched else FAR
	arm.spring_length = move_toward(arm.spring_length, target, (FAR - CLOSE) * delta / TRANSITION)
	_branch_tilt = move_toward(_branch_tilt, 0.34 if perched else 0.0, delta)
	arm.rotation.x = maxf(pitch - _branch_tilt, -1.42)
