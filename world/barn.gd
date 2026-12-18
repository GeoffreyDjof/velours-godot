extends "timber.gd"
## Origine au milieu de l'ancienne grange, faîtage nord-sud.
const EAVES := 3.65
const PITCH := 0.53
const RIDGE := EAVES + 3.9 * PITCH
const BLUE := "476d78"
var _rays := ShaderMaterial.new()
var _shafts: MeshInstance3D
var _bounce: Array[OmniLight3D] = []


func _ready() -> void:
	add_to_group(&"sun_listeners")
	for side: int in [-1, 1]:
		_side(side)
		_gable(side)
		_roof(side)
	_frame()
	_door()
	_loft()
	_ramp()
	_tools()
	_batch_by_material()
	_rays.shader = preload("shaders/sunbeams.gdshader")
	_light_shafts()


# Les rotations des tuiles et des poutres sont définitives à ce stade.
# La paille, les collisions et les rais animés restent indépendants.
func _batch_by_material() -> void:
	var batches: Dictionary[Material, SurfaceTool] = {}
	for piece in get_children():
		if not piece is MeshInstance3D:
			continue
		var material: Material = piece.material_override
		if not batches.has(material):
			var batch := SurfaceTool.new()
			batch.begin(Mesh.PRIMITIVE_TRIANGLES)
			batch.set_material(material)
			batches[material] = batch
		batches[material].append_from(piece.mesh, 0, piece.transform)
		piece.free()
	for batch in batches.values():
		mesh_at(batch.commit(), Vector3.ZERO)


func _side(side: int) -> void:
	var x := side * 3.9
	# La lucarne ouverte regarde la maison. Un chat qui sait bondir peut rentrer.
	for i in 44:
		var z := (i - 21.5) * 0.20
		var gap := 0.061 if i % 7 == 2 else 0.012
		var bottom := 0.0
		if side < 0 and i in range(22, 28):
			bottom = 2.26
			plank(Vector3(x, 0.32, z), Vector3(0.085, 0.64, 0.19), OAK[i % 6])
		var center := Vector3(x, (EAVES + bottom) / 2, z)
		plank(center, Vector3(0.036, EAVES - bottom, 0.20 - gap), OAK[(i * 5 + side) % 6])
	if side > 0:
		solid(Vector3(x, EAVES / 2, 0), Vector3(0.1, EAVES, 8.8))
		return
	solid(Vector3(x, EAVES / 2, -2.2), Vector3(0.1, EAVES, 4.4))
	solid(Vector3(x, EAVES / 2, 2.8), Vector3(0.1, EAVES, 3.2))
	solid(Vector3(x, 0.32, 0.6), Vector3(0.21, 0.64, 1.2))
	solid(Vector3(x, 2.955, 0.6), Vector3(0.11, 1.39, 1.2))
	for y: float in [0.61, 2.29]:
		plank(Vector3(x, y, 0.6), Vector3(0.23, 0.10, 1.48), DARK)
	for z: float in [-0.06, 1.26]:
		plank(Vector3(x, 1.45, z), Vector3(0.16, 1.62, 0.12), DARK)


func _gable(side: int) -> void:
	var z := 4.4 * side
	for i in 40:
		var x := (i - 19.5) * 0.195
		var top := RIDGE - absf(x) * PITCH
		var bottom := 0.0
		if side > 0 and absf(x) < 1.56:
			bottom = 3.03
		if absf(x) < 0.78:
			plank(Vector3(x, (bottom + 3.64) / 2, z), Vector3(0.182, 3.64 - bottom, 0.09), OAK[i % 6])
			bottom = 4.73
		plank(Vector3(x, (top + bottom) / 2, z), Vector3(0.182, top - bottom, 0.09), OAK[i % 6])
	for sign_x: int in [-1, 1]:
		solid(Vector3(sign_x * 2.73, 1.52, z), Vector3(2.34, 3.04, 0.11))
		plank(Vector3(sign_x * 0.81, 4.2, z), Vector3(0.1, 1.23, 0.18), DARK)
	solid(Vector3(0, 3.335, z), Vector3(7.8, 0.61, 0.12))
	if side < 0:
		solid(Vector3(0, 1.52, z), Vector3(3.12, 3.04, 0.11))
	for y: float in [3.62, 4.77]:
		plank(Vector3(0, y, z), Vector3(1.87, 0.13, 0.23), DARK)
	for i in 7:
		var shutter := plank(Vector3((i - 3) * 0.221, 4.19, z), Vector3(0.195, 1.08, 0.06), BLUE)
		shutter.rotation.y = 0.79
	solid(Vector3(0, 4.18, z), Vector3(5, 1.1, 0.12))


