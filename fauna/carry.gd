extends RefCounted


static func pose(cat: Node3D) -> Transform3D:
	if cat.has_method(&"carry_anchor"):
		var anchor: Node3D = cat.carry_anchor()
		if is_instance_valid(anchor):
			return anchor.global_transform
	return cat.global_transform.translated_local(Vector3(0, 0.12, 0.22))
