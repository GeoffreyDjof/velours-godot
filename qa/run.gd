extends SceneTree

# Les suites longues ont priorité sur leur dossier. Toute nouvelle suite a un groupe.
const LONG_SUITES := ["res://game/tests/test_tranche.gd", "res://world/tests/test_layout.gd"]


func _group(path: String) -> String:
	if path in LONG_SUITES:
		return "longs"
	if path.begins_with("res://cat/"):
		return "cat"
	return "autres"


# Sans argument, conserver la suite complète du README.
# Après --, utiliser --folders=core,progress ou --group=longs.
func _select(files: Array[String]) -> Array[String]:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--folders="):
			var folders := argument.trim_prefix("--folders=").split(",", false)
			files = files.filter(func(path: String) -> bool:
				return path.trim_prefix("res://").get_slice("/", 0) in folders)
		elif argument.begins_with("--group="):
			var group := argument.trim_prefix("--group=")
			files = files.filter(func(path: String) -> bool: return _group(path) == group)
	return files


# Une assertion GDScript interrompt la méthode, mais ne fixe pas le code de sortie.
class Errors extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type != ERROR_TYPE_WARNING:
			count += 1


var _errors := Errors.new()
var _total := 0
var _failed := 0


func _initialize() -> void:
	OS.add_logger(_errors)
	_run.call_deferred()


func _run() -> void:
	var files: Array[String] = []
	_discover("res://", files)
	files.sort()
	for path in _select(files):
		await _run_file(path)
	if _total == 0:
		push_error("Aucun test découvert.")
	# Le mixage des Ogg libérés avec la dernière scène se termine en temps réel,
	# même quand --fixed-fps fait défiler les images sans attendre.
	var drain_until := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < drain_until:
		OS.delay_msec(5)
		await process_frame
	OS.remove_logger(_errors)
	print("%d tests · %d réussis · %d échecs · %d erreurs Godot" % [
		_total, _total - _failed, _failed, _errors.count])
	quit(1 if _failed > 0 or _errors.count > 0 else 0)


func _discover(folder: String, files: Array[String]) -> void:
	if FileAccess.file_exists(folder.path_join(".gdignore")):
		return
	if folder.get_file() == "tests":
		for file in DirAccess.get_files_at(folder):
			if file.match("test_*.gd"):
				files.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		if not child.begins_with(".") and child != "build":
			_discover(folder.path_join(child), files)


func _run_file(path: String) -> void:
	var script := load(path) as GDScript
	if not script or not script.can_instantiate():
		push_error("Suite illisible · " + path)
		return
	var before := _total
	for method in script.get_script_method_list():
		var method_name: StringName = method.name
		if String(method_name).begins_with("test_"):
			await _run_test(script, method_name)
	if _total == before:
		push_error("Suite vide · " + path)


func _run_test(script: GDScript, method: StringName) -> void:
	_total += 1
	var before := _errors.count
	var suite: Object = script.new()
	if suite is Node:
		root.add_child(suite)
	var result: Variant = await suite.call(method)
	if not suite is RefCounted:
		suite.free()
	var ok: bool = _errors.count == before and (result == null or (result is bool and result))
	if not ok:
		_failed += 1
	print("OK" if ok else "ÉCHEC", " · ", script.resource_path, " · ", method)
