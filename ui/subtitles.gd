extends VBoxContainer

const FADE := 0.18
const MAX_LINES := 2

var queue: Array[Dictionary] = []
var active: Array[Dictionary] = []


func _ready() -> void:
	get_viewport().size_changed.connect(_resize_lines)
	_resize_lines()


func _resize_lines() -> void:
	var width := floorf(get_viewport_rect().size.x * 0.6)
	for label: Label in get_children():
		label.custom_maximum_size.x = width
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
	# Conserver l’ordre et la durée restante si la fenêtre rétrécit.
	var pending := active + queue
	active.clear()
	queue.clear()
	while not pending.is_empty():
		var line: Dictionary = pending.pop_front()
		var text: String = line.text
		if line.paired:
			text += "\n" + pending.pop_front().text
		_wrap(text, line.duration - line.age)
	_fill()
	_draw_lines()


func _split_line(text: String, parts: Array[String]) -> void:
	var label := get_child(0) as Label
	var paragraph := TextParagraph.new()
	paragraph.width = maxf(1, label.custom_maximum_size.x - label.get_theme_stylebox("normal").get_minimum_size().x - 1)
	paragraph.break_flags = TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.add_string(text, label.get_theme_font("font"), label.get_theme_font_size("font_size"))
	for i in paragraph.get_line_count():
		var span := paragraph.get_line_range(i)
		var part := text.substr(span.x, span.y - span.x).strip_edges()
		if not part.is_empty():
			parts.append(part)


func _wrap(text: String, seconds: float) -> void:
	var parts: Array[String] = []
	for line in text.split("\n", false):
		_split_line(line, parts)
	if parts.is_empty():
		return
	var duration := seconds / ceili(float(parts.size()) / MAX_LINES)
	for i in parts.size():
		var paired := i % MAX_LINES == 0 and i + 1 < parts.size()
		queue.append({"text": parts[i], "duration": duration, "age": 0.0, "paired": paired})


func enqueue(text: String, _source: Node, seconds: float) -> void:
	if seconds <= 0.0:
		return
	_wrap(text, seconds)
	_fill()
	_draw_lines()


func clear() -> void:
	queue.clear()
	active.clear()
	_draw_lines()


func _fill() -> void:
	while active.size() < MAX_LINES and not queue.is_empty():
		# Une page de deux lignes attend deux places et expire d’un seul bloc.
		if queue[0].paired and not active.is_empty():
			break
		active.append(queue.pop_front())
	set_process(not active.is_empty())


func _process(delta: float) -> void:
	# La durée de la troisième réplique ne commence qu'une fois une ligne libre.
	while delta > 0.0 and not active.is_empty():
		var step := delta
		for line in active:
			step = minf(step, line.duration - line.age)
		for i in range(active.size() - 1, -1, -1):
			var line := active[i]
			line.age += step
			if line.age + 1e-7 >= line.duration:
				active.remove_at(i)
		delta -= step
		_fill()
	_draw_lines()


func _draw_lines() -> void:
	for i in MAX_LINES:
		var label := get_child(i) as Label
		label.visible = i < active.size()
		if label.visible:
			var line := active[i]
			label.text = line.text
			var edge := minf(FADE, line.duration * 0.5)
			label.modulate.a = smoothstep(0.0, edge, minf(line.age, line.duration - line.age))
