extends SceneTree

# Le lanceur principal considère toute erreur Godot comme un échec.
# Isoler le push_error attendu pendant le chargement tardif du monde.
func _initialize() -> void:
	# Une erreur de script interrompt la méthode, mais laisse tourner SceneTree.
	create_timer(5.0).timeout.connect(quit.bind(2))
	_load_world_late.call_deferred()


func _load_world_late() -> void:
	var ronce := (load("res://ronce/Ronce.tscn") as PackedScene).instantiate()
	root.add_child(ronce)
	for frame in 3:
		await process_frame
	var world := (load("res://world/World.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	var ready: bool = ronce.circuit == world.layout.sites.ronce_spot and ronce.state == &"hunt"
	if ready:
		ready = ronce.position == world.ronce_spawn.global_position
	quit(0 if ready else 1)
