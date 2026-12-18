extends "scenery.gd"

const COVER := preload("ground_cover.res")
const Layout := preload("layout.gd")
const Ground := preload("terrain.gd")
const PEAR := preload("PearTree.tscn")
const TREE := preload("res://assets/arbres/commun/commun.glb")
const POPLAR := preload("res://assets/arbres/bosquet/bosquet.glb")
const BUSH := preload("res://assets/vegetation/buisson/buisson.glb")
const LEAF := ["326463", "457652", "709a4b", "92b344", "bad453"]
const STONE := ["99897a", "b19e88", "ab9984", "cabba3"]
var _crowns: Dictionary[bool, ArrayMesh] = {}
var _rng: RandomNumberGenerator
var _shade := Image.create(240, 160, false, Image.FORMAT_RGBA8)
var _brushes: Dictionary[int, Image] = {}


func build(plan: Layout) -> void:
	_shade.fill(Color.BLACK) # Fond opaque pour conserver le dégradé après conversion en R8.
	for id: StringName in plan.sites.pear:
		var p := plan.points[id]
		var pear := model(PEAR, Ground.at(p.x + 1.1, p.z + 1.56), 1.0)
		pear.add_to_group(&"pear_tree")
		_shade_ground(pear.position, 2.8)
	_rng = Seed.rng_for(&"world", &"haies")
	_hedge(-38, 6, false, plan.sites.breaches, Layout.GAPS)
	_hedge(-28, -15, true, [], [-21])
	_hedge(-9, 11, true, [], [-4, 4])
	_hedge(18, 28, true, [], [22])
	_wall(Vector2(8, -15), Vector2(8, -10.98))
	_wall(Vector2(8, 12.98), Vector2(8, 18))
	# Sur la butte, le pied du saut est 83 cm plus bas que la réception.
	_wall(Vector2(-38, 8), Vector2(-32, 8), 2)
	_orchard()
	_woodland()
	_horizon()
	_edges()
	_pebbles()
	_food_and_shelter(plan)
	_shade_ground(Vector3(-22, 0, -14), 6.2)
	_shade_ground(Layout.Places.BARN, 5.1)
	_shade_ground(Layout.Places.shelter(), 1.5)
	_shade.convert(Image.FORMAT_R8)
	var soil := $"../Terrain".material_override as ShaderMaterial
	soil.set_shader_parameter("shade", ImageTexture.create_from_image(_shade))


# Ombres de contact sur le relief, encore lisibles au-delà des cascades du soleil.
func _shade_ground(pos: Vector3, radius: float) -> void:
	var center := Vector2i((Vector2(pos.x + 60, pos.z + 40) * 2.0).round())
	var r := ceili(radius * 2.0)
	if not _brushes.has(r):
		var brush := COVER.shadow.duplicate() as Image
		brush.resize(2 * r, 2 * r, Image.INTERPOLATE_BILINEAR)
		_brushes[r] = brush
	_shade.blend_rect(_brushes[r], Rect2i(0, 0, 2 * r, 2 * r), center - Vector2i(r, r))


func _hedge(start: int, end: int, vertical: bool, gaps: Array, holes: Array) -> void:
	# La planche ferme le cinquième passage. Les autres trous ne laissent passer qu'une souris.
	var cursor := float(start)
	for n in range(start, end):
		if n not in gaps and n not in holes and (vertical or n != 2):
			continue
		var width := 0.68 if not vertical and n == 2 else 1.0
		_hedge_section(cursor, n - width, vertical, false)
		if n not in gaps and n in holes:
			_hedge_section(n - width, n - 0.25, vertical, false)
			_hedge_section(n - 0.25, n + 0.25, vertical, true)
			_hedge_section(n + 0.25, n + width, vertical, false)
		cursor = n + width
	_hedge_section(cursor, end, vertical, false)


