extends SkeletonModifier3D

var alert := 0.0
var seated := 0.0
var jolt := 0.0
var stir := 0.0
var tuck := 0.0
var hand := Vector3.ZERO
var reach := 0.0
var left := true
var slipper: RigidBody3D

@onready var rig := get_skeleton()


# Dans le squelette couché, X va vers la cour, Y vers l'oreiller et Z vers le ciel.
func _process_modification() -> void:
	_bend("Abdomen", 0.33 * alert + 0.84 * seated)
	_bend("Torso", 0.2 + 0.20 * seated)
	_bend("Chest", 0.22 * seated)
	_bend("Head", 0.59 * alert + 0.36 * reach - 0.49 * seated)
	_leg(".L", tuck + jolt * 0.38, stir)
	_leg(".R", tuck + jolt * 0.25, 0.0)
	if seated > 0.0:
		_startle(".L", 1.0)
		_startle(".R", -1.0)
	if reach > 0.0:
		_stroke(".L" if left else ".R", rig.to_local(hand))


func _bend(bone: String, angle: float) -> void:
	var index := rig.find_bone(bone)
	var pose := rig.get_bone_global_pose(index)
	pose.basis = Basis(Vector3.RIGHT, angle) * pose.basis
	rig.set_bone_global_pose(index, pose)


func _leg(side: String, lift: float, swing: float) -> void:
	# Les pieds sont enfants de Root, indépendants du genou dans le GLB.
	var shin := rig.find_bone("LowerLeg" + side)
	var ankle := rig.find_bone("Foot" + side)
	var foot := rig.get_bone_global_pose(ankle)
	var before := rig.get_bone_global_pose(shin)
	_bend("UpperLeg" + side, -0.91 * lift - 0.06 * swing)
	_bend("LowerLeg" + side, 1.56 * lift)
	foot = rig.get_bone_global_pose(shin) * before.affine_inverse() * foot
	foot.basis = Basis(Vector3.RIGHT, 0.39 * swing) * foot.basis
	rig.set_bone_global_pose(ankle, foot)
	if side == ".L" and slipper.freeze:
		var shoe := (rig.global_transform * foot).orthonormalized()
		shoe = shoe.translated_local(Vector3(0, 0.071, -0.022))
		slipper.global_transform = shoe.rotated_local(Vector3.RIGHT, -PI / 2.0)


func _startle(side: String, sign_x: float) -> void:
	_aim("UpperArm" + side, Vector3(sign_x * (0.32 + jolt * 0.6), -0.18, -0.96 + jolt * 0.66), seated)
	_aim("LowerArm" + side, Vector3(sign_x * (0.12 + 0.53 * jolt), -0.84, -0.44 + jolt * 1.0), seated)


func _stroke(side: String, target: Vector3) -> void:
	var shoulder := rig.get_bone_global_pose(rig.find_bone("UpperArm" + side)).origin
	var forearm := rig.get_bone_global_pose(rig.find_bone("LowerArm" + side)).origin
	var arm := shoulder.distance_to(forearm)
	var palm := 0.0035  # 35 cm du coude à la paume.
	var offset := target - shoulder
	# Triangle épaule-coude-paume. Plier le coude vers le matelas.
	var length := clampf(offset.length(), palm - arm + 0.0001, palm + arm)
	var along := (arm * arm + length * length - palm * palm) / (2.0 * length)
	var direction := offset.normalized()
	var pole := Vector3(0.65 if left else -0.65, 0, -0.7).slide(direction).normalized()
	var elbow := direction * along + pole * sqrt(maxf(0.0, arm * arm - along * along))
	_aim("UpperArm" + side, elbow, reach)
	_aim("LowerArm" + side, offset - elbow, reach)
	var wrist := rig.find_bone("Wrist" + side)
	var palm_pose := rig.get_bone_global_pose(wrist)
	palm_pose = palm_pose.rotated_local(Vector3.UP, (1.3 if left else -1.3) * reach)
	rig.set_bone_global_pose(wrist, palm_pose)


func _aim(bone: String, direction: Vector3, weight: float) -> void:
	var index := rig.find_bone(bone)
	var pose := rig.get_bone_global_pose(index)
	var turn := Quaternion(pose.basis.y.normalized(), direction.normalized())
	pose.basis = Basis(Quaternion.IDENTITY.slerp(turn, weight)) * pose.basis
	rig.set_bone_global_pose(index, pose)
