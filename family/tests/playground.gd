extends "fixture.gd"
## Avec --out=… enregistre les six tableaux. Sans argument, montre la patte.
const Meadow := preload("res://fauna/tests/meadow.gd")
const Scenes := [&"01_retour", &"02_patte", &"03_paille", &"04_breche", &"05_porte", &"06_matou"]
var _out := ""
var _rng := Seed.rng_for(&"family", &"decor")
@onready var camera: Camera3D = $Camera
@onready var sun: DirectionalLight3D = $Sun


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	get_viewport().msaa_3d = Viewport.MSAA_4X
	camera.environment = preload("res://look/campagne.tres").duplicate()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("d9e3ea")
	camera.environment.ambient_light_color = Color("bfcef0")
	camera.environment.ambient_light_energy = 0.68
	camera.environment.fog_light_color = Color("a6c5cc")
	camera.attributes = CameraAttributesPractical.new()
	if _out.is_empty():
		_paw()
		return
	DirAccess.make_dir_recursive_absolute(_out)
	for i in Scenes.size():
		var compose: Callable = [_turn, _paw, _drop, _gap, _fox, _rivals][i]
		compose.call()
		for frame in 20:
			await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		var path := _out.path_join(Scenes[i] + ".png")
		if shot.get_size() != Vector2i(1920, 1080) or shot.save_png(path) != OK:
			push_error(path)
			get_tree().quit(1)
			return
		if shot.save_jpg(_out.path_join(Scenes[i] + ".jpg"), 0.94) != OK:
			get_tree().quit(1)
			return
		print("Capture · ", path)
	get_tree().quit()


func _view(focus: Vector3, offset: Vector3, fov := 31.0) -> void:
	camera.fov = fov
	camera.look_at_from_position(focus + offset, focus)
	var lens := camera.attributes as CameraAttributesPractical
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_distance = offset.length() + 0.38
	lens.dof_blur_far_transition = 1.6
	lens.dof_blur_amount = 0.09
	for child in family.litter.siblings:
		child.hide()
	for butterfly in fauna.butterflies:
		butterfly.hide()
	_box(Vector3(0, -0.02, 0), Vector3(30, 0.04, 30), "a39960")
	var meadow := Meadow.new()
	garden.add_child(meadow)
	if focus.x > 2.0:
		meadow.scale.y = 0.20
		meadow.position.y = -0.01
	else:
		meadow.position.y = -0.26 if focus.z < -1.0 else -0.115
	if fox and fox.state != Fox.State.DOOR:
		fox.hide()


func _miso(pos: Vector3, target: Vector3, clip: StringName) -> void:
	cat.position = pos
	cat.look_at(Vector3(target.x, pos.y, target.z), Vector3.UP, true)
	var model := preload("res://assets/chats/chaton/Chaton.tscn").instantiate()
	cat.add_child(model)
	model.get_node("AnimationPlayer").play(clip)


func _turn() -> void:
	start()
	mouse._hide()
	mouse._timer = 60.0
	until(func() -> bool: return mother.state == Mother.State.LOOK)
	steps(0.44)
	var pos := mother.position
	_miso(pos + Vector3(0.13, 0, -0.79), pos, &"walk")
	_view(pos + Vector3(0, 0.21, -0.31), Vector3(1.49, 0.11, -0.72))
	_fence(-1.6)


func _paw() -> void:
	meal(false)
	steps(0.45)
	_miso(Vector3(0.27, 0, 0.63), mouse.position, &"idle")
	_view(Vector3(0, 0.20, 0.41), Vector3(1.34, 0.105, -0.26))
	_fence(-1.6)


func _drop() -> void:
	release_mouse()
	steps(0.033)
	_miso(mouse.position + Vector3(0.08, 0, 0.31), mouse.position, &"pounce_ready")
	_view(mouse.position + Vector3(0, 0.23, -0.13), Vector3(1.56, 0.21, 0.24))
	_fence(-1.1)
	_straw(mouse.position)


