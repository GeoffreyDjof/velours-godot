extends WorldEnvironment

# Matin, midi, heure dorée, clair de lune. L'horloge du jeu garde ses trois phases.
const Ground := preload("terrain.gd")
const TOP := [Color("317cc0"), Color("206db3"), Color("554e9b"), Color("0d1646")]
const EDGE := [Color("ffe7c0"), Color("cceceb"), Color("ffac67"), Color("657dc0")]
const AMBIENT := [Color("aecff6"), Color("bddafc"), Color("c1afe2"), Color("7898ed")]
const DIRECT := [Color("ffcf89"), Color("fff0ca"), Color("ffae59"), Color("a3caff")]
const CLOUD := [Color("fff0da"), Color("ffffee"), Color("ffbd90"), Color("617db6")]
const BASE := [Color("beaecb"), Color("93b5da"), Color("bd7190"), Color("283562")]
const ANGLE := [Vector2(-29, -39), Vector2(-57, 14), Vector2(-18, 104), Vector2(-24, 226)]
const ENERGY := [2.15, 1.67, 2.25, 0.64]
const BOUNCE := [0.59, 0.51, 0.53, 0.36]
const HAZE := [0.37, 0.27, 0.29, 0.37]

@onready var sun: DirectionalLight3D = $Soleil
@onready var pane: StandardMaterial3D = $"../Ferme/Fenetre".material_override
var sky := ProceduralSkyMaterial.new()
var _clouds := ShaderMaterial.new()
var _last_time := -1.0
var _phase := Clock.DAY
var _motes := ShaderMaterial.new()


func _ready() -> void:
	environment = preload("res://look/campagne.tres").duplicate()
	environment.sky = Sky.new()
	environment.sky.sky_material = sky
	sky.sky_curve = 0.22
	sky.sun_angle_max = 22.0
	sky.sun_curve = 0.23
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		environment.ssao_enabled = false
		environment.glow_enabled = false
	_dome()
	_pollen()
	sun.shadow_enabled = true
	sun.shadow_bias = 0.032
	sun.shadow_normal_bias = 0.92
	sun.directional_shadow_max_distance = 35.0
	sun.light_angular_distance = 1.65
	Clock.phase_changed.connect(set_phase)
	set_phase(Clock.phase)


func _dome() -> void:
	var dome := MeshInstance3D.new()
	var shell := SphereMesh.new()
	shell.radius = 300.0
	shell.height = 600.0
	dome.mesh = shell
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clouds.shader = preload("res://look/clouds.gdshader")
	dome.material_override = _clouds
	add_child(dome)


func _pollen() -> void:
	var rng := Seed.rng_for(&"world", &"pollen")
	_motes.shader = preload("res://look/motes.gdshader")
	var flake := QuadMesh.new()
	flake.size = Vector2.ONE * 0.055
	flake.material = _motes
	var specks := MultiMesh.new()
	specks.transform_format = MultiMesh.TRANSFORM_3D
	specks.mesh = flake
	specks.instance_count = 2400
	for i in specks.instance_count:
		var x := rng.randf_range(-48, 48)
		var z := rng.randf_range(-25, 30)
		var p := Ground.at(x, z) + Vector3.UP * rng.randf_range(0.26, 3.1)
		specks.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
	var swarm := MultiMeshInstance3D.new()
	swarm.multimesh = specks
	swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(swarm)


func set_phase(phase: StringName) -> void:
	_phase = phase
	pane.emission_enabled = phase == Clock.NIGHT
	var terrain: ShaderMaterial = $"../Terrain".material_override
	terrain.set_shader_parameter("moonlight", pane.emission_enabled)
	# Garder la silhouette de Ronce à 13 m devant le voile nocturne.
	environment.fog_depth_begin = 14.0 if pane.emission_enabled else 3.5
	$"../Ferme/Lueur".visible = pane.emission_enabled
	_last_time = Clock.elapsed_seconds
	match phase:
		Clock.DAY:
			_day()
		Clock.DUSK:
			_light(2, 2, 0.0)
		Clock.NIGHT:
			_light(3, 3, 0.0)


func _process(_delta: float) -> void:
	if _phase != Clock.DAY or Clock.elapsed_seconds - _last_time < 0.25:
		return
	_last_time = Clock.elapsed_seconds
	_day()


func _day() -> void:
	var noon := Clock.DAY_SECONDS * 0.5
	var seconds := fmod(Clock.elapsed_seconds, Clock.CYCLE_SECONDS)
	var start := 0 if seconds < noon else 1
	_light(start, start + 1, smoothstep(0.0, noon, seconds - start * noon))


func _light(a: int, b: int, t: float) -> void:
	var angle: Vector2 = ANGLE[a].lerp(ANGLE[b], t)
	sun.rotation_degrees = Vector3(angle.x, angle.y, 0)
	sun.light_color = DIRECT[a].lerp(DIRECT[b], t)
	sun.light_energy = lerpf(ENERGY[a], ENERGY[b], t)
	get_tree().call_group(&"sun_listeners", &"set_sun", sun)
	sky.sky_top_color = TOP[a].lerp(TOP[b], t)
	sky.sky_horizon_color = EDGE[a].lerp(EDGE[b], t)
	sky.ground_horizon_color = sky.sky_horizon_color
	environment.ambient_light_color = AMBIENT[a].lerp(AMBIENT[b], t)
	environment.ambient_light_energy = lerpf(BOUNCE[a], BOUNCE[b], t)
	environment.fog_light_color = sky.sky_horizon_color.lerp(environment.ambient_light_color, 0.42)
	environment.fog_density = lerpf(HAZE[a], HAZE[b], t)
	_clouds.set_shader_parameter("light_dir", sun.basis.z)
	_clouds.set_shader_parameter("lining", CLOUD[a].lerp(CLOUD[b], t))
	_clouds.set_shader_parameter("shade", BASE[a].lerp(BASE[b], t))
	_clouds.set_shader_parameter("moon", 1.0 if a == 3 else 0.0)
	_motes.set_shader_parameter("evening", smoothstep(1.0, 2.0, lerpf(a, b, t)))
