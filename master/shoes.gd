extends Node3D

const Scenery := preload("res://world/scenery.gd")

var slipper: RigidBody3D


func _ready() -> void:
	for side: int in [-1, 1]:
		var clog := _shoe("b87841", "78462b")
		clog.position = Vector3(0.37 + side * 0.095, -0.54, 0.23)
		clog.rotation.y = side * 0.19
		add_child(clog)
	_make_slipper()


func _shoe(tint: String, edge: String) -> Node3D:
	var shoe := Scenery.new()
	var sole := shoe.limb(Vector3.ZERO, Vector3.UP * 0.036, 0.085, 0.089, edge)
	sole.scale.z = 1.90
	var cap := SphereMesh.new()
	cap.radial_segments = 10
	cap.rings = 4
	cap.is_hemisphere = true
	cap.height = 0.5
	var toe := shoe.mesh_at(cap, Vector3(0, 0.031, 0.054), tint)
	toe.scale = Vector3(0.176, 0.193, 0.222)
	shoe.clump(Vector3(0, 0.035, -0.076), Vector3(0.139, 0.022, 0.152), "473431")
	shoe.block(Vector3(0, 0.113, 0.016), Vector3(0.097, 0.014, 0.026), "ebc36b")
	return shoe


func _make_slipper() -> void:
	slipper = RigidBody3D.new()
	slipper.name = "Pantoufle"
	slipper.mass = 0.18
	slipper.collision_layer = 0
	slipper.collision_mask = 1
	slipper.freeze = true
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.18, 0.116, 0.356)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	slipper.add_child(collider)
	var shoe := _shoe("b45c42", "593e35")
	shoe.scale = Vector3(1.09, 1.05, 1.10)
	shoe.position.y = -0.058
	slipper.add_child(shoe)
	add_child(slipper)


func launch() -> void:
	if not slipper.freeze:
		return
	slipper.freeze = false
	slipper.sleeping = false
	slipper.linear_velocity = global_basis * Vector3(0.37, 3.25, 1.45)
	slipper.angular_velocity = global_basis * Vector3(5.2, -3.2, 1.7)


func reset() -> void:
	slipper.freeze = true
	slipper.linear_velocity = Vector3.ZERO
	slipper.angular_velocity = Vector3.ZERO
