extends RefCounted

const ROOT := "res://assets/sons"
const STEREO := ["oiseaux", "vent", "merle", "grillons"]


func test_licences_formats_et_budget() -> void:
	var files: Array[String] = []
	_collect(ROOT, files)
	assert(files.size() >= 24)
	var total := 0
	for path in files:
		_check_license(path)
		var clip := FileAccess.open(path, FileAccess.READ)
		total += clip.get_length()
		var name := path.get_file().get_basename()
		# L'en-tête d'identification Vorbis suit la table des segments Ogg.
		clip.seek(26)
		var packet := 27 + clip.get_8()
		clip.seek(packet)
		assert(clip.get_8() == 1 and clip.get_buffer(6).get_string_from_ascii() == "vorbis", path)
		clip.seek(packet + 11)
		assert(clip.get_8() == (2 if name in STEREO else 1), path)
		var stream := load(path) as AudioStreamOggVorbis
		assert(stream and stream.get_length() > 0.0, path)
		assert(stream.loop == (name in STEREO or name == "souffle"), path)
	assert(total < 25_000_000)


func _collect(folder: String, files: Array[String]) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.get_extension().to_lower() in ["ogg", "wav", "mp3", "flac"]:
			files.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		_collect(folder.path_join(child), files)


func _check_license(path: String) -> void:
	var license := path.get_base_dir().path_join("LICENSE.txt")
	assert(FileAccess.file_exists(license), path)
	var fields: Dictionary[String, String] = {}
	for line in FileAccess.get_file_as_string(license).split("\n"):
		var parts := line.split(" : ", false, 1)
		if parts.size() == 2:
			fields[parts[0]] = parts[1].strip_edges()
	assert(fields.get("Fichier") == path.get_file(), path)
	assert(not String(fields.get("Auteur", "")).is_empty(), path)
	var url := String(fields.get("URL", ""))
	assert(url.begins_with("https://kenney.nl/assets/") or url.begins_with("https://opengameart.org/content/") \
			or url.begins_with("https://freesound.org/people/"), path)
	var license_id := String(fields.get("Licence", ""))
	var by := url.begins_with("https://opengameart.org/") and license_id in ["CC-BY 3.0", "CC-BY 4.0"]
	assert(license_id == "CC0 1.0" or by, path)
	assert(fields.get("SHA-256") == FileAccess.get_sha256(path), path)
