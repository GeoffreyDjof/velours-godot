extends RefCounted

const BROTHER := preload("res://assets/chats/frere/Frere.tscn")
const SISTER := preload("res://assets/chats/soeur/Soeur.tscn")
const KITTEN := preload("res://assets/chats/chaton/Chaton.tscn")
const Animal := preload("res://fauna/animal.gd")

var members: Array[Dictionary] = []
var siblings: Array[Animal] = []
var brother: Animal
var sister: Animal
var bumped := false


func _init() -> void:
	var rng := Seed.rng_for(&"family", &"litter")
	var count := rng.randi_range(3, 4)
	var side := 1 if rng.randi_range(0, 1) else -1
	members.append({"name": &"Miso", "coat": &"roux", "place": Vector3.ZERO})
	members.append({"name": [&"Suie", &"Brin"][rng.randi_range(0, 1)], "coat": &"cendre",
		"place": Vector3(0.095 * side, 0, -0.10)})
	members.append({"name": [&"Lune", &"Miette"][rng.randi_range(0, 1)], "coat": &"creme",
		"place": Vector3(-0.15 * side, 0, -0.14)})
	if count == 4:
		members.append({"name": &"Fauve", "coat": &"roux", "place": Vector3(0.24 * side, 0, -0.15)})


func spawn(parent: Node3D, nest: Vector3, beds: Array[Vector3]) -> void:
	for i in range(1, members.size()):
		var member := members[i]
		var child := Animal.new()
		child.name = member.name
		parent.add_child(child)
		if beds.size() >= i and Life.age != &"young":
			member.place = beds[i - 1] - nest
		child.global_position = nest + member.place
		child.height = 0.25 if Life.age == &"young" else 0.12
		if Life.age != &"young":
			child.species = Animal.layout_script.get_script_constant_map().get("KITTEN", 4)
		child.dress([KITTEN, BROTHER, SISTER, KITTEN][i], child.height / 0.12)
		child.rotation.y = PI * 0.5 if i == 1 else PI
		var clip := &"lie" if i == 1 else &"knead"
		child.pose(&"sit" if Life.age == &"young" else clip)
		siblings.append(child)
	brother = siblings[0]
	sister = siblings[1]


func nudge(cat: Node3D) -> void:
	# Le frère est en travers. Le contact peut se faire sur le flanc dès les
	# premiers centimètres de reptation, sans toucher son pivot.
	var d := brother.to_local(cat.global_position)
	if bumped or absf(d.x) > 0.055 or absf(d.z) > 0.13 or absf(d.y) > 0.08:
		return
	bumped = true
	brother.pose(&"hit")
	var side := -signf(d.z)
	brother.translate_object_local(Vector3.BACK * (side if side != 0.0 else 1.0) * 0.10)
	Events.memory_recorded.emit(&"brother_bumped", {"name": brother.name})


func follow(lead: Vector3, nest: Vector3, delta: float, home: bool) -> void:
	for i in siblings.size():
		var child := siblings[i]
		var rest: Vector3 = nest + members[i + 1].place
		var target := rest if home else lead + Vector3.RIGHT * (i - 0.5) * 0.45
		if child.travel(target, delta, 2.2, &"run", 0.04 if home else 0.70 + i * 0.16):
			child.pose(&"sleep" if home else &"idle")
