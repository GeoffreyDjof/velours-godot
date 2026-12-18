extends Node

const WORD_BUDGET := 320
const RESERVE := 5
const Hud := preload("res://ui/hud.gd")
const Farm := preload("res://world/farm.gd")
const Memories := preload("res://progress/memories.gd")
const Cat := preload("res://cat/cat.gd")
const Lucien := preload("res://master/lucien.gd")
const Soundscape := preload("res://audio/soundscape.gd")

# Une apostrophe ne coupe pas un mot. Un nombre ou un nom de touche compte aussi.
var _word := RegEx.create_from_string(r"[\p{L}\p{N}]+(?:['’-][\p{L}\p{N}]+)*")


func _words(lines: Array) -> int:
	return _word.search_all(" ".join(lines)).size()


func _hud_text() -> Array[String]:
	var hud := preload("res://ui/Hud.tscn").instantiate()
	add_child(hud)
	# Renseigner les libellés dynamiques. La phrase est déjà comptée dans LINES.
	hud.show_memory({"cycle": 1, "text": ""}, 1.0)
	hud.show_menu()
	var lines: Array[String] = []
	for node in hud.find_children("*", "", true, false):
		if node is Label or node is Button:
			lines.append(node.text)
		elif node is LineEdit:
			lines.append(node.placeholder_text)
	lines.append_array(Hud.AGES)
	lines.append_array(Hud.CARDS)
	lines.append_array([Hud.NEW_GAME, Hud.WINTER, Hud.CROSS, Hud.FIND, Hud.HOME, Hud.REST, Hud.FINAL])
	return lines


# Les répliques et les légendes sont écrites directement aux points d'émission.
func _literals(script: GDScript, prefixes: Array[String]) -> Array[String]:
	var quoted := RegEx.create_from_string(r'(?<!&)"([^"]*)"')
	var lines: Array[String] = []
	for line in script.source_code.split("\n"):
		for prefix in prefixes:
			if not line.strip_edges().begins_with(prefix):
				continue
			for literal in quoted.search_all(line):
				var value := literal.get_string(1).c_unescape()
				if not value.is_empty() and value not in lines:
					lines.append(value)
	return lines


func test_resume_is_counted_once_even_when_hidden_after_the_album() -> void:
	var resume := "Reprendre à l’âge…"
	assert(_hud_text().count(resume) == 1 and _words([resume]) == 3)


func test_french_word_budget_including_help_and_subtitles() -> void:
	var memories: Array[String] = []
	for line: Array in Memories.LINES.values():
		memories.append(line[0])
	var game := preload("res://game/Main.tscn").instantiate()
	var help: String = game.get_node("HUD/Help").text
	game.free()
	assert(help.split("\n", false).size() == 4)
	var replies := _literals(Lucien, ["_say("])
	assert("Encore toi…" in replies and "Ah. C'est toi." in replies and replies.size() <= 6)
	var cat := _literals(Cat, ["Events.subtitle.emit("])
	cat.append_array(Cat.FIRST_USE.values())
	var sounds := _literals(Soundscape, ["_play(", "_breath_announced = _caption(",
		"var label := ", "const FLEE_LABEL := ", "side = "])
	var signs := _literals(Farm, ["label.text = "])
	assert(_words(signs) == 3)
	var counts := {"décor": _words(signs), "souvenirs": _words(memories), "interface": _words(_hud_text()),
		"aide": _words([help]), "Lucien": _words(replies), "Miso": _words(cat), "sons": _words(sounds)}
	var total := 0
	for count: int in counts.values():
		total += count
	print("Budget · %d mots · " % total, counts)
	assert(total <= WORD_BUDGET - RESERVE, str(counts))
