extends Node3D
## Terrain jouable. Avec --balade, les entrées de Miso sont rejouées sur 20 s à 60 Hz.

var _tick := 0


func _place_cat() -> void:
	$Cat.global_transform = $World/cat_spawn.global_transform


func _ready() -> void:
	$Cat.apply_floor_snap()
	set_physics_process("--balade" in OS.get_cmdline_user_args())


func _physics_process(_delta: float) -> void:
	_tick += 1
	_hold(&"meow", _tick == 45 or _tick == 490 or _tick == 1050)
	_hold(&"move_right", _between(80, 200))
	_hold(&"move_back", _between(231, 440) or _between(530, 845) or _between(900, 995))
	_hold(&"run", _between(255, 341) or _between(670, 778))
	_hold(&"jump", _between(350, 380) or _between(614, 631) or _between(788, 809))
	_hold(&"stalk", _between(525, 660))
	if _between(1150, 1190):
		AudioServer.set_bus_volume_linear(0, db_to_linear($Soundscape.master_db) * (1190 - _tick) / 40.0)
	if _tick == 1190:
		$Soundscape.queue_free()
		set_physics_process(false)


func _between(start: int, end: int) -> bool:
	return start <= _tick and _tick < end


# Une fenêtre qui perd le focus relâche les touches, y compris pendant Movie Maker.
func _hold(action: StringName, down: bool) -> void:
	if Input.is_action_pressed(action) == down:
		return
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)
