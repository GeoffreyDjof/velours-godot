extends Node3D

const GARDEN := preload("res://cat/tests/garden.gd")
const DEMO := preload("res://cat/tests/demo.gd")
const BARK := Color("81553d")

var branches: Array[Marker3D] = []


func _ready() -> void:
	_box("Ground", Vector3.DOWN * 0.10, Vector3(64, 0.2, 64), Color("839b61"))
	var slope := _box("Slope", Vector3(-3.5, 0.40, 2.0), Vector3(2.5, 0.20, 3.0), Color("dab76b"))
	slope.rotation.x = deg_to_rad(20.0)
	_box("Wall", Vector3(3.2, 0.3, 2.0), Vector3(3.6, 0.6, 0.35), Color("ddbf93"))
	_branch(Vector3(0, 0.55, -4.0))
	_branch(Vector3(0, 1.20, -5.6))
	_branch(Vector3(0, 2.00, -7.2))
	if DisplayServer.get_name() != "headless":
		var garden := GARDEN.new()
		add_child(garden)
		garden.dress($Prey, $Toy, branches)
	if "--demo" in OS.get_cmdline_user_args():
		add_child(DEMO.new())


func _branch(point: Vector3) -> void:
	var branch := _box("Branch%d" % (branches.size() + 1), point + Vector3(-0.2, -0.10, 0),
			Vector3(2.6, 0.20, 0.44), BARK)
	branch.collision_layer = 8
	var marker := Marker3D.new()
	marker.name = "Grip"
	branch.add_child(marker)
	marker.position = point - branch.position
	marker.rotation.y = -PI / 2.0
	marker.add_to_group(&"climb_grip")
	marker.set_meta(&"grip_radius", 0.32)
	branches.append(marker)


func _box(id: String, pos: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = id
	body.position = pos
	body.collision_mask = 0
	add_child(body)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	var visual := MeshInstance3D.new()
	visual.name = "Surface"
	visual.mesh = mesh
	body.add_child(visual)
	return body
