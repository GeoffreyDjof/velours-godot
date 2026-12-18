extends Node3D

const Ground := preload("terrain.gd")
const Places := preload("places.gd")
const Band := preload("tall_grass.gd")
const Layout := preload("layout.gd")
const Cover := preload("ground_cover.gd")
const COVER: Cover = preload("ground_cover.res")
const GRASS_RANGE := 26.0
const FLOWER_RANGE := 40.0
const PETALS := ["fff6de", "e85152", "a99bee"]
var paths := preload("worn_paths.gd").new()
var _wind := ShaderMaterial.new()
var _tuft: ArrayMesh
var _rng: RandomNumberGenerator


func plant(plan: Layout) -> void:
	_wind.shader = preload("shaders/grass.gdshader")
	_wind.set_shader_parameter("fade_end", GRASS_RANGE)
	_wind.set_shader_parameter("wear", paths.texture)
	var soil: ShaderMaterial = $"../Terrain".material_override
	soil.set_shader_parameter("wear", paths.texture)
	var center := Places.SHELTER
	var radii := paths.SHELTER_RADII
	soil.set_shader_parameter("shelter", Vector4(center.x, center.y, radii.x, radii.y))
	_tuft = _tuft_mesh()
	for origin in COVER.grass:
		var patch := _batch(_tuft, COVER.grass[origin], true)
		patch.position = origin
		add_child(patch)
	_rng = Seed.rng_for(&"world", &"brins")
	for id: StringName in plan.sites.tall_grass:
		_band(plan.points[id])
	_flowers(plan)
	Events.passage_opened.connect(_on_open)


func _physics_process(_delta: float) -> void:
	var cat := get_tree().get_first_node_in_group(&"player_cat") as CharacterBody3D
	if cat and cat.is_on_floor():
		paths.step(cat.global_position)


func _process(_delta: float) -> void:
	paths.flush()


func _on_open(id: StringName) -> void:
	if id == &"planche":
		_wind.set_shader_parameter("flattened", true)


func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_wind)
	st.set_normal(Vector3.UP)
	# Neuf brins jusqu'au fond de la tuile. Les rubans courbes remplissent
	# les interstices au premier plan et se résorbent avant le changement de LOD.
	for i in 22:
		var axis := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var base := axis * (0.03 + i * 0.0085)
		var width := axis.cross(Vector3.UP) * (0.013 + 0.004 * sin(i))
		var h := 0.155 + 0.057 * sin(i * 5.32)
		if i >= 9:
			h *= 0.76
		var point := base + Vector3.UP * h + axis * 0.075
		st.set_uv(Vector2(0, 0 if i < 9 else 1))
		st.set_color(Color(0.35, 0.49, 0.32))
		st.add_vertex(base - width)
		st.add_vertex(base + width)
		if i >= 9:
			var mid := base + Vector3.UP * h * 0.66 + axis * 0.02
			st.set_color(Color(0.87, 0.89, 0.65))
			st.add_vertex(mid + width * 0.7)
			st.add_vertex(mid - width * 0.7)
			var k := 27 + (i - 9) * 5
			for offset in [0, 1, 2, 0, 2, 3, 3, 2, 4]:
				st.add_index(k + offset)
		else:
			for j in 3:
				st.add_index(i * 3 + j)
		st.set_color(Color(1.0, 1.0, 0.76))
		st.add_vertex(point)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [],
			{0.013: PackedInt32Array(range(27))})
	mesh.surface_set_material(0, _wind)
	return mesh


func _batch(mesh: Mesh, buffer: PackedFloat32Array, grass: bool) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.mesh = mesh
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = grass
	@warning_ignore("integer_division")
	multi.instance_count = buffer.size() / (16 if grass else 12)
	multi.buffer = buffer
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = GRASS_RANGE if grass else FLOWER_RANGE
	return node