func _hedge_section(start: float, end: float, vertical: bool, tunnel: bool) -> void:
	var count := ceili((end - start) / 1.35)
	for i in count:
		var width := (end - start) / count
		var mid := start + width * (i + 0.5)
		var pos := Ground.at(8, mid) if vertical else Ground.at(mid, 0)
		var h := _rng.randf_range(1.69, 1.98)
		var y := 0.20 if tunnel else -0.22
		var size := Vector3(1.24, h - y, width) if vertical else Vector3(width, h - y, 1.24)
		solid(pos + Vector3.UP * (h + y) * 0.5, size)
		_shade_ground(pos, 1.8)
		_leaf_mass(pos, size, h, vertical, tunnel)
		if i % 3 == 1:
			model(BUSH, pos + Vector3.UP * 0.10, 0.99, mid)


func _leaf_mass(pos: Vector3, size: Vector3, h: float, vertical: bool, tunnel: bool) -> void:
	var side := Vector3.RIGHT if vertical else Vector3.BACK
	var along := side.cross(Vector3.UP)
	var width := size.z if vertical else size.x
	var base := 0.20 if tunnel else -0.16
	var core := pos + Vector3.UP * (0.5 * (base + h) - 0.09)
	block(core, size * Vector3(0.90, 0.80, 0.90), LEAF[1])
	for j in 3:
		var lift := base + (h - base) * (0.16 + j * 0.315)
		var puff := pos + Vector3.UP * lift
		var diam := Vector3(1.68, 1.30, width * 1.61) if vertical else Vector3(width * 1.61, 1.30, 1.68)
		foliage(puff, diam, LEAF[j + 1]).rotation.y = sin(pos.x + pos.z + j) * 0.18
		for s: int in [-1, 1]:
			var center := puff + side * s * 0.61 + along * width * _rng.randf_range(-0.24, 0.24)
			var radius := _rng.randf_range(0.50, 0.84)
			foliage(center, Vector3(radius, radius, radius), LEAF[j + _rng.randi_range(0, 2)]).rotation.y = lift
	if tunnel:
		clump(pos + Vector3.UP * 0.13, Vector3(0.45, 0.36, 1.45) if not vertical else Vector3(1.45, 0.36, 0.45), "293d36")


func _wall(a: Vector2, b: Vector2, buried_rows := 0) -> void:
	var dir := (b - a).normalized()
	var count := ceili(a.distance_to(b) / 0.64)
	var step := a.distance_to(b) / count
	for i in count:
		var p := a + dir * (i + 0.5) * step
		var pos := Ground.at(p.x, p.y) - Vector3.UP * (buried_rows * 0.185)
		solid(pos + Vector3.UP * 0.28, Vector3(step, 0.89, 0.48)).rotation.y = -dir.angle()
		for j in 4:
			var center := pos + Vector3.UP * (j * 0.185 + 0.05)
			var stone := rounded_block(center, Vector3(step - 0.012, 0.18, 0.46 + j * 0.021), STONE[_rng.randi_range(0, 3)])
			stone.rotation.y = -dir.angle() + _rng.randf_range(-0.04, 0.04)


func _tree(x: float, z: float, height: float, slim: bool) -> void:
	var p := Ground.at(x, z)
	_shade_ground(p, height * 0.69)
	var factor := height / (5.56 if slim else 2.48)
	var tree := model(POPLAR if slim else TREE, p - Vector3.UP * 0.08, factor, _rng.randf() * TAU)
	var mesh := tree.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	if not _crowns.has(slim):
		_crowns[slim] = Foliage.new().tree(mesh.mesh, slim)
		var leaves := leaf_paint("729f66" if slim else "83a657")
		leaves.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		leaves.distance_fade_min_distance = 0.85
		leaves.distance_fade_max_distance = 1.20
		_crowns[slim].surface_set_material(1, leaves)
	mesh.mesh = _crowns[slim]
	solid(p + Vector3.UP * 1.33, Vector3(0.39, 3.2, 0.39))


