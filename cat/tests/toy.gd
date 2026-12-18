extends Node3D

var touches := 0


func interact_range() -> float:
	return 0.9


func interact(cat: Node3D) -> void:
	touches += 1
	var away := (global_position - cat.global_position).slide(Vector3.UP).normalized()
	create_tween().tween_property(self, "global_position", global_position + away * 1.5, 0.5)
