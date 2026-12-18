extends RefCounted
## Trois plans de collines à l'extérieur des limites du terrain.
## La vallée s'éclaircit vers le bas et les crêtes portent une lisière irrégulière.

const STEPS := 3072
const RIDGE := [Color("253952"), Color("52669b"), Color("9fa1c9")]
const VALLEY := [Color("a7a4aa"), Color("c2b5bc"), Color("dccbcb")]


static func mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 3:
		for i in STEPS + 1:
			var a := TAU * i / STEPS
			var axis := Vector3.RIGHT.rotated(Vector3.UP, a)
			var radius := 85.0 + row * 54.0
			var height := 8.6 + 8.9 * row + 2.4 * sin(7 * a + row * 4.7) + 1.5 * cos(15 * a + row)
			var grove := smoothstep(0.1, 0.9, sin(a * 24 + row * 5))
			var canopy := 0.53 + 0.24 * cos(a * 203) + 0.21 * sin(a * 637) + 0.12 * sin(a * 1153)
			var peak := height + grove * canopy
			surface.set_normal((Vector3.UP * 0.45 - axis).normalized())
			surface.set_color(VALLEY[row].srgb_to_linear())
			surface.add_vertex(axis * radius + Vector3.DOWN * 5.0)
			surface.set_color(RIDGE[row].srgb_to_linear())
			surface.add_vertex(axis * radius + Vector3.UP * peak)
			if i < STEPS:
				var first := (row * (STEPS + 1) + i) * 2
				for offset in [0, 1, 2, 1, 3, 2]:
					surface.add_index(first + offset)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.metallic_specular = 0.0
	surface.set_material(paint)
	return surface.commit()
