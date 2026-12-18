extends Area3D

const Butterfly := preload("res://fauna/butterfly.gd")
const Petals := ["fff1cb", "e8c1f5", "90b5fa", "ffb4a1"]
var _rng := Seed.rng_for(&"fauna", &"decor_demo")
var _blades := ShaderMaterial.new()
var _pieces: Array[Transform3D] = []
var _colors: Array[Color] = []
var _pressure := 0.0
var disturbances := 0


func _ready() -> void:
	_grass()
	for patch: Marker3D in get_tree().get_nodes_in_group(&"flower_patch"):
		for offset: Vector3 in Butterfly.OFFSETS:
			_flower(patch.position + offset, Butterfly.FLOWER_HEIGHT)
	for i in 180:
		var pos := Vector3(_rng.randf_range(-2, 7), 0, _rng.randf_range(-3, 3))
		if absf(pos.z) > 0.6:
			_flower(pos, _rng.randf_range(0.09, 0.25))
	for i in 32:
		var seed := Vector3(_rng.randf_range(-0.032, 0.032), 0.004, _rng.randf_range(-0.03, 0.03))
		_piece(seed, Vector3(0.003, 0.004, 0.008), Color("e2ad58"), _rng.randf() * PI)
	for i in 42:
		var angle := i * TAU / 42.0
		var hill := Vector3(sin(angle) * 20, -3.2, cos(angle) * 20)
		_piece(hill, Vector3(6, _rng.randf_range(5, 9), 6), Color("588084"))
		if cos(angle) < 0.83:
			var bush := Vector3(sin(angle), 0, cos(angle)) * 6.0 + Vector3.RIGHT * 2.0
			_piece(bush, Vector3(1.05, _rng.randf_range(0.6, 1.65), 1.0), Color("40614c"))
	_batch()


func disturb(pos: Vector3, strength: float) -> void:
	disturbances += 1
	_pressure = strength
	_blades.set_shader_parameter("wake", pos)


func _process(delta: float) -> void:
	_pressure = move_toward(_pressure, 0.0, delta * 2.0)
	_blades.set_shader_parameter("strength", _pressure)


func _grass() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 14500:
		var pos := Vector3(_rng.randf_range(-1, 6), 0, _rng.randf_range(-2.0, 2.0))
		if pos.length() < 0.17:
			continue
		var h := _rng.randf_range(0.065, 0.18)
		if absf(pos.z) < 0.11 or pos.length() < 0.69 or (pos.x > 4.3 and absf(pos.z) < 0.72):
			h *= 0.17
		var tint := Color("628436").lerp(Color("d4b853"), _rng.randf()).srgb_to_linear()
		for blade in 4:
			var skew := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
			var width := skew.cross(Vector3.UP) * minf(h * 0.09, 0.009)
			var tip := pos + (Vector3.UP + skew * _rng.randf_range(0.1, 0.65)) * h
			surface.set_color(tint.darkened(0.72))
			surface.add_vertex(pos + width)
			surface.add_vertex(pos - width)
			surface.set_color(tint)
			surface.add_vertex(tip)
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	_blades.shader = preload("res://fauna/tests/blades.gdshader")
	mesh.material_override = _blades
	add_child(mesh)


func _flower(base: Vector3, height: float) -> void:
	var top := base + Vector3.UP * (height - 0.01)
	var scale := height / Butterfly.FLOWER_HEIGHT
	var tint := Color(Petals[_rng.randi_range(0, Petals.size() - 1)])
	_piece((base + top) * 0.5, Vector3(0.004, height * 0.53, 0.004), Color("44753c"))
	_piece(base + Vector3(0.023, height * 0.55, 0), Vector3(0.045, 0.006, 0.014), Color("629b4f"))
	_piece(top, Vector3(0.017, 0.01, 0.017) * scale, Color("ffac2b"))
	for i in 9:
		var angle := i * TAU / 9
		var petal := Vector3.BACK.rotated(Vector3.UP, angle) * 0.028 * scale
		_piece(top + petal, Vector3(0.012, 0.005, 0.022) * scale, tint, angle)


func _piece(pos: Vector3, size: Vector3, tint: Color, yaw := 0.0) -> void:
	_pieces.append(Transform3D(Basis(Vector3.UP, yaw).scaled_local(size), pos))
	_colors.append(tint.srgb_to_linear())


func _batch() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	sphere.material = mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = sphere
	batch.instance_count = _pieces.size()
	for i in _pieces.size():
		batch.set_instance_transform(i, _pieces[i])
		batch.set_instance_color(i, _colors[i])
	var display := MultiMeshInstance3D.new()
	display.multimesh = batch
	add_child(display)
