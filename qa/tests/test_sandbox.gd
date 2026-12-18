extends Node

const SANDBOX := preload("res://world/Sandbox.tscn")


func test_idle_on_single_mesh() -> void:
	var scene := SANDBOX.instantiate()
	add_child(scene)
	var player: AnimationPlayer = scene.get_node("Miso/AnimationPlayer")
	var skeleton: Skeleton3D = scene.get_node("Miso/cat/Skeleton3D")
	assert(skeleton.get_node("cat_LOD0").visible)
	assert(not skeleton.get_node("cat_LOD1").visible)
	assert(player.is_playing() and player.current_animation == "idle")
	assert(player.get_animation(&"idle").loop_mode == Animation.LOOP_LINEAR)


func test_mouse_and_stick_orbit() -> void:
	var scene := SANDBOX.instantiate()
	add_child(scene)
	var pivot: Node3D = scene.get_node("Pivot")
	var start := pivot.rotation
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.screen_relative = Vector2(30, 60)
	scene._unhandled_input(drag)
	var after_drag := pivot.rotation
	assert(after_drag.x < start.x and after_drag.y < start.y)
	Input.action_press("look_left")
	scene._process(0.1)
	Input.action_release("look_left")
	assert(pivot.rotation.y > after_drag.y)
