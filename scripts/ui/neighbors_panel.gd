class_name NeighborsPanel
extends CanvasLayer
## Lo que hace el barrio por su cuenta. La V abre la lista; las placas y los avisos salen solos.

var _panel := PanelContainer.new()
var _people := RichTextLabel.new()
var _news := RichTextLabel.new()
var _notice := Label.new()
var _plates: Array[Label3D] = []
var _notice_left := 0.0
var _wait := 0.0


func _ready() -> void:
	layer = 11
	add_to_group("hud")
	_build()
	var town := _town()
	if town != null:
		town.happened.connect(func(line: String) -> void:
			_notice.text = line
			_notice_left = 6.0)


func _town() -> Neighbors:
	return get_tree().get_first_node_in_group("neighbors") as Neighbors


func _process(delta: float) -> void:
	_notice_left = maxf(0.0, _notice_left - delta)
	_notice.modulate.a = clampf(_notice_left, 0.0, 1.0)
	if Input.is_action_just_pressed("neighbors") and not GameFlow.modal_open():
		_panel.visible = not _panel.visible
		_wait = 0.0
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	var town := _town()
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if town == null or player == null:
		return
	_name_plates(town, player)
	if _panel.visible:
		_fill(town, player)


## Nombre e intención encima de quien tienes cerca.
func _name_plates(town: Neighbors, player: Node3D) -> void:
	var near := town.residents.filter(func(one: Resident) -> bool: return is_instance_valid(one.body) and one.body.visible and not one.indoors and str(one.body.get("errand")) != "chat" and one.body.global_position.distance_to(player.global_position) < 13.0)
	while _plates.size() < near.size():
		var plate := Label3D.new()
		plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		plate.font_size = 34
		plate.outline_size = 10
		plate.pixel_size = 0.0050
		plate.modulate = Color(0.97, 0.93, 0.85)
		plate.outline_modulate = Color(0.08, 0.06, 0.05, 0.85)
		player.get_parent().add_child(plate)
		_plates.append(plate)
	for i in _plates.size():
		var plate := _plates[i]
		if not is_instance_valid(plate):
			_plates.clear()
			return
		plate.visible = i < near.size() and not GameFlow.story.busy()
		if i >= near.size():
			continue
		var one: Resident = near[i]
		if plate.get_parent() != one.body:
			plate.reparent(one.body, false)
		plate.position = Vector3.UP * 2.16
		plate.text = "%s\n%s" % [one.name, town.describe(one)]


func _fill(town: Neighbors, player: Node3D) -> void:
	var list := town.residents.duplicate()
	list.sort_custom(func(a: Resident, b: Resident) -> bool: return a.body.global_position.distance_squared_to(player.global_position) < b.body.global_position.distance_squared_to(player.global_position))
	var lines := PackedStringArray()
	var crimes := get_tree().get_first_node_in_group("crimes") as Crimes
	for one: Resident in list:
		var why := town.reason(one)
		var mark := "  [color=#%s]encaja con las pistas[/color]" % VisualStyle.color("lamp").to_html(false) if crimes != null and crimes.fits(one) else ""
		lines.append("[b]%s[/b]  %s%s  [color=#%s]%s[/color]%s" % [one.name, town.describe(one), "" if why == "" else ", " + why, _tint(one).to_html(false), regard(one), mark])
	_people.text = "\n".join(lines)
	var news := town.feed.slice(maxi(0, town.feed.size() - (6 if GameFlow.career.role != "" else 9)))
	news.reverse()
	_news.text = "\n".join(news) if not news.is_empty() else "Todavía no ha pasado nada."
	var mine := GameFlow.career.summary()
	if mine != "":
		_news.text += "\n\n[color=#%s][font_size=20]Tus decisiones[/font_size][/color]\n%s" % [VisualStyle.color("lamp").to_html(false), mine]


static func regard(one: Resident) -> String:
	if one.opinion >= float(Neighbors.rules().opinion.gift):
		return "te quiere mucho"
	if one.opinion >= float(Neighbors.rules().opinion.friend):
		return "te aprecia"
	if one.opinion < float(Neighbors.rules().opinion.avoid):
		return "te evita"
	return "desconfía de ti" if one.opinion < 42.0 else "te conoce de vista"


func _tint(one: Resident) -> Color:
	if one.opinion >= float(Neighbors.rules().opinion.friend):
		return VisualStyle.color("hygiene").lightened(0.35)
	return VisualStyle.color("danger").lightened(0.25) if one.opinion < 42.0 else VisualStyle.color("text_dim")


func _build() -> void:
	var box := VisualStyle.panel(VisualStyle.color("lamp", 0.5), 12, 0.92)
	box.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", box)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.offset_left = -480
	_panel.offset_right = 480
	_panel.offset_top = -310
	_panel.offset_bottom = 290
	_panel.visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	_panel.add_child(row)
	_column(row, "Qué hace cada uno", _people, 1.75)
	_column(row, "Hoy en el barrio", _news, 1.0)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_notice.position = Vector2(24, 96)
	VisualStyle.style_label(_notice, 15, DialogBox.INK)
	var shade := StyleBoxFlat.new()
	shade.bg_color = VisualStyle.color("panel", 0.62)
	shade.set_corner_radius_all(6)
	shade.set_expand_margin_all(5)
	_notice.add_theme_stylebox_override("normal", shade)
	_notice.modulate.a = 0.0
	add_child(_notice)


func _column(parent: Control, title: String, body: RichTextLabel, share: float) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = share
	parent.add_child(column)
	var head := Label.new()
	head.text = title
	head.add_theme_font_size_override("font_size", 20)
	head.add_theme_color_override("font_color", VisualStyle.color("lamp"))
	column.add_child(head)
	body.bbcode_enabled = true
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("normal_font_size", 14)
	body.add_theme_font_size_override("bold_font_size", 14)
	body.add_theme_color_override("default_color", DialogBox.INK)
	body.add_theme_constant_override("line_separation", 5)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(body)
