extends Node3D

# Les surfaces du fermier suivent l'ordre du GLB. Chemise et mains partagent Brown.
const SKIN := "dea17b"
const PALETTE := {
	&"Farmer_Feet": ["aa9381", "f1d8ae"],
	&"Farmer_Pants": ["426782"],
	&"Farmer_Body": ["efe0c4", "fff6df", SKIN, "fff6df"],
	&"Farmer_Head": [SKIN, "fff6df", "58382b", "426782", "392623"],
}

@onready var player: AnimationPlayer = $Modele/AnimationPlayer
@onready var rig: Skeleton3D = $Modele/RootNode/CharacterArmature/Skeleton3D
@onready var head: MeshInstance3D = rig.get_node("Farmer_Head")
@onready var eyes_open := head.mesh
var eyes_closed: ArrayMesh
var one_eye: ArrayMesh
@onready var pose := preload("pose.gd").new()
@onready var shoes := preload("shoes.gd").new()
var target: Node3D
var _state: StringName
var _start := 0.0
var _tuck_at := -INF
var _tap_at := -INF


func _ready() -> void:
	var body: MeshInstance3D = rig.get_node("Farmer_Body")
	body.mesh = _tailor(body.mesh)
	eyes_closed = _tailor(eyes_open, 2)
	one_eye = _tailor(eyes_open, 1)
	head.mesh = eyes_closed
	for part: StringName in PALETTE:
		_dress(rig.get_node(NodePath(part)), PALETTE[part])
	player.get_animation(&"Sleep").loop_mode = Animation.LOOP_LINEAR
	player.play(&"Sleep")
	add_child(shoes)
	pose.slipper = shoes.slipper
	rig.add_child(pose)


func _dress(part: MeshInstance3D, colors: Array) -> void:
	for i in colors.size():
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(colors[i])
		mat.roughness = 1.0
		mat.metallic_specular = 0.08
		if part.name == &"Farmer_Body" and i == 0:
			mat.albedo_color = Color.WHITE
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
		part.set_surface_override_material(i, mat)


# Le maillage au repos est en unités de 100 mètres, Z vers la tête.
func _tailor(original: Mesh, closed_eyes: int = 0) -> ArrayMesh:
	var result := ArrayMesh.new()
	for i in original.get_surface_count():
		var arrays := original.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if closed_eyes > 0 and i == 4:
			for j in points.size():
				if closed_eyes == 1 and points[j].x > 0:
					continue
				points[j].z = 0.01691 + (points[j].z - 0.01697) * 0.22
			arrays[Mesh.ARRAY_VERTEX] = points
		elif closed_eyes == 0 and i == 0:
			var colors := PackedColorArray()
			for point in points:
				colors.append(Color(SKIN if absf(point.x) > 0.0045 else PALETTE.Farmer_Body[0]))
			arrays[Mesh.ARRAY_COLOR] = colors
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


func reset() -> void:
	shoes.reset()
	_tap_at = -INF
	_tuck_at = -INF
	pose.alert = 0.0
	pose.seated = 0.0
	pose.reach = 0.0


func react(state: StringName) -> void:
	_state = state
	_start = Clock.elapsed_seconds
	target = null
	_tap_at = -INF
	match state:
		&"eye_open":
			head.mesh = one_eye
		&"petting", &"startled":
			head.mesh = eyes_open
		_:
			head.mesh = eyes_closed
	if state == &"startled":
		shoes.launch()
	elif state == &"asleep":
		shoes.reset()
	player.active = state != &"away" and state != &"window"


func reach_to(cat: Node3D) -> float:
	var back := to_local(cat.global_position) + Vector3.UP * 0.27
	var side := 0.065 if back.z >= -0.09 else -0.245
	return back.distance_to(Vector3(0.44, 0.40, side))


func invite() -> void:
	_tap_at = Clock.elapsed_seconds


func tuck_feet() -> void:
	_tuck_at = Clock.elapsed_seconds


func _physics_process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var now := Clock.elapsed_seconds
	var t := now - _start
	var step := delta * Clock.time_scale
	pose.alert = move_toward(pose.alert, float(head.mesh != eyes_closed), step * 3.8)
	var startled := _state == &"startled"
	pose.seated = move_toward(pose.seated, float(startled), step * (4.8 if startled else 2.1))
	pose.jolt = 1.0 - smoothstep(0.27, 0.8, t) if startled else 0.0
	pose.stir = absf(sin(t * 7.0)) if _state == &"stirring" else 0.0
	pose.tuck = 1.0 - smoothstep(0.95, 1.55, now - _tuck_at)
	_hand(step, t, now - _tap_at)


func _hand(step: float, t: float, tap_time: float) -> void:
	var pet := is_instance_valid(target)
	var tapping := tap_time < 1.4
	pose.reach = move_toward(pose.reach, float(pet or tapping), step * 3.7)
	if pet:
		pose.left = to_local(target.global_position).z >= -0.09
		pose.hand = target.global_position + Vector3.UP * 0.35
		pose.hand += target.global_basis.z * sin(t * 4.5) * 0.057
	elif tapping:
		pose.left = true
		pose.hand = to_global(Vector3(0.25, 0.05 + absf(sin(tap_time * 7.5)) * 0.13, 0.32))
