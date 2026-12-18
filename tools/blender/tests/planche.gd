extends Node3D
## Banc d'essai dans le monde du jeu. Sans --out, ouvre le nid en temps réel.

const COUR := Vector3(-21.68, 0, -6.88)
const GRANGE := Vector3(-4.05, 0, -12.47)
const CHEMIN := Vector3(-23.04, 0, -5.92)
@onready var stage: Node3D = $Plateau
@onready var camera: Camera3D = $Camera
var output := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
	get_viewport().msaa_3d = Viewport.MSAA_4X
	_nest()
	if output.is_empty():
		return
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error(output)
		get_tree().quit(1)
		return
	await _save("01_nid")
	_frame(COUR, Vector3(0, .28, 1.3), .24)
	_actor("miso", "idle", .21, 43, -.17, -.08)
	_actor("chaton", "idle", .38, -30, .21, .08)
	await _save("02_echelle")
	_frame(COUR, Vector3(0, .26, .91), .187)
	_actor("jeune", "idle", .51, 53)
	await _save("03_jeune")
	_frame(COUR, Vector3(0, .32, 1.21), .235)
	_actor("vieux", "idle", .4, 57)
	await _save("04_vieux")
	_frame(CHEMIN, Vector3(0, .34, 1.47), .255)
	_actor("renard", "idle", .14, -61)
	await _save("05_renard_jour")
	$World/Lumiere.set_phase(Clock.NIGHT)
	await _save("06_renard_nuit")
	_frame(COUR, Vector3(0, .39, 1.78), .236)
	_actor("miso", "idle_alt", .05, 81, -.34)
	_actor("matou", "threat", .38, -76, .34)
	await _save("07_duel")
	var view := Vector3(0, .5, sqrt(225 - .25)).rotated(Vector3.UP, deg_to_rad(44))
	_frame(GRANGE, view + Vector3.UP * .31, .31, 54)
	_actor("mere", "idle", .28, -10)
	await _save("08_mere_15m")
	_frame(GRANGE, view + Vector3.UP * .31, .31, 54)
	_actor("mere", "walk", .45, 205)
	await _save("09_suivre_15m")
	_frame(GRANGE, Vector3(0, .16, .60), .087, 32)
	_straw()
	_actor("frere", "idle", .78, 24, -.167, -.005)
	_actor("chaton", "idle", .27, -10, 0, .05)
	_actor("soeur", "idle", .42, -39, .165, -.018)
	await _save("10_portee")
	_frame(COUR, Vector3(0, .35, 1.52), .286)
	_actor("miso", "idle", .21, 54, -.31)
	_actor("mere", "idle", .28, -54, .31)
	await _save("11_miso_mere")
	_frame(GRANGE, Vector3(0, .27, 1.24), .25)
	_actor("matou", "idle", .28, -27)
	await _save("matou_oreille")
	await _gestures()
	await _sheet("planche", "La famille de Miso et le renard", 3, {
		"01_nid": "Le nid", "10_portee": "La portée", "02_echelle": "Six semaines et trois ans",
		"03_jeune": "Premier printemps", "04_vieux": "Treize ans", "07_duel": "Le gros matou",
		"05_renard_jour": "Renard de jour", "06_renard_nuit": "Renard de nuit",
		"09_suivre_15m": "La mère à 15 m  ·  détail ×4",
	})
	await _sheet("gestes", "Les gestes et les allures", 4, {
		"chaton_crawl": "crawl", "chaton_knead": "knead", "chaton_suckle": "suckle",
		"chaton_play_pounce": "play_pounce", "mere_paw_raised": "paw_raised",
		"mere_carry_mouse": "carry_mouse", "mere_lie_nursing": "lie_nursing", "matou_threat": "threat",
		"renard_idle": "idle", "renard_walk": "walk", "renard_trot": "trot", "renard_sniff": "sniff",
		"renard_pounce": "pounce", "renard_flee": "flee", "vieux_walk": "walk · vieux Miso",
		"vieux_knead": "knead · vieux Miso",
	})
	get_tree().quit()


func _nest() -> void:
	_frame(GRANGE, Vector3(0, .751, .558), .059, 39)
	_straw()
	_actor("mere", "lie_nursing", .16, -90, -.085, -.084)
	_actor("chaton", "suckle", .1, 172, -.12, .123)
	_actor("frere", "crawl", .43, -101, .20, .178)
	_actor("soeur", "knead", .72, -155, -.006, .135)


func _gestures() -> void:
	_frame(GRANGE, Vector3(.26, .219, .28), .05, 32)
	camera.look_at_from_position(GRANGE + Vector3(.23, .18, .185), GRANGE + Vector3(-.111, .049, .08))
	_straw()
	_actor("mere", "lie_nursing", .16, -90, -.085, -.084)
	_actor("chaton", "suckle", .1, 172, -.12, .123)
	await _save("chaton_suckle")
	_kitten("crawl", .23, -69, Vector3(0, .17, .426), .052)
	await _save("chaton_crawl")
	_kitten("knead", .73, -32, Vector3(0, .23, .36), .042)
	await _save("chaton_knead")
	_kitten("play_pounce", .53, -37, Vector3(0, .16, .49), .07)
	await _save("chaton_play_pounce")
	_kitten("idle", .23, -37, Vector3(0, .16, .43), .091)
	await _save("chaton_idle")
	for clip: String in ["paw_raised", "carry_mouse", "lie_nursing", "walk"]:
		var lying := clip == "lie_nursing"
		_frame(GRANGE, Vector3(0, .80 if lying else .31, 1.12 if lying else 1.47), .081 if lying else .292)
		if lying:
			_straw()
		_actor("mere", clip, .33, -89 if lying else -48)
		await _save("mere_" + clip)
	for clip: String in ["idle", "walk", "trot", "sniff", "pounce", "flee"]:
		_frame(CHEMIN, Vector3(0, .43, 1.60), .234)
		_actor("renard", clip, .49 if clip == "pounce" else (.30 if clip == "trot" else .18), 60)
		await _save("renard_" + clip)
	_frame(COUR, Vector3(0, .27, 1.12), .20)
	_actor("matou", "threat", .41, -52)
	await _save("matou_threat")
	_frame(COUR, Vector3(0, .28, 1.12), .18)
	_actor("vieux", "walk", .26, 74)
	await _save("vieux_walk")
	_frame(COUR, Vector3(0, .34, .94), .13)
	_actor("vieux", "knead", .24, -45)
	await _save("vieux_knead")


