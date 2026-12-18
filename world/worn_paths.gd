extends RefCounted
## Une case de 20 cm, un compteur par case visitée. Les clefs décimales
## restent les mêmes après un aller-retour JSON. L'image se reconstruit au réveil.
const Ground := preload("terrain.gd")
const Places := preload("places.gd")
const SCALE := 5
const WIDTH := Ground.HALF_X * 2 * SCALE
const HEIGHT := Ground.HALF_Z * 2 * SCALE
const FULL := 6
const OUT := Vector2i(-1, -1)
const UPLOAD_INTERVAL := 10
const SHELTER_RADII := Vector2(1.34, 1.04)

var texture: ImageTexture
var _field := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_R8)
var _previous := OUT
var _dirty := false
var _next_upload := 0


func _init() -> void:
	# La terre battue reprend le grain et la lumière du terrain environnant.
	var corner := Places.BARN - Vector3(3.9, 0, 4.4)
	_field.fill_rect(Rect2i(_cell(corner), Vector2i(Vector2(7.8, 8.8) * SCALE)), Color.WHITE)
	_shelter()
	var saved: Variant = Legacy.world.get("worn_paths")
	if saved is Dictionary:
		for key: String in saved:
			var index := key.to_int()
			if key.is_valid_int() and index >= 0 and index < WIDTH * HEIGHT:
				@warning_ignore("integer_division")
				_stamp(Vector2i(index % WIDTH, index / WIDTH), int(saved[key]))
	texture = ImageTexture.create_from_image(_field)


func _cell(pos: Vector3) -> Vector2i:
	return Vector2i(floori((pos.x + Ground.HALF_X) * SCALE), floori((pos.z + Ground.HALF_Z) * SCALE))


func _shelter() -> void:
	var rng := Seed.rng_for(&"world", &"sol_remise")
	var center := _cell(Places.shelter())
	var extent := Vector2i((SHELTER_RADII * SCALE).ceil())
	for y in range(-extent.y, extent.y):
		for x in range(-extent.x, extent.x):
			var radius := (Vector2(x + 0.5, y + 0.5) / (SHELTER_RADII * SCALE)).length()
			var edge := rng.randf_range(0.86, 1.0)
			var wear := 0.8 * (1.0 - smoothstep(0.43, edge, radius))
			_field.set_pixelv(center + Vector2i(x, y), Color(wear, 0, 0))


func _stamp(center: Vector2i, count: int) -> void:
	for y in range(maxi(0, center.y - 1), mini(HEIGHT, center.y + 2)):
		for x in range(maxi(0, center.x - 1), mini(WIDTH, center.x + 2)):
			var d := center.distance_squared_to(Vector2i(x, y))
			var level := minf(1.0, float(count) / FULL) * (1.0 - 0.36 * d)
			if level > _field.get_pixel(x, y).r:
				_field.set_pixel(x, y, Color(level, 0, 0))


func step(pos: Vector3) -> void:
	var world := Legacy.world
	var cell := _cell(pos)
	if cell == _previous:
		return
	var start := _previous
	_previous = cell
	# Une arrivée, une téléportation ou un appui sur le toit ne trace pas un chemin.
	if start == OUT or start.distance_squared_to(cell) > 2:
		return
	if cell.x < 0 or cell.x >= WIDTH or cell.y < 0 or cell.y >= HEIGHT:
		return
	if absf(pos.y - Ground.height(pos.x, pos.z)) > 0.06 or _field.get_pixelv(cell).r >= 1.0:
		return
	var key := str(cell.x + cell.y * WIDTH)
	if not world.get("worn_paths") is Dictionary:
		world.worn_paths = {}
	var count := int(world.worn_paths.get(key, 0)) + 1
	world.worn_paths[key] = count
	_stamp(cell, count)
	_dirty = true


func flush() -> void:
	var frame := Engine.get_process_frames()
	if not _dirty or frame < _next_upload:
		return
	texture.update(_field)
	_next_upload = frame + UPLOAD_INTERVAL
	_dirty = false
