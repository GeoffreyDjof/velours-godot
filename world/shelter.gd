extends "timber.gd"
## Ancienne remise du verger. Le pan intact repose sur deux poteaux inégaux.
const Ground := preload("terrain.gd")


func _ready() -> void:
	position = Places.shelter()
	var rng := Seed.rng_for(&"world", &"remise")
	for s: int in [-1, 1]:
		for z: float in [-0.71, 0.74]:
			var h := 1.27 - s * 0.42
			var post := Vector3(s * 1.04, h / 2 - 0.19, z)
			plank(post, Vector3(0.15, h + 0.38, 0.15), DARK)
			solid(post, Vector3(0.15, h + 0.38, 0.15))
		beam(Vector3(-1.16, 1.73, 0.75 * s), Vector3(1.16, 0.80, 0.75 * s), 0.15)
		beam(Vector3(-1.04, 1.14, 0.75 * s), Vector3(-0.64, 1.52, 0.75 * s), 0.1)
	for i in 10:
		var x := i * 0.204 - 0.92
		var h := 1.27 - x * 0.40
		plank(Vector3(x, h / 2 - 0.15, 0.81), Vector3(0.194, h + 0.3, 0.1), OAK[i % 6])
	solid(Vector3(0, 0.62, 0.81), Vector3(2.08, 1.72, 0.12))
	_roof(rng)
	_leaves(rng)


func _roof(rng: RandomNumberGenerator) -> void:
	for i in 10:
		var z := 0.98 - i * 0.218
		var p := Vector3(0, 1.42, z)
		plank(p, Vector3(2.95, 0.12, 0.21), OAK[i % 6]).rotation.z = -0.38
		if i >= 7:
			continue
		var fallen := Vector3(1.67, 0.33, z)
		fallen.x += rng.randf_range(-0.1, 0.1)
		plank(fallen, Vector3(1.54, 0.09, 0.211), OAK[i % 6]).rotation.z = -0.87
	solid(Vector3(0, 1.42, 0), Vector3(2.95, 0.12, 2.16)).rotation.z = -0.38
	solid(Vector3(1.67, 0.33, 0.32), Vector3(1.54, 0.12, 1.52)).rotation.z = -0.87


func _leaves(rng: RandomNumberGenerator) -> void:
	for i in 21:
		var p := Vector3(rng.randf_range(0.7, 1.5), 0, rng.randf_range(-0.92, 0.96))
		p.y = 1.51 - p.x * 0.4
		foliage(p, Vector3(0.72, 0.38, 0.5), "658342" if i % 2 else "8ca442")
	_litter(rng)


func _litter(rng: RandomNumberGenerator) -> void:
	var leaf := SphereMesh.new()
	leaf.radial_segments = 8
	leaf.rings = 2
	leaf.material = paint("ffffff")
	leaf.material.vertex_color_use_as_albedo = true
	var leaves := MultiMesh.new()
	leaves.mesh = leaf
	leaves.transform_format = MultiMesh.TRANSFORM_3D
	leaves.use_colors = true
	leaves.instance_count = 200
	var tones := [Color("c68a42"), Color("93532b"), Color("eab859"), Color("79422a")]
	for i in leaves.instance_count:
		var offset := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * Vector2(0.94, 0.73)
		var p := Ground.at(position.x + offset.x, position.z + offset.y)
		p.y += rng.randf_range(0.012, 0.026)
		var size := Vector3(0.078, 0.012, 0.15) * rng.randf_range(0.66, 1.12)
		var axes := Basis(Vector3.UP, rng.randf() * TAU).scaled_local(size)
		leaves.set_instance_transform(i, Transform3D(axes, p - position))
		leaves.set_instance_color(i, tones[i % tones.size()].srgb_to_linear())
	var litter := MultiMeshInstance3D.new()
	litter.multimesh = leaves
	litter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(litter)
