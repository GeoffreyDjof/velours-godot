extends Node3D
## World possède tout le graphe Nav. Seule la première entrée le remplace.
## Une ré-entrée conserve les passages ouverts et les surcoûts des animaux.

const Route := preload("res://ronce/route.gd")
const Layout := preload("layout.gd")
const Ridge := preload("ridge.gd")
var layout := Layout.new()
var lucien_nap_minute: int
var ronce_spawn: Marker3D
var _initialized := false


func _enter_tree() -> void:
	if _initialized:
		return
	layout.generate()
	Layout.Places.mark(self, layout.points, layout.sites)
	lucien_nap_minute = layout.nap_minute
	$cat_spawn.position = Layout.SPAWN
	var ridge := Ridge.new()
	ridge.name = "Crete"
	ridge.position = layout.points[Ridge.POINT]
	ridge.set_meta(&"nav_point", Ridge.POINT)
	ridge.add_to_group(&"ridge_view")
	add_child(ridge)
	$Terrain/Sol/Collision.shape = $Terrain.mesh.create_trimesh_shape()
	for group: StringName in [&"food_spot", &"burrow", &"flower_patch", &"ronce_spot", &"cat_bed", &"bowl"]:
		for id: StringName in layout.sites[group]:
			_marker(group, id)


func _marker(group: StringName, id: StringName) -> void:
	var marker := Marker3D.new()
	marker.name = "%s_%s" % [group, id]
	marker.position = layout.points[id]
	if group == &"cat_bed":
		marker.position += Vector3(0, 0.54, -0.65)
	marker.set_meta(&"nav_point", id)
	marker.add_to_group(group)
	add_child(marker)


func _ready() -> void:
	if _initialized:
		return
	_initialized = true
	ronce_spawn = $Ferme.cardboard(layout.points[layout.sites.ronce_spot[2]])
	$Bocage.build(layout)
	$Prairie.plant(layout)
	Events.ronce_changed.connect(_on_ronce_changed)
	if "--demo" in OS.get_cmdline_user_args():
		start_demo()


# Au premier état annoncé, la route est prête, même si Ronce est arrivée avant
# World. Son contrôleur saute les passages muret_* réservés à CAT, alors que
# la liaison lucarne de Nav est aussi ouverte à la mère.
func _on_ronce_changed(_state: StringName) -> void:
	var ronce := get_tree().get_first_node_in_group(&"ronce")
	if not ronce:
		return
	var route := ronce.get(&"route") as Route
	if route and layout.hatch_jump not in route.passages:
		route.passages.append(layout.hatch_jump)


func start_demo() -> Camera3D:
	var demo := preload("demo.gd").new()
	add_child(demo)
	return demo
