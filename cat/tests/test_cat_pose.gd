extends "res://cat/tests/cat_fixture.gd"


var rig: Skeleton3D
var pose: Dictionary[StringName, Quaternion] = {}


func _ready() -> void:
	# Les mesures des os et du clip corrigé ciblent explicitement le rig Vuena.
	cat.model_scene = preload("res://assets/chats/vuena/vuena.glb")
	super()


func test_camera_relative_movement_and_stalk() -> void:
	await _start()
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.screen_relative = Vector2(PI / 0.008, 10.0)
	cat.camera._unhandled_input(drag)
	_press(&"stalk")
	await _hold(&"move_forward", 18)
	assert(absf(cat.position.x - 0.24) < 0.01)
	assert(absf(cat.camera.arm.spring_length - 1.7) < 0.001)
	assert(absf(cat.camera.global_position.y - cat.position.y - 0.45) < 0.001)
	var yaw := cat.camera.rotation.y
	Input.action_release("stalk")
	await _hold(&"look_right", 18)
	assert(cat.camera.rotation.y < yaw and is_equal_approx(cat.camera.arm.spring_length, 2.6))


func test_arm_retracts_against_wall() -> void:
	await _start(Vector3(3.2, 0.002, 1.4))
	assert(cat.camera.arm.get_hit_length() < 0.55)
	await _hold(&"move_forward", 90)
	assert(cat.camera.arm.get_hit_length() > 2.5)


func test_branch_view_preserves_yaw() -> void:
	var pitch := cat.camera.arm.rotation.x
	cat.camera.rotation.y = 0.5
	await _start(Vector3(0, 2.005, -7.2))
	await _ticks(24)
	assert(cat.camera.arm.rotation.x < pitch - 0.3)
	assert(is_equal_approx(cat.camera.rotation.y, 0.5))


func _sample() -> void:
	for id: StringName in [&"Ear_R", &"Ear_L", &"Head", &"Tail_2"]:
		pose[id] = rig.get_bone_global_pose(rig.find_bone(id)).basis.get_rotation_quaternion()


func _angle(id: StringName) -> float:
	# Après skeleton_updated, Godot restaure la pose d'animation avant modificateurs.
	var raw := rig.get_bone_global_pose(rig.find_bone(id)).basis.get_rotation_quaternion()
	return rad_to_deg(raw.angle_to(pose[id]))


func test_hearing_side_range_and_delay() -> void:
	rig = cat.visual.find_child("Skeleton3D", true, false)
	rig.skeleton_updated.connect(_sample)
	await _start()
	Events.noise_emitted.emit(cat.position + Vector3.LEFT * 16.0, 20.0, &"call", toy)
	await _ticks(2)
	assert(_angle(&"Ear_L") < 0.1)
	Events.noise_emitted.emit(cat.position + Vector3.RIGHT, 1.6, &"step", mouse)
	await _ticks(9)
	assert(absf(_angle(&"Ear_R") - 20.0) < 0.1 and _angle(&"Ear_L") < 0.1)
	assert(_angle(&"Head") < 0.1)
	await _ticks(4)
	assert(_angle(&"Head") > 8.0)
	Events.noise_emitted.emit(cat.position + Vector3.LEFT, 1.6, &"step", mouse)
	await _ticks(2)
	assert(absf(_angle(&"Ear_L") - 20.0) < 0.1 and _angle(&"Ear_R") < 0.1)


func test_tail_starts_at_short_charge() -> void:
	rig = cat.visual.find_child("Skeleton3D", true, false)
	rig.skeleton_updated.connect(_sample)
	await _start()
	_press(&"jump")
	await _ticks(11)
	assert(_angle(&"Tail_2") < 0.1)
	await _ticks(1)
	assert(_angle(&"Tail_2") > 5.0)
	Input.action_release("jump")
	await _ticks(3)
	assert(_angle(&"Tail_2") < 0.1)


func test_vuena_clips_and_private_jump() -> void:
	await _start()
	var tree := cat.visual.find_children("*", "AnimationTree", true, false)[0] as AnimationTree
	var graph := tree.tree_root as AnimationNodeBlendTree
	var machine := graph.get_node(&"pose") as AnimationNodeStateMachine
	assert(machine.get_node(&"move") is AnimationNodeBlendSpace1D)
	assert(not cat.visual.find_child("cat_LOD1", true, false).visible)
	for id: StringName in CAT.VISUAL.FALLBACK:
		var action := machine.get_node(id) as AnimationNodeAnimation
		assert(action.animation == CAT.VISUAL.FALLBACK[id])
	var player := tree.get_node(tree.anim_player) as AnimationPlayer
	var jump := player.get_animation(&"jump")
	var track := jump.find_track(^"cat/Skeleton3D:Hips", Animation.TYPE_POSITION_3D)
	var first: Vector3 = jump.track_get_key_value(track, 0)
	for i in jump.track_get_key_count(track):
		assert(is_equal_approx(jump.track_get_key_value(track, i).z, first.z))
	var original := cat.model_scene.instantiate()
	var other: AnimationPlayer = original.get_node("AnimationPlayer")
	var shared := other.get_animation(&"jump")
	original.free()
	assert(shared != jump and shared.position_track_interpolate(track, 0.67).z > 0.4)
	await _hold(&"meow", 10)
	var playback: AnimationNodeStateMachinePlayback = tree.get("parameters/pose/playback")
	assert(playback.get_current_node() == &"call")


func test_vuena_relaxes_when_eating_after_stalking() -> void:
	await _start()
	var bowl := Marker3D.new()
	bowl.position = cat.position + Vector3.FORWARD * 0.33
	bowl.add_to_group(&"bowl")
	add_child(bowl)
	_press(&"stalk")
	await _ticks(12)
	assert(is_equal_approx(cat.visual._expression.crouch, 1.0))
	await _hold(&"interact", 15)
	assert(cat.visual._state == &"eat" and is_zero_approx(cat.visual._expression.crouch))


func test_vuena_relaxes_when_lying_down_after_stalking() -> void:
	await _start(Vector3(-3.0, 0.002, 8.5))
	_press(&"stalk")
	await _ticks(12)
	assert(is_equal_approx(cat.visual._expression.crouch, 1.0))
	var previous := Clock.elapsed_seconds
	var running := Clock.is_physics_processing()
	Clock.set_physics_process(false)
	Clock.elapsed_seconds = 1920.0
	await _hold(&"interact", 105)
	Clock.elapsed_seconds = previous
	Clock.set_physics_process(running)
	assert(cat.visual._state == &"lie" and is_zero_approx(cat.visual._expression.crouch))
