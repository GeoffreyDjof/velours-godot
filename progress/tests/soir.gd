extends Node3D
## tools/shots.sh --capture=res://progress/tests/Soir.tscn --seed=1234 --soir --frames=60,180,480,720,960,1200,1360,1440
## Sans --soir, le terrain est libre. La touche Fin déclenche le coucher.

var _tick := 0


func _place_cat() -> void:
	$Cat.global_transform = $World/cat_spawn.global_transform


func _ready() -> void:
	$Cat.apply_floor_snap()
	set_physics_process("--soir" in OS.get_cmdline_user_args())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_END and event.pressed:
		_sleep()


func _physics_process(_delta: float) -> void:
	_tick += 1
	match _tick:
		12:
			Events.subtitle.emit("Mes pas se font plus légers.", $Cat, 1.5)
		95:
			Events.memory_recorded.emit(&"first_climb", {"position": $Cat.global_position})
		120:
			Clock.advance(Clock.CYCLE_SECONDS)
			Events.memory_recorded.emit(&"ronce_called", {})
			Clock.advance(Clock.CYCLE_SECONDS + Clock.DAY_SECONDS + Clock.DUSK_SECONDS)
		135:
			Events.subtitle.emit("Tu lui as montré le chemin ?", self, 1.6)
			Events.subtitle.emit("[Ronce miaule, à gauche]", self, 1.4)
		200:
			Events.memory_recorded.emit(&"ronce_found_bed", {})
		240:
			_sleep()
			await get_tree().create_timer(19.2).timeout
			$Hud.change.pressed.emit()


func _sleep() -> void:
	# Le chat se couche dès l’émission du signal, comme en jeu.
	var mixer: AnimationTree = $Cat.find_children("*", "AnimationTree", true, false).front()
	var playback: AnimationNodeStateMachinePlayback = mixer.get("parameters/pose/playback")
	playback.travel(&"lie")
	Events.sleep_requested.emit($Cat)
