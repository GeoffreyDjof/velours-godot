extends Node3D
## Décor de la piste d'essai, construit uniquement en fenêtre.

const BARK := Color("75513c")
const LEAVES := [Color("315a4c"), Color("568152"), Color("8ba249")]
const LIMESTONE := [Color("eed4ad"), Color("e6c598"), Color("d7b78d")]
const MILK := Color("fff3cd")
const GOLD := Color("e6b342")

var _rng := Seed.rng_for(&"cat", &"playground")


func dress(prey: Node3D, toy: Node3D, branches: Array[Marker3D]) -> void:
	_mouse(prey)
	_oval(toy, Vector3(0, 0.12, 0), Vector3.ONE * 0.12, Color("426782"))
	_oval(toy, Vector3(0, 0.12, 0), Vector3(0.124, 0.035, 0.124), MILK)
	_path()
	_pear_tree(branches)
	_wall()
	_meadow()
	_horizon()


func _mouse(parent: Node3D) -> void:
	var coat := Color("765451")
	_oval(parent, Vector3(0, 0.06, 0), Vector3(0.054, 0.052, 0.09), coat)
	_oval(parent, Vector3(0, 0.06, -0.07), Vector3(0.048, 0.045, 0.06), Color("94726b"))
	_oval(parent, Vector3(0, 0.05, -0.13), Vector3.ONE * 0.012, Color("e79788"))
	for side in [-1, 1]:
		_oval(parent, Vector3(0.035 * side, 0.096, -0.055), Vector3(0.024, 0.026, 0.013), Color("d9988c"))
		_oval(parent, Vector3(0.035 * side, 0.074, -0.10), Vector3.ONE * 0.008, Color("231f30"))
	_stick(parent, Vector3(0, 0.05, 0.07), Vector3(0.025, 0.014, 0.17), 0.007, Color("d9988c"))


func _pear_tree(branches: Array[Marker3D]) -> void:
	var last := Vector3(-1.3, 0, -3.4)
	for marker in branches:
		var arm := marker.get_node("../Surface") as MeshInstance3D
		var bough := CylinderMesh.new()
		bough.radial_segments = 8
		bough.height = 2.6
		bough.top_radius = 0.19
		bough.bottom_radius = 0.23
		bough.material = (arm.mesh as BoxMesh).material
		arm.mesh = bough
		arm.rotation.z = -PI / 2.0
		arm.scale.x = 0.50
		var join := marker.global_position + Vector3(-1.3, -0.08, 0)
		_stick(self, last, join, 0.23, BARK)
		_stick(self, join, join + Vector3(-1.0, 1.5, 0.35), 0.13, BARK)
		_crown(join + Vector3(-1.2, 1.85, 0.35), 1.25)
		last = join
	_stick(self, last, last + Vector3(0.15, 2.4, -0.9), 0.20, BARK)
	_crown(last + Vector3(0.15, 2.65, -0.9), 1.8)


func _crown(center: Vector3, size: float) -> void:
	for i in 6:
		var angle := TAU * i / 6.0
		var offset := Vector3(cos(angle), _rng.randf_range(-0.3, 0.6), sin(angle)) * size * 0.6
		_oval(self, center + offset, Vector3(0.91, 0.75, 0.88) * size, LEAVES[i % 3])
		if size < 2:
			_oval(self, center + offset - Vector3.UP * 0.72 * size, Vector3(0.065, 0.09, 0.065), GOLD)


func _wall() -> void:
	for x in [-4.6, -2.4]:
		for i in 3:
			var height := 0.2 + i * 0.29
			_block(Vector3(x, height / 2.0, 2.6 - i * 0.8), Vector3(0.13, height, 0.13), BARK)
	for row in 3:
		for i in 8:
			var x := 1.625 + i * 0.45
			var pos := Vector3(x, 0.1 + row * 0.2, 2.0)
			var color: Color = LIMESTONE[_rng.randi_range(0, 2)]
			_block(pos, Vector3(0.44, 0.19, 0.37), color)