func _gap() -> void:
	start()
	mother.position = Vector3(4, 0, -0.4)
	mouse.hear(Vector3.ZERO, 7.0, &"run")
	until(func() -> bool: return mother.state == Mother.State.WAIT)
	until(func() -> bool: return mouse.position.x > 2.26, 0.7)
	_view(GAP + Vector3(-0.18, 0.18, 0), Vector3(-0.5, 0.14, 1.86), 29.0)
	_hedge()


func _fox() -> void:
	start()
	Clock.advance(400.0)
	cat.position = NEST
	until(func() -> bool: return fox.state == Fox.State.DOOR)
	steps(0.6)
	mother.hide()
	_miso(DOOR + Vector3(0.23, 0, -0.035), NEST, &"crawl")
	_view(DOOR + Vector3(0, 0.18, 0.51), Vector3(1.95, 0.02, 0.98), 27.0)
	_dusk()
	for i in range(-9, 10):
		var pos := DOOR + Vector3(i * 0.23, 1.19, 0)
		_box(pos, Vector3(0.227, 2, 0.065), ["88573d", "855338", "925e40"][posmod(i, 3)])
	_box(DOOR + Vector3(0, 0.34, 0.05), Vector3(4, 0.103, 0.06), "68382c")
	_straw(DOOR)


func _rivals() -> void:
	start(&"young")
	Clock.advance(Clock.DAY_SECONDS + young.visit_time)
	until(func() -> bool: return young.passage == Young.Passage.FACING)
	steps(0.42)
	_view(GAP + Vector3(-0.42, 0.21, 0), Vector3(-0.29, 0.15, 1.98), 30.0)
	family.litter.brother.show()
	_hedge()


func _dusk() -> void:
	sun.rotation_degrees = Vector3(-24, 69, 0)
	sun.light_color = Color("ffbc8f")
	sun.light_energy = 1.82
	camera.environment.ambient_light_color = Color("a5b1ff")
	camera.environment.ambient_light_energy = 0.48


func _hedge() -> void:
	for sign_z in [-1, 1]:
		for i in 12:
			var leaf := MeshInstance3D.new()
			var shape := SphereMesh.new()
			shape.radial_segments = 8
			shape.rings = 4
			shape.radius = _rng.randf_range(0.22, 0.36)
			shape.height = _rng.randf_range(0.54, 1.13)
			leaf.mesh = shape
			leaf.position = GAP + Vector3(_rng.randf_range(0, 0.72), 0.18, sign_z * _rng.randf_range(1.01, 1.45))
			if sign_z > 0:
				leaf.position.x += 0.26
			_tint(leaf, ["456442", "71843d", "365844"][i % 3])
	_fence(4.5)


func _fence(x: float) -> void:
	for i in range(-8, 8):
		_box(Vector3(x, 0.35, i * 0.94), Vector3(0.10, 0.8, 0.1), "785441")
	for h: float in [0.27, 0.59]:
		_box(Vector3(x, h, 0), Vector3(0.06, 0.12, 14), "a0724c")


func _straw(center: Vector3) -> void:
	_box(center, Vector3(3.2, 0.005, 4), "bb894f")
	for i in 680:
		var pos := center + Vector3(_rng.randf_range(-1, 1), 0.004, _rng.randf_range(-1.4, 1.4))
		var stalk := _box(pos, Vector3(0.009, 0.005, _rng.randf_range(0.04, 0.23)),
			["edbd63", "dba354", "ffda89", "bd8146"][i % 4])
		stalk.rotation.y = TAU * _rng.randf()


func _box(pos: Vector3, size: Vector3, color: String) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.position = pos
	_tint(mesh, color)
	return mesh


func _tint(mesh: MeshInstance3D, color: String) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = 1.0
	mesh.material_override = mat
	garden.add_child(mesh)