func _orchard() -> void:
	_rng = Seed.rng_for(&"world", &"verger")
	for x: float in [-35, -28, -20.5, -12.9, -5.7, 5.2]:
		for z: float in [7.6, 17.9, 26.7]:
			if x < -31 and z < 9:
				continue
			_tree(x + _rng.randf_range(-0.43, 0.43), z + _rng.randf_range(-0.48, 0.48),
					_rng.randf_range(3.2, 5.8), false)
	for p: Vector2 in [Vector2(-28, -14), Vector2(-15, -16), Vector2(-9, -26),
			Vector2(-32, -8), Vector2(4, -14), Vector2(-12, -12.1), Vector2(17, 15), Vector2(35, 18)]:
		_tree(p.x, p.y, _rng.randf_range(4.2, 7.4), p.x > 0)


func _woodland() -> void:
	_rng = Seed.rng_for(&"world", &"lisiere")
	for i in 235:
		var x := _rng.randf_range(-59, 59)
		var z := _rng.randf_range(34.1, 39.9)
		if i % 3 == 0:
			z = -z
		if i % 5 == 0:
			x = _rng.randf_range(-59, -54)
			z = _rng.randf_range(-37, 37)
		_tree(x, z, _rng.randf_range(4.2, 11.6), i % 3 != 0)
	for i in 70:
		var x := _rng.randf_range(-56, 56)
		var z := _rng.randf_range(32.7, 35.8)
		model(BUSH, Ground.at(x, z), _rng.randf_range(0.59, 1.75), x)


func _horizon() -> void:
	var hills := mesh_at(preload("res://look/hills.gd").mesh(), Vector3.ZERO)
	hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _edges() -> void:
	# Les collines restent inaccessibles. Le talus extérieur cache la tranche du terrain.
	for s: int in [-1, 1]:
		solid(Vector3(60.2 * s, 3, 0), Vector3(0.4, 13, 81))
		solid(Vector3(0, 3, 40.2 * s), Vector3(121, 13, 0.4))
		for z in range(-40, 41, 5):
			var p := Ground.at(60 * s, z) + Vector3(s * 5, -1.5, 0)
			clump(p, Vector3(15, 5, 13), "a8ad63")
	block(Vector3(0, -3.2, 0), Vector3(250, 1, 220), "859460").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _pebbles() -> void:
	var rng := Seed.rng_for(&"world", &"galets")
	var stones := MultiMesh.new()
	stones.transform_format = MultiMesh.TRANSFORM_3D
	stones.mesh = Volumes.cushion()
	stones.use_colors = true
	stones.instance_count = 620
	for i in stones.instance_count:
		var x := rng.randf_range(-57, 57)
		var z := Ground.lane(x) + rng.randf_range(0.63, 1.17) * (-1 if i % 2 else 1)
		var size := rng.randf_range(0.035, 0.14)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, 0.39, 0.69) * size)
		stones.set_instance_transform(i, Transform3D(basis, Ground.at(x, z)))
		stones.set_instance_color(i, Color(STONE[i % STONE.size()]).srgb_to_linear())
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = stones
	batch.material_override = paint("ffffff")
	batch.material_override.vertex_color_use_as_albedo = true
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)


func _food_and_shelter(plan: Layout) -> void:
	for id: StringName in plan.sites.food_spot:
		var pos := plan.points[id]
		for i in 14:
			var offset := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * i * 0.032
			var fruit := Ground.at(pos.x + offset.x, pos.z + offset.z)
			clump(fruit + Vector3.UP * 0.058, Vector3(0.125, 0.139, 0.13), "dbac4b" if i % 2 else "b5a239")
	for id: StringName in plan.sites.burrow:
		var pos := plan.points[id]
		clump(pos, Vector3(0.86, 0.4, 0.79), "805937")
		clump(pos + Vector3(0, 0.1, 0.21), Vector3(0.28, 0.24, 0.29), "392b29")
