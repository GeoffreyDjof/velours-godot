extends Node3D
## Sans --capture, le contrôleur et la caméra de Miso restent jouables.

@onready var bed: Marker3D = get_tree().get_first_node_in_group(&"cat_bed")
var _frame := 0


static func capture_path(args: PackedStringArray) -> String:
	var path := ""
	for arg in args:
		if arg.begins_with("--capture="):
			path = arg.trim_prefix("--capture=")
	if path.is_empty():
		return ""
	if path.is_relative_path():
		path = "res://".path_join(path)
	return ProjectSettings.localize_path(path.simplify_path())


func _ready() -> void:
	$Cat.global_position = bed.global_position + Vector3(0.06, 0.01, 0.31)
	if capture_path(OS.get_cmdline_user_args()) != scene_file_path:
		set_physics_process(false)
		return
	$Camera.global_position = bed.global_position + Vector3(-1.3, 0.83, 4.65)
	$Camera.look_at(bed.global_position + Vector3.UP * 0.58)
	$Camera.make_current()


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 40:
		$Camera.global_position = bed.global_position + Vector3(-0.74, 1.14, 2.19)
		$Camera.look_at(bed.global_position + Vector3.UP * 0.12)
	if _frame in [65, 103, 148, 207]:
		# Espacer les réceptions en temps de jeu sans décaler les images de référence.
		if _frame != 65:
			Clock.advance(3.0)
		Events.noise_emitted.emit($Cat.global_position, 3.0, &"land", $Cat)
	if _frame == 200:
		$Camera.global_position = bed.global_position + Vector3(-0.92, 1.05, 2.72)
		$Camera.look_at(bed.global_position + Vector3.UP * 0.28)
	if _frame == 300:
		Clock.advance(Clock.DAY_SECONDS - Clock.elapsed_seconds)
		var pane: MeshInstance3D = $World/Ferme/Fenetre
		$Camera.global_position = pane.global_position + Vector3(-2.5, 0.5, 5.2)
		$Camera.look_at(pane.global_position)
	if _frame == 320:
		Events.noise_emitted.emit($Cat.global_position, 15.0, &"meow", $Cat)
