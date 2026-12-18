extends RefCounted

const Navigation := preload("res://core/nav.gd")
const MOUSE := Navigation.Species.MOUSE
const CAT := Navigation.Species.CAT
const SHORT := [&"lit", &"pre"]
const DETOUR := [&"lit", &"haie", &"pre"]


func _garden() -> Navigation:
	var nav := Navigation.new()
	nav.add_point(&"lit", Vector3.ZERO)
	nav.add_point(&"haie", Vector3(4, 0, 5))
	nav.add_point(&"pre", Vector3(8, 0, 0))
	nav.add_link(&"cour", &"lit", &"haie")
	nav.add_link(&"verger", &"haie", &"pre")
	nav.add_link(&"planche", &"lit", &"pre", Navigation.Species.ALL, false)
	return nav


func test_closed_link_forces_detour() -> void:
	var nav := _garden()
	assert(nav.path(&"lit", &"pre", CAT, &"ronce") == DETOUR)
	assert(nav.path(&"lit", &"pre", MOUSE, &"grise") == DETOUR)
	nav.free()


func test_shortcut_available_at_signal_and_only_sent_once() -> void:
	var nav := _garden()
	var opened: Array[StringName] = []
	var on_open := func(id: StringName) -> void:
		opened.append(id)
		assert(nav.path(&"lit", &"pre", CAT, &"ronce") == SHORT)
	Events.passage_opened.connect(on_open)
	nav.open_link(&"planche")
	nav.open_link(&"planche")
	Events.passage_opened.disconnect(on_open)
	assert(opened == [&"planche"])
	assert(nav.path(&"lit", &"pre", MOUSE, &"grise") == SHORT)
	nav.free()


func test_fear_is_individual_and_reversible() -> void:
	var nav := _garden()
	nav.open_link(&"planche")
	nav.set_extra_cost(&"rouille", &"pre", &"lit", 20.0)
	assert(nav.extra_cost(&"rouille", &"lit", &"pre") == 20.0)
	assert(nav.path(&"lit", &"pre", MOUSE, &"rouille") == DETOUR)
	assert(nav.path(&"lit", &"pre", MOUSE, &"grise") == SHORT)
	nav.set_extra_cost(&"rouille", &"lit", &"pre", 0.0)
	assert(nav.path(&"lit", &"pre", MOUSE, &"rouille") == SHORT)
	nav.free()


func test_species_filter_and_only_exit() -> void:
	var nav := Navigation.new()
	nav.add_point(&"lit", Vector3.ZERO)
	nav.add_point(&"pre", Vector3.RIGHT)
	nav.add_link(&"trou", &"lit", &"pre", MOUSE)
	nav.set_extra_cost(&"rouille", &"lit", &"pre", 20.0)
	assert(nav.path(&"lit", &"pre", CAT, &"ronce").is_empty())
	assert(nav.path(&"lit", &"pre", MOUSE, &"rouille") == SHORT)
	nav.free()
