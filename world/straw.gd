extends "scenery.gd"
## Brins groupés en une surface. Le centre du nid reste dégagé pour les pattes.

const Places := preload("places.gd")
const GOLD := ["d6a64f", "f7cc6e", "ffe495", "bd8641", "ffda84"]
const BALE := Vector3(1.48, Places.STEP.y, -Places.STEP.z)
var _rng := Seed.rng_for(&"world", &"paille")
var _hay := ShaderMaterial.new()
var _straw := SurfaceTool.new()


func _ready() -> void:
	_hay.shader = preload("shaders/straw.gdshader")
	_straw.begin(Mesh.PRIMITIVE_TRIANGLES)
	_straw.set_normal(Vector3.UP)
	for i in range(1, 4):
		var top := Places.FOOT - Places.BARN + Places.STEP * i
		for layer in i:
			_bale(top - Vector3.UP * (layer + 0.5) * BALE.y)
	for i in 3:
		_bale(Vector3(-3.03, (0.5 + i) * BALE.y, -3.58))
	_bale(Vector3(-3.03, BALE.y / 2, -2.22))
	_bale(Vector3(2.94, Places.BED.y + BALE.y / 2, -3.6))
	_bed(Places.NEST - Places.BARN)
	_bed(Places.BED - Places.BARN)
	_litter()
	var straw := paint("ffffff")
	straw.vertex_color_use_as_albedo = true
	straw.cull_mode = BaseMaterial3D.CULL_DISABLED
	_straw.set_material(straw)
	var batch := mesh_at(_straw.commit(), Vector3.ZERO)
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _bale(center: Vector3) -> void:
	rounded_block(center, BALE - Vector3.ONE * 0.01, "bb853b").material_override = _hay
	solid(center, BALE)
	for side: int in [-1, 1]:
		var tie := center + Vector3.RIGHT * side * 0.407
		rounded_block(tie, Vector3(0.023, BALE.y + 0.015, BALE.z + 0.015), "785339")
	for i in 540:
		var offset := Vector3(_rng.randf() - 0.5, _rng.randf() - 0.5, _rng.randf() - 0.5)
		var axis := i % 3
		offset[axis] = 0.5 if i % 2 else -0.5
		var along := Vector3.BACK if axis == 0 else Vector3.RIGHT
		var across := Vector3.BACK if axis == 1 else Vector3.UP
		along += across * _rng.randf_range(-0.19, 0.19)
		_blade(center + offset * BALE, along * _rng.randf_range(0.04, 0.12), across * 0.006)


func _bed(center: Vector3) -> void:
	clump(center, Vector3(1.43, 0.026, 1.18), "b87933").material_override = _hay
	for i in 21:
		var pos := Vector3.RIGHT.rotated(Vector3.UP, 0.3 * i)
		var bundle := clump(center + pos * Vector3(0.61, 0, 0.50), Vector3(0.23, 0.145, 0.38), "d19c46")
		bundle.rotation.y = 0.3 * i
	for i in 2100:
		var radius := sqrt(_rng.randf())
		var axis := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
		var p := center + axis * Vector3(0.78, 0, 0.68) * radius
		var rim := smoothstep(0.47, 0.74, radius) * (1.0 - smoothstep(0.81, 1.0, radius))
		p.y += 0.014 + _rng.randf() * 0.008 + rim * _rng.randf_range(0.06, 0.095)
		var along := axis.rotated(Vector3.UP, PI / 2 + _rng.randf_range(-0.52, 0.52))
		along.y = rim * _rng.randf_range(-0.33, 0.33)
		_blade(p, along * _rng.randf_range(0.034, 0.158), (axis + Vector3.UP * 0.43) * 0.007)


func _litter() -> void:
	for i in 1100:
		var p := Vector3(_rng.randf_range(-3.7, 3.7), 0.006, _rng.randf_range(-4.3, 4.8))
		var axis := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
		_blade(p, axis * _rng.randf_range(0.03, 0.15), axis.cross(Vector3.UP) * 0.006)


func _blade(p: Vector3, along: Vector3, width: Vector3) -> void:
	_straw.set_color(Color(GOLD[_rng.randi_range(0, GOLD.size() - 1)]).srgb_to_linear())
	_straw.add_vertex(p - along)
	_straw.add_vertex(p + width)
	_straw.add_vertex(p + along)
	_straw.add_vertex(p + along)
	_straw.add_vertex(p - width)
	_straw.add_vertex(p - along)
