extends CanvasLayer
## Cuadro de texto del Director. Mientras se escribe, la ciudad espera.

var box: Panel
var field: LineEdit
var hint: Label
var card: Panel
var card_text: Label
var meter: Label
var meter_bar: ProgressBar
var _card_left := 0.0


func _ready() -> void:
	add_to_group("director_panel")
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	Director.answered.connect(_show_reply)
	get_viewport().size_changed.connect(_layout)
	_layout()


func is_open() -> bool:
	return box.visible


func open() -> void:
	if GameFlow.paused or box.visible:
		return
	box.visible = true
	var status := Director.safety.status(Time.get_unix_time_from_system())
	hint.text = status if status != "" else "Escribe lo que quieras, o pulsa una idea. Puedes pedir dos cosas a la vez. Intro envía, Esc cierra."
	if status == "" and Director.ai.enabled and not OS.has_feature("mobile"):
		hint.text += " " + str(GameData.dig(GameData.director, "text.ai_on"))
	field.text = ""
	get_tree().paused = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# En diferido: la misma tecla que abre el cuadro no debe escribirse dentro.
	field.grab_focus.call_deferred()


func close() -> void:
	if not box.visible:
		return
	box.visible = false
	field.release_focus()
	get_tree().paused = GameFlow.paused
	_let_go()
	if DisplayServer.get_name() != "headless" and not GameFlow.paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Lo que se teclea en el cuadro no mueve al personaje: se sueltan los mandos al cerrarlo.
## Si no, la A o la S de una frase podían quedarse pulsadas y echarlo a la calzada.
func _let_go() -> void:
	for action: String in ["move_left", "move_right", "move_forward", "move_back", "run", "jump"]:
		if Input.is_action_pressed(action):
			Input.action_release(action)


func send(phrase: String) -> void:
	field.text = ""
	close()
	Director.ask(phrase)


func _input(event: InputEvent) -> void:
	if box.visible:
		if event.is_action_pressed("pause"):
			close()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("director") and not GameFlow.paused and not GameFlow.modal_open():
		open()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not get_tree().paused:
		_card_left = maxf(0.0, _card_left - delta)
	card.visible = _card_left > 0.0 and not GameFlow.paused
	var shown := Director.chaos >= 1.0 or box.visible
	meter.visible = shown
	meter_bar.visible = shown
	if shown:
		meter.text = "Estabilidad %d · %s" % [Director.stability(), str(Director.level().get("label", ""))]
		meter_bar.value = Director.stability()
		var from := float(GameData.dig(GameData.director, "chaos.event_from"))
		meter_bar.modulate = VisualStyle.color("danger") * 1.6 if Director.chaos >= from else VisualStyle.color("tech")


func _show_reply(reply: Dictionary) -> void:
	card_text.text = str(reply.get("text", ""))
	# Tiempo para leerlo entero: los avisos largos duran más.
	_card_left = clampf(card_text.text.length() * 0.085, 4.0, 30.0)
	var tint := "tech" if bool(reply.get("ok", false)) else "lamp"
	card.add_theme_stylebox_override("panel", VisualStyle.panel(VisualStyle.color(tint), 10, 0.86))
	_layout()


func _build() -> void:
	meter = _label(self, 12)
	meter.position = Vector2(24, 58)
	meter_bar = VisualStyle.bar(Color.WHITE)
	meter_bar.position = Vector2(24, 78)
	meter_bar.size = Vector2(130, 3)
	meter_bar.max_value = 100
	add_child(meter_bar)
	card = Panel.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	card_text = _label(card, 15)
	card_text.position = Vector2(16, 12)
	card_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.visible = false
	box = Panel.new()
	box.add_theme_stylebox_override("panel", VisualStyle.panel(VisualStyle.color("tech"), 16, 0.9))
	box.visible = false
	add_child(box)
	var title := _label(box, 18)
	title.text = "HILO · Director"
	title.position = Vector2(20, 14)
	title.add_theme_color_override("font_color", VisualStyle.color("tech"))
	field = LineEdit.new()
	field.position = Vector2(20, 48)
	field.max_length = int(GameData.director.get("max_chars", 140))
	field.placeholder_text = "Que llueva sobre la plaza…"
	field.add_theme_font_override("font", VisualStyle.mono())
	field.add_theme_font_size_override("font_size", 18)
	field.text_submitted.connect(send)
	box.add_child(field)
	hint = _label(box, 12)
	hint.position = Vector2(20, 98)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var ideas := HFlowContainer.new()
	ideas.name = "Ideas"
	ideas.position = Vector2(20, 138)
	box.add_child(ideas)
	for entry: Dictionary in GameData.director.get("actions", []):
		var button := Button.new()
		button.text = str(entry.get("example", ""))
		button.add_theme_font_override("font", VisualStyle.mono())
		button.add_theme_font_size_override("font_size", 14)
		button.pressed.connect(send.bind(button.text))
		ideas.add_child(button)


func _layout() -> void:
	var screen := get_viewport().get_visible_rect().size
	var width := minf(860.0, screen.x - 40.0)
	box.size = Vector2(width, 380)
	box.position = Vector2((screen.x - width) * 0.5, screen.y * 0.5 - 190.0)
	field.size = Vector2(width - 40.0, 40)
	hint.size = Vector2(width - 40.0, 34)
	(box.get_node("Ideas") as Control).size = Vector2(width - 40.0, 230)
	var card_width := minf(560.0, screen.x - 40.0)
	card_text.size = Vector2(card_width - 32.0, 0)
	# Suma la separación entre líneas: sin ella los avisos largos tocan el borde.
	var height := float(card_text.get_line_count() * (card_text.get_line_height() + card_text.get_theme_constant("line_spacing")))
	card.size = Vector2(card_width, height + 32.0)
	card.position = Vector2((screen.x - card_width) * 0.5, 74)


func _label(parent: Node, size: int) -> Label:
	var label := Label.new()
	VisualStyle.style_label(label, size, VisualStyle.color("text"))
	parent.add_child(label)
	return label
