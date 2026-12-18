extends Node3D

@onready var pivot: Node3D = $Pivot


func _ready() -> void:
	$Miso/cat/Skeleton3D/cat_LOD1.hide()
	var player: AnimationPlayer = $Miso/AnimationPlayer
	player.get_animation(&"idle").loop_mode = Animation.LOOP_LINEAR
	player.play(&"idle")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_orbit(event.screen_relative * 0.004)


func _process(delta: float) -> void:
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	_orbit(stick * delta * 2.0)


func _orbit(motion: Vector2) -> void:
	pivot.rotation.y -= motion.x
	pivot.rotation.x = clampf(pivot.rotation.x - motion.y, -1.4, 0.15)
