extends Node

const Progress := preload("res://progress/progress.gd")
const World := preload("res://world/world.gd")

var _seed := Seed.game_seed
var _legacy := Legacy.data
var _clock := [Clock.elapsed_seconds, Clock.phase, Clock.cycle, Clock._next_transition, Clock.time_scale]
var _mode := Input.mouse_mode
var _points: Array[int] = []


func _exit_tree() -> void:
	Seed.game_seed = _seed
	Legacy.data = _legacy
	Clock.elapsed_seconds = _clock[0]
	Clock.phase = _clock[1]
	Clock.cycle = _clock[2]
	Clock._next_transition = _clock[3]
	Clock.time_scale = _clock[4]
	Input.mouse_mode = _mode


func _observe_graph(node: Node) -> void:
	# Main entre avant World. Le nettoyage de World masquerait celui du redémarrage.
	if node.scene_file_path == Progress.MAIN or node is World:
		_points.append(Nav._graph.get_point_count())


func test_restart_rebuilds_navigation_once_per_morning() -> void:
	var tree := get_tree()
	Seed.game_seed = 1234
	Legacy.data = {}
	Legacy.start_morning({}, 1234)
	var error := tree.change_scene_to_file(Progress.MAIN)
	assert(error == OK)
	await tree.scene_changed
	tree.node_added.connect(_observe_graph)
	for keep: bool in [true, false]:
		var game := tree.current_scene
		var progress := game.get_node_or_null("Progress") as Progress
		if not progress:
			progress = preload("res://progress/Progress.tscn").instantiate()
			game.add_child(progress)
		Nav.set_extra_cost(&"rousse", &"lit", &"gamelle", 20.0)
		Clock.advance(2000.0)
		Clock.time_scale = 60.0
		_points.clear()
		progress.restart(keep, 1234 if keep else 4567)
		await tree.scene_changed
		_check_morning(tree.current_scene.get_node("World"), is_instance_valid(game))
	tree.unload_current_scene()


func _check_morning(world: World, old_scene_alive: bool) -> void:
	assert(not old_scene_alive)
	assert(_points == [0, world.layout.points.size()], str(_points))
	assert(Nav._links.size() == world.layout.links.size())
	assert(Nav.extra_cost(&"rousse", &"lit", &"gamelle") == 0.0)
	assert(not Nav.path(&"lit", &"gamelle", Nav.Species.CAT, &"ronce").is_empty())
	assert(Clock.cycle == 1 and Clock.phase == Clock.DAY and Clock.time_scale == 1.0)
