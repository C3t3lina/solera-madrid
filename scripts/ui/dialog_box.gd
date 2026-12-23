class_name DialogBox
extends CanvasLayer
## Conversaciones con respuestas y pantallas de narración en negro. Teclas 1 a 3, clic, E o Espacio.

const INK := Color(0.96, 0.92, 0.84)

var _veil := ColorRect.new()
var _story := Label.new()
var _panel := PanelContainer.new()
var _name := Label.new()
var _words := Label.new()
var _choices := VBoxContainer.new()
var _hint := Label.new()
var _beats: Array = []
var _beat := 0
var _reply := ""
var _lines: Array = []
var _options: Array = []
var _on_option := Callable()
var _on_end := Callable()
var _body: Node3D
var _mode := ""
var _typed := 0.0
var _guard := 0.0


func _ready() -> void:
	add_to_group("dialog_box")
	add_to_group("modal")
	layer = 24
	_build()
	EventBus.player_damaged.connect(func(_amount: float) -> void:
		if _mode == "talk":
			_finish())


func is_open() -> bool:
	return _mode != ""


## Cada intervención es {text, options}. Al elegir, contesta y sigue.
func converse(who: String, beats: Array, body: Node3D, on_option: Callable, on_end: Callable) -> void:
	_beats = beats
	_beat = 0
	_reply = ""
	_body = body
	_on_option = on_option
	_on_end = on_end
	_name.text = who
	_name.visible = who != ""
	_open("talk")
	_show_beat()


## Pregunta suelta. Devuelve el número de la respuesta.
func ask(question: String, options: Array, on_pick: Callable) -> void:
	var list: Array = []
	for i in options.size():
		list.append({"say": options[i], "index": i})
	converse("", [{"text": question, "options": list}], null, func(option: Dictionary) -> void: on_pick.call(int(option.index)), Callable())


## Frases en negro, una tras otra. on_end se llama antes de que vuelva la luz.
func narrate(lines: Array, on_end: Callable) -> void:
	_lines = lines.duplicate()
	_on_end = on_end
	_open("dark")
	_next_line()


func _open(mode: String) -> void:
	_mode = mode
	_guard = 0.3
	_panel.visible = mode == "talk"
	_story.visible = mode == "dark"
	_mouse(true)


func _show_beat() -> void:
	var beat: Dictionary = _beats[_beat]
	_type(Story.say(str(beat.text)))
	_offer(beat.get("options", []))
	_animate(true)


func _offer(options: Array) -> void:
	_options = options
	for child in _choices.get_children():
		child.queue_free()
	for i in options.size():
		var button := Button.new()
		button.text = "%d   %s" % [i + 1, Story.say(str(options[i].say))]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.flat = true
		button.add_theme_font_size_override("font_size", 19)
		button.add_theme_color_override("font_color", VisualStyle.color("lamp"))
		button.add_theme_color_override("font_hover_color", INK)
		button.pressed.connect(choose.bind(i))
		_choices.add_child(button)
	_hint.text = "Pulsa el número de tu respuesta" if options.size() > 0 else "E para seguir"


func choose(index: int) -> void:
	if _mode != "talk" or index < 0 or index >= _options.size():
		return
	var option: Dictionary = _options[index]
	_guard = 0.3
	_offer([])
	if _on_option.is_valid():
		_on_option.call(option)
	if str(option.get("reply", "")) == "":
		_advance_beat()
		return
	_type(Story.say(str(option.reply)))


## Seguir: primero acaba de escribir la frase, luego pasa a la siguiente.
func advance() -> void:
	if _mode == "" or _guard > 0.0:
		return
	var label := _story if _mode == "dark" else _words
	if label.visible_ratio < 1.0:
		_typed = 9999.0
		label.visible_ratio = 1.0
		return
	if _mode == "dark":
		_next_line()
	elif _options.is_empty():
		_advance_beat()


func _advance_beat() -> void:
	_beat += 1
	if _beat < _beats.size():
		_show_beat()
	else:
		_finish()


