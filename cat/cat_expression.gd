extends SkeletonModifier3D

var listening := 1.0
var side := 0.0
var both_ears := false
var tremor := 0.0
var sink := 0.0
var crouch := 0.0
var _hips: int
var _pelvis: int
var _supports: Array[int] = []
var _feet: Array[int] = []
var _left: int
var _right: int
var _head: int
var _tail: int
var _tip: int


func _ready() -> void:
	var skeleton := get_skeleton()
	_hips = skeleton.find_bone("Hips")
	_pelvis = skeleton.find_bone("Pelvis")
	if _pelvis >= 0:
		for id in ["Spine03", "Hock.L", "Hock.R"]:
			_supports.append(skeleton.find_bone(id))
	for id in ["FrontLowerLeg_L", "FrontLowerLeg_R", "BackLowerLeg_L", "BackLowerLeg_R"]:
		var foot := skeleton.find_bone(id)
		if foot >= 0:
			_feet.append(foot)
	_left = _bone("Ear.L", "Ear_L")
	_right = _bone("Ear.R", "Ear_R")
	_head = skeleton.find_bone("Head")
	_tail = _bone("Tail06", "Tail_2")
	_tip = skeleton.find_bone("Tail05")


func _bone(miso: String, vuena: String) -> int:
	var index := get_skeleton().find_bone(miso)
	return index if index >= 0 else get_skeleton().find_bone(vuena)


func _process_modification() -> void:
	if sink > 0.0 and _pelvis >= 0:
		_sink_haunches()
	if crouch > 0.0 and _hips >= 0:
		_lower_body()
	var weight := 1.0 - smoothstep(0.45, 0.75, listening)
	if sink >= 1.0:
		_turn(_left, 0.0, deg_to_rad(20.0), deg_to_rad(-55.0))
		_turn(_right, 0.0, deg_to_rad(-20.0), deg_to_rad(-55.0))
	elif weight > 0.0:
		var yaw := -side * deg_to_rad(20.0) * weight
		if both_ears:
			var lift := deg_to_rad(14.0) * weight
			_turn(_left, yaw, lift)
			_turn(_right, yaw, -lift)
		else:
			_turn(_right if side > 0.0 else _left, yaw)
		var follow := smoothstep(0.15, 0.25, listening)
		_turn(_head, -side * deg_to_rad(13.0) * weight * follow)
	if tremor > 0.0:
		var beat := sin(tremor * TAU * 9.0) * (2.0 if sink >= 1.0 else 1.0)
		_turn(_tip, beat * deg_to_rad(18.0))
		_turn(_tail, beat * deg_to_rad(12.0))


func _sink_haunches() -> void:
	# Maintenir le poitrail et les jarrets sur les appuis du clip pendant la flexion.
	var skeleton := get_skeleton()
	var poses: Array[Transform3D] = []
	for index in _supports:
		poses.append(skeleton.get_bone_global_pose(index))
	var hips := skeleton.get_bone_global_pose(_pelvis)
	hips.origin.y -= 0.04 * sink
	skeleton.set_bone_global_pose(_pelvis, hips)
	for i in _supports.size():
		skeleton.set_bone_global_pose(_supports[i], poses[i])


func _turn(index: int, angle: float, tilt := 0.0, pitch := 0.0) -> void:
	if index < 0:
		return
	var skeleton := get_skeleton()
	var pose := skeleton.get_bone_global_pose(index)
	pose.basis = Basis(Vector3.UP, angle) * Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, pitch) * pose.basis
	skeleton.set_bone_global_pose(index, pose)


# Repli Vuena en l'absence de clip de traque. Préserver les appuis animés.
func _lower_body() -> void:
	var skeleton := get_skeleton()
	var supports: Array[Transform3D] = []
	for foot in _feet:
		supports.append(skeleton.get_bone_global_pose(foot))
	var hips := skeleton.get_bone_global_pose(_hips)
	hips.origin.y -= 0.043 * crouch
	skeleton.set_bone_global_pose(_hips, hips)
	for i in _feet.size():
		skeleton.set_bone_global_pose(_feet[i], supports[i])
	if _head >= 0:
		var head := skeleton.get_bone_global_pose(_head)
		head.origin += Vector3(0, -0.02, 0.04) * crouch
		head.basis = Basis(Vector3.RIGHT, 0.13 * crouch) * head.basis
		skeleton.set_bone_global_pose(_head, head)
