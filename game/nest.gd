extends Node3D

signal asleep

const Cat := preload("res://cat/cat.gd")
const MOTHER := preload("res://assets/chats/mere/Mere.tscn")
const BABY := preload("res://assets/chats/chaton/Chaton.tscn")
const CRAWL := 0.015 # m/s
const KNEAD := 3.2
# Les repères désignent le contact des pattes. Le pivot du GLB est au bassin.
const HIPS := Vector3.BACK * 0.064

var camera := Camera3D.new()
var eyes := ShaderMaterial.new()
var player: AnimationPlayer
var _cat: Cat
var _start: Vector3
var _belly: Vector3
var _distance := 0.0
var _side := 0.0
var _rest := 0.0


func begin(cat: Cat) -> void:
	_cat = cat
	cat.set_physics_process(false)
	cat.visual._tree.active = false
	player = cat.visual._player
	player.play(&"crawl")
	_start = _marker(&"nest_spawn").global_position + HIPS
	_belly = _marker(&"nest_belly").global_position + HIPS
	cat.global_position = _start
	var shot := _marker(&"nest_camera")
	_camera(shot.global_transform, shot.get_meta(&"fov"))
	var layer := CanvasLayer.new()
	add_child(layer)
	var veil := ColorRect.new()
	layer.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	eyes.shader = preload("closed_eyes.gdshader")
	eyes.set_shader_parameter(&"warmth", camera.unproject_position(_belly + Vector3.UP * 0.06)
			/ get_viewport().get_visible_rect().size)
	veil.material = eyes


func _marker(group: StringName) -> Marker3D:
	return get_tree().get_first_node_in_group(group) as Marker3D


func _camera(pose: Transform3D, fov: float) -> void:
	add_child(camera)
	camera.global_transform = pose
	camera.near = 0.005
	camera.fov = fov
	camera.make_current()


func _physics_process(delta: float) -> void:
	if not _cat:
		return
	var dt := delta * Clock.time_scale
	if _distance < _start.distance_to(_belly):
		_crawl(dt)
		return
	_rest += dt
	if _rest >= KNEAD and player.current_animation == &"knead":
		player.play(&"sleep", 0.45)
	eyes.set_shader_parameter(&"sleep", smoothstep(KNEAD, KNEAD + 1.2, _rest))
	if _rest >= KNEAD + 1.2:
		set_physics_process(false)
		asleep.emit()


func _crawl(dt: float) -> void:
	var stick := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Le nouveau-né finit par se guider à l'odeur, même sans geste du joueur.
	var drive := maxf(-stick.y, 1.0 if Clock.elapsed_seconds > 11.0 else 0.16)
	player.speed_scale = drive
	var length := _start.distance_to(_belly)
	_distance = minf(length, _distance + dt * drive * CRAWL)
	_side = move_toward(_side, stick.x * 0.055, dt * 0.045)
	_cat.global_position = _start.move_toward(_belly, _distance) + Vector3.RIGHT * _side
	if _distance >= length:
		player.speed_scale = 1.0
		player.play(&"knead", 0.22)
		Events.memory_recorded.emit(&"nest_kneaded", {})


# Plan de deux secondes. On ne recrée ni les habitants ni le journal du premier jour.
func match_cut(phase: float) -> void:
	var mother := _marker(&"nest_mother")
	_pose(MOTHER, mother.global_position, mother.rotation.y + PI, &"lie_nursing")
	var belly := _marker(&"nest_belly").global_position + HIPS
	player = _pose(BABY, belly, PI, &"knead")
	player.seek(phase * player.current_animation_length, true)
	var focus := belly + Vector3(0, 0.036, -0.068)
	var eye := focus + Vector3(-0.18, 0.035, 0.086)
	_camera(Transform3D(Basis.looking_at(focus - eye), eye), 39.0)


func _pose(scene: PackedScene, pos: Vector3, yaw: float, clip: StringName) -> AnimationPlayer:
	var model := scene.instantiate() as Node3D
	add_child(model)
	model.global_position = pos
	model.rotation.y = yaw
	var animation := model.get_node("AnimationPlayer") as AnimationPlayer
	animation.play(clip)
	animation.advance(0.0)
	return animation
