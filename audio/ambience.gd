extends Node3D

signal owl_called(pos: Vector3)

const FADE_SECONDS := 8.0
# Puissance des trois prises, dans l'ordre oiseaux, merle, grillons.
const MIX := {
	&"day": Vector3(1, 0, 0),
	&"dusk": Vector3(0, 0.65, 0.12),
	&"night": Vector3(0, 0, 0.72),
}

var _from: Vector3
var _target: Vector3
var _fade := 1.0
var _owl: RandomNumberGenerator
var _delay := INF
var _time := 0.0
var _rollover: float = ProjectSettings.get_setting("rendering/limits/time/time_rollover_secs")

@onready var birds: AudioStreamPlayer3D = $Oiseaux
@onready var blackbird: AudioStreamPlayer3D = $Merle
@onready var crickets: AudioStreamPlayer3D = $Grillons
@onready var wind: AudioStreamPlayer3D = $Vent


func _ready() -> void:
	_owl = Seed.rng_for(&"audio", &"chouette")
	_change_phase(Clock.phase)
	_fade = 1.0
	Clock.phase_changed.connect(_change_phase)
	for layer: AudioStreamPlayer3D in get_children():
		# Le fond stéréo suit la caméra, sans panoramique supplémentaire.
		layer.bus = &"Ambiance"
		layer.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		layer.panning_strength = 0.0
	_process(0.0)


func _change_phase(phase: StringName) -> void:
	_from = _from.lerp(_target, _fade)
	_target = MIX[phase]
	match Life.age:
		&"nest":
			_target *= 0.045
		&"kitten":
			_target *= 0.34
		&"young":
			if phase == Clock.NIGHT:
				_target.z = 1.0
				crickets.pitch_scale = 0.78
			else:
				crickets.pitch_scale = 1.0
	_fade = 0.0
	_delay = _owl.randf_range(55.0, 110.0) if phase == Clock.NIGHT else INF


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		global_position = camera.global_position
	# Attendre la caméra avant de décoder les quatre boucles du monde.
	if (camera != null) != wind.playing:
		for layer: AudioStreamPlayer3D in get_children():
			layer.playing = camera != null
	# TIME de Forward+ additionne le pas de rendu, y compris dans Movie Maker.
	_time = fmod(_time + delta, _rollover)
	_fade = minf(1.0, _fade + delta / FADE_SECONDS)
	_mix()
	_delay -= delta
	if _delay <= 0.0:
		var offset := Vector3(14, 5, 0).rotated(Vector3.UP, _owl.randf_range(0.0, TAU))
		_delay += _owl.randf_range(55.0, 110.0)
		owl_called.emit(global_position + offset)


func _mix() -> void:
	var power := _from.lerp(_target, _fade)
	birds.volume_linear = sqrt(power.x)
	blackbird.volume_linear = sqrt(power.y)
	crickets.volume_linear = sqrt(power.z)
	var p := Vector2(global_position.x, global_position.z)
	wind.volume_db = -11.0 + 26.0 * breeze(p, _time)
	if Life.age in [&"nest", &"kitten"]:
		wind.volume_db -= 14.0 if Life.age == &"nest" else 7.0
	elif Life.age == &"young" and Clock.phase == Clock.NIGHT:
		wind.volume_db -= 4.0


# Même déplacement que wind(p, TIME).x dans world/shaders/wind.gdshaderinc.
static func breeze(p: Vector2, time: float) -> float:
	var swell := sin(p.dot(Vector2(0.79, 0.34)) - time * 2.1)
	var gust := sin(p.dot(Vector2(1.27, -0.75)) - time * 3.5)
	return 0.16 + 0.14 * swell + 0.055 * gust