func _roof(side: int) -> void:
	var angle := -side * atan(PITCH)
	var center := Vector3(side * 2.22, RIDGE - 2.22 * PITCH, 0)
	solid(center, Vector3(5.04, 0.16, 9.84)).rotation.z = angle
	plank(center, Vector3(5.04, 0.15, 9.84), "674437").rotation.z = angle
	for i in 13:
		var x := (i + 0.5) * 0.345
		var p := Vector3(side * x, RIDGE - x * PITCH + 0.09, 0)
		rounded_block(p, Vector3(0.42, 0.145, 9.89), TILE[i % 4]).rotation.z = angle - side * 0.095
	for z: float in [-4.94, 4.94]:
		plank(center + Vector3.BACK * z, Vector3(5.17, 0.24, 0.15), "704135").rotation.z = angle


func _frame() -> void:
	limb(Vector3(0, RIDGE + 0.1, -5.07), Vector3(0, RIDGE + 0.1, 5.07), 0.145, 0.145, "ac5539")
	for z: float in [-4.39, -1.6, 2.0, 4.39]:
		for side: int in [-1, 1]:
			var x := 3.85 * side
			plank(Vector3(x, 1.81, z), Vector3(0.25, 3.68, 0.25), DARK)
			beam(Vector3(x, 2.49, z), Vector3(2.83 * side, 3.5, z), 0.15)
			beam(Vector3(x, 3.48, z), Vector3(0, RIDGE - 0.17, z), 0.16, "865337")
		plank(Vector3(0, 3.51, z), Vector3(7.9, 0.21, 0.22), DARK)
		plank(Vector3(0, 4.49, z), Vector3(0.17, 2.1, 0.17), DARK)


func _door() -> void:
	var ground := Places.Ground.at(Places.DOOR.x, Places.DOOR.z)
	var base := ground.y - global_position.y
	var low := base + Places.OPENING
	var door := solid(Vector3(0, (3.04 + low) / 2, 4.4), Vector3(3.12, 3.04 - low, 0.105))
	door.add_to_group(&"barn_door")
	door.set_meta(&"clearance", Places.OPENING)
	plank(Vector3(0, 3.1, 4.45), Vector3(3.8, 0.23, 0.30), DARK)
	for side: int in [-1, 1]:
		plank(Vector3(side * 1.62, 1.52, 4.45), Vector3(0.19, 3.04, 0.3), DARK)
		for i in 8:
			var x := side * (0.105 + 0.19 * i)
			var tint: String = ["416677", "4d7380", "527b85", "426782"][i % 4]
			plank(Vector3(x, (3.0 + low) / 2, 4.4), Vector3(0.184, 3.0 - low, 0.10), tint)
		for y: float in [base + 0.37, 2.75]:
			plank(Vector3(side * 0.77, y, 4.49), Vector3(1.51, 0.16, 0.086), "345565")
			rounded_block(Vector3(side * 1.32, y, 4.55), Vector3(0.69, 0.068, 0.037), IRON)
			for d: float in [1.06, 1.38, 1.63]:
				clump(Vector3(side * d, y, 4.57), Vector3.ONE * 0.042, "949488")
		beam(Vector3(side * 1.45, base + 0.47, 4.49), Vector3(side * 0.09, 2.65, 4.49), 0.115, "345565")
		rounded_block(Vector3(side * 0.12, 1.26, 4.5), Vector3(0.14, 0.22, 0.06), IRON)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.061
		ring.outer_radius = 0.081
		mesh_at(ring, Vector3(side * 0.12, 1.18, 4.55), "b49c6d").rotation.x = PI / 2


