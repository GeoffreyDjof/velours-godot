extends CharacterBody3D

var is_stalking := false
var carried: Node3D


func _ready() -> void:
	Events.prey_released.connect(_on_released)


func _on_released(prey: Node, _pos: Vector3) -> void:
	if carried == prey:
		carried = null


func noise(kind: StringName, radius: float) -> void:
	Events.noise_emitted.emit(global_position, radius, kind, self)


func catch_prey(prey: Node3D) -> void:
	if not prey.can_be_caught():
		return
	carried = prey
	prey.on_caught(self)
	Events.prey_caught.emit(prey)


func release_prey(pos: Vector3) -> void:
	var prey := carried
	carried = null
	prey.on_released(pos)
	Events.prey_released.emit(prey, pos)