func _next_line() -> void:
	if _lines.is_empty():
		_finish()
		return
	_guard = 0.25
	_type(Story.say(str(_lines.pop_front())))


func _finish() -> void:
	_animate(false)
	_mode = ""
	_body = null
	_panel.visible = false
	_story.visible = false
	_mouse(false)
	var end := _on_end
	_on_end = Callable()
	_on_option = Callable()
	if end.is_valid():
		end.call()


func _type(line: String) -> void:
	var label := _story if _mode == "dark" else _words
	label.text = line
	label.visible_ratio = 0.0
	_typed = 0.0


func _process(delta: float) -> void:
	_guard = maxf(0.0, _guard - delta)
	_veil.color.a = move_toward(_veil.color.a, 1.0 if _mode == "dark" else 0.0, delta * (4.0 if _mode == "dark" else 0.9))
	_veil.visible = _veil.color.a > 0.0
	if _mode == "":
		return
	var label := _story if _mode == "dark" else _words
	_typed += delta * 46.0
	label.visible_ratio = clampf(_typed / maxf(1.0, float(label.text.length())), 0.0, 1.0)
	if _mode == "talk" and _body != null and not is_instance_valid(_body):
		_finish()


func _input(event: InputEvent) -> void:
	if _mode == "" or not event.is_pressed() or event.is_echo() or GameFlow.paused:
		return
	var key := event as InputEventKey
	if key != null and _mode == "talk":
		var number := int(key.physical_keycode) - KEY_1
		if number >= 0 and number < _options.size():
			if _guard <= 0.0:
				choose(number)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventJoypadButton and _mode == "talk" and not _options.is_empty():
		var order := [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_B].find((event as InputEventJoypadButton).button_index)
		if order >= 0 and _guard <= 0.0:
			choose(order)
		get_viewport().set_input_as_handled()
		return
	var click := event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if event.is_action("interact") or event.is_action("jump") or key != null and key.keycode in [KEY_ENTER, KEY_KP_ENTER] or click and _options.is_empty():
		advance()
		get_viewport().set_input_as_handled()


func _animate(on: bool) -> void:
	if _body == null or not is_instance_valid(_body):
		return
	var rig := _body.get_node_or_null("Visual") as NpcRealistic
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if rig == null:
		return
	if on:
		rig.enter("Talk")
		if player != null and _body.has_method("talk"):
			var to := player.global_position - _body.global_position
			rig.rotation.y = atan2(to.x, to.z)
	elif rig.state == "Talk":
		rig.release()


func _mouse(free: bool) -> void:
	if DisplayServer.get_name() == "headless" or Engine.has_meta("solera_capture"):
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if free else Input.MOUSE_MODE_CAPTURED


func _build() -> void:
	_veil.color = Color(0.02, 0.018, 0.016, 0.0)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.visible = false
	add_child(_veil)
	_story.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_story.offset_left = -400
	_story.offset_right = 400
	_story.offset_top = -120
	_story.offset_bottom = 120
	_story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story.add_theme_font_size_override("font_size", 27)
	_story.add_theme_color_override("font_color", INK)
	_story.add_theme_constant_override("line_spacing", 9)
	_story.visible = false
	add_child(_story)
	var box := VisualStyle.panel(VisualStyle.color("lamp", 0.55), 12, 0.9)
	box.set_content_margin_all(22)
	_panel.add_theme_stylebox_override("panel", box)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -390
	_panel.offset_right = 390
	_panel.offset_top = -270
	_panel.offset_bottom = -36
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.visible = false
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_panel.add_child(column)
	_name.add_theme_font_size_override("font_size", 16)
	_name.add_theme_color_override("font_color", VisualStyle.color("mood"))
	column.add_child(_name)
	_words.add_theme_font_size_override("font_size", 22)
	_words.add_theme_color_override("font_color", INK)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.custom_minimum_size = Vector2(730, 62)
	column.add_child(_words)
	column.add_child(_choices)
	_hint.add_theme_font_size_override("font_size", 13)
	_hint.add_theme_color_override("font_color", VisualStyle.color("text_dim"))
	column.add_child(_hint)
