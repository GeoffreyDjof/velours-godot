extends Area3D

var caught_by: Node3D
var _home: Node


func can_be_caught() -> bool:
	return caught_by == null


func on_caught(by: Node3D) -> void:
	caught_by = by
	_home = get_parent()
	var butterfly := is_in_group(&"butterfly")
	reparent(by.get_node("PawHold") if butterfly else by.carry_anchor(), false)
	position = Vector3.DOWN * (0.07 if butterfly else 0.098)
	rotation.y = PI / 2.0


func on_released(pos: Vector3) -> void:
	caught_by = null
	reparent(_home, false)
	global_position = pos
