extends RefCounted

var pane: MeshInstance3D
var _glass: StandardMaterial3D
var _glow: OmniLight3D
var _emission: float
var _energy: float
var _start := -INF


func bind_world(world: Node3D) -> void:
	pane = world.get_node_or_null("Ferme/Fenetre") as MeshInstance3D
	_glow = world.get_node_or_null("Ferme/Lueur") as OmniLight3D
	if not pane:
		push_warning("Lucien · Ferme/Fenetre introuvable")
	if not _glow:
		push_warning("Lucien · Ferme/Lueur introuvable")
	if not pane or not _glow:
		return
	_glass = pane.material_override as StandardMaterial3D
	if not _glass:
		push_warning("Lucien · matériau manquant sur Ferme/Fenetre")
		return
	_emission = _glass.emission_energy_multiplier
	_energy = _glow.light_energy


func respond(pos: Vector3) -> bool:
	if not pane or not _glow or not _glass or pos.distance_to(pane.global_position) >= 15.0:
		return false
	_start = Clock.elapsed_seconds
	_glass.emission_enabled = true
	_glow.show()
	return pulse(_start)


func pulse(now: float) -> bool:
	var t := (now - _start) / 2.2
	if t >= 1.0:
		finish()
		return false
	var intensity := 0.25 + 1.6 * pow(sin(TAU * t), 2)
	_glass.emission_energy_multiplier = _emission * intensity
	_glow.light_energy = _energy * intensity
	return true


func finish() -> void:
	if _start == -INF:
		return
	_start = -INF
	_glass.emission_energy_multiplier = _emission
	_glow.light_energy = _energy
	# La nuit, le monde garde la fenêtre allumée.
	_glass.emission_enabled = Clock.phase == Clock.NIGHT
	_glow.visible = _glass.emission_enabled