func _kitten(clip: String, phase: float, yaw: float, eye: Vector3, height: float) -> void:
	_frame(GRANGE, eye, height, 34)
	_straw()
	_actor("chaton", clip, phase, yaw)


func _frame(origin: Vector3, eye: Vector3, height: float, angle := 30.0) -> void:
	for child in stage.get_children():
		child.free()
	stage.position = origin
	$World/Lumiere.set_phase(Clock.DAY)
	camera.fov = angle
	camera.look_at_from_position(origin + eye, origin + Vector3.UP * height)
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = eye.length() < 3
	lens.dof_blur_far_distance = eye.length() * 1.45
	lens.dof_blur_far_transition = 2.0
	lens.dof_blur_amount = .24
	camera.attributes = lens


func _actor(id: String, clip: String, t: float, yaw: float, x := 0.0, z := 0.0) -> void:
	var category := "faune" if id == "renard" else "chats"
	var file := "res://assets/%s/%s/%s.tscn" % [category, id, id.capitalize()]
	if id == "miso":
		file = "res://assets/chats/miso/miso.glb"
	var actor := (load(file) as PackedScene).instantiate() as Node3D
	stage.add_child(actor)
	actor.position = Vector3(x, 0, z)
	actor.rotation_degrees.y = yaw
	var player := actor.get_node("AnimationPlayer") as AnimationPlayer
	player.play(clip)
	player.seek(player.current_animation_length * t, true)
	if not output.is_empty():
		player.pause()


func _straw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 15
	var straw := MultiMesh.new()
	straw.transform_format = MultiMesh.TRANSFORM_3D
	straw.use_colors = true
	straw.mesh = BoxMesh.new()
	straw.instance_count = 2200
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1
	straw.mesh.material = mat
	var colors := [Color("a46129"), Color("bd7e32"), Color("d59e4b"), Color("e8c176"), Color("925022")]
	for i in straw.instance_count:
		var a := rng.randf_range(-PI, PI)
		var r := sqrt(rng.randf())
		var rim := smoothstep(.60, .98, r)
		var pos := Vector3(.52 * r * sin(a), .002 + rim * .041, .36 * r * cos(a))
		pos.y += rng.randf_range(-.002, .003)
		var size := Vector3(rng.randf_range(.04, .16), .0021, rng.randf_range(.002, .006))
		var yaw := -a + rng.randf_range(-1.6, 1.6) * (1 - .78 * rim)
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, rng.randf_range(-.3, .3) * rim)
		straw.set_instance_transform(i, Transform3D(basis * Basis.from_scale(size), pos))
		straw.set_instance_color(i, colors[rng.randi_range(0, colors.size() - 1)])
	var bed := MultiMeshInstance3D.new()
	bed.multimesh = straw
	stage.add_child(bed)


func _save(id: String) -> void:
	for i in 5:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image.get_size() != Vector2i(1920, 1080) or image.save_png(output.path_join(id + ".png")) != OK:
		push_error("Échec de la capture " + id)
		get_tree().quit(1)
		return
	print(id, " · ", image.get_size())


func _sheet(file: String, title: String, columns: int, labels: Dictionary) -> void:
	var board := ColorRect.new()
	board.color = Color("251e28")
	board.size = Vector2(1920, 1080)
	add_child(board)
	var tile := Vector2i(576, 324) if columns == 3 else Vector2i(432, 243)
	var start := (1920 - columns * tile.x - (columns - 1) * 12) / 2
	_label(board, title, Vector2(start, 13), 32, "ffefd9")
	_label(board, "VELOURS  3D    /    FAUNE", Vector2(1920 - start - 246, 23), 18, "f1b672")
	var i := 0
	for id: String in labels:
		var frame := Image.load_from_file(output.path_join(id + ".png"))
		if id == "09_suivre_15m":
			frame = frame.get_region(Rect2i(720, 405, 480, 270))
		frame.resize(tile.x, tile.y, Image.INTERPOLATE_LANCZOS)
		var photo := TextureRect.new()
		photo.texture = ImageTexture.create_from_image(frame)
		photo.position = Vector2(start + i % columns * (tile.x + 12), 67 + (i / columns) * (tile.y + 9))
		board.add_child(photo)
		_label(photo, labels[id], Vector2(10, 9), 17, "fff6e8")
		i += 1
	await _save(file)
	board.free()


func _label(parent: Control, text: String, pos: Vector2, size: int, color: String) -> void:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(color))
	if parent is TextureRect:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("251e28e0")
		style.set_corner_radius_all(4)
		style.set_content_margin_all(5)
		label.add_theme_stylebox_override("normal", style)
	parent.add_child(label)