func _loft() -> void:
	var y := Places.LOFT.y
	var edge := Places.LOFT.z - Places.BARN.z - Places.STEP.z / 2
	var depth := 4.4 + edge
	var z := edge - depth / 2
	solid(Vector3(1.65, y - 0.08, z), Vector3(4.5, 0.16, depth))
	for i in 20:
		var center := Vector3(-0.49 + i * 0.225, y - 0.08, z)
		plank(center, Vector3(0.221, 0.16, depth), OAK[i % 6])
	for x: float in [-0.46, 1.46, 3.68]:
		plank(Vector3(x, y - 0.24, z), Vector3(0.17, 0.19, depth), DARK)
	for back: float in [edge - 0.12, -4.25]:
		var post := Vector3(-0.46, y / 2, back)
		plank(post, Vector3(0.2, y, 0.2), DARK)
		solid(post, Vector3(0.2, y, 0.2))
		beam(Vector3(-0.46, 1.45, back), Vector3(0.24, 2.1, back), 0.14)
	# Petite balustrade côté vide, arrivée des bottes libre.
	for x: float in [-0.46, 0.5, 1.38]:
		plank(Vector3(x, y + 0.34, edge), Vector3(0.09, 0.68, 0.09), DARK)
	for h: float in [0.25, 0.62]:
		plank(Vector3(0.47, y + h, edge), Vector3(2.1, 0.1, 0.1), "865139")
	solid(Vector3(0.47, y + 0.34, edge), Vector3(2.1, 0.68, 0.1))


func _ramp() -> void:
	var a := Places.RAMP_START - Places.BARN
	var b := Places.RAMP_END - Places.BARN
	var slope := atan2(b.y, a.z - b.z)
	var middle := (a + b) / 2
	var length := a.distance_to(b)
	var down := Vector3.DOWN.rotated(Vector3.RIGHT, slope)
	var center := middle + down * 0.042
	solid(center, Vector3(0.74, 0.084, length)).rotation.x = slope
	for i in 4:
		var p := center + Vector3.RIGHT * (i - 1.5) * 0.185
		plank(p, Vector3(0.18, 0.084, length), OAK[i]).rotation.x = slope
	for i in range(1, 16):
		var p := a.lerp(b, i / 16.0)
		plank(p, Vector3(0.74, 0.023, 0.054), "d4a675").rotation.x = slope


func _tools() -> void:
	for i in 2:
		var foot := Vector3(-3.31 + i * 0.41, 0, 2.62 + i * 0.57)
		var top := foot + Vector3(-0.39, 1.63, -0.07)
		limb(foot, top, 0.035, 0.029, "cea064")
		if i == 0:
			rounded_block(foot + Vector3.UP * 0.1, Vector3(0.055, 0.23, 0.25), IRON)
			continue
		rounded_block(foot, Vector3(0.07, 0.06, 0.6), DARK)
		for j in 9:
			var p := foot + Vector3.BACK * (j - 4) * 0.067
			limb(p, p + Vector3(0.11, 0.02, 0), 0.014, 0.01, IRON)
	var wheel := TorusMesh.new()
	wheel.inner_radius = 0.51
	wheel.outer_radius = 0.61
	var hub := Vector3(-2.51, 0.6, 4.20)
	mesh_at(wheel, hub, DARK).rotation.x = PI / 2
	limb(hub, hub + Vector3.FORWARD * 0.21, 0.105, 0.09, "b58851")
	for i in 12:
		var rim := hub + Vector3.UP.rotated(Vector3.FORWARD, TAU * i / 12) * 0.54
		limb(hub, rim, 0.027, 0.021, "b58851")


func _light_shafts() -> void:
	var beams := SurfaceTool.new()
	beams.begin(Mesh.PRIMITIVE_TRIANGLES)
	beams.set_material(_rays)
	for i: int in [9, 16, 23, 30, 37]:
		var z := (i - 21.5) * 0.20
		for h: float in [1.32, 2.67, 3.19]:
			for uv: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE,
					Vector2.ONE, Vector2.DOWN, Vector2.ZERO]:
				beams.set_uv(uv)
				beams.add_vertex(Vector3(-3.87, h + (uv.x - 0.5) * 0.46, z))
	_shafts = mesh_at(beams.commit(), Vector3.ZERO)
	_shafts.extra_cull_margin = 5.0
	_shafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for p: Vector3 in [Places.NEST, Places.BED]:
		var glow := OmniLight3D.new()
		glow.position = p - Places.BARN + Vector3(0, 0.76, 0.48)
		glow.omni_range = 2.5
		glow.light_color = Color("ffce88")
		glow.omni_attenuation = 0.75
		add_child(glow)
		_bounce.append(glow)


func set_sun(sun: DirectionalLight3D) -> void:
	if not is_instance_valid(_shafts):
		return
	var direct := sun.basis.z
	_shafts.visible = direct.x < -0.22 and direct.y > 0.3
	_rays.set_shader_parameter("toward_sun", direct)
	_rays.set_shader_parameter("sunlight", sun.light_color)
	var energy := smoothstep(0.65, 2.15, sun.light_energy)
	for glow in _bounce:
		glow.light_energy = 0.73 * energy
