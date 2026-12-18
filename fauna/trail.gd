extends MultiMeshInstance3D

# Deux brins tous les 5 cm, réutilisés dès qu'ils se sont redressés.
const LIFETIME := 0.6
const COUNT := 96
var _remaining := PackedFloat32Array()
var _next := 0
var _last := Vector3.INF


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var straw := CylinderMesh.new()
	straw.radial_segments = 4
	straw.rings = 0
	straw.top_radius = 0.001
	straw.bottom_radius = 0.0035
	straw.height = 0.10
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("fff3af")
	material.emission_enabled = true
	material.emission = Color("ffe4a0")
	material.emission_energy_multiplier = 0.32
	straw.material = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = straw
	multimesh.instance_count = COUNT
	multimesh.visible_instance_count = 0
	_remaining.resize(COUNT)


func advance(delta: float) -> void:
	if multimesh.visible_instance_count == 0:
		return
	var active := false
	for i in multimesh.visible_instance_count:
		if _remaining[i] <= 0.0:
			continue
		_remaining[i] -= delta
		if _remaining[i] < 0.00001:
			_remaining[i] = 0.0
			multimesh.set_instance_transform(i, Transform3D().scaled(Vector3.ZERO))
		else:
			active = true
	if not active:
		multimesh.visible_instance_count = 0
		_next = 0


func disturb(body: CharacterBody3D) -> void:
	var pos := body.global_position
	if pos.distance_squared_to(_last) < 0.05 * 0.05:
		return
	_last = pos
	var query := PhysicsPointQueryParameters3D.new()
	query.position = pos + Vector3.UP * 0.04
	query.collide_with_bodies = false
	query.collide_with_areas = true
	var inside := false
	for hit in body.get_world_3d().direct_space_state.intersect_point(query):
		var area: Area3D = hit.collider
		if area.is_in_group(&"tall_grass"):
			area.disturb(pos, 1.0)
			inside = true
	if inside:
		for side: int in [-1, 1]:
			var tilt := sin(float(_next) * 2.37)
			var stem := body.global_basis.rotated(Vector3.UP, side * (0.72 + tilt * 0.28))
			stem = stem.rotated(stem.x, 0.87 + tilt * 0.21)
			var base := pos + body.global_basis.x * side * 0.032 + body.global_basis.z * 0.064
			multimesh.set_instance_transform(_next, Transform3D(stem, base + stem.y * 0.05))
			if _next >= multimesh.visible_instance_count:
				multimesh.visible_instance_count = _next + 1
			_remaining[_next] = LIFETIME
			_next = (_next + 1) % COUNT