func _band(origin: Vector3) -> void:
	var area := Band.new()
	area.position = origin
	var buffer := PackedFloat32Array()
	for i in 740:
		var dx := _rng.randf_range(-0.5, 0.5) * Band.SIZE.x
		var dz := _rng.randf_range(-0.5, 0.5) * Band.SIZE.z
		var pos := Ground.at(origin.x + dx, origin.z + dz)
		var h := _rng.randf_range(2.4, 3.8) * (1.0 - smoothstep(0.94, 1.36, absf(dz)) * 0.66)
		var base := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1, h, 1))
		Cover.append_tuft(buffer, base, pos - origin, pos.x, _rng)
	area.setup(_batch(_tuft, buffer, true), _wind)
	add_child(area)


func _flowers(plan: Layout) -> void:
	_rng = Seed.rng_for(&"world", &"petales")
	var groups: Dictionary[Vector3i, PackedFloat32Array] = {}
	for i in 650:
		var x := _rng.randf_range(-54.0, 48.0)
		var z := _rng.randf_range(-31.0, 34.0)
		if i < 140:
			x = _rng.randf_range(-31, -14)
			z = _rng.randf_range(-10, 4)
		var k := _rng.randi_range(0, 2)
		for j in _rng.randi_range(4, 14):
			var p := Vector2(x, z) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * 0.59
			if Ground.path_distance(p.x, p.y) > 0:
				_bloom(groups, k, p.x, p.y, _rng.randf_range(0.58, 1.11))
	for id: StringName in plan.sites.flower_patch:
		var pos := plan.points[id]
		for i in 170:
			var offset := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.16, 1.32)
			_bloom(groups, i % 3, pos.x + offset.x, pos.z + offset.y, _rng.randf_range(1.1, 1.63))
	var wind := _wind.duplicate() as ShaderMaterial
	wind.set_shader_parameter("fade_end", FLOWER_RANGE)
	var meshes: Array[ArrayMesh] = []
	for tint: String in PETALS:
		meshes.append(_flower_mesh(tint, wind))
	for key in groups:
		var flowers := _batch(meshes[key.y], groups[key], false)
		flowers.position = Vector3(key.x, 0, key.z)
		add_child(flowers)


func _bloom(groups: Dictionary[Vector3i, PackedFloat32Array], tint: int,
		x: float, z: float, size: float) -> void:
	var cx := floori((x + 60) / Cover.TILE) * Cover.TILE - 52
	var cz := floori((z + 40) / Cover.TILE) * Cover.TILE - 32
	var key := Vector3i(cx, tint, cz)
	var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size)
	Cover.append_transform(groups.get_or_add(key, PackedFloat32Array()), basis,
			Ground.at(x, z) - Vector3(cx, 0, cz))


func _flower_mesh(tint: String, wind: ShaderMaterial) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(wind)
	st.set_normal(Vector3.UP)
	st.set_color(Color("547735").srgb_to_linear())
	var head := Vector3(0.035, 0.21, 0)
	for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		st.add_vertex(axis * 0.006)
		st.add_vertex(-axis * 0.006)
		st.add_vertex(head)
		st.add_vertex(head * 0.47)
		st.add_vertex(head * 0.69 + axis * 0.072)
		st.add_vertex(head * 0.55 + axis.cross(Vector3.UP) * 0.027)
	var tilt := Basis(Vector3.RIGHT, 0.59)
	for j in 7:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * j / 7)
		var tip := head + tilt * (d * 0.046 + Vector3.UP * 0.01)
		var w := tilt * d.cross(Vector3.UP) * 0.018
		var mid := head.lerp(tip, 0.64)
		st.set_color(Color(tint).srgb_to_linear())
		st.add_vertex(head)
		st.add_vertex(mid - w)
		st.add_vertex(mid + w)
		st.add_vertex(mid - w)
		st.add_vertex(tip - w * 0.5)
		st.add_vertex(mid + w)
		st.add_vertex(mid + w)
		st.add_vertex(tip - w * 0.5)
		st.add_vertex(tip + w * 0.5)
		st.set_color(Color("e59721").srgb_to_linear())
		st.add_vertex(head + tilt * Vector3.UP * 0.012)
		st.add_vertex(head + tilt * d * 0.015)
		st.add_vertex(head + tilt * d.rotated(Vector3.UP, TAU / 7) * 0.015)
	return st.commit()
