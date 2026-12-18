extends Node3D

const Ages := preload("ages.gd")
const Cat := preload("res://cat/cat.gd")
const Ronce := preload("res://ronce/ronce.gd")
const MODELS := {
	&"nest": preload("res://assets/chats/chaton/Chaton.tscn"),
	&"kitten": preload("res://assets/chats/chaton/Chaton.tscn"),
	&"young": preload("res://assets/chats/jeune/Jeune.tscn"),
	&"old": preload("res://assets/chats/vieux/Vieux.tscn"),
}

var _handles_close := false


func _enter_tree() -> void:
	if Life.age in [&"nest", &"kitten", &"young"]:
		$Ronce.free()


# World a déjà généré le graphe. La caméra enfant lira la bonne pose dès son _ready.
func _place_cat() -> void:
	var cat: Cat = $Cat
	var spawn := get_tree().get_first_node_in_group(&"cat_spawn") as Marker3D
	if Life.age in [&"nest", &"kitten"]:
		spawn = get_tree().get_first_node_in_group(&"nest_spawn")
	elif Life.age == &"old" and Legacy.life.has("home"):
		var home := get_tree().get_first_node_in_group(Legacy.life.home) as Marker3D
		if home and home.is_in_group(&"sleep_spot"):
			spawn = home
	cat.global_transform = spawn.global_transform
	if Life.age == &"kitten":
		cat.rotation.y = PI
	if Life.age in MODELS:
		cat.model_scene = MODELS[Life.age]
	if Life.age in [&"nest", &"kitten", &"young"]:
		_fit_body(cat, 0.25 if Life.age == &"young" else 0.12)


func _fit_body(cat: Cat, height: float) -> void:
	var body: CollisionShape3D = cat.get_node("Body")
	var shape := body.shape.duplicate() as CylinderShape3D
	var ratio := height / shape.height
	shape.height = height
	shape.radius *= ratio
	body.shape = shape
	body.position.y = height / 2.0
	for part: String in ["Paws", "PawHold", "Grass/Shape"]:
		var node := cat.get_node(part) as Node3D
		node.position *= ratio
		node.scale *= ratio


# Préparer l'arrivée de Ronce avant son _ready et restaurer la planche
# quand la prairie écoute déjà le passage, avant le son et le journal.
func _world_ready() -> void:
	if Life.age != &"adult":
		$World/Ferme/Carton.free()
		$World.ronce_spawn = null
	if Life.age == &"old":
		$World.ronce_spawn = get_tree().get_first_node_in_group(&"cat_bed")
	if "planche" in Legacy.world.get("passages", []):
		var directions: Dictionary = Legacy.world.get("passages_dir", {})
		$World/Planche.lower(directions.get("planche", -1))


func _ready() -> void:
	_handles_close = get_tree().current_scene == self and get_tree().auto_accept_quit
	if _handles_close:
		get_tree().auto_accept_quit = false
	var positions: Dictionary = Legacy.life.get("positions", {})
	if Legacy.life.get("lucien_woken", false):
		$Lucien.recognize_miso()
	if Life.age == &"old":
		_ronce_asleep()
	elif has_node("Ronce"):
		$Ronce.resume_morning(Legacy.life.get("ronce_found_bed", false),
				positions.get("ronce", []))
	for mouse in $Fauna.mice:
		if positions.has(mouse.name):
			var xyz: Array = positions[mouse.name]
			mouse.resume_morning(Vector3(xyz[0], xyz[1], xyz[2]))
	Events.sleep_requested.connect(_hide_help)
	$Cat.apply_floor_snap()
	if Legacy.title_pending and get_tree().current_scene == self:
		_title()
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Legacy.multi_age:
		var ages := Ages.new()
		ages.name = "Ages"
		add_child(ages)


func _ronce_asleep() -> void:
	# Le passage de la planche ne doit plus rappeler Ronce au carton.
	var ronce: Ronce = $Ronce
	ronce.set_physics_process(false)
	Events.passage_opened.disconnect(ronce._opened)
	ronce.found_bed = Legacy.life.get("ronce_found_bed", false)
	if not ronce.found_bed:
		ronce.global_position = Nav.point_position($World.ronce_spawn.get_meta(&"nav_point"))
	ronce._change(&"nap")
	ronce.visual.play(&"sleep")


func _hide_help(cat: Node) -> void:
	if cat == $Cat:
		$HUD/Help.hide()


func _title() -> void:
	$HUD/Help.hide()
	var camera := Camera3D.new()
	add_child(camera)
	var subject: Vector3 = $Cat.global_position + Vector3.UP * 0.21
	var eye := subject + Vector3(-0.88, 0.26, 0.97)
	var side := Basis.looking_at(subject - eye).x
	camera.look_at_from_position(eye, subject - side * 0.42)
	camera.fov = 39
	camera.make_current()
	$Cat.look_at(subject + Vector3(-0.96, -0.21, 0.16))
	$Cat.visual._playback.start(&"sit")
	$Cat.visual._tree.advance(0.5)
	$Hud.age_requested.connect(_start, CONNECT_ONE_SHOT)
	$Hud.show_title()
	get_tree().paused = true


func _start(age: StringName) -> void:
	Legacy.travel.call_deferred(age, true, Seed.game_seed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _handles_close:
		Legacy.quit_game.call_deferred()


func _exit_tree() -> void:
	if _handles_close:
		get_tree().auto_accept_quit = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed(&"help") and Life.age != &"nest":
		$HUD/Help.visible = not $HUD/Help.visible
	elif event is InputEventKey and event.pressed and event.meta_pressed and event.keycode == KEY_Q:
		Legacy.quit_game.call_deferred()
	else:
		return
	get_viewport().set_input_as_handled()
