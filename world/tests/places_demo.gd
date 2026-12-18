extends Node3D
## godot --windowed --resolution 1920x1080 res://world/tests/Places.tscn -- --seed=1234
## Terrain photo. La scène ajoute les animaux au décor de World.

const Places := preload("../places.gd")
const OUT := "res://build/lieux/"
@onready var camera: Camera3D = $Camera


func _ready() -> void:
	get_window().borderless = true
	get_window().size = Vector2i(1920, 1080)
	Clock.time_scale = 0
	DirAccess.make_dir_recursive_absolute(OUT)
	_view(Vector3(-10.7, 1.21, -5.3), Vector3(-4, 2.6, -16), 44)
	await _save("01-cour")
	_view(Vector3(-3.43, 0.86, -19.21), Vector3(-6.43, 1.25, -16.22), 66)
	await _save("02-interieur")
	_view(Vector3(-6.34, 1.04, -14.86), Vector3(-2.27, 1.17, -18.08), 65)
	await _save("08-montee")
	var nest: Marker3D = get_tree().get_first_node_in_group(&"nest_camera")
	camera.global_transform = nest.global_transform
	camera.fov = nest.get_meta(&"fov")
	camera.near = nest.get_meta(&"near")
	_family()
	await _save("03-nid")
	_cat("chaton", Places.DOOR + Vector3(-0.2, 0, 0.34), 2.32, &"walk")
	_view(Places.DOOR + Vector3(0.52, 0.105, 0.74), Places.DOOR + Vector3(-0.12, 0.14, 0.21), 34)
	await _save("04-porte")
	_view(Vector3(-0.85, 3.12, -18.44), Places.BED + Vector3(-0.31, 0.31, 0.56), 61)
	await _save("05-grenier")
	$World/Lumiere.set_phase(Clock.NIGHT)
	_view(Places.shelter() + Vector3(-1.66, 0.88, -4.13), Places.shelter() + Vector3(0, 0.9, 0), 39)
	await _save("06-abri")
	$World/Lumiere.set_phase(Clock.DAY)
	_trail()
	_view(Vector3(-16.5, 2.8, 21.3), Vector3(-19, 0, 16), 47)
	await _save("07-chemin")
	get_tree().quit()


func _family() -> void:
	var mother: Node3D = get_tree().get_first_node_in_group(&"nest_mother")
	_cat("mere", mother.position, mother.rotation.y + PI, &"lie_nursing")
	var spawn: Node3D = get_tree().get_first_node_in_group(&"nest_spawn")
	_cat("chaton", spawn.position, PI, &"crawl")
	var litter := get_tree().get_nodes_in_group(&"nest_kitten")
	_cat("frere", litter[0].position, PI, &"sleep")
	_cat("soeur", litter[1].position, PI, &"suckle")


func _cat(id: String, pos: Vector3, yaw: float, clip: StringName) -> void:
	var path := "res://assets/chats/%s/%s.tscn" % [id, id.capitalize()]
	var cat := (load(path) as PackedScene).instantiate() as Node3D
	cat.position = pos + Vector3.UP * 0.015
	cat.rotation.y = yaw
	add_child(cat)
	var player := cat.get_node("AnimationPlayer") as AnimationPlayer
	player.play(clip)
	player.seek(0.26, true)
	player.pause()


func _trail() -> void:
	for pass_index in 7:
		for i in 180:
			var z := 7.0 + i * 0.08
			$World/Prairie.paths.step(Places.Ground.at(-19.1 + 1.15 * sin(z * 0.83), z))


func _view(eye: Vector3, target: Vector3, fov: float) -> void:
	camera.look_at_from_position(eye, target)
	camera.fov = fov


func _save(id: String) -> void:
	for i in 12:
		await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	assert(frame.get_size() == Vector2i(1920, 1080))
	var result := frame.save_png(OUT + id + ".png")
	assert(result == OK)
	print(id, " · ", frame.get_size())
