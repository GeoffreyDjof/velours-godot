extends "scenery.gd"

const Scenery := preload("scenery.gd")
const Ground := preload("terrain.gd")
const HOUSE := preload("res://assets/ferme/maison/maison.glb")
const BARN := preload("Barn.tscn")
const BUSH := preload("res://assets/vegetation/buisson/buisson.glb")
const WOOD := "855635"
const BLUE := "426782"
const LINEN := "f7e6be"


func _ready() -> void:
	_buildings()
	_awning()
	_wisteria()
	_bed()
	_bowl()
	_laundry()
	for p: Vector3 in [Vector3(-27.3, 0, -8.7), Vector3(-19.1, 0, -10.6),
			Vector3(-18.5, 0, -11.2), Vector3(-26.8, 0, -10.9), Vector3(-8.6, 0, -14.4)]:
		model(BUSH, p, 0.59, p.x)


func _buildings() -> void:
	model(BARN, preload("places.gd").BARN, 1.0)
	var cottage := model(HOUSE, Vector3(-22, 0.0, -14), 18.0)
	var facade: MeshInstance3D = cottage.find_child("Cottage", true, false)
	var plaster := ShaderMaterial.new()
	plaster.shader = preload("shaders/lime.gdshader")
	plaster.set_shader_parameter("palette", facade.get_active_material(0).albedo_texture)
	facade.material_override = plaster
	solid(Vector3(-22, 1.54, -14.3), Vector3(4.93, 3.08, 7.42))
	_window()
	_loft()
	for z: float in [-13.3, -15.3]:
		for side: int in [-1, 1]:
			for sign_x: int in [-1, 1]:
				var pos := Vector3(-22 + sign_x * 2.49, 1.3, z + side * 0.67)
				rounded_block(pos, Vector3(0.06, 1, 0.39), BLUE)


func _window() -> void:
	var center := Vector3(-20.35, 1.31, -10.55)
	var pane := rounded_block(center, Vector3(0.89, 0.93, 0.055), "354655")
	pane.name = "Fenetre"
	var glass := pane.material_override as StandardMaterial3D
	glass.emission = Color("ffac4a")
	glass.emission_energy_multiplier = 3.7
	var glow := OmniLight3D.new()
	glow.name = "Lueur"
	glow.position = center + Vector3.BACK * 0.63
	glow.light_color = Color("ffac53")
	glow.light_energy = 1.36
	glow.omni_range = 4.65
	add_child(glow)
	for i: int in [-1, 0, 1]:
		rounded_block(center + Vector3(i * 0.435, 0, 0.042), Vector3(0.043, 0.98, 0.06), "f3e2bf")
		rounded_block(center + Vector3(0, i * 0.46, 0.042), Vector3(0.91, 0.039, 0.06), "f3e2bf")
	for side: int in [-1, 1]:
		var edge := center + Vector3(side * 0.68, 0, 0)
		for j in 4:
			rounded_block(edge + Vector3(j * 0.102 - 0.153, 0, 0), Vector3(0.098, 1, 0.073), BLUE)
		for h: float in [-0.31, 0.31]:
			rounded_block(edge + Vector3(0, h, 0.05), Vector3(0.4, 0.062, 0.04), "324f68")
	rounded_block(center - Vector3.UP * 0.55, Vector3(1.05, 0.12, 0.23), "c5ae89")

	rounded_block(center + Vector3(0, -0.65, 0.11), Vector3(1.13, 0.18, 0.26), "99583e")
	for i in 12:
		var p := center + Vector3(i * 0.088 - 0.49, -0.53, 0.20)
		foliage(p, Vector3(0.20, 0.14, 0.21), "528447").rotation.z = i * 0.68
		for j in 3:
			var bud := p + Vector3(j * 0.032 - 0.03, 0.078 + 0.051 * sin(i * 1.5 + j), 0.08)
			clump(bud, Vector3.ONE * 0.065, "f57b76" if i % 3 else "ffd1a3")


func _loft() -> void:
	var center := Vector3(-22, 3.28, -10.52)
	for i in 3:
		var radius := 0.45 - 0.058 * i
		var p := center + Vector3.BACK * 0.025 * i
		limb(p, p + Vector3.BACK * 0.029, radius, radius, ["59382e", "c69062", "314758"][i])
	for i in range(-2, 3):
		var length := sqrt(0.33 * 0.33 - i * i * 0.0121)
		rounded_block(center + Vector3(0, 0.11 * i, 0.092), Vector3(length * 2, 0.062, 0.038), BLUE)


