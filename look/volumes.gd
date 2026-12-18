extends RefCounted
## Modelé visuel uniquement. Les dimensions restent celles du décor en mètres.


static func cushion() -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 18
	sphere.rings = 9
	var arrays := sphere.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		var p := points[i]
		var wave := sin(p.x * 11 + p.z * 7) * cos(p.y * 13 + p.x * 5)
		points[i] *= 1.0 + 0.075 * wave
	# Conserver les normales sphériques malgré les petites irrégularités du contour.
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func bevel(size: Vector3) -> ArrayMesh:
	var box := BoxMesh.new()
	box.size = size
	box.subdivide_width = 2
	box.subdivide_height = 2
	box.subdivide_depth = 2
	var arrays := box.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var radius := minf(0.033, size[size.min_axis_index()] * 0.32)
	var core := size * 0.5 - Vector3.ONE * radius
	for i in points.size():
		# Deux boucles par face, rejetées vers les bords pour garder le milieu plat.
		var p := points[i]
		var edge := p.sign() * core
		var n := normals[i]
		for axis in 3:
			if absf(p[axis]) > size[axis] * 0.45:
				n[axis] = signf(p[axis])
		normals[i] = n.normalized()
		points[i] = edge + normals[i] * radius
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
