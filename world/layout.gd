extends RefCounted

const Places := preload("places.gd")
# Le renard ne quitte pas sa ronde. La mère peut bondir par la lucarne.
const KITTEN := 4
const FOX := 8
const MOTHER := 16
const COMMON := Nav.Species.ALL | KITTEN | MOTHER
const PATROL := COMMON | FOX
const Ground := preload("terrain.gd")
const X := [-51, -40, -30, -24, -17, -10, 2, 14, 28, 44, 54]
const Z := [-31, -21, -10, -4, 4, 12, 22, 32]
const SPAWN := Vector3(-21, 0.03, -5.7)

# 24 sites. Les huit parcelles se partagent entre poiriers, hautes herbes et fleurs.
const GAPS := [-30, -24, -17, -10]
const PLOTS := [Vector2i(-30, 4), Vector2i(-17, 4), Vector2i(-24, 12), Vector2i(-10, 12),
		Vector2i(2, 12), Vector2i(-17, 22), Vector2i(14, 4), Vector2i(28, 12)]
const PANTRIES := [Vector2i(-30, -4), Vector2i(-17, -4), Vector2i(-10, -10), Vector2i(2, -10),
		Vector2i(-40, 12), Vector2i(-24, 22), Vector2i(14, -4), Vector2i(28, 22)]
const REFUGES := [Vector2i(-40, -4), Vector2i(-30, 12), Vector2i(2, 22), Vector2i(28, -10)]
const CIRCUITS := [
	[Vector2i(-30, 12), Vector2i(-17, 4), Vector2i(-40, 22)],
	[Vector2i(2, 12), Vector2i(14, 4), Vector2i(-10, 22)],
	[Vector2i(-17, -4), Vector2i(-10, 12), Vector2i(2, -10)]
]

class Link:
	var a: StringName
	var b: StringName
	var species: int
	var id: StringName

	func _init(start: StringName, end: StringName, mask: int, name: StringName) -> void:
		a = start
		b = end
		species = mask
		id = name if name else StringName("%s_%s" % [a, b])


var links: Array[Link] = []
var hatch_jump := Link.new(&"cour_haute", &"fenil", Nav.Species.CAT, &"muret_lucarne")
var sites: Dictionary
var nap_minute: int
var points: Dictionary[StringName, Vector3] = {}


static func cat_mask(profile: Dictionary) -> int:
	return KITTEN if profile.fits_barn_door else Nav.Species.CAT


func generate() -> void:
	_make_points()
	var gaps := Seed.rng_for(&"world", &"breches")
	var plots := Seed.rng_for(&"world", &"parcelles")
	var food := Seed.rng_for(&"world", &"reserves")
	var burrows := Seed.rng_for(&"world", &"terriers")
	var circuit := Seed.rng_for(&"world", &"ronce").randi_range(0, 2)
	var nap := Seed.rng_for(&"world", &"lucien")
	nap_minute = nap.randi_range(1, 2) * 12 + nap.randi_range(0, 5)
	for attempt in 8:
		_choose(_draw(GAPS, gaps, 2), _draw(PLOTS, plots, 8),
				_draw(PANTRIES, food, food.randi_range(2, 3)), _draw(REFUGES, burrows, 3), circuit)
		if _nearby_clue():
			_make_links()
			if _two_returns():
				_register()
				return
	_choose([-30, -17], PLOTS, PANTRIES.slice(0, 2), REFUGES.slice(0, 3), 0)
	nap_minute = 14
	_make_links()
	_register()


func _draw(pool: Array, rng: RandomNumberGenerator, count: int) -> Array:
	var choices := pool.duplicate()
	var picked := []
	for i in count:
		picked.append(choices.pop_at(rng.randi_range(0, choices.size() - 1)))
	return picked


func _ids(coords: Array) -> Array[StringName]:
	var ids: Array[StringName] = []
	for p: Vector2i in coords:
		ids.append(point(p.x, p.y))
	return ids


