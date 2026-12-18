extends "res://cat/tests/cat_fixture.gd"


class ClipWarnings extends Logger:
	var calls := 0

	func _log_error(_function: String, _file: String, _line: int, code: String,
			message: String, _notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_WARNING and "call" in (code + message):
			calls += 1


var rig: Skeleton3D
var forward: Dictionary[StringName, Vector3] = {}


func _tree() -> AnimationTree:
	return cat.visual.find_children("*", "AnimationTree", true, false)[0]


func _sample() -> void:
	# La tête et les pavillons n'ont pas le même axe longitudinal au repos.
	for id: StringName in [&"Ear.R", &"Ear.L", &"Head"]:
		var index := rig.find_bone(id)
		var rest := rig.global_basis * rig.get_bone_global_rest(index).basis
		var pose := rig.global_basis * rig.get_bone_global_pose(index).basis
		forward[id] = pose * (rest.inverse() * Vector3.FORWARD)


func test_miso_turns_right_then_left_in_world_space() -> void:
	rig = cat.visual.find_child("Skeleton3D", true, false)
	assert(rig.find_bone("Ear.R") >= 0 and rig.find_bone("Ear.L") >= 0)
	rig.skeleton_updated.connect(_sample)
	await _start()
	Events.noise_emitted.emit(cat.position + Vector3.RIGHT, 1.6, &"step", mouse)
	await _ticks(8)
	assert(forward[&"Ear.R"].x > 0.25 and absf(forward[&"Ear.L"].x) < 0.1)
	assert(absf(forward[&"Head"].x) < 0.1)
	await _ticks(8)
	assert(forward[&"Head"].x > 0.15)
	Events.noise_emitted.emit(cat.position + Vector3.LEFT, 1.6, &"step", mouse)
	await _ticks(16)
	assert(forward[&"Ear.L"].x < -0.25 and forward[&"Head"].x < -0.15)


func test_miso_crouches_without_displacing_root() -> void:
	rig = cat.visual.find_child("Skeleton3D", true, false)
	var pelvis := rig.find_bone("Pelvis")
	var root := rig.find_bone("Root")
	assert(pelvis >= 0 and root >= 0)
	await _start()
	var rest := rig.get_bone_global_pose(root)
	var height := rig.get_bone_global_pose(pelvis).origin.y
	_press(&"stalk")
	await _ticks(20)
	assert(rig.get_bone_global_pose(pelvis).origin.y < height - 0.03)
	await _hold(&"jump", 27)
	for i in 40:
		await _ticks(1)
		assert(rig.get_bone_global_pose(root).is_equal_approx(rest))


func test_miso_native_clips() -> void:
	await _start(Vector3(0, 0.002, -2.0))
	var graph := _tree().tree_root as AnimationNodeBlendTree
	var machine := graph.get_node(&"pose") as AnimationNodeStateMachine
	for id: StringName in [&"stalk", &"climb", &"pounce_ready", &"groom", &"lie"]:
		var action := machine.get_node(id) as AnimationNodeAnimation
		assert(action.animation == id)
	var playback: AnimationNodeStateMachinePlayback = _tree().get("parameters/pose/playback")
	_press(&"stalk")
	await _ticks(10)
	assert(playback.get_current_node() == &"stalk")
	await _hold(&"jump", 27)
	assert(playback.get_current_node() == &"pounce_ready")
	await _ticks(10)
	assert(playback.get_current_node() == &"climb")


func test_miso_grooms_then_lies_until_movement() -> void:
	await _start()
	var playback: AnimationNodeStateMachinePlayback = _tree().get("parameters/pose/playback")
	await _ticks(450)
	assert(playback.get_current_node() == &"groom")
	await _ticks(120)
	assert(playback.get_current_node() == &"lie")
	_press(&"move_forward")
	await _ticks(10)
	assert(playback.get_current_node() == &"move")
	assert(cat.position.z < 8.2)


func test_walk_cadence_on_branch() -> void:
	await _start(Vector3(0, 0.552, -4.0))
	_press(&"move_right")
	await _ticks(1)
	assert(is_equal_approx(_tree().get("parameters/rate/scale"), 0.75))
	await _ticks(15)
	assert(cat.grip and is_equal_approx(cat.velocity.length(), 1.5))
	var playback: AnimationNodeStateMachinePlayback = _tree().get("parameters/pose/playback")
	assert(playback.get_current_node() == &"walk")
	assert(is_equal_approx(_tree().get("parameters/rate/scale"), 0.75))


func test_missing_call_falls_back_once() -> void:
	await _start()
	var player := _tree().get_node(_tree().anim_player) as AnimationPlayer
	player.get_animation_library(&"").remove_animation(&"call")
	var warnings := ClipWarnings.new()
	OS.add_logger(warnings)
	var clip := cat.visual._clip(&"call")
	cat.visual.call_out()
	cat.visual.call_out()
	OS.remove_logger(warnings)
	assert(clip and clip.animation == &"idle" and warnings.calls == 1)
	await _ticks(10)
	var playback: AnimationNodeStateMachinePlayback = _tree().get("parameters/pose/playback")
	assert(playback.get_current_node() == &"move")
