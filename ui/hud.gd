extends CanvasLayer

signal age_requested(age: StringName)
signal restart_requested(keep_legacy: bool, new_seed: int)

const Subtitles := preload("subtitles.gd")
const CREAM := Color("fff6de")
const GOLD := Color("ebc272")
const INK := Color("0e2025")
const NEW_GAME := "Une vie"
const AGES := ["Nid", "Chaton", "Jeune", "Adulte", "Vieux"]
const CARDS := ["", "Six semaines", "Un printemps", "Trois ans", "Treize ans"]
const WINTER := "Ma mère est morte cet hiver."
const CROSS := "Au-delà de la haie…"
const FIND := "Trouver où dormir seul"
const HOME := "E maintenu · dormir ici"
const REST := "E · Se coucher"
const FINAL := "E · Dernier sommeil"
const ACTIONS := ["Une autre vie", "Changer de graine", "Jouer", "Retour"]

@onready var subtitles: Subtitles = $Subtitles
@onready var memory: Control = $Memory
@onready var menu: Control = $Menu
@onready var morning: Button = %Morning
@onready var change: Button = %Change
@onready var play: Button = %Play
@onready var back: Button = %Back
@onready var field: LineEdit = %SeedField

var _asleep := false
var _title := false
var _seeds: RandomNumberGenerator


func _ready() -> void:
	Events.subtitle.connect(_subtitle)
	var buttons: Array[Button] = [morning, change, play, back]
	for i in buttons.size():
		buttons[i].text = ACTIONS[i]
		_style_button(buttons[i], i % 2 == 0)
	_seeds = Seed.rng_for(&"ui", &"graines")
	_style_button(%Resume, false)
	%Resume.pressed.connect(_list_ages.bind(true))
	morning.pressed.connect(_morning)
	change.pressed.connect(_edit_seed.bind(true))
	back.pressed.connect(_edit_seed.bind(false))
	play.pressed.connect(_start)
	field.text_submitted.connect(func(_value: String) -> void: _start())
	field.text_changed.connect(_validate)
	field.add_theme_stylebox_override(&"normal", _box(INK, Color("7d9896")))
	field.add_theme_stylebox_override(&"focus", _box(INK, GOLD))
	set_process_input(false)