func _choose(gaps: Array, plots: Array, food: Array, burrows: Array, circuit: int) -> void:
	gaps.sort()
	sites = {
		&"breaches": gaps, &"pear": _ids(plots.slice(0, 2)),
		&"tall_grass": _ids(plots.slice(2, 5)), &"flower_patch": _ids(plots.slice(5)),
		&"food_spot": _ids(food), &"burrow": _ids(burrows), &"ronce_spot": _ids(CIRCUITS[circuit]),
		&"cat_bed": [&"lit"], &"bowl": [&"gamelle"]
	}
	# L’ordre interne des StringName dépend des ressources déjà chargées.
	sites.food_spot.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))


func _nearby_clue() -> bool:
	for id: StringName in sites.food_spot + sites.flower_patch:
		if points[id].distance_to(SPAWN) < 12:
			return true
	return false


# Couper toutes les traversées de la haie, y compris les contournements.
# Un retour exige un accès côté verger ET un débouché côté lit.
func _two_returns() -> bool:
	var neighbors: Dictionary[StringName, Array] = {}
	var crossings: Array[Link] = []
	for link in links:
		if (link.species & Nav.Species.CAT) == 0:
			continue
		var a := points[link.a]
		var b := points[link.b]
		if a.z * b.z < 0:
			if link.id == &"planche" or (a.x == b.x and int(a.x) in sites.breaches):
				crossings.append(link)
			continue
		neighbors.get_or_add(link.a, []).append(link.b)
		neighbors.get_or_add(link.b, []).append(link.a)
	var orchard := _reachable(&"verger", neighbors)
	var yard := _reachable(sites.cat_bed[0], neighbors)
	var returns: Dictionary[float, bool] = {}
	for link in crossings:
		if (link.a in orchard and link.b in yard) or (link.b in orchard and link.a in yard):
			returns[points[link.a].x] = true
	return returns.size() >= 2


func _reachable(start: StringName, neighbors: Dictionary[StringName, Array]) -> Dictionary:
	var seen := {start: true}
	var pending: Array[StringName] = [start]
	while not pending.is_empty():
		var current: StringName = pending.pop_back()
		for next: StringName in neighbors.get(current, []):
			if not seen.has(next):
				seen[next] = true
				pending.append(next)
	return seen


func point(x: int, z: int) -> StringName:
	if x == -17 and z == 12:
		return &"verger"
	var zone := "cour" if z < 0 else "verger"
	if x >= 14:
		zone = "pre"
	return StringName("%s_%02d" % [zone, Z.find(z) * X.size() + X.find(x)])


func _make_points() -> void:
	for z: int in Z:
		for x: int in X:
			if x == -24 and z in [-21, -10]:
				continue # Emprise de la maison et de l'auvent.
			points[point(x, z)] = Ground.at(x, z)
	points[&"lit"] = Vector3(-25, 0, -8.35)
	points[&"gamelle"] = Vector3(-22.4, 0, -8.15)


func _register() -> void:
	_places()
	_visitors()
	Nav.clear()
	for id in points:
		Nav.add_point(id, points[id])
	for link in links:
		Nav.add_link(link.id, link.a, link.b, link.species, link.id != &"planche")


func _places() -> void:
	points[&"seuil"] = Ground.at(Places.DOOR.x, Places.DOOR.z + 0.9)
	points[&"entree"] = Ground.at(Places.DOOR.x, Places.DOOR.z - 0.9)
	points[&"cour_haute"] = Ground.at(Places.HATCH.x - 1.15, Places.HATCH.z)
	points[&"fenil"] = Ground.at(Places.HATCH.x + 1.15, Places.HATCH.z)
	points[&"nid"] = Places.NEST
	points[&"souris_nid"] = Places.NEST + Vector3(0.48, 0, 0.73)
	points[&"abri"] = Places.shelter()
	points[&"remise"] = Ground.at(Places.SHELTER.x, Places.SHELTER.y - 1.65)
	_link(&"remise", &"verger")
	_link(&"abri", &"remise")
	_link(&"seuil", &"entree", KITTEN | Nav.Species.MOUSE, &"porte_basse")
	_link(&"cour_haute", point(-10, -10))
	_link(hatch_jump.a, hatch_jump.b, hatch_jump.species | MOTHER, &"lucarne")
	_link(&"fenil", &"entree")
	_link(&"entree", &"souris_nid")
	_link(&"souris_nid", &"nid")
	_loft()


