extends Node3D

const CatExpression := preload("res://cat/cat_expression.gd")

# Dans le clip sit, la queue est enroulée autour des pattes. Redresser la chaîne
# dans le repère du squelette, en conservant ses longueurs et la pose du bassin.
class Greeting extends SkeletonModifier3D:
	const HIGH := [25, 50, 66, 75, 79, 82]
	const HOOK := [38, 72, 96, 123, 164, 212]
	var curl := 0.0
	var voice := 0.0
	var tail: Array[int] = []
	var jaw: int

	func _ready() -> void:
		for i in 6:
			tail.append(get_skeleton().find_bone("Tail%02d" % (i + 1)))
		jaw = get_skeleton().find_bone("Jaw")

	func _process_modification() -> void:
		var rig := get_skeleton()
		for i in tail.size():
			var pose := rig.get_bone_global_pose(tail[i])
			var angle := lerpf(HIGH[i], HOOK[i], curl)
			pose.basis = Basis(Vector3.RIGHT, deg_to_rad(angle - 90.0))
			rig.set_bone_global_pose(tail[i], pose)
		if voice > 0.0:
			var mouth := rig.get_bone_global_pose(jaw)
			mouth.basis = Basis(Vector3.RIGHT, voice * 0.38) * mouth.basis
			rig.set_bone_global_pose(jaw, mouth)


var _moonlight := ShaderMaterial.new()
@onready var greeting := Greeting.new()
@onready var expression := CatExpression.new()
@onready var player: AnimationPlayer = $Model/AnimationPlayer
@onready var rig: Skeleton3D = $Model.find_child("Skeleton3D", true, false)
@onready var _mouth: Marker3D = $"../Mouth"
@onready var _jaw := rig.find_bone("Jaw")


func _ready() -> void:
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	rig.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
	rig.add_child(expression)
	greeting.influence = 0.0
	rig.add_child(greeting)
	rig.skeleton_updated.connect(_follow_jaw)
	_moonlight.shader = preload("moonlight.gdshader")
	Clock.phase_changed.connect(_light)
	_light(Clock.phase)
	play(&"stalk", 0.0)


func _light(phase: StringName) -> void:
	var coat := rig.find_child("cat_LOD0", true, false) as MeshInstance3D
	coat.material_override = _moonlight if phase == Clock.NIGHT else null


func _follow_jaw() -> void:
	var jaw := rig.global_transform * rig.get_bone_global_pose(_jaw)
	_mouth.global_position = jaw.origin + jaw.basis.y.normalized() * 0.05


func listen(side: float) -> void:
	expression.side = signf(side)
	expression.listening = 0.0


func play(clip: StringName, rate := 1.0) -> void:
	if player.current_animation != clip:
		player.play(clip, 0.10)
	# Le fondu doit pouvoir se terminer même quand les pattes s'immobilisent.
	player.speed_scale = rate if rate > 0.0 or player.current_animation_position >= 0.11 else 1.0


func update_greeting(delta: float, seated: bool, calling: bool) -> void:
	expression.listening += delta
	greeting.influence = move_toward(greeting.influence, 1.0 if seated else 0.0, delta * 8.0)
	greeting.curl = move_toward(greeting.curl, 1.0 if calling else 0.0, delta * 9.0)
	greeting.voice = move_toward(greeting.voice, 0.0, delta * 3.0)
