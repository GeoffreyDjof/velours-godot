extends "scenery.gd"

const Places := preload("places.gd")
const OAK := ["89593d", "986746", "ad7950", "99613c", "855338", "ab7048"]
const DARK := "5b3a31"
const IRON := "394452"
const TILE := ["984d3e", "b76348", "ac563f", "c47252"]
var _wood: Dictionary[String, ShaderMaterial] = {}


func plank(pos: Vector3, size: Vector3, tint: String) -> MeshInstance3D:
	if not _wood.has(tint):
		var grain := ShaderMaterial.new()
		grain.shader = preload("res://look/wood.gdshader")
		grain.set_shader_parameter("tint", Color(tint))
		_wood[tint] = grain
	var piece := rounded_block(pos, size, tint)
	piece.material_override = _wood[tint]
	return piece


func beam(a: Vector3, b: Vector3, width: float, tint := DARK) -> void:
	var size := Vector3(width, a.distance_to(b), width)
	plank((a + b) / 2, size, tint).quaternion = Quaternion(Vector3.UP, (b - a).normalized())
