extends Node

const SIZE := Vector2i(1920, 1080)

var _scene := "res://world/Sandbox.tscn"
var _frames: Array[int] = [60, 120]
var _out := "build/shots/"


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		_fail("La capture demande une fenêtre.")
		return
	if not _parse_options():
		_fail("Vérifier --capture=<scène> --frames=60,120 --out=build/shots/")
		return
	var error := DirAccess.make_dir_recursive_absolute(_out)
	if error != OK:
		_fail("%s · %s" % [_out, error_string(error)])
		return
	var scene := load(_scene) as PackedScene
	if not scene or not scene.can_instantiate():
		_fail("Scène illisible · " + _scene)
		return
	add_child(scene.instantiate())
	var frame := 0
	for target in _frames:
		while frame < target:
			await RenderingServer.frame_post_draw
			frame += 1
		if not _save(frame):
			return
	get_tree().quit()


func _parse_options() -> bool:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			_scene = argument.trim_prefix("--capture=")
		elif argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
		elif argument.begins_with("--frames="):
			_frames.clear()
			for item in argument.trim_prefix("--frames=").split(","):
				if not item.is_valid_int() or item.to_int() < 1:
					return false
				if not _frames.has(item.to_int()):
					_frames.append(item.to_int())
			_frames.sort()
	if _scene.is_relative_path():
		_scene = "res://".path_join(_scene)
	if _out.is_empty() or _frames.is_empty():
		return false
	if _out.is_relative_path():
		_out = "res://".path_join(_out)
	_out = ProjectSettings.globalize_path(_out)
	_scene = ProjectSettings.localize_path(_scene.simplify_path())
	return _scene.get_extension() in ["tscn", "scn"] and _scene != scene_file_path


func _save(frame: int) -> bool:
	var image := get_viewport().get_texture().get_image()
	if not image or image.get_size() != SIZE:
		_fail("Capture attendue en 1920 × 1080.")
		return false
	var file := _out.path_join("%s-%04d.png" % [_scene.get_file().get_basename(), frame])
	var error := image.save_png(file)
	if error != OK:
		_fail("%s · %s" % [file, error_string(error)])
		return false
	print("Capture · ", file, " · ", image.get_size())
	return true


func _fail(message: String) -> void:
	push_error(message)
	get_tree().quit(1)
