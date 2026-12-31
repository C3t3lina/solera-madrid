extends CanvasLayer

var panel: PanelContainer
var graphics_panel: PanelContainer
var controls_panel: PanelContainer
var licenses_panel: PanelContainer
var licenses_body: TextEdit
var preset_button: OptionButton
var scale_slider: HSlider
var fsr_check: CheckBox
var shadow_button: OptionButton
var aa_button: OptionButton
var universe_button: OptionButton
var ai_check: CheckBox

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_build()
	visible = false
	EventBus.pause_changed.connect(_on_pause)


func _on_pause(is_paused: bool) -> void:
	visible = is_paused
	Sound.set_menu(is_paused)
	if is_paused:
		_show_main()
		_sync_graphics_widgets()
		universe_button.select((GameData.director.get("universes", {}) as Dictionary).keys().find(Director.universe))
		ai_check.set_pressed_no_signal(Director.ai.enabled)


func _show_main() -> void:
	panel.visible = true
	graphics_panel.visible = false
	controls_panel.visible = false
	licenses_panel.visible = false


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.05, 0.03, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	panel = _column()
	_button(panel, GameData.t("continue"), func(): GameFlow.set_paused(false))
	_button(panel, GameData.t("save"), _save)
	_button(panel, GameData.t("load"), _load)
	_button(panel, GameData.t("graphics"), func():
		panel.visible = false
		graphics_panel.visible = true
	)
	_vbox(panel).add_child(_caption(GameData.t("universe")))
	universe_button = OptionButton.new()
	var universes: Dictionary = GameData.director.get("universes", {})
	for id: String in universes:
		universe_button.add_item(str(universes[id].label))
	universe_button.item_selected.connect(func(i: int) -> void: Director.set_universe(str(universes.keys()[i])))
	_vbox(panel).add_child(universe_button)
	ai_check = CheckBox.new()
	ai_check.text = GameData.t("local_ai")
	ai_check.toggled.connect(func(on: bool) -> void: Director.ai.set_enabled(on))
	_vbox(panel).add_child(ai_check)
	var danger := CheckBox.new()
	danger.text = GameData.t("threats")
	danger.button_pressed = true
	danger.toggled.connect(func(on: bool) -> void:
		var threat := get_tree().get_first_node_in_group("threat") as Threat
		var crimes := get_tree().get_first_node_in_group("crimes") as Crimes
		if crimes != null:
			crimes.enabled = on
			if not on:
				crimes.stand_down()
		if threat != null:
			threat.enabled = on
			if not on:
				threat.stand_down())
	_vbox(panel).add_child(danger)
	_vbox(panel).add_child(_caption(GameData.t("music") if not Sound.music.tracks.is_empty() else GameData.t("music_empty")))
	var music_slider := HSlider.new()
	music_slider.max_value = 1.0
	music_slider.step = 0.05
	music_slider.custom_minimum_size = Vector2(280, 24)
	music_slider.set_value_no_signal(Sound.music.volume)
	music_slider.value_changed.connect(func(v: float) -> void: Sound.music.set_volume(v))
	_vbox(panel).add_child(music_slider)
	_button(panel, GameData.t("controls"), func():
		panel.visible = false
		controls_panel.visible = true
	)
	_button(panel, GameData.t("licenses"), _show_licenses)
	_button(panel, GameData.t("quit"), func(): get_tree().quit())
	graphics_panel = _column()
	graphics_panel.visible = false
	_title(graphics_panel, GameData.t("graphics"))
	preset_button = OptionButton.new()
	for id in GraphicsSettings.preset_ids():
		preset_button.add_item(str(GraphicsSettings.resolve(id).get("label", id)))
	preset_button.item_selected.connect(_on_preset)
	_vbox(graphics_panel).add_child(preset_button)
	_vbox(graphics_panel).add_child(_caption(GameData.t("brightness")))
	var glow := HSlider.new()
	glow.min_value = 0.5
	glow.max_value = 1.4
	glow.step = 0.05
	glow.custom_minimum_size = Vector2(280, 24)
	glow.set_value_no_signal(GraphicsSettings.brightness)
	glow.value_changed.connect(func(v: float) -> void: GraphicsSettings.set_brightness(v))
	_vbox(graphics_panel).add_child(glow)
	_vbox(graphics_panel).add_child(_caption(GameData.t("resolution_scale")))
	scale_slider = HSlider.new()
	scale_slider.min_value = 0.5
	scale_slider.max_value = 1.0
	scale_slider.step = 0.01
	scale_slider.custom_minimum_size = Vector2(280, 24)
	scale_slider.value_changed.connect(func(v): GraphicsSettings.set_override("scale", v))
	_vbox(graphics_panel).add_child(scale_slider)
	fsr_check = CheckBox.new()
	fsr_check.text = GameData.t("fsr")
	fsr_check.toggled.connect(func(on): GraphicsSettings.set_override("fsr", "fsr2" if on else "off"))
	_vbox(graphics_panel).add_child(fsr_check)
	_vbox(graphics_panel).add_child(_caption(GameData.t("shadows")))
	shadow_button = OptionButton.new()
	for key in [GameData.t("shadow_off"), GameData.t("shadow_med"), GameData.t("shadow_high"), GameData.t("shadow_ultra"), GameData.t("shadow_cine")]:
		shadow_button.add_item(key)
	shadow_button.item_selected.connect(func(i):
		var values := ["off", "medio", "alto", "ultra", "cine"]
		GraphicsSettings.set_override("shadows", values[i])
		GraphicsSettings.set_override("shadow_distance", [0, 70, 130, 190, 260][i])
	)
	_vbox(graphics_panel).add_child(shadow_button)
	_vbox(graphics_panel).add_child(_caption(GameData.t("aa")))
	aa_button = OptionButton.new()
	for key in [GameData.t("aa_off"), GameData.t("aa_fxaa"), GameData.t("aa_taa"), GameData.t("aa_msaa")]:
		aa_button.add_item(key)
	aa_button.item_selected.connect(func(i):
		GraphicsSettings.set_override("aa", ["off", "fxaa", "taa", "msaa4"][i])
	)
	_vbox(graphics_panel).add_child(aa_button)
	_button(graphics_panel, GameData.t("back"), _show_main)
	controls_panel = _column()
	controls_panel.visible = false
	var body := Label.new()
	body.text = GameData.t("controls_body")
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(460, 180)
	body.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
	controls_panel.add_child(body)
	_button(controls_panel, GameData.t("back"), _show_main)
	licenses_panel = _column()
	licenses_panel.offset_left = -380
	licenses_panel.offset_right = 380
	licenses_panel.offset_top = -300
	licenses_panel.offset_bottom = 300
	licenses_panel.visible = false
	_title(licenses_panel, GameData.t("licenses"))
	licenses_body = TextEdit.new()
	licenses_body.editable = false
	licenses_body.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	licenses_body.custom_minimum_size = Vector2(700, 460)
	licenses_body.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
	licenses_panel.get_child(0).add_child(licenses_body)
	_button(licenses_panel, GameData.t("back"), _show_main)


