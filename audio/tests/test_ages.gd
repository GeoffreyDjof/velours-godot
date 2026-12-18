extends Node

const Ambience := preload("res://audio/ambience.gd")
const Soundscape := preload("res://audio/soundscape.gd")
const SOUND := preload("res://audio/Soundscape.tscn")

var _seed := Seed.game_seed
var _age := Life.age
var _volume := AudioServer.get_bus_volume_db(0)


func _ready() -> void:
	Seed.game_seed = 1234


func _exit_tree() -> void:
	Life.age = _age
	Seed.game_seed = _seed
	AudioServer.set_bus_volume_db(0, _volume)


func _listen(age: StringName) -> Soundscape:
	Life.age = age
	var sound: Soundscape = SOUND.instantiate()
	add_child(sound)
	return sound


func test_low_pass_belongs_to_the_nest_only() -> void:
	var sound := _listen(&"nest")
	var effects := AudioServer.get_bus_index(&"Effets")
	var count := AudioServer.get_bus_effect_count(effects)
	assert(count and sound._filters[1].cutoff_hz < 800)
	assert(not sound.grunt.playing)
	sound.brother()
	assert(sound.grunt.playing)
	sound.free()
	assert(AudioServer.get_bus_effect_count(effects) == count - 1)


func test_barn_plays_around_the_straw() -> void:
	var straw := Marker3D.new()
	straw.add_to_group(&"nest_spawn")
	add_child(straw)
	straw.position = Vector3(1, 0, 3)
	var sound := _listen(&"kitten")
	sound._physics_process(1.1)
	var voice := sound._voices[0]
	assert(voice.playing and voice.global_position == straw.position)
	assert(voice.stream in [Soundscape.RUSTLE, Soundscape.CREAK])


func test_young_night_and_day() -> void:
	var ambient := _listen(&"young").get_node("Ambiance") as Ambience
	ambient._change_phase(Clock.NIGHT)
	ambient._process(ambient.FADE_SECONDS)
	assert(ambient.crickets.pitch_scale < 0.8 and ambient.crickets.volume_linear > 0.95)
	ambient._change_phase(Clock.DAY)
	assert(ambient.crickets.pitch_scale == 1.0)


func test_only_old_misos_walk_slows() -> void:
	var sound := _listen(&"old")
	add_to_group(&"player_cat")
	for i in 3:
		sound._step(Vector3.ZERO, 0.0, &"step", self)
		sound._physics_process(0.16)
	assert(sound._next == 2 and sound._voices[0].pitch_scale < 0.9)
	sound._step(Vector3.ZERO, 0.0, &"step", sound)
	assert(sound._next == 3 and sound._voices[2].pitch_scale >= 0.91)