func _loft() -> void:
	points[&"approche"] = Places.RAMP_START + Vector3.BACK * 0.39
	points[&"rampe"] = Places.RAMP_START
	points[&"palier"] = Places.RAMP_END
	points[&"grenier"] = Places.BED
	var climbers := Nav.Species.ALL | MOTHER
	_link(&"entree", &"approche", climbers)
	_link(&"approche", &"rampe", climbers)
	_link(&"rampe", &"palier", climbers)
	_link(&"palier", &"grenier", climbers)


func _visitors() -> void:
	var choice := Seed.rng_for(&"world", &"matou").randi_range(0, sites.breaches.size() - 1)
	sites.tomcat = sites.breaches[choice]
	sites.ambush = point(sites.tomcat, -4)
	points[&"lisiere_ouest"] = Ground.at(-10, -33.4)
	points[&"lisiere_est"] = Ground.at(2, -33.4)
	_link(&"lisiere_ouest", point(-10, -31), PATROL)
	_link(&"lisiere_est", point(2, -31), PATROL)
	# Rejoindre l'axe est à plat pour contourner le carton de Ronce.
	points[&"virage_est"] = Ground.at(0, -10)
	_link(point(-10, -10), &"seuil", PATROL)
	_link(&"seuil", &"virage_est", PATROL)
	_link(&"virage_est", point(2, -10), PATROL)
	sites.fox = [&"lisiere_ouest", point(-10, -31), point(-10, -21), point(-10, -10),
			&"seuil", &"virage_est", point(2, -10), point(2, -21), point(2, -31), &"lisiere_est"]
	if Seed.rng_for(&"world", &"renard").randi_range(0, 1):
		sites.fox.reverse()


func _make_links() -> void:
	links.clear()
	for row in Z.size():
		for col in X.size():
			var a := point(X[col], Z[row])
			if not points.has(a):
				continue
			if col > 0:
				_across(a, X[col - 1], Z[row])
			if row > 0:
				_along(a, X[col], Z[row - 1])
	_link(&"lit", point(-30, -10))
	_link(&"lit", point(-24, -4))
	_link(&"gamelle", point(-17, -10))
	_link(&"gamelle", point(-24, -4))
	_jump(&"muret_nord", Vector2(8, -13), Vector2.RIGHT, point(2, -10), point(14, -10))
	_jump(&"muret_sud", Vector2(8, 15), Vector2.RIGHT, point(2, 12), point(14, 12))
	_jump(&"muret_verger", Vector2(-35, 8), Vector2.DOWN, point(-40, 4), point(-30, 12))


# Appel et réception à 2,30 m l'un de l'autre, pour un bond chargé de Miso.
func _jump(id: StringName, center: Vector2, axis: Vector2, start: StringName, end: StringName) -> void:
	var a := StringName("%s_a" % id)
	var b := StringName("%s_b" % id)
	var offset := axis * 1.15
	points[a] = Ground.at(center.x - offset.x, center.y - offset.y)
	points[b] = Ground.at(center.x + offset.x, center.y + offset.y)
	_link(start, a)
	_link(a, b, Nav.Species.CAT, id)
	_link(b, end)


func _across(a: StringName, x: int, z: int) -> void:
	if x == -10 and z == -21:
		return # Grange.
	var mask := COMMON
	if x == 2 and abs(z) < 28 and z not in [-10, 12]:
		mask = Nav.Species.MOUSE
	# Le talus du fossé dépasse les 30° de Miso. Seul le gué passe au pas.
	if x == 14 and z != 4:
		mask = Nav.Species.MOUSE
	_link(a, point(x, z), mask)


func _along(a: StringName, x: int, z: int) -> void:
	var b := point(x, z)
	if x in [-10, 2] and z in [-31, -21]:
		_link(a, b, PATROL)
		return
	if z == -4:
		if x == 2:
			_link(a, b, COMMON, &"planche")
			return
		if x in GAPS and x not in sites.breaches:
			_link(a, b, Nav.Species.MOUSE)
			return
	_link(a, b)


func _link(a: StringName, b: StringName, mask := COMMON, id: StringName = &"") -> void:
	if not points.has(b):
		return
	# À six semaines le territoire du chaton s'arrête à la cour.
	if points[a].z > 0 or points[b].z > 0 or points[a].x >= 8 or points[b].x >= 8:
		mask &= ~KITTEN
	links.append(Link.new(a, b, mask, id))