func _box(fill: Color, outline: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(10)
	box.set_border_width_all(2)
	box.border_color = outline
	box.content_margin_left = 22
	box.content_margin_right = 22
	return box


func _style_button(button: Button, primary: bool) -> void:
	var fill := GOLD if primary else Color("102b32c0")
	var text := INK if primary else CREAM
	for state in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		button.add_theme_color_override(state, text)
	button.add_theme_stylebox_override(&"normal", _box(fill, fill if primary else Color("8ba3a0")))
	button.add_theme_stylebox_override(&"hover", _box(CREAM if primary else Color("244751"), CREAM))
	button.add_theme_stylebox_override(&"pressed", _box(fill.darkened(0.15), GOLD))
	var focus := _box(Color.TRANSPARENT, CREAM)
	focus.expand_margin_left = 5
	focus.expand_margin_right = 5
	focus.expand_margin_top = 5
	focus.expand_margin_bottom = 5
	button.add_theme_stylebox_override(&"focus", focus)


func _subtitle(text: String, source: Node, seconds: float) -> void:
	if not _asleep:
		subtitles.enqueue(text, source, seconds)


func begin_sleep() -> void:
	_asleep = true
	$AtPaws.hide()
	$Prompts.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_process_input(true)
	subtitles.process_mode = Node.PROCESS_MODE_ALWAYS
	subtitles.clear()


func prepare_album() -> void:
	# La photo de la cour laisse la place au noir. Recentrer les deux compositions.
	%Day.position.y = 456
	%Phrase.position.y = 516
	var offset: float = menu.size.x * 0.5 - %CurrentSeed.get_rect().get_center().x
	for control: Control in menu.get_children():
		control.position.x += offset
	menu.material = null
	menu.color = INK.darkened(0.52)


func show_memory(fact: Dictionary, alpha: float) -> void:
	memory.show()
	%Day.text = AGES[Life.AGES.find(fact.age)].to_upper() if Legacy.multi_age and fact.has("age") else "JOUR  %d" % fact.cycle
	%Phrase.text = fact.text
	memory.modulate.a = alpha


func show_title() -> void:
	_title = true
	begin_sleep()
	morning.text = NEW_GAME
	%Resume.show()
	%Resume.disabled = not Legacy.completed
	%Resume.add_theme_color_override(&"font_disabled_color", Color("9badad"))
	%Resume.add_theme_stylebox_override(&"disabled", _box(Color("102b3280"), Color("486163")))
	show_menu()


func _morning() -> void:
	if _title:
		age_requested.emit(&"nest")
	else:
		restart_requested.emit(true, Seed.game_seed)


func _list_ages(open: bool) -> void:
	%Choices.visible = not open
	%Ages.visible = open
	if not open:
		%Resume.grab_focus()
		return
	if %Ages.get_child_count() == 0:
		for i in AGES.size() + 1:
			var button := Button.new()
			button.custom_minimum_size.y = 58
			button.add_theme_font_size_override(&"font_size", 25)
			_style_button(button, false)
			%Ages.add_child(button)
			if i < AGES.size():
				button.text = AGES[i]
				button.pressed.connect(age_requested.emit.bind(Life.AGES[i]))
			else:
				button.text = ACTIONS[3]
				button.pressed.connect(_list_ages.bind(false))
	%Ages.get_child(0).grab_focus()


func show_menu() -> void:
	memory.hide()
	menu.show()
	%CurrentSeed.text = "GRAINE  %d" % Seed.game_seed
	morning.grab_focus()
	set_process_input(true)


func _edit_seed(editing: bool) -> void:
	%Choices.visible = not editing
	%Editor.visible = editing
	if editing:
		field.grab_focus()
		field.select_all()
	else:
		change.grab_focus()


func _input(event: InputEvent) -> void:
	if not (event.is_action(&"ui_cancel") or event.is_action(&"pause")):
		return
	if %Editor.is_visible_in_tree() and event.is_action_pressed(&"ui_cancel"):
		_edit_seed(false)
	elif %Ages.visible and event.is_action_pressed(&"ui_cancel"):
		_list_ages(false)
	get_viewport().set_input_as_handled()


func _validate(value: String) -> void:
	var cleaned := value.strip_edges()
	play.disabled = not cleaned.is_empty() and not _fits_seed(cleaned)
	field.add_theme_color_override(&"font_color", Color("ffb29c") if play.disabled else CREAM)


# Éviter la saturation silencieuse de to_int() sur une graine hors 64 bits.
func _fits_seed(value: String) -> bool:
	if not value.is_valid_int():
		return false
	var digits := value.trim_prefix("-").trim_prefix("+").lstrip("0")
	var limit := "9223372036854775808" if value.begins_with("-") else "9223372036854775807"
	return digits.length() < limit.length() or (digits.length() == limit.length() and digits <= limit)


func _start() -> void:
	var value := field.text.strip_edges()
	_validate(value)
	if play.disabled:
		return
	var next := _seeds.randi() if value.is_empty() else value.to_int()
	if _title:
		Seed.game_seed = next
		age_requested.emit(&"nest")
	else:
		restart_requested.emit(false, next)


func at_paws(text: String, paws: Vector3) -> void:
	var label: Label = $AtPaws
	label.visible = not text.is_empty()
	$Prompts.visible = not label.visible
	if not label.visible:
		return
	if label.text != text:
		label.text = text
		label.reset_size()
	var camera := get_viewport().get_camera_3d()
	var bounds := get_viewport().get_visible_rect().size
	var center := bounds * Vector2(0.5, 0.8)
	if camera and not camera.is_position_behind(paws):
		center = camera.unproject_position(paws)
	var point := center + Vector2(-label.size.x * 0.5, 46)
	var limit := bounds - label.size - Vector2(24, 24)
	if not subtitles.active.is_empty():
		limit.y = minf(limit.y, subtitles.position.y - label.size.y - 16.0)
	label.position = point.clamp(Vector2(24, 24), limit).round()


func card(text: String, alpha := 1.0) -> void:
	$Black.show()
	$Black/Card.text = text
	$Black/Card.modulate.a = alpha
