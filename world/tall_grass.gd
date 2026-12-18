extends Area3D

const Ground := preload("terrain.gd")
const LIFETIME := 0.6
const SIZE := Vector3(6.0, 0.72, 2.4)
var _ripples := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
var _next := 0
var _wind: ShaderMaterial


func setup(plants: MultiMeshInstance3D, wind: ShaderMaterial) -> void:
	add_to_group(&"tall_grass")
	collision_layer = 32
	collision_mask = 6
	var volume := CollisionShape3D.new()
	volume.shape = _envelope()
	add_child(volume)
	_wind = wind.duplicate() as ShaderMaterial
	_wind.set_shader_parameter("tall", true)
	_wind.set_shader_parameter("ripples", _ripples)
	plants.name = "Brins"
	plants.material_override = _wind
	add_child(plants)
	set_process(false)


# Le volume englobe aussi les brins aux deux extrémités d’une bande en pente.
func _envelope() -> ConvexPolygonShape3D:
	var vertices := PackedVector3Array()
	var half := SIZE * 0.5
	for x in range(-int(half.x), int(half.x) + 1):
		for z: float in [-half.z, -1.0, 0.0, 1.0, half.z]:
			var foot := Ground.at(position.x + x, position.z + z) - position
			vertices.append(foot - Vector3.UP * 0.09)
			vertices.append(foot + Vector3.UP * SIZE.y)
	var envelope := ConvexPolygonShape3D.new()
	envelope.points = vertices
	return envelope


func disturb(pos: Vector3, strength: float) -> void:
	_ripples[_next] = Vector4(pos.x, pos.z, clampf(strength, 0, 1), 1.0)
	_next = (_next + 1) % _ripples.size()
	_wind.set_shader_parameter("ripples", _ripples)
	set_process(true)


func _process(delta: float) -> void:
	var active := false
	for i in _ripples.size():
		_ripples[i].w = maxf(0, _ripples[i].w - delta / LIFETIME)
		active = active or _ripples[i].w > 0
	_wind.set_shader_parameter("ripples", _ripples)
	set_process(active)
