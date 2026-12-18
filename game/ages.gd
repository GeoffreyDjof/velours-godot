extends Node
## Un exemplaire par âge. Les cartons et le raccord ont leur propre temps réel.

const Cat := preload("res://cat/cat.gd")
const Progress := preload("res://progress/progress.gd")
const Hud := preload("res://ui/hud.gd")
const Nest := preload("nest.gd")
const LastSleep := preload("last_sleep.gd")
const Family := preload("res://family/family.gd")
const SECOND_NIGHT := Clock.CYCLE_SECONDS + Clock.DAY_SECONDS + Clock.DUSK_SECONDS
const CARD_TIME := 2.8
const WINTER_TIME := 4.0

@onready var cat: Cat = $"../Cat"
@onready var progress: Progress = $"../Progress"
@onready var hud: Hud = $"../Hud"
@onready var family: Family = $"../Fauna".family
@onready var _sleep_text: String = $"../Hud/Prompts/sleep".text

var nest: Nest
var last: LastSleep
var leaving := false
var _time := 0.0
var _next: StringName
var _homes: Array[Marker3D] = []
var _chosen_home: Marker3D
var _home_hold := 0.0


func _ready() -> void:
	progress.in_lifetime = true
	set_process(false)
	match Life.age:
		&"nest":
			$"../HUD/Help".hide()
			hud.hide()
			nest = Nest.new()
			add_child(nest)
			nest.begin(cat)
			nest.asleep.connect(_finish.bind(&""))
			Events.memory_recorded.connect(_nest_sound)
		&"kitten":
			family.kitten_finished.connect(_finish.bind(&"winter"), CONNECT_ONE_SHOT)
		&"young":
			# Observer l'appui avant que Miso ait lâché ou pris une proie.
			process_physics_priority = cat.process_physics_priority - 1
			Clock.limit = SECOND_NIGHT
			_homes.assign(get_tree().get_nodes_in_group(&"sleep_spot"))
		&"adult":
			Events.sleep_requested.connect(_adult_sleep)
		&"old":
			last = LastSleep.new()
			add_child(last)
			last.begin(cat, hud)
			last.finished.connect(_album, CONNECT_ONE_SHOT)


func _nest_sound(id: StringName, _data: Dictionary) -> void:
	if id == &"brother_bumped" and not leaving:
		$"../Soundscape".brother()


func _physics_process(delta: float) -> void:
	if leaving:
		return
	if Life.age == &"young":
		_young(delta)
	elif Life.age == &"adult":
		var ready := cat.can_sleep() and LastSleep.can_rest(cat)
		hud.at_paws(_sleep_text if ready else "", cat.global_position)


func _young(delta: float) -> void:
	if Clock.cycle != 2 or Clock.phase == Clock.DAY:
		return
	if Clock.phase == Clock.DUSK:
		# La deuxième nuit attend Miso de l'autre côté de la haie.
		Clock.limit = 2 * Clock.CYCLE_SECONDS if cat.position.z > 0.5 else SECOND_NIGHT
		hud.at_paws(Hud.CROSS if cat.position.z <= 0.5 else "", cat.global_position)
		return
	var home := _nearby_home()
	if not home or not LastSleep.can_rest(cat):
		hud.at_paws("" if home else Hud.FIND, cat.global_position)
		_chosen_home = null
		return
	hud.at_paws(Hud.HOME, cat.global_position)
	_hold_at_home(home, delta)


func _hold_at_home(home: Marker3D, delta: float) -> void:
	if Input.is_action_just_pressed(&"interact"):
		_chosen_home = home
		_home_hold = 0.0
	if home != _chosen_home or not Input.is_action_pressed(&"interact"):
		_chosen_home = null
		return
	_home_hold += delta
	if _home_hold + Cat.EPS < Cat.SLEEP_HOLD:
		return
	for group: StringName in home.get_groups():
		if group.begins_with("home_"):
			Legacy.life.home = String(group)
			_finish(&"home_chosen")
			return


func _nearby_home() -> Marker3D:
	if not cat.is_on_floor():
		return null
	for marker in _homes:
		var offset := cat.global_position - marker.global_position
		if absf(offset.y) < 0.18 and offset.length() <= 0.78:
			return marker
	return null


func _adult_sleep(source: Node) -> void:
	if source == cat and Clock.elapsed_seconds >= Life.profile().sleep_after_s:
		_finish(&"adult_sleep")


func _finish(fact: StringName) -> void:
	if leaving:
		return
	leaving = true
	if fact:
		Events.memory_recorded.emit(fact, {"position": cat.global_position})
	if Life.age != &"kitten":
		Events.age_finished.emit(Life.age)
	_next = Life.AGES[Life.AGES.find(Life.age) + 1]
	$"../HUD/Help".hide()
	hud.show()
	hud.begin_sleep()
	hud.card("")
	if Life.age != &"nest":
		cat.visual._tree.active = false
		cat.visual._player.play(&"sleep", 0.35)
		cat.visual._player.process_mode = Node.PROCESS_MODE_ALWAYS
		hud.get_node("Black").modulate.a = 0.0
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_physics_process(false)
	set_process(true)
	get_tree().paused = true


func _process(delta: float) -> void:
	_time += delta
	var t := _time
	if Life.age != &"nest":
		hud.get_node("Black").modulate.a = smoothstep(0.25, 1.15, t)
		t -= 1.15
	if Life.age == &"kitten":
		if t < WINTER_TIME:
			_card(Hud.WINTER, t, WINTER_TIME)
			return
		t -= WINTER_TIME
	if t < CARD_TIME:
		_card(Hud.CARDS[Life.AGES.find(_next)], t, CARD_TIME)
		return
	set_process(false)
	Legacy.travel.call_deferred(_next)


func _card(line: String, t: float, duration: float) -> void:
	hud.card(line, smoothstep(0.1, 0.6, minf(t, duration - t)))


func _album() -> void:
	# Un départ de développement à treize ans ne débloque pas une vie entière.
	if Legacy.journal.any(func(fact: Dictionary) -> bool: return fact.id == &"nest_kneaded"):
		Legacy.complete()
	progress.ending = Progress.Ending.new()
	add_child(progress.ending)
	progress.ending.restart_requested.connect(_restart, CONNECT_ONE_SHOT)
	progress.ending.album(hud, Progress.Memories.choose(progress.journal, true))


func _restart(same_farm: bool, value: int) -> void:
	Legacy.travel.call_deferred(&"nest", true, value, same_farm)
