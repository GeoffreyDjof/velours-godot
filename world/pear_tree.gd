extends "scenery.gd"

const FADE_SECONDS := 0.25
const BARK := "604238"
const BRANCH := "80563e"
const LEAVES := ["25494b", "456d50", "618846", "839b51", "a7b94f"]

var _leaves: Array[MeshInstance3D] = []
var _fading := false
var _wood: Dictionary[String, ShaderMaterial] = {}


func _ready() -> void:
	var root := Vector3(0, -0.14, 0)
	var bend := Vector3(0.33, 1.33, -0.18)
	var crown := Vector3(0.67, 2.85, -0.40)
	limb(root, bend, 0.27, 0.19, BARK)
	limb(bend, crown, 0.20, 0.115, BRANCH)
	solid((root + bend) / 2, Vector3(0.39, 1.52, 0.39)).quaternion = Quaternion(Vector3.UP, (bend - root).normalized())
	solid((bend + crown) / 2, Vector3(0.28, 1.6, 0.28)).quaternion = Quaternion(Vector3.UP, (crown - bend).normalized())
	for i in 6:
		limb(Vector3.UP * 0.32, Vector3.RIGHT.rotated(Vector3.UP, i * 1.05) * 0.56, 0.14, 0.04, BARK)
	_grip("Fourche1", Vector3(0.09, 0.25, 0), Vector3(-0.74, 0.55, 0.64))
	_grip("Fourche2", Vector3(0.22, 0.76, -0.10), Vector3(0.62, 1.20, 1.01))
	_grip("Fourche3", Vector3(0.42, 1.51, -0.19), Vector3(1.59, 2, 0.13))
	_grip("SortieEst", bend, Vector3(2.42, 1.53, -0.56))
	_grip("SortieNord", bend, Vector3(1.04, 1.51, -1.71))
	$Fourche1.set_meta(&"next_grip", $Fourche2)
	$Fourche2.set_meta(&"next_grip", $Fourche3)
	_foliage(crown)


func limb(a: Vector3, b: Vector3, foot: float, tip: float, tint: String) -> MeshInstance3D:
	var branch := super.limb(a, b, foot, tip, tint)
	if foot < 0.04:
		return branch
	if not _wood.has(tint):
		var bark := ShaderMaterial.new()
		bark.shader = preload("res://look/wood.gdshader")
		bark.set_shader_parameter("tint", Color(tint))
		_wood[tint] = bark
	branch.material_override = null
	branch.mesh.material = _wood[tint]
	# Les articulations et extrémités suivent le diamètre des branches existantes.
	for end: Vector3 in [a, b]:
		var radius := foot if end == a else tip
		var joint := clump(end, Vector3.ONE * radius * 2.03, tint)
		joint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return branch


func _leaf(pos: Vector3, size: Vector3, tint: String) -> MeshInstance3D:
	var leaf := foliage(pos, size, tint)
	# Les touffes d'une même teinte partagent la peinture, mais pas leur opacité.
	var material := leaf.material_override.duplicate() as StandardMaterial3D
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
	leaf.material_override = material
	_leaves.append(leaf)
	return leaf


# Le bras de caméra évite les branches solides. Écarter aussi les touffes
# décoratives qui coupent la ligne de vue, sans ajouter de collision au chat.
func _process(delta: float) -> void:
	var cat := get_tree().get_first_node_in_group(&"player_cat") as Node3D
	var camera := get_viewport().get_camera_3d()
	var near := cat and camera and cat.global_position.distance_squared_to(global_position) <= 49.0
	if not near and not _fading:
		return
	var back := cat.global_position + Vector3.UP * 0.19 if near else Vector3.ZERO
	_fading = false
	for leaf in _leaves:
		var target := 1.0
		if near:
			var box := leaf.get_aabb().grow(0.14)
			if box.intersects_segment(leaf.to_local(camera.global_position), leaf.to_local(back)) != null:
				target = 0.0
		var material := leaf.material_override as StandardMaterial3D
		var alpha := material.albedo_color.a
		if alpha != target:
			alpha = move_toward(alpha, target, delta / FADE_SECONDS)
			material.albedo_color.a = target if absf(alpha - target) < 1e-6 else alpha
		if material.albedo_color.a < 1.0:
			_fading = true


func _grip(label: String, start: Vector3, top: Vector3) -> void:
	var axis := (top - start) * Vector3(1, 0, 1)
	var orientation := Basis.looking_at(axis.normalized())
	var center := top - Vector3.UP * 0.13
	var length := 1.03
	var half := axis.normalized() * length * 0.5
	limb(start, center - half * 0.75, 0.16, 0.14, BARK)
	limb(center - half, center + half, 0.14, 0.11, BRANCH)
	var seat := clump(top - Vector3.UP * 0.064, Vector3.ONE, "a37248")
	seat.basis = orientation.scaled_local(Vector3(0.39, 0.14, 1.15))
	_twigs(center + half * 0.84, half)
	solid(top - Vector3.UP * 0.11, Vector3(0.36, 0.22, length), 8).basis = orientation
	var grip := Marker3D.new()
	grip.name = label
	grip.transform = Transform3D(orientation, top)
	grip.set_meta(&"grip_radius", 0.18)
	grip.add_to_group(&"climb_grip")
	add_child(grip)


func _twigs(base: Vector3, direction: Vector3) -> void:
	var turn := direction.rotated(Vector3.UP, 0.57)
	var tip := base + turn * 0.71 + Vector3.UP * 0.21
	limb(base, tip, 0.093, 0.042, BRANCH)
	for i in 3:
		var side := turn.rotated(Vector3.UP, i * 1.37 - 1.53)
		var leaf := tip + side * 0.39 + Vector3.UP * (0.075 + 0.042 * i)
		limb(tip, leaf, 0.028, 0.009, BRANCH)
		var bud := _leaf(leaf, Vector3(0.225, 0.048, 0.118), LEAVES[i + 2])
		bud.rotation = Vector3(i * 0.26, i * 2.4, -0.21)
	if base.y > 1.1:
		_pear(tip - Vector3.UP * 0.13)


func _foliage(crown: Vector3) -> void:
	var rng := Seed.rng_for(&"world", &"ramure")
	for i in 9:
		var axis := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var center := crown + axis * (1.65 - i * 0.17) + Vector3.UP * (0.53 + i * 0.15)
		limb(crown - Vector3.UP * 0.33, center, 0.095, 0.05, BRANCH)
		_leaf(center, Vector3(2.08, 1.32, 1.84), LEAVES[1 + i % 3]).rotation.y = i
		for j in 4:
			var side := Vector3.RIGHT.rotated(Vector3.UP, rng.randf_range(0, TAU))
			var tip := center + side * 0.83 + Vector3.UP * rng.randf_range(-0.27, 0.51)
			_leaf(tip, Vector3(1.16, 0.82, 1.10), LEAVES[0 if tip.y < center.y else 3 + j % 2])
			if j % 2 == 0:
				_pear(tip - Vector3.UP * 0.43)


func _pear(p: Vector3) -> void:
	limb(p, p + Vector3.UP * 0.13, 0.01, 0.009, BRANCH)
	clump(p, Vector3(0.108, 0.17, 0.108), "eac747")
	clump(p - Vector3.UP * 0.045, Vector3(0.16, 0.15, 0.16), "f1ce57")
