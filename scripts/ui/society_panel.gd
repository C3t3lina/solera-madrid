class_name SocietyPanel
extends CanvasLayer
## Solera por dentro (tecla B): quién manda, cómo va el dinero, las familias y lo que ha ido pasando.

var _panel := PanelContainer.new()
var _town := RichTextLabel.new()
var _homes := RichTextLabel.new()
var _news := RichTextLabel.new()
var _wait := 0.0


func _ready() -> void:
	layer = 11
	add_to_group("hud")
	_build()


func _society() -> Society:
	return get_tree().get_first_node_in_group("society") as Society


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("society") and not GameFlow.modal_open():
		_panel.visible = not _panel.visible
		_wait = 0.0
	if not _panel.visible:
		return
	var society := _society()
	if society == null or society.count == 0:
		return
	for index in 2:
		if Input.is_action_just_pressed(["weapon_fists", "weapon_pistol"][index]) and society.back(index):
			EventBus.toast_requested.emit("Apoyas a %s." % society.full_name(int(society.hall.candidates[index])))
			_wait = 0.0
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.5
	_town.text = town_text(society)
	_homes.text = homes_text(society)
	_news.text = news_text(society)


static func _tint(key: String) -> String:
	return VisualStyle.color(key).lightened(0.3).to_html(false)


static func town_text(society: Society) -> String:
	var facts := society.summary()
	var lines := PackedStringArray()
	lines.append("[b]Día %d[/b] · %d personas" % [int(facts.day), int(facts.people)])
	lines.append("Alcaldía: [b]%s[/b]" % str(facts.mayor))
	lines.append("Juzgado: %s" % str(facts.judge))
	lines.append("Impuestos: %d %%" % int(round(float(facts.tax) * 100.0)))
	lines.append("Arcas: %s" % Economy.format_money(int(facts.treasury)))
	lines.append("Sin trabajo: [color=#%s]%d %%[/color]" % [_tint("danger" if float(facts.jobless) > 0.2 else "hygiene"), int(round(float(facts.jobless) * 100.0))])
	lines.append("Comercios abiertos: %d de %d" % [int(facts.open), int(facts.shops)])
	lines.append("Precios: %d %%" % int(round(float(facts.prices) * 100.0)))
	var list: Array = society.hall.candidates
	if list.is_empty():
		lines.append("Elecciones en %d días" % maxi(0, int(facts.vote_in)))
	else:
		lines.append("")
		lines.append("[color=#%s]Elecciones en %d días[/color]" % [VisualStyle.color("lamp").to_html(false), maxi(0, int(facts.vote_in))])
		for i in list.size():
			var who := int(list[i])
			lines.append("%d. [b]%s[/b]: %s%s" % [i + 1, society.full_name(who), str(Society.rules().platforms[str(society.hall.plans[i])].says), "  ← tu apoyo" if int(society.hall.get("backed", -1)) == who else ""])
	lines.append("")
	lines.append("[color=#%s]Tú y la justicia[/color]" % VisualStyle.color("lamp").to_html(false))
	lines.append("Condenas: %d" % int(facts.record))
	lines.append("Cargos pendientes: %s" % (society.court.charges_text() if int(facts.charges) > 0 else "ninguno"))
	return "\n".join(lines)


## Las casas donde vive alguien del barrio, con lo que piensan de ti.
static func homes_text(society: Society) -> String:
	var lines := PackedStringArray()
	var shown: Array = society.families.filter(func(group: Dictionary) -> bool: return society.members(int(group.id)).any(func(c: int) -> bool: return society.slot[c] >= 0))
	shown.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absf(float(a.standing) - 50.0) > absf(float(b.standing) - 50.0))
	for group: Dictionary in shown.slice(0, 11):
		var f := int(group.id)
		var names := PackedStringArray()
		for c: int in society.members(f):
			var mark := " (calabozo)" if society.status[c] == Society.JAILED else ""
			names.append(("[b]%s[/b]" % society.first[c] if society.slot[c] >= 0 else society.first[c]) + mark)
		var view := "te aprecian" if int(group.told) > 0 else ("no te saludan" if int(group.told) < 0 else "")
		var notes := PackedStringArray()
		if view != "":
			notes.append("[color=#%s]%s[/color]" % [_tint("hygiene" if int(group.told) > 0 else "danger"), view])
		if int(group.arrears) > 0:
			notes.append("con deudas")
		if int(group.mourning) >= society.day:
			notes.append("de luto")
		for other: String in group.grudge:
			notes.append("reñidos con los %s" % str(society.families[int(other)].surname))
		lines.append("[b]Los %s[/b]: %s%s" % [str(group.surname), ", ".join(names), "" if notes.is_empty() else "\n   " + " · ".join(notes)])
	return "\n".join(lines)


static func news_text(society: Society) -> String:
	var lines := PackedStringArray()
	var list := society.chronicle.slice(maxi(0, society.chronicle.size() - 14))
	list.reverse()
	for entry: Dictionary in list:
		lines.append("[color=#%s]Día %d[/color]  %s" % [VisualStyle.color("text_dim").to_html(false), int(entry.day), str(entry.text)])
	return "\n".join(lines) if not lines.is_empty() else "Todavía no ha pasado nada."


func _build() -> void:
	var box := VisualStyle.panel(VisualStyle.color("lamp", 0.5), 12, 0.92)
	box.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", box)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.offset_left = -560
	_panel.offset_right = 560
	_panel.offset_top = -320
	_panel.offset_bottom = 300
	_panel.visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	_panel.add_child(rows)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 26)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(columns)
	_column(columns, str(Society.rules().panel.title), _town, 0.8)
	_column(columns, "Las casas del barrio", _homes, 1.3)
	_column(columns, "Crónica", _news, 1.3)
	var hint := Label.new()
	hint.text = str(Society.rules().panel.hint)
	VisualStyle.style_label(hint, 13, VisualStyle.color("text_dim"))
	rows.add_child(hint)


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
