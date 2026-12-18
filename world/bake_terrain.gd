extends SceneTree
## Régénérer après modification du relief avec godot --headless --script res://world/bake_terrain.gd

const Ground := preload("terrain.gd")


func _initialize() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	Ground.build_grid()
	for z in range(-Ground.HALF_Z, Ground.HALF_Z + 1):
		for x in range(-Ground.HALF_X, Ground.HALF_X + 1):
			surface.set_uv(Vector2(Ground.path_distance(x, z), 0.0))
			surface.add_vertex(Ground.at(x, z))
	for z in 80:
		for x in 120:
			var a := z * Ground.STRIDE + x
			var b := a + Ground.STRIDE
			for i: int in [a, a + 1, b, b, a + 1, b + 1]:
				surface.add_index(i)
	surface.generate_normals()
	var error := ResourceSaver.save(surface.commit(), "res://world/terrain.res", ResourceSaver.FLAG_COMPRESS)
	if error == OK:
		var cover := preload("ground_cover.gd").new()
		cover.bake()
		error = ResourceSaver.save(cover, "res://world/ground_cover.res", ResourceSaver.FLAG_COMPRESS)
	quit(error)
