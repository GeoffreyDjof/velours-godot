extends RefCounted
## Petites grappes opaques au bord de la couronne. Un seul maillage par essence.
## Les feuilles du poirier gardent le matériau effaçable de la caméra.

const Volumes := preload("volumes.gd")
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func hedge() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	_crown(mesh, Volumes.cushion().surface_get_arrays(0), Vector3.UP, 0.13)
	return mesh


func tree(source: Mesh, slim: bool) -> ArrayMesh:
	# Les deux glTF ont leur tronc en surface 0 et poussent suivant +Z avant import.
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(0))
	mesh.surface_set_material(0, source.surface_get_material(0))
	_crown(mesh, source.surface_get_arrays(1), Vector3.BACK, 0.0028 if slim else 0.0022)
	return mesh


func _crown(mesh: ArrayMesh, data: Array, up: Vector3, size: float) -> void:
	_vertices = data[Mesh.ARRAY_VERTEX]
	_normals = data[Mesh.ARRAY_NORMAL]
	_indices = data[Mesh.ARRAY_INDEX]
	var smooth: Dictionary[Vector3, Vector3] = {}
	for i in _vertices.size():
		var p := _vertices[i]
		smooth[p] = smooth.get(p, Vector3.ZERO) + _normals[i]
	for i in _vertices.size():
		var n := smooth[_vertices[i]].normalized()
		_normals[i] = (n + up * 0.29).normalized()
		var value := smoothstep(-0.88, 0.72, n.dot(up))
		_colors.append(Color("688894").lerp(Color("e6e9bb"), value))
	var distant := _indices.duplicate()
	var index := 0
	for p: Vector3 in smooth:
		var n := smooth[p].normalized()
		if not n.is_zero_approx():
			_sprig(p, n, up, size, index)
		index += 1
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	# À distance, ne soumettre que la masse intérieure, sans changer de matériau.
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {size * 0.16: distant})


func _sprig(p: Vector3, n: Vector3, up: Vector3, size: float, index: int) -> void:
	var tangent := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else up).normalized()
	for j in 3:
		var d := tangent.rotated(n, index * 2.4 + j * 2.08)
		var length := size * (0.87 + 0.24 * sin(index * 31 + j))
		var side := d.cross(n) * length * 0.34
		var axis := (d + n * 0.36) * length
		var base := p - n * 0.07 * length
		var first := _vertices.size()
		for offset: Vector3 in [Vector3.ZERO, axis * 0.44 - side, axis * 0.81 - side * 0.66,
				axis, axis * 0.81 + side * 0.66, axis * 0.44 + side]:
			_vertices.append(base + offset)
			_normals.append((n + d * 0.31 + up * 0.48).normalized())
			var tone := 0.48 + 0.27 * n.dot(up) + 0.24 * sin(index * 17 + j)
			_colors.append(Color("6b9990").lerp(Color("ffffab"), tone + 0.17 * offset.length() / length))
		for k in [0, 1, 5, 5, 1, 2, 5, 2, 4, 4, 2, 3]:
			_indices.append(first + k)