func _awning() -> void:
	for x: float in [-26.65, -23.45]:
		for z: float in [-11.4, -7.65]:
			if x > -24 and z < -10:
				continue
			var h := 2.45 if z < -10 else 1.97
			var post := Vector3(x, h / 2, z)
			rounded_block(post, Vector3(0.13, h, 0.13), WOOD)
			solid(post, Vector3(0.13, h, 0.13))
			var dx := 0.46 if x < -24 else -0.46
			limb(Vector3(x, h - 0.5, z), Vector3(x + dx, h - 0.09, z), 0.059, 0.059, WOOD)
	rounded_block(Vector3(-25.05, 1.90, -7.65), Vector3(3.66, 0.13, 0.17), "613f2c")
	for i in 19:
		var cover := rounded_block(Vector3(-26.85 + 0.2 * i, 2.24, -9.5), Vector3(0.198, 0.11, 4.45),
				"965d40" if i % 2 else "aa7050")
		cover.rotation.x = 0.133


func _wisteria() -> void:
	var rng := Seed.rng_for(&"world", &"glycine")
	for i in 24:
		var x := -26.86 + 0.157 * i
		var p := Vector3(x, 2.04 + 0.06 * sin(i * 0.56), -7.34)
		var size := rng.randf_range(0.22, 0.51)
		foliage(p, Vector3(0.48, size * 0.68, size), "598044" if i % 3 else "8fa642")
		if i % 3 == 2:
			continue
		var n := rng.randi_range(5, 11)
		for j in n:
			var offset := Vector3(sin(j * 2.4 + i) * 0.038, -0.036 * j, 0.12 + cos(j * 2.4) * 0.038)
			var bud := clump(p + offset, Vector3(1, 1.33, 1) * (0.115 - 0.083 * j / n), "a092d5" if j % 3 else "d6b7ed")
			bud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 11:
		var p := Vector3(-26.65 + sin(i) * 0.099, 0.17 * i + 0.18, -7.65 + cos(i) * 0.099)
		foliage(p, Vector3(0.26, 0.33, 0.32), "557b42")


func _bed() -> void:
	var center := Vector3(-25, 0, -9)
	rounded_block(center + Vector3.UP * 0.42, Vector3(2.07, 0.12, 0.81), "809b9c")
	rounded_block(center + Vector3.UP * 0.5, Vector3(2.04, 0.075, 0.80), LINEN)
	var plaid := rounded_block(center + Vector3(-0.49, 0.555, 0), Vector3(0.93, 0.08, 0.84), "507a8b")
	var cotton := ShaderMaterial.new()
	cotton.shader = preload("res://look/blanket.gdshader")
	plaid.material_override = cotton
	for x: float in [-0.92, -0.78, -0.12]:
		rounded_block(center + Vector3(x, 0.6, 0), Vector3(0.047, 0.018, 0.84), "ebc36b")
	clump(center + Vector3(0.72, 0.605, 0), Vector3(0.56, 0.23, 0.74), "fff6da")
	solid(center + Vector3.UP * 0.46, Vector3(2.07, 0.16, 0.81))
	for side: int in [-1, 1]:
		var end := center + Vector3.RIGHT * side * 0.86
		for dz: float in [-0.36, 0.36]:
			limb(end + Vector3.BACK * dz, end + Vector3(0, 0.41, -dz), 0.039, 0.038, WOOD)
		limb(center + Vector3(-1.09, 0.41, side * 0.41), center + Vector3(1.09, 0.41, side * 0.41), 0.033, 0.033, WOOD)


func _bowl() -> void:
	var pos := Vector3(-22.4, 0, -8.15)
	limb(pos, pos + Vector3.UP * 0.11, 0.19, 0.144, BLUE)
	limb(pos + Vector3.UP * 0.11, pos + Vector3.UP * 0.13, 0.153, 0.153, LINEN)
	limb(pos + Vector3.UP * 0.13, pos + Vector3.UP * 0.132, 0.126, 0.126, "714831")
	for i in 15:
		var p := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * 0.092 * i / 15.0
		clump(pos + p + Vector3.UP * 0.135, Vector3.ONE * 0.038, "ad7647")


