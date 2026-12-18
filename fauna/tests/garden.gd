extends Node3D

# Le muret et la haie relient le même garde-manger au même terrier.
func _enter_tree() -> void:
	Nav.clear()
	_mark(&"graines", Vector3.ZERO, &"food_spot")
	_mark(&"nid", Vector3(6, 0, 0), &"burrow")
	_mark(&"impasse", Vector3(1, 0, -1), &"burrow")
	_mark(&"muret", Vector3(3, 0, 0), &"flower_patch")
	_mark(&"haie", Vector3(3, 0, -2), &"flower_patch")
	Nav.add_link(&"cour", &"graines", &"muret")
	Nav.add_link(&"sentier", &"muret", &"nid")
	Nav.add_link(&"verger", &"graines", &"haie")
	Nav.add_link(&"pre", &"haie", &"nid")
	Nav.add_link(&"chat", &"graines", &"impasse", Nav.Species.CAT)


func _mark(id: StringName, pos: Vector3, group: StringName) -> void:
	Nav.add_point(id, pos)
	var marker := Marker3D.new()
	marker.name = id
	marker.position = pos
	marker.add_to_group(group)
	marker.set_meta(&"nav_point", id)
	add_child(marker)


func _exit_tree() -> void:
	Nav.clear()
