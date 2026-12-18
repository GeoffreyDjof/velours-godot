extends Node

signal phase_changed(phase: StringName)
signal cycle_changed(n: int)

const DAY := &"day"
const DUSK := &"dusk"
const NIGHT := &"night"
const DAY_SECONDS := 6 * 60
const DUSK_SECONDS := 2 * 60
const NIGHT_SECONDS := 4 * 60
const CYCLE_SECONDS := DAY_SECONDS + DUSK_SECONDS + NIGHT_SECONDS
const TOTAL_SECONDS := 3 * CYCLE_SECONDS

var limit := float(TOTAL_SECONDS)
var time_scale := 1.0
var elapsed_seconds := 0.0
var cycle := 1
var phase: StringName = DAY
var _next_transition := DAY_SECONDS


func reset() -> void:
	limit = TOTAL_SECONDS
	elapsed_seconds = 0.0
	cycle = 1
	phase = DAY
	time_scale = 1.0
	_next_transition = DAY_SECONDS


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	var target := minf(elapsed_seconds + maxf(delta * time_scale, 0.0), limit)
	# Absorber l'arrondi des pas de 1/60 s sans perdre de transition en accéléré.
	while _next_transition < limit and target + 1e-7 >= _next_transition:
		elapsed_seconds = _next_transition
		_change_phase()
	elapsed_seconds = maxf(elapsed_seconds, target)


func _change_phase() -> void:
	match phase:
		DAY:
			phase = DUSK
			_next_transition += DUSK_SECONDS
		DUSK:
			phase = NIGHT
			_next_transition += NIGHT_SECONDS
		NIGHT:
			phase = DAY
			_next_transition += DAY_SECONDS
			cycle += 1
			cycle_changed.emit(cycle)
	phase_changed.emit(phase)
