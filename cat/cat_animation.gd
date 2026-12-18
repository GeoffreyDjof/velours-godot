extends Node3D

const EXPRESSION := preload("res://cat/cat_expression.gd")
const VUENA := "res://assets/chats/vuena/vuena.glb"
const FALLBACK := {
	&"stalk": &"walk", &"pounce_ready": &"idle", &"groom": &"sit",
	&"climb": &"jump", &"lie": &"sleep",
}
const ACTIONS := [&"walk", &"jump", &"sit", &"sleep", &"attack", &"call", &"eat",
		&"stalk", &"pounce_ready", &"groom", &"climb", &"lie"]

var _player: AnimationPlayer
var _tree: AnimationTree
var _playback: AnimationNodeStateMachinePlayback
var _skeleton: Skeleton3D
var _expression: EXPRESSION
var _mouth: Marker3D
var _jaw := -1
var _vuena := false
var _air_clip: StringName = &"jump"
var _air_rate := 1.0
var _calling := 0.0
var _rest_time := 0.0
var _state: StringName
var _missing: Dictionary[StringName, bool] = {}


func setup(scene: PackedScene, mouth: Marker3D) -> void:
	if not scene:
		return
	var model := scene.instantiate() as Node3D
	_vuena = scene.resource_path == VUENA
	# Vuena et Miso ont le nez vers +Z. Le contrôleur avance vers -Z.
	model.rotation.y = PI
	if _vuena:
		model.scale = Vector3.ONE * 0.607
	add_child(model)
	var lod := model.find_child("cat_LOD1", true, false) as Node3D
	if lod:
		lod.hide()
	_mouth = mouth
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if not rigs.is_empty():
		_skeleton = rigs[0]
		_skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
		_jaw = _skeleton.find_bone("Jaw")
		_expression = EXPRESSION.new()
		_skeleton.add_child(_expression)
		if _jaw >= 0:
			_skeleton.skeleton_updated.connect(_follow_jaw)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	_player = players[0]
	_prepare_clips()
	_build_tree()


func _prepare_clips() -> void:
	# La bibliothèque du GLB est partagée avec les autres chats.
	var library := AnimationLibrary.new()
	for id in _player.get_animation_list():
		var clip := _player.get_animation(id)
		if _vuena:
			clip = clip.duplicate() as Animation
			if id in [&"idle", &"walk", &"run", &"sleep"]:
				clip.loop_mode = Animation.LOOP_LINEAR
			if id == &"jump":
				_flatten_jump(clip)
		library.add_animation(id, clip)
	if not library.has_animation(&"idle"):
		_warn_missing(&"idle")
		library.add_animation(&"idle", Animation.new())
	if _player.has_animation_library(&""):
		_player.remove_animation_library(&"")
	_player.add_animation_library(&"", library)


func _flatten_jump(clip: Animation) -> void:
	# L'axe Z du parent de Hips correspond à la verticale dans le GLB Vuena.
	var track := clip.find_track(^"cat/Skeleton3D:Hips", Animation.TYPE_POSITION_3D)
	if track < 0:
		return
	var rest: Vector3 = clip.track_get_key_value(track, 0)
	for i in clip.track_get_key_count(track):
		var pos: Vector3 = clip.track_get_key_value(track, i)
		pos.z = rest.z
		clip.track_set_key_value(track, i, pos)


func _warn_missing(id: StringName) -> void:
	if not _missing.has(id):
		_missing[id] = true
		push_warning("Animation absente « %s », repli sur idle." % id)


func _clip_name(id: StringName) -> StringName:
	if _player and _player.has_animation(id):
		return id
	if _vuena and FALLBACK.has(id) and _player.has_animation(FALLBACK[id]):
		return FALLBACK[id]
	_warn_missing(id)
	return &"idle"


func _clip(id: StringName) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = _clip_name(id)
	return node


func _meal_pose() -> AnimationNodeBlendSpace1D:
	# Le clip natif vise le sol. Le rebord de la gamelle atteint 13 cm.
	var meal := AnimationNodeBlendSpace1D.new()
	meal.min_space = 0.0
	meal.add_blend_point(_clip(&"eat"), 0.0, -1, &"eat")
	meal.add_blend_point(_clip(&"idle"), 1.0, -1, &"idle")
	return meal


