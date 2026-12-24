class_name TitleScreen
extends CanvasLayer
## Portada: la ciudad viva detrás y tres opciones. Partida nueva, seguir o salir.

var _root := Control.new()
var _camera := Camera3D.new()
var _time := 0.0
var _open := true


func _ready() -> void:
	add_to_group("modal")
	layer = 22
	GameClock.frozen = true
	GameClock.set_hour(17.1)
	_camera.fov = 52.0
	_camera.far = 900.0
	add_child(_camera)
	_camera.current = true
	_place(0.0)
	_build()
	_hud(false)
	if not Engine.has_meta("solera_capture"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func is_open() -> bool:
	return _open


func _process(delta: float) -> void:
	_time += delta
	_place(_time)


## Paseo lento sobre la avenida.
func _place(time: float) -> void:
	var drift := sin(time * 0.03) * 26.0
	_camera.position = Vector3(-92.0 + drift, 13.0 + sin(time * 0.05) * 1.5, 1.0)
	_camera.look_at(Vector3(-30.0 + drift * 0.6, 6.5, -4.0))


func new_game() -> void:
	_leave()
	GameFlow.story.begin()
	GameClock.frozen = true
	var box := get_tree().get_first_node_in_group("dialog_box") as DialogBox
	var order: Array = Career.rules().order
	var says := order.map(func(id: String) -> String: return str(Career.rules().roles[id].say))
	box.ask(str(Career.rules().question), says, func(index: int) -> void: start_as.call_deferred(str(order[index])))


## Guardia y caco empiezan en la calle. El vecino vive la historia por días.
static func start_as(id: String) -> void:
	var box := GameFlow.get_tree().get_first_node_in_group("dialog_box") as DialogBox
	if id == "vecino":
		GameFlow.career.start(id)
		_origin_story(box)
		return
	GameFlow.story.begin_free()
	GameFlow.career.start(id)
	GameClock.frozen = true
	var info := GameFlow.career.info()
	box.narrate(info.intro, func() -> void:
		GameClock.frozen = false
		EventBus.toast_requested.emit(str(info.tip)))


static func _origin_story(box: DialogBox) -> void:
	var story := GameFlow.story
	box.narrate(Story.text().intro, func() -> void:
		var says: Array = (Story.text().origins as Array).map(func(entry: Dictionary) -> String: return str(entry.say))
		box.ask(str(Story.text().question), says, func(index: int) -> void:
			story.choose_origin(index)
			box.narrate.call_deferred([str(Story.text().origins[index].reply), story.title()], func() -> void:
				GameClock.frozen = false
				EventBus.toast_requested.emit("W A S D para andar · E para usar y hablar · el rombo del mapa te guía"))))


## Directo al barrio: los vecinos hacen su vida y tú haces la tuya.
func free_life() -> void:
	_leave()
	GameFlow.story.begin_free()
	GameFlow.career.start("vecino")
	GameClock.frozen = false
	EventBus.toast_requested.emit("Nadie te manda nada. V vecinos · E hablar · N avisar a la Guardia")


func resume() -> void:
	_leave()
	GameClock.frozen = false
	if SaveGame.load_from(SaveGame.latest()):
		EventBus.toast_requested.emit(GameFlow.story.title())


func _leave() -> void:
	_open = false
	_hud(true)
	_camera.current = false
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.get("cam") != null:
		(player.get("cam") as Camera3D).current = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	GameFlow.got_input = true
	remove_from_group("modal")
	queue_free()


func _hud(on: bool) -> void:
	for node in get_tree().get_nodes_in_group("hud"):
		(node as CanvasLayer).visible = on


func _build() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade := TextureRect.new()
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color(0.03, 0.025, 0.04, 0.9), Color(0.03, 0.025, 0.04, 0.0)])
	fade.fill_to = Vector2(0.72, 0.0)
	shade.texture = fade
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	var column := VBoxContainer.new()
	column.anchor_top = 0.5
	column.anchor_bottom = 0.5
	column.offset_left = 84
	column.offset_top = -190
	column.offset_right = 560
	column.offset_bottom = 200
	column.add_theme_constant_override("separation", 12)
	_root.add_child(column)
	var name_label := Label.new()
	name_label.text = "Solera"
	name_label.add_theme_font_size_override("font_size", 92)
	name_label.add_theme_color_override("font_color", DialogBox.INK)
	column.add_child(name_label)
	var line := Label.new()
	line.text = "Guardia, caco o vecino. Tú eliges, y el barrio se acuerda."
	line.add_theme_font_size_override("font_size", 19)
	line.add_theme_color_override("font_color", DialogBox.INK.darkened(0.15))
	column.add_child(line)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 26)
	column.add_child(gap)
	if SaveGame.latest() != "":
		_button(column, "Continuar", resume)
	_button(column, "Partida nueva", new_game)
	_button(column, "Vida libre, sin historia", free_life)
	_button(column, "Salir", func() -> void: get_tree().quit())


func _button(parent: Control, words: String, action: Callable) -> void:
	var button := Button.new()
	button.text = words
	button.flat = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 30)
	button.add_theme_color_override("font_color", DialogBox.INK)
	button.add_theme_color_override("font_hover_color", VisualStyle.color("lamp"))
	button.add_theme_color_override("font_focus_color", VisualStyle.color("lamp"))
	button.pressed.connect(action)
	parent.add_child(button)
	if parent.find_children("*", "Button", false, false).size() == 1:
		button.grab_focus.call_deferred()