# La face ouverte regarde le repère de sieste. Les deux axes de passage restent libres.
func cardboard(spot: Vector3) -> Marker3D:
	var box := Scenery.new()
	box.name = "Carton"
	# Côté cour, laisser libre la diagonale qui rejoint le seuil de la grange.
	var offset := 0.80 if spot.z < 0 else -0.80
	var yaw := 3.0 * PI / 4.0 if spot.z < 0 else -PI / 4.0
	box.position = Ground.at(spot.x + offset, spot.z + offset)
	box.basis = _slope(box.position) * Basis(Vector3.UP, yaw)
	add_child(box)
	_fold(box)
	_label(box)
	var spawn := Marker3D.new()
	spawn.name = "Arrivee"
	# Ronce reste à moins d'un mètre du repère, à l'intérieur du carton.
	spawn.position = Vector3(0.22, 0.008, 0)
	box.add_child(spawn)
	spawn.global_basis = Basis(Vector3.UP, yaw - PI / 2.0)
	return spawn


func _slope(p: Vector3) -> Basis:
	var dx := Ground.at(p.x + 0.4, p.z) - Ground.at(p.x - 0.4, p.z)
	var dz := Ground.at(p.x, p.z + 0.4) - Ground.at(p.x, p.z - 0.4)
	return Basis(Quaternion(Vector3.UP, dz.cross(dx).normalized()))


func _fold(box: Scenery) -> void:
	for side: int in [-1, 1]:
		var wall := Vector3(0, 0.18, side * 0.32)
		var size := Vector3(0.90, 0.38, 0.022)
		box.rounded_block(wall, size, "d8ac78")
		box.solid(wall, size)
		var flap := box.rounded_block(wall + Vector3(0, 0.24, side * 0.11), Vector3(0.90, 0.017, 0.25), "daa875")
		flap.rotation.x = -side * 0.43
	var back := Vector3(-0.45, 0.18, 0)
	box.rounded_block(back, Vector3(0.022, 0.38, 0.66), "bc8d56")
	box.solid(back, Vector3(0.022, 0.38, 0.66))
	box.rounded_block(Vector3.ZERO, Vector3(0.9, 0.016, 0.64), "99663f")
	box.rounded_block(Vector3(0.61, 0, 0), Vector3(0.32, 0.012, 0.64), "bc8d56")


func _label(box: Scenery) -> void:
	var label := Label3D.new()
	label.position = Vector3(-0.035, 0.21, 0.334)
	label.text = "PARIS 11ᵉ\n· FRAGILE ·"
	label.font_size = 66
	label.pixel_size = 0.00160
	label.outline_size = 0
	label.modulate = Color("59382b")
	label.shaded = true
	box.add_child(label)


func _laundry() -> void:
	var start := Vector3(-17.8, 2.17, -8.3)
	var end := Vector3(-11.1, 2.17, -8.3)
	for p: Vector3 in [start, end]:
		limb(p - Vector3.UP * 2.17, p + Vector3.UP * 0.16, 0.062, 0.05, WOOD)
		solid(p - Vector3.UP * 1.1, Vector3(0.12, 2.2, 0.12))
	limb(start, end, 0.01, 0.01, "705542")
	for i in 5:
		var cloth := PlaneMesh.new()
		cloth.orientation = PlaneMesh.FACE_Z
		cloth.size = Vector2(1.05, 1.31 if i % 2 == 0 else 0.82)
		cloth.subdivide_width = 23
		cloth.subdivide_depth = 8
		var wind := ShaderMaterial.new()
		wind.shader = preload("shaders/laundry.gdshader")
		wind.set_shader_parameter("fabric", Color(["fff8ec", "aecfce", "fffaf1", "f9ddaf", "fffaf5"][i]))
		wind.set_shader_parameter("stripes", i == 1)
		cloth.material = wind
		var pin := start + Vector3.RIGHT * (0.85 + i * 1.24)
		mesh_at(cloth, pin - Vector3.UP * cloth.size.y / 2)
		for dx: float in [-0.45, 0.45]:
			rounded_block(pin + Vector3.RIGHT * dx, Vector3(0.028, 0.1, 0.035), WOOD)
