extends Node

const WORLD := preload("res://world/World.tscn")


func _exit_tree() -> void:
	Nav.clear()


func test_sky_mist_shadows_and_paint() -> void:
	var world := WORLD.instantiate()
	add_child(world)
	var light: WorldEnvironment = world.get_node("Lumiere")
	var env := light.environment
	assert(env != null and env.background_mode == Environment.BG_SKY)
	assert(env.sky.sky_material is ProceduralSkyMaterial)
	assert(env.tonemap_mode == Environment.TONE_MAPPER_AGX and env.adjustment_enabled)
	assert(env.fog_enabled and env.fog_mode == Environment.FOG_MODE_DEPTH)
	assert(env.fog_depth_begin > 0.0 and env.fog_depth_end > 35.0)
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		assert(env.ssao_enabled and env.glow_enabled)
	var sun: DirectionalLight3D = light.get_node("Soleil")
	assert(sun.shadow_enabled and sun.light_angular_distance > 1.0)
	var shaders: Array[String] = []
	for mesh: MeshInstance3D in world.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface)
			if material is ShaderMaterial:
				_check_shader(material, shaders)
	for batch: MultiMeshInstance3D in world.find_children("*", "MultiMeshInstance3D", true, false):
		var material := batch.multimesh.mesh.surface_get_material(0)
		if material is ShaderMaterial:
			_check_shader(material, shaders)
	for expected in ["clouds", "motes", "blanket", "wood", "terrain", "lime", "grass", "laundry"]:
		assert(expected + ".gdshader" in shaders, expected)


func _check_shader(material: ShaderMaterial, shaders: Array[String]) -> void:
	var shader := material.shader
	assert(shader != null and shader.get_rid().is_valid())
	var file := shader.resource_path.get_file()
	if file not in shaders:
		assert(shader.get_mode() == Shader.MODE_SPATIAL)
		assert(load(shader.resource_path) == shader)
		shaders.append(file)


func test_moonlight_keeps_the_near_ground_clear_until_dawn() -> void:
	var world := WORLD.instantiate()
	add_child(world)
	var light: WorldEnvironment = world.get_node("Lumiere")
	var ground: ShaderMaterial = world.get_node("Terrain").material_override
	light.set_phase(Clock.NIGHT)
	assert(light.environment.fog_depth_begin > 13.0)
	assert(ground.get_shader_parameter("moonlight") == true)
	light.set_phase(Clock.DAY)
	assert(light.environment.fog_depth_begin < 13.0)
	assert(ground.get_shader_parameter("moonlight") == false)
