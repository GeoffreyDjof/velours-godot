extends Node3D
## Primitives communes aux décors construits en mètres, sans mise à l'échelle des collisions.

const Volumes := preload("res://look/volumes.gd")
const Foliage := preload("res://look/foliage.gd")

var _paint: Dictionary[String, StandardMaterial3D] = {}
var _leaves_by_tint: Dictionary[String, StandardMaterial3D] = {}
var _leaf_mesh: ArrayMesh
var _rounded: ArrayMesh
var _blocks: Dictionary[Vector3, ArrayMesh] = {}


func paint(tint: String) -> StandardMaterial3D:
	if not _paint.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(tint)
		mat.roughness = 0.96
		_paint[tint] = mat
	return _paint[tint]


func mesh_at(mesh: Mesh, pos: Vector3, tint: String = "") -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	if not tint.is_empty():
		node.material_override = paint(tint)
	add_child(node)
	return node


func block(pos: Vector3, size: Vector3, tint: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh_at(mesh, pos, tint)


func rounded_block(pos: Vector3, size: Vector3, tint: String) -> MeshInstance3D:
	if not _blocks.has(size):
		_blocks[size] = Volumes.bevel(size)
	return mesh_at(_blocks[size], pos, tint)


func solid(pos: Vector3, size: Vector3, layer: int = 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.position = pos
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	return body


func limb(a: Vector3, b: Vector3, foot: float, tip: float, tint: String) -> MeshInstance3D:
	var wood := CylinderMesh.new()
	wood.radial_segments = 24 if foot > 0.2 else 14
	wood.rings = 0
	wood.bottom_radius = foot
	wood.top_radius = tip
	wood.height = a.distance_to(b)
	var branch := mesh_at(wood, (a + b) / 2, tint)
	branch.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	return branch


func clump(pos: Vector3, size: Vector3, tint: String) -> MeshInstance3D:
	if not _rounded:
		_rounded = Volumes.cushion()
	var node := mesh_at(_rounded, pos, tint)
	node.scale = size
	return node


func leaf_paint(tint: String) -> StandardMaterial3D:
	if _leaves_by_tint.has(tint):
		return _leaves_by_tint[tint]
	var material := paint(tint).duplicate() as StandardMaterial3D
	_leaves_by_tint[tint] = material
	material.vertex_color_use_as_albedo = true
	material.backlight_enabled = true
	material.backlight = Color("806c32")
	material.cull_mode = BaseMaterial3D.CULL_BACK
	material.metallic_specular = 0.0
	return material


func foliage(pos: Vector3, size: Vector3, tint: String) -> MeshInstance3D:
	if not _leaf_mesh:
		_leaf_mesh = Foliage.new().hedge()
	var node := mesh_at(_leaf_mesh, pos)
	node.material_override = leaf_paint(tint)
	node.scale = size
	return node


func model(scene: PackedScene, pos: Vector3, size: float, angle := 0.0) -> Node3D:
	var node := scene.instantiate() as Node3D
	node.position = pos
	node.rotation.y = angle
	node.scale = Vector3.ONE * size
	add_child(node)
	return node
