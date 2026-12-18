extends Camera3D
## Six travellings de dix secondes. En capture à 60 i/s, le milieu de chaque plan
## tombe aux images 30, 90, 150, 210, 270 et 330 (lecture accélérée dix fois).

const Ground := preload("terrain.gd")
const PHASES := [Clock.DAY, Clock.DAY, Clock.DUSK, Clock.DAY, Clock.DAY, Clock.NIGHT]
var _time := 0.0
var _speed := 1.0
var _shot := -1
var _pear: Vector3
var _light: WorldEnvironment


func _ready() -> void:
	_light = get_parent().get_node("Lumiere")
	_pear = get_tree().get_first_node_in_group(&"pear_tree").global_position
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_speed = 10.0
	current = true
	seek(0)


func _process(delta: float) -> void:
	seek(_time + delta * _speed)


func seek(seconds: float) -> void:
	_time = fposmod(seconds, 60.0)
	var index := floori(_time / 10.0)
	if _shot != index:
		_shot = index
		_light.set_phase(PHASES[index])
	var slide := sin((_time / 10.0 - index - 0.5) * PI) * 0.89
	match index:
		0:
			_shoot(Vector3(-21.2 + slide, 1.04, -2.35), Vector3(-22.78, 1.65, -9.60), 51)
		1:
			_shoot(Vector3(-25.5 + slide, 2.56, -0.40), Vector3(-21.5, 1.32, 12.6), 49)
		2:
			_shoot(Ground.at(32 + slide, 22.8) + Vector3.UP * 1.20, Vector3(51, 6.62, 13), 46)
		3:
			_shoot(_pear + Vector3(-0.77 + slide, 1.34, 5.21), _pear + Vector3(0.54, 2.24, 0), 54)
		4:
			_shoot(Vector3(10 + slide * 5, 23, 26), Vector3(-11, 0.20, -2), 63)
		5:
			_shoot(Vector3(-17.9 + slide, 1.23, -2.52), Vector3(-21.23, 1.69, -10.65), 46)


func _shoot(eye: Vector3, target: Vector3, angle: float) -> void:
	fov = angle
	look_at_from_position(eye, target)
