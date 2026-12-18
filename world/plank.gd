extends "scenery.gd"

const DURATION := 0.6
var _elapsed := 0.0
var _moving := false
var _opened := false
var _direction := 0
var _landing := PhysicsShapeQueryParameters3D.new()
@onready var _size: Vector3 = $Bascule/Collision.shape.size


func _ready() -> void:
	var zone := BoxShape3D.new()
	# Partir de la charnière, pour laisser le chat pousser au contact du bois.
	zone.size = Vector3(_size.x, _size.y + _size.z, _size.y + _size.z * 0.5)
	_landing.shape = zone
	_landing.collision_mask = 2
	for i in 4:
		var slat := block(Vector3(i * 0.33 - 0.495, 0.84, 0.048), Vector3(0.32, 1.68, 0.012),
				["b1784d", "ce955d", "b88452", "c08b60"][i])
		slat.reparent($Bascule, false)
	for y: float in [0.26, 1.39]:
		var batten := block(Vector3(0, y, 0.06), Vector3(1.28, 0.1, 0.02), "815139")
		batten.reparent($Bascule, false)
	var rng := Seed.rng_for(&"world", &"trace")
	for i in 110:
		var z := rng.randf_range(-2.0, 1.8)
		var p := Vector3(rng.randf_range(-0.19, 0.19), 0.012 + (0.025 if z < 0 and z > -1.68 else 0.0), z)
		var blade := block(p, Vector3(0.019, 0.012, 0.29), "c9bc73" if i % 2 else "dfca83")
		blade.rotation.y = rng.randf_range(-0.15, 0.15)
		blade.reparent($Trace, false)
	set_physics_process(false)


func interact_range() -> float:
	return maxf(1.8, Vector2(_size.x * 0.5, _size.y).length() + 0.12)


func is_open() -> bool:
	return _opened


func can_push(cat: Node3D) -> bool:
	if _moving or _opened or global_position.distance_to(cat.global_position) > interact_range():
		return false
	var direction := -int(signf(to_local(cat.global_position).z))
	return direction != 0 and _landing_clear(direction)


func interact(cat: Node3D) -> bool:
	if not can_push(cat):
		return false
	_direction = -int(signf(to_local(cat.global_position).z))
	_moving = true
	set_physics_process(true)
	Events.noise_emitted.emit(global_position, 6.0, &"wood", self)
	return true


# Le volume englobe l’arc entier. Suspendre aussi la chute si un chat arrive en cours de route.
func _landing_clear(direction: int) -> bool:
	var center := Vector3(0, _size.y, direction * (_size.y + _size.z * 0.5)) * 0.5
	_landing.transform = global_transform.translated_local(center)
	return get_world_3d().direct_space_state.intersect_shape(_landing, 1).is_empty()


func _physics_process(delta: float) -> void:
	if not _moving or not _landing_clear(_direction):
		return
	_elapsed += delta
	$Bascule.rotation.x = _direction * PI * 0.5 * pow(minf(1, _elapsed / DURATION), 2)
	if _elapsed + 1e-8 < DURATION:
		return
	lower(_direction)
	Events.memory_recorded.emit(&"plank_pushed", {"side": _direction, "position": global_position})


func lower(direction: int = -1) -> void:
	_direction = direction
	$Bascule.rotation.x = _direction * PI * 0.5
	_moving = false
	_opened = true
	set_physics_process(false)
	# Au ras du sol, le bord ne doit plus arrêter une souris.
	$Bascule.position.y = -0.04
	$Bascule/Collision.disabled = true
	$Trace.rotation.y = PI if _direction > 0 else 0.0
	$Trace.show()
	Nav.open_link(&"planche")
