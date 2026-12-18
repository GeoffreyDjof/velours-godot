extends Node
## Vérifie les scènes héritées, donc aussi la véritable conversion GLB → PackedScene.

const MISO := preload("res://assets/chats/miso/miso.glb")
const NID := ["crawl", "knead", "suckle", "play_pounce"]
const ONCE := ["attack", "jump", "call", "hit", "death", "play_pounce", "pounce"]


func test_chaton() -> void:
	_check("chaton", 12, NID)


func test_frere() -> void:
	_check("frere", 12, NID)


func test_soeur() -> void:
	_check("soeur", 12, NID)


func test_jeune() -> void:
	_check("jeune", 25, [])


func test_vieux() -> void:
	_check("vieux", 34, ["knead"])


func test_mere() -> void:
	_check("mere", 34, ["paw_raised", "carry_mouse", "lie_nursing"])


func test_matou() -> void:
	_check("matou", 34, ["threat"])


func test_renard() -> void:
	_check("renard", 40, ["idle", "walk", "trot", "sniff", "pounce", "flee"])


func _check(id: String, height: int, clips: Array) -> void:
	var category := "faune" if id == "renard" else "chats"
	var path := "res://assets/%s/%s/%s.tscn" % [category, id, id.capitalize()]
	var packed := load(path) as PackedScene
	assert(packed != null and packed.can_instantiate(), path)
	var model := packed.instantiate()
	var reference := MISO.instantiate()
	add_child(reference)
	add_child(model)
	var player := model.get_node("AnimationPlayer") as AnimationPlayer
	var other := reference.get_node("AnimationPlayer") as AnimationPlayer
	var rig := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var mesh := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_skeleton(rig, reference.find_child("Skeleton3D", true, false))
	_geometry(mesh.mesh, rig, height)
	var expected := PackedStringArray(clips)
	if id != "renard":
		expected.append_array(other.get_animation_list())
	if id == "vieux":
		assert(player.get_animation("walk").length > other.get_animation("walk").length)
	assert(player.get_animation_list().size() == expected.size(), path)
	for clip in expected:
		assert(player.has_animation(clip), id + " · " + clip)
		_sample(player, rig, mesh, clip)
	print(id, " · ", mesh.mesh.get_faces().size() / 3, " triangles · ", expected.size(), " clips")


func _skeleton(rig: Skeleton3D, reference: Skeleton3D) -> void:
	assert(rig.get_bone_count() == reference.get_bone_count())
	for i in reference.get_bone_count():
		assert(rig.get_bone_name(i) == reference.get_bone_name(i))
		assert(rig.get_bone_parent(i) == reference.get_bone_parent(i))


func _geometry(mesh: Mesh, rig: Skeleton3D, height: int) -> void:
	var triangles := mesh.get_faces().size() / 3
	if height == 12:
		assert(triangles > 0 and triangles < 3000)
	else:
		assert(triangles >= 3000 and triangles < 9000)
	var mat := mesh.surface_get_material(0) as BaseMaterial3D
	assert(mat.vertex_color_use_as_albedo and mat.roughness > .85)
	var arrays := mesh.surface_get_arrays(0)
	_coat(arrays)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	# Section dorsale entre omoplates, avant la remontée du cou.
	var neck := rig.get_bone_global_rest(rig.find_bone("Neck")).origin
	var top := 0.0
	for v in vertices:
		if absf(v.x) < .001 and v.z > neck.z * .85 and v.z < neck.z * .95:
			top = maxf(top, v.y)
	assert(absf(top * 100 - height) < .2, "Garrot mesuré en cm · " + str(top * 100))


func _coat(arrays: Array) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var smooth_faces := 0
	for i in range(0, indices.size(), 3):
		var a := normals[indices[i]]
		var b := normals[indices[i + 1]]
		var c := normals[indices[i + 2]]
		if not a.is_equal_approx(b) or not a.is_equal_approx(c):
			smooth_faces += 1
	assert(smooth_faces * 2 > indices.size() / 3, "La majorité des triangles doit être lissée")
	# Aux limites de la robe, une même position garde sa normale et deux couleurs distinctes.
	var seen: Dictionary[Vector3, int] = {}
	for i in vertices.size():
		var j: int = seen.get(vertices[i], i)
		if colors[i] != colors[j] and normals[i].is_equal_approx(normals[j]):
			return
		seen[vertices[i]] = i
	assert(false, "Aucune démarcation de robe sur une surface lissée")


func _sample(player: AnimationPlayer, rig: Skeleton3D, mesh: MeshInstance3D, clip: String) -> void:
	var animation := player.get_animation(clip)
	assert(animation.length > 0 and animation.get_track_count() > 0)
	assert(animation.loop_mode == (Animation.LOOP_NONE if clip in ONCE else Animation.LOOP_LINEAR), clip)
	player.play(clip)
	var root := rig.find_bone("Root")
	var left := rig.find_bone("Forepaw.L")
	var right := rig.find_bone("Forepaw.R")
	var lids := rig.find_bone("Lids")
	var amplitude := Vector2.ZERO
	for frame in range(roundi(animation.length * 60) + 1):
		player.seek(frame / 60.0, true)
		assert(rig.get_bone_global_pose(root).is_equal_approx(Transform3D.IDENTITY), clip)
		for i in rig.get_bone_count():
			assert(rig.get_bone_global_pose(i).is_finite(), clip)
		if clip in ["crawl", "knead", "suckle"]:
			assert(rig.get_bone_pose_scale(lids).y < .1, clip)
		if clip in ["knead", "paw_raised"]:
			var diff := rig.get_bone_global_pose(left).origin.y - rig.get_bone_global_pose(right).origin.y
			amplitude.x = minf(amplitude.x, diff)
			amplitude.y = maxf(amplitude.y, diff)
	if clip == "knead":
		assert(amplitude.x < -.015 and amplitude.y > .015, "Appuis alternés")
	if clip == "paw_raised":
		assert(amplitude.y > .08 and is_zero_approx(amplitude.x), "Antérieur gauche levé")
	if clip in ["carry_mouse", "threat"]:
		assert(mesh.get_blend_shape_count() == 1)
	if mesh.get_blend_shape_count() > 0:
		var amount := 1.0 if clip in ["carry_mouse", "threat"] else 0.0
		assert(is_equal_approx(mesh.get_blend_shape_value(0), amount), clip)
