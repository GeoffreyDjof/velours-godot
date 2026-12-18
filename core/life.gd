extends Node

# Ordre des ellipses et des souvenirs. Les hauteurs de pivot sont en mètres.
const AGES := [&"nest", &"kitten", &"young", &"adult", &"old"]
const MAX_SPRINT_BONUS := 2.0
const PROFILES := {
	&"nest": {"sleep_after_s": 0.0, "sprint_base": 0.0, "jump_short_m": 0.0, "jump_long_m": 0.0,
		"fits_barn_door": true, "camera_height": 0.08, "territory": &"nest"},
	&"kitten": {"sleep_after_s": 300.0, "sprint_base": 2.0, "jump_short_m": 1.20, "jump_long_m": 0.0,
		"fits_barn_door": true, "camera_height": 0.20, "territory": &"barn_yard"},
	&"young": {"sleep_after_s": 1920.0, "sprint_base": 3.0, "jump_short_m": 1.20, "jump_long_m": 2.40,
		"fits_barn_door": false, "camera_height": 0.33, "territory": &"hedge"},
	&"adult": {"sleep_after_s": 1920.0, "sprint_base": 4.0, "jump_short_m": 1.20, "jump_long_m": 2.40,
		"fits_barn_door": false, "camera_height": 0.45, "territory": &"ridge"},
	&"old": {"sleep_after_s": 600.0, "sprint_base": 2.0, "jump_short_m": 1.20, "jump_long_m": 2.40,
		"fits_barn_door": false, "camera_height": 0.45, "territory": &"shortcuts"},
}

var age: StringName = &"adult":
	set(value):
		if not PROFILES.has(value):
			push_error("Âge inconnu · " + String(value))
			return
		if age != value:
			age = value
			Events.age_changed.emit(age)


func profile() -> Dictionary:
	return PROFILES[age].merged({"charge_short_s": 0.20, "charge_long_s": 0.45})


func sprint_limit(bonus_s := 0.0) -> float:
	var base: float = PROFILES[age].sprint_base
	# Au nid, Miso peut seulement ramper.
	return base + clampf(bonus_s, 0.0, MAX_SPRINT_BONUS) if base > 0.0 else 0.0
