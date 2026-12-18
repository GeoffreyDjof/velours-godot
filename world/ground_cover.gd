extends Resource
## Herbe rase et empreinte d’ombre communes à toutes les graines, cuites avec terrain.res.

const Ground := preload("terrain.gd")
const TILE := 16
const DENSITY := 12

@export var grass: Dictionary[Vector3, PackedFloat32Array] = {}
@export var shadow: Image


func bake() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for x in range(-60, 60, TILE):
		for z in range(-40, 40, TILE):
			_tile(x, z, rng)
	shadow = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length()
			shadow.set_pixel(x, y, Color(1, 1, 1, 1.0 - smoothstep(0, 32, d)))


func _tile(x: int, z: int, rng: RandomNumberGenerator) -> void:
	var buffer := PackedFloat32Array()
	var width := mini(60 - x, TILE)
	var origin := Vector3(x + width * 0.5, 0, z + TILE * 0.5)
	for i in width * TILE * DENSITY:
		var u := x + rng.randf() * width
		var v := z + rng.randf() * TILE
		var verge := Ground.path_distance(u, v)
		if verge < rng.randf_range(-0.14, 0.12):
			continue
		var size := rng.randf_range(0.63, 1.36) * smoothstep(-0.23, 0.35, verge)
		var base := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size)
		append_tuft(buffer, base, Ground.at(u, v) - origin, u, rng)
	grass[origin] = buffer


static func append_tuft(buffer: PackedFloat32Array, base: Basis, pos: Vector3,
		x: float, rng: RandomNumberGenerator) -> void:
	var green := Color("628e39").lerp(Color("acc756"), rng.randf())
	var gold := Color("b88638").lerp(Color("ffe391"), rng.randf())
	var c := green.lerp(gold, smoothstep(7, 13, x)).srgb_to_linear()
	append_transform(buffer, base, pos)
	buffer.append_array(PackedFloat32Array([c.r, c.g, c.b, c.a]))


# MultiMesh attend les trois lignes de la matrice 3 × 4, puis la couleur si activée.
static func append_transform(buffer: PackedFloat32Array, basis: Basis, pos: Vector3) -> void:
	buffer.append_array(PackedFloat32Array([
		basis.x.x, basis.y.x, basis.z.x, pos.x,
		basis.x.y, basis.y.y, basis.z.y, pos.y,
		basis.x.z, basis.y.z, basis.z.z, pos.z,
	]))
