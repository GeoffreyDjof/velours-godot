extends RefCounted

# Un même fait garde sa voix et son bruit, même après la disparition de sa source.
const LINES := {
	&"brother_bumped": ["Je pousse mon frère. Il grogne.", &"rustle"],
	&"paw_copied": ["Je retiens ma patte aussi.", &"stalk_step"],
	&"fox_seen": ["Je vois son museau roux.", &"rustle"],
	&"fox_escaped_under_door": ["Je passe. Son nez reste dehors.", &"run"],
	&"took_mother_place": ["Je guette à sa place.", &"stalk_step"],
	&"brother_kept": ["Je reconnais son pas sur le bois.", &"wood"],
	&"brother_left": ["Je le perds sur la crête.", &"step"],
	&"tomcat_faced": ["Je tiens tête au gros.", &"meow"],
	&"plank_pushed": ["Je pousse. Le bois cède.", &"plank"],
	&"first_climb": ["Du poirier, le linge danse.", &"land"],
	&"mouse_caught": ["Son cœur contre mes dents.", &"rustle"],
	&"butterfly_caught": ["Deux ailes entre mes pattes.", &"rustle"],
	&"mouse_escaped": ["J’ai attrapé le vent.", &"pounce_land"],
	&"ronce_sat": ["Je m’arrête. Elle s’assied.", &"stalk_step"],
	&"ronce_called": ["Sa voix derrière la haie.", &"ronce_meow"],
	&"ronce_followed": ["Quatre pattes me suivent.", &"step"],
	&"ronce_breach_shared": ["Sous la haie, nos moustaches se frôlent.", &"step"],
	&"ridge_reached": ["D’ici, la ferme tient sous ma patte.", &"step"],
	&"ronce_found_bed": ["Je sais où elle est. Lui aussi.", &"step"],
	&"ronce_returned": ["Je n’ai eu à lui montrer qu’une fois.", &"land"],
	&"lucien_woken": ["Lucien sursaute.", &"startle"],
	&"nest_kneaded": ["Du lait sous mes pattes.", &"rustle"],
	&"winter": ["Son odeur dans la paille.", &"rustle"],
	&"home_chosen": ["Cette nuit, je dors seul.", &"step"],
	&"adult_sleep": ["Je ferme les yeux.", &"stalk_step"],
	&"last_sleep": ["Mes pattes se souviennent.", &"rustle"],
	&"home_alone": ["La maison tient entre mes oreilles.", &"step"],
}


static func choose(journal: Array[Dictionary], multi_age := false) -> Array[Dictionary]:
	# La tranche adulte garde ses trois journées et le même tirage par graine.
	var per_age := multi_age or journal.any(func(fact: Dictionary) -> bool:
		return fact.get("age", &"adult") != &"adult")
	var periods: Array[Dictionary] = []
	for i in (Life.AGES.size() if per_age else 3):
		periods.append({})
	for fact in journal:
		var id: StringName = fact.id
		var age: StringName = fact.get("age", &"adult")
		if not LINES.has(id) or age not in Life.AGES or fact.cycle not in [1, 2, 3]:
			continue
		var index: int = Life.AGES.find(age) if per_age else fact.cycle - 1
		var period := periods[index]
		if not period.has(id):
			period[id] = {"id": id, "age": age, "cycle": fact.cycle, "text": LINES[id][0],
				"kind": fact.get("kind", LINES[id][1])}
	var rng := Seed.rng_for(&"progress", &"souvenirs")
	var choices: Array[Array] = []
	for period in periods:
		var ids := period.keys()
		ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
		for i in range(ids.size() - 1, 0, -1):
			var other := rng.randi_range(0, i)
			var swap: StringName = ids[i]
			ids[i] = ids[other]
			ids[other] = swap
		choices.append(ids)
	var result: Array[Dictionary] = []
	var ids_by_period := _distinct(choices, 0, [])
	for i in periods.size():
		if ids_by_period[i]:
			result.append(periods[i][ids_by_period[i]])
	return result


# Réserver la planche pour un âge ou un jour où elle est le seul souvenir.
static func _distinct(periods: Array[Array], index: int, used: Array) -> Array:
	if index == periods.size():
		return used
	var best: Array = []
	for id in periods[index] + [null]:
		if id and id in used:
			continue
		var candidate := _distinct(periods, index + 1, used + [id])
		if best.is_empty() or candidate.count(null) < best.count(null):
			best = candidate
		if not best.has(null):
			break
	return best
