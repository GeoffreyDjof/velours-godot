extends Node3D

# Coordonnées du modèle au repos. Les détails suivent la tête dans tous les clips.
func attach(model: Node3D, coat: Color) -> void:
	var skeleton: Skeleton3D = model.get_node("RootNode/RatArmature/Skeleton3D")
	var head := BoneAttachment3D.new()
	skeleton.add_child(head)
	head.bone_name = "Head"
	head.add_child(self)
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone("Head"))
	transform = (skeleton.global_transform * rest).affine_inverse() * model.global_transform
	for side: int in [-1, 1]:
		var eye := Vector3(0.252 * side, 1.49, 1.49)
		_bead(eye, Vector3.ONE * 0.102, Color("211922"))
		_bead(eye + Vector3(0.048 * side, 0.053, 0.069), Vector3.ONE * 0.027, Color.WHITE)
		var ear := Vector3(0.27 * side, 1.76, 1.09)
		_bead(ear, Vector3(0.238, 0.26, 0.082), coat, side * 0.52)
		_bead(ear + Vector3(0.028 * side, 0.012, 0.049),
			Vector3(0.177, 0.199, 0.056), Color("ef9a95"), side * 0.52)
		for i in 3:
			var root := Vector3(side * 0.132, 1.255, 1.854)
			var tip := root + Vector3(side * 0.48, (i - 1) * 0.079, 0.1 - i * 0.105)
			_bead((root + tip) * 0.5, Vector3(0.008, 0.008, root.distance_to(tip) * 0.53),
				Color("ffe8d6")).look_at(to_global(tip))


func _bead(pos: Vector3, radii: Vector3, tint: Color, yaw := 0.0) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 6
	mesh.radius = 1.0
	mesh.height = 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mesh.material = mat
	piece.mesh = mesh
	add_child(piece)
	piece.position = pos
	piece.rotation.y = yaw
	piece.scale = radii
	return piece