func _build_tree() -> void:
	var machine := AnimationNodeStateMachine.new()
	var gait := AnimationNodeBlendSpace1D.new()
	gait.min_space = 0.0
	gait.max_space = 6.0
	gait.add_blend_point(_clip(&"idle"), 0.0, -1, &"idle")
	gait.add_blend_point(_clip(&"walk"), 2.0, -1, &"walk")
	gait.add_blend_point(_clip(&"run"), 6.0, -1, &"run")
	machine.add_node(&"move", gait)
	for id: StringName in ACTIONS:
		machine.add_node(id, _meal_pose() if id == &"eat" and not _vuena else _clip(id))
		_transition(machine, &"move", id)
		_transition(machine, id, &"move")
	_transition(machine, &"groom", &"lie")
	for air: StringName in [&"jump", &"climb", &"attack"]:
		_transition(machine, &"pounce_ready", air)
		_transition(machine, &"stalk", air)
		_transition(machine, air, &"stalk")
	var graph := AnimationNodeBlendTree.new()
	graph.add_node(&"pose", machine)
	graph.add_node(&"rate", AnimationNodeTimeScale.new())
	graph.connect_node(&"rate", 0, &"pose")
	graph.connect_node(&"output", 0, &"rate")
	_tree = AnimationTree.new()
	_tree.tree_root = graph
	add_child(_tree)
	_tree.anim_player = _tree.get_path_to(_player)
	_tree.root_node = _tree.get_path_to(_player.get_node(_player.root_node))
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	_tree.active = true
	if not _vuena:
		_tree.set("parameters/pose/eat/blend_position", 0.46)
	_playback = _tree.get("parameters/pose/playback")
	_playback.start(&"move")
	_state = &"move"


func _transition(machine: AnimationNodeStateMachine, from: StringName, to: StringName) -> void:
	var edge := AnimationNodeStateMachineTransition.new()
	edge.xfade_time = 0.07
	machine.add_transition(from, to, edge)


func _follow_jaw() -> void:
	var jaw := _skeleton.global_transform * _skeleton.get_bone_global_pose(_jaw)
	_mouth.global_position = jaw.origin + jaw.basis.y.normalized() * 0.05


func listen(x: float, both_ears := false) -> void:
	_rest_time = 0.0
	if _expression:
		_expression.side = signf(x)
		_expression.both_ears = both_ears
		_expression.listening = 0.0


func call_out() -> void:
	if _tree and _clip_name(&"call") == &"call":
		_calling = _player.get_animation(&"call").length


func take_off(duration: float, pounce: bool, climbing: bool) -> void:
	if not _tree:
		return
	_air_clip = &"climb" if climbing else (&"attack" if pounce else &"jump")
	_air_rate = _player.get_animation(_clip_name(_air_clip)).length / duration
	_calling = 0.0


func update_pose(delta: float, speed: float, grounded: bool, stalking: bool,
		charge: float, perched: bool, carrying: bool, activity: StringName = &"") -> void:
	if _expression:
		_expression.listening += delta
		if charge >= 2.0 and _expression.sink < 1.0:
			_expression.tremor = 0.0
		_expression.tremor = _expression.tremor + delta if charge >= 1.0 else 0.0
		_expression.sink = maxf(0.0, charge - 1.0)
		if _vuena:
			var low := grounded and not activity and (stalking or charge > 0.0)
			_expression.crouch = move_toward(_expression.crouch, 1.0 if low else 0.0, delta * 8.0)
	if not _tree:
		return
	if activity:
		_calling = 0.0
		_rest_time = 0.0
		_play(activity)
		return
	_calling -= delta
	var resting := grounded and not (perched or stalking or carrying or _vuena) \
			and charge == 0.0 and _calling <= 0.0 and speed < 0.05
	_rest_time = _rest_time + delta if resting else 0.0
	_tree.set("parameters/pose/move/blend_position", minf(speed, 6.0))
	if not grounded:
		_play(_air_clip, _air_rate)
		return
	_air_clip = &"jump"
	_air_rate = 1.0
	if charge > 0.0:
		# Après le fondu, retenir le balancement natif jusqu'au signal de la queue.
		_play(&"pounce_ready", 0.0 if charge < 1.0 else 1.0)
	elif _calling > 0.0 and speed < 0.05:
		_play(&"call")
	elif perched and speed > 0.05:
		# Les fourches sont horizontales. Le clip climb incorpore déjà la pente du tronc.
		_play(&"walk", speed / 2.0)
	elif stalking and _player.has_animation(&"stalk"):
		_play(&"stalk", speed / 0.8)
	elif stalking and speed > 0.05:
		_play(&"stalk", _cadence(speed))
	elif resting:
		_rest_pose()
	else:
		_play(&"move", _cadence(speed))


func _rest_pose() -> void:
	# Deux boucles au repos, une toilette, puis Miso s'allonge tant que le calme dure.
	var elapsed := _rest_time - 2.0 * _player.get_animation(&"idle").length
	if elapsed < 0.0:
		_play(&"move")
	elif elapsed < _player.get_animation(_clip_name(&"groom")).length:
		_play(&"groom")
	else:
		_play(&"lie")


func _cadence(speed: float) -> float:
	if speed < 0.05:
		return 1.0
	# Les boucles de Miso sont déjà calées à 2 et 6 m/s. Vuena a une foulée plus courte.
	var reference := clampf(speed, 2.0, 6.0)
	return speed / reference * (2.0 if _vuena else 1.0)


func _play(state: StringName, rate: float = 1.0) -> void:
	# À l'arrêt, laisser finir le fondu vers la traque avant de figer les pattes.
	var fading := _state != state or not _playback.get_fading_from_node().is_empty()
	if _state != state:
		_playback.travel(state)
		_state = state
	_tree.set("parameters/rate/scale", 1.0 if fading and rate == 0.0 else rate)
