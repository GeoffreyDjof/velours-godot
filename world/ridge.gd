extends Marker3D

const POINT := &"pre_42"
const RADIUS := 1.2
const Cat := preload("res://cat/cat.gd")
const Scenery := preload("scenery.gd")
const Ground := preload("terrain.gd")
const BARK := "604238"
const LEAVES := ["25494b", "456d50", "618846", "839b51"]

var tree := Scenery.new()
var _reached := false
var _seated := false


func _ready() -> void:
	process_physics_priority = 1 # Après le contrôleur et ses actions.
	tree.name = "Fourche"
	var foot := Ground.at(position.x + 1.7, position.z + 1.9)
	tree.position = foot - position
	add_child(tree)
	var fork := Vector3(0, 2.65, -0.15)
	tree.limb(Vector3.DOWN * 0.25, fork, 0.48, 0.29, BARK)
	tree.solid(Vector3.UP * 1.15, Vector3(0.7, 2.9, 0.7))
	for i in 6:
		var root := Vector3.RIGHT.rotated(Vector3.UP, i * PI / 3.0)
		tree.limb(Vector3.UP * 0.55, root * 0.94 - Vector3.UP * 0.15, 0.23, 0.06, BARK)
	_branch(fork, Vector3(-0.2, 4.1, -2.0), Vector3(0.2, 6.4, -2.7), 1.0)
	_branch(fork, Vector3(0.25, 3.85, 1.5), Vector3(-0.45, 5.3, 3.1), 0.85)


func _branch(fork: Vector3, bend: Vector3, top: Vector3, size: float) -> void:
	tree.limb(fork, bend, 0.31, 0.23, BARK)
	tree.limb(bend, top, 0.24, 0.12, BARK)
	var edge := top + Vector3(0.3, -0.65, signf(top.z) * 1.95)
	tree.limb(bend, edge, 0.16, 0.065, BARK)
	var twig := top + Vector3(1.1, -0.72, -signf(top.z) * 1.2)
	tree.limb(bend, twig, 0.13, 0.07, BARK)
	for i in 4:
		var offset := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * 0.53
		var center := top + offset + Vector3.UP * (i * 0.55 - 0.34)
		tree.clump(center, Vector3(4.2, 2.3, 4.6 - i * 0.22) * size, LEAVES[i])
		tree.clump(edge + offset + Vector3.UP * i * 0.36, Vector3(3.2, 1.7, 3.2) * size, LEAVES[i])
		tree.clump(twig + Vector3.UP * i * 0.29, Vector3(2.3, 1.5, 2.4) * size, LEAVES[i])


func _physics_process(_delta: float) -> void:
	var cat := get_tree().get_first_node_in_group(&"player_cat") as Cat
	if not cat:
		return
	var here := cat.is_on_floor() and global_position.distance_to(cat.global_position) <= RADIUS
	if here or _seated:
		_rest_pose(cat, here)


# Insérer l’assise dans les deux boucles de repos qui précèdent la toilette.
# Le contrôleur reste actif et garde la priorité pour l’appel, la charge et le sommeil.
func _rest_pose(cat: Cat, here: bool) -> void:
	var pose := cat.visual
	if not pose._playback:
		return
	var sitting := here and pose._state == &"move" and pose._rest_time >= 0.75
	if sitting == _seated:
		return
	_seated = sitting
	if sitting:
		pose._playback.travel(&"sit")
		if Life.age == &"adult" and not _reached:
			_reached = true
			Events.memory_recorded.emit(&"ridge_reached", {"position": cat.global_position})
	elif pose._state == &"move":
		pose._playback.travel(&"move")