func _sync_graphics_widgets() -> void:
	var current := GraphicsSettings.current
	var ids: Array = GraphicsSettings.preset_ids()
	var idx := ids.find(GraphicsSettings.preset_id)
	if idx >= 0:
		preset_button.set_block_signals(true)
		preset_button.select(idx)
		preset_button.set_block_signals(false)
	scale_slider.set_value_no_signal(float(current.get("scale", 1.0)))
	fsr_check.set_pressed_no_signal(str(current.get("fsr", "off")) != "off")
	var shadow_ids := ["off", "medio", "alto", "ultra", "cine"]
	var shadow_index := shadow_ids.find(str(current.get("shadows", "alto")))
	if shadow_index >= 0:
		shadow_button.set_block_signals(true)
		shadow_button.select(shadow_index)
		shadow_button.set_block_signals(false)
	var aa_ids := ["off", "fxaa", "taa", "msaa4"]
	var aa_index := aa_ids.find(str(current.get("aa", "taa")))
	if aa_index >= 0:
		aa_button.set_block_signals(true)
		aa_button.select(aa_index)
		aa_button.set_block_signals(false)


func _on_preset(index: int) -> void:
	var ids: Array = GraphicsSettings.preset_ids()
	GraphicsSettings.apply_preset(str(ids[index]))
	_sync_graphics_widgets()


func _show_licenses() -> void:
	panel.visible = false
	graphics_panel.visible = false
	controls_panel.visible = false
	licenses_panel.visible = true
	if licenses_body.text == "":
		licenses_body.text = _license_text()


func _license_text() -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append(_read_res("res://LICENSE"))
	parts.append("\n\n--- CREDITS ---\n\n")
	parts.append(_read_res("res://CREDITS.md"))
	parts.append("\n\n--- GODOT ENGINE ---\n\n")
	parts.append(Engine.get_license_text())
	parts.append("\n")
	var info: Dictionary = Engine.get_license_info()
	for key in info.keys():
		parts.append("%s: %s\n" % [str(key), str(info[key])])
	return "\n".join(parts)


func _read_res(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


func _save() -> void:
	if SaveGame.save_to():
		EventBus.toast_requested.emit(GameData.t("saved"))


func _load() -> void:
	if SaveGame.load_from():
		EventBus.toast_requested.emit(GameData.t("loaded"))
	else:
		EventBus.toast_requested.emit(GameData.t("no_save"))


func _column() -> PanelContainer:
	var box := PanelContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -240
	box.offset_top = -220
	box.offset_right = 240
	box.offset_bottom = 220
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.1, 0.07, 0.94)
	style.border_color = Color(0.78, 0.58, 0.32)
	style.set_border_width_all(2)
	style.set_content_margin_all(16)
	box.add_theme_stylebox_override("panel", style)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	box.add_child(vbox)
	add_child(box)
	return box


func _vbox(panel: PanelContainer) -> VBoxContainer:
	return panel.get_child(0) as VBoxContainer


func _button(column: PanelContainer, text: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 36)
	button.pressed.connect(callback)
	column.get_child(0).add_child(button)


func _title(column: PanelContainer, text: String) -> void:
	var label := _caption(text)
	label.add_theme_font_size_override("font_size", 26)
	column.get_child(0).add_child(label)


func _caption(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color(0.96, 0.9, 0.78))
	return label