func _path() -> void:
	_block(Vector3(0, -0.009, -2.0), Vector3(2.15, 0.02, 32), Color("dbb978"))
	for i in 360:
		var x := _rng.randf_range(0.95, 1.22) * (-1 if i % 2 else 1)
		var z := _rng.randf_range(-18, 14)
		var p := Vector3(x, -0.025, z)
		_oval(self, p, Vector3(0.19, 0.03, 0.27), Color("dbb978"))
	for i in 140:
		var p := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-18, 14))
		_oval(self, p, Vector3(0.04, 0.008, 0.025), LIMESTONE[i % 3])


func _meadow() -> void:
	var blade := CylinderMesh.new()
	blade.radial_segments = 3
	blade.top_radius = 0.0
	blade.bottom_radius = 0.014
	blade.height = 0.14
	var blades := MultiMesh.new()
	blades.transform_format = MultiMesh.TRANSFORM_3D
	blades.use_colors = true
	blades.mesh = blade
	blades.instance_count = 48000
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = blades
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color("98aa76")
	batch.material_override = mat
	add_child(batch)
	for i in blades.instance_count / 3:
		var x := _rng.randf_range(1.05, 8.0) * (-1 if i % 2 else 1)
		var pos := Vector3(x, 0.04, _rng.randf_range(-17, 12))
		var yaw := Basis(Vector3.UP, _rng.randf_range(0.0, TAU))
		var color := Color("58733a").lerp(Color("c8c963"), _rng.randf())
		for j in 3:
			var angle := (j - 1) * 0.52
			var blade_basis := yaw * Basis(Vector3.FORWARD, angle)
			var origin := pos + yaw.x * angle * 0.06
			var transform := Transform3D(blade_basis * _rng.randf_range(0.7, 1.5), origin)
			blades.set_instance_transform(i * 3 + j, transform)
			blades.set_instance_color(i * 3 + j, color)
		if i % 103 == 0:
			var top := pos + Vector3.UP * 0.10
			_stick(self, pos, top, 0.006, LEAVES[1])
			_oval(self, top, Vector3(0.05, 0.02, 0.05), MILK if i % 3 else GOLD)
			_oval(self, top + Vector3.UP * 0.016, Vector3.ONE * 0.014, GOLD)


func _horizon() -> void:
	for i in 34:
		var angle := i * TAU / 34.0
		var dir := Vector3(cos(angle), 0, sin(angle))
		var hill := _oval(self, dir * 45.0, Vector3(14, _rng.randf_range(4, 9), 13), Color("688997"))
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pos := Vector3(dir.x * 10, 0, dir.z * 20)
		_oval(self, pos, Vector3(2.0, _rng.randf_range(0.6, 1.5), 2.3), LEAVES[i % 3])
		if i % 3 == 0:
			_stick(self, pos, pos + Vector3.UP * 3, 0.25, BARK)
			_crown(pos + Vector3.UP * 3.8, 2.1)
	for side in [-1, 1]:
		for i in 15:
			var pos := Vector3(side * 7.0, 0.5, 12 - i * 2)
			_block(pos, Vector3(0.14, 1.0, 0.14), BARK)
			for y in [-0.24, 0.24]:
				_block(pos + Vector3(0, y, -1), Vector3(0.08, 0.13, 2), Color("ac7f52"))


func _block(pos: Vector3, size: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_draw_mesh(self, pos, mesh, color)


func _oval(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 9
	mesh.rings = 4
	mesh.radius = 1.0
	mesh.height = 2.0
	var node := _draw_mesh(parent, pos, mesh, color)
	node.scale = size
	return node


func _stick(parent: Node3D, start: Vector3, end: Vector3, radius: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 8
	mesh.top_radius = radius * 0.85
	mesh.bottom_radius = radius
	mesh.height = start.distance_to(end)
	var node := _draw_mesh(parent, (start + end) / 2.0, mesh, color)
	node.quaternion = Quaternion(Vector3.UP, start.direction_to(end))


func _draw_mesh(parent: Node3D, pos: Vector3, mesh: PrimitiveMesh, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	node.position = pos
	parent.add_child(node)
	return node
