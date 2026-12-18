extends "res://fauna/tests/garden.gd"

@onready var red: CharacterBody3D = $Fauna/rousse
@onready var camera: Camera3D = $Camera
@onready var cat: CharacterBody3D = $Cat
var _frame := 0


func _enter_tree() -> void:
	super()
	$muret.position.z = -0.36
	$haie.position = Vector3(4.05, 0, -0.45)
	$haie.set_meta(&"nav_point", &"muret")


func _ready() -> void:
	var player: AnimationPlayer = $Cat/Model/AnimationPlayer
	player.get_animation(&"idle").loop_mode = Animation.LOOP_LINEAR
	player.play(&"idle")
	camera.attributes = CameraAttributesPractical.new()
	_view(Vector3(-0.8, 1.65, 1.42), Vector3.ZERO)


func _view(offset: Vector3, focus: Vector3) -> void:
	camera.global_position = focus + offset
	camera.look_at(focus)
	var lens := camera.attributes as CameraAttributesPractical
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_distance = offset.length() * 1.18
	lens.dof_blur_far_transition = offset.length() * 1.8
	lens.dof_blur_amount = 0.075


func _physics_process(_delta: float) -> void:
	_frame += 1
	match _frame:
		40:
			_view(Vector3(-0.45, 0.29, 0.28), Vector3(0, 0.038, 0))
		75:
			_view(Vector3(0.115, 0.13, 0.17), $Fauna/monarque_0.position)
		121:
			cat.position = red.position.normalized() * 7.07
			cat.noise(&"run", 7.0)
			cat.position = Vector3(-10, 0, 0)
		168:
			var offset := Vector3(0.45, 0.79, 2.72)
			if "--from-tree" in OS.get_cmdline_user_args():
				camera.fov = 54.0
				offset = Vector3(0, 3, 14.697)
			_view(offset, Vector3(3.35, 0.71, -0.15))
		203:
			camera.fov = 35.0
			cat.position = red.position + Vector3(0, 0, -0.23)
			cat.noise(&"land", 3.0)
			cat.noise(&"pounce_land", 1.0)
			cat.catch_prey(red)
			_view(Vector3(0.58, 0.08, 0.64), cat.position + Vector3(0, 0.235, 0.13))
		268:
			cat.release_prey(red.position)
			cat.position = Vector3(-10, 0, 0)
			_view(Vector3(0.31, 0.13, 0.56), red.position - Vector3.UP * 0.18)
		305:
			_night()
		348:
			_view(Vector3(-0.34, 0.25, 0.57), $Fauna/monarque_0.position)
	if (_frame > 121 and _frame < 168) or (_frame >= 280 and _frame < 305):
		_view(Vector3(0.32, 0.29, 0.63), red.position + Vector3(-0.11, 0.045, 0))


func _night() -> void:
	Clock.advance(Clock.DAY_SECONDS + Clock.DUSK_SECONDS)
	$Soleil.light_color = Color("99ccff")
	$Soleil.light_energy = 0.58
	var env: Environment = $Ciel.environment
	env.ambient_light_color = Color("7896ec")
	env.ambient_light_energy = 0.34
	env.fog_light_color = Color("243971")
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("142344")
