class_name KeyHints
extends CanvasLayer
## Los botones, siempre a la vista. Lo que sirve ahora mismo se enciende. La C los esconde.

## [tecla, qué hace, cuándo se enciende]
const KEYS := [
	["F", "Golpear (o clic)", "pelea"], ["E", "Hablar, usar, detener", "usar"], ["N", "Denunciar a alguien", "denuncia"], ["X", "Robar a quien tengas al lado", "robar"],
	["V", "Qué hace cada vecino", ""], ["B", "Solera por dentro", ""], ["M", "Radio: encender y apagar", ""], [". y ,", "Canción siguiente y anterior", ""], ["Mayús", "Correr", "pelea"], ["2", "Sacar la pistola", "tiros"],
	["G", "Pedir un taxi", ""], ["T", "Pedirle algo a HILO", ""], ["C", "Esconder esta ayuda", ""],
]

var _rows: Array[Dictionary] = []
var _box := PanelContainer.new()
var _alert := Label.new()
var _wait := 0.0


func _ready() -> void:
	layer = 11
	add_to_group("hud")
	_build()


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("hide_help") and not GameFlow.modal_open():
		_box.visible = not _box.visible
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.15
	refresh()


func refresh() -> void:
	var now := context()
	for row in _rows:
		if str(row.when) == "robar":
			(row.cap as Label).visible = GameFlow.career.role == "caco"
			(row.text as Label).visible = GameFlow.career.role == "caco"
		var on := now.has(str(row.when))
		(row.cap as Label).add_theme_color_override("font_color", VisualStyle.color("night") if on else DialogBox.INK)
		(row.cap as Label).add_theme_stylebox_override("normal", _cap(VisualStyle.color("lamp") if on else VisualStyle.color("panel")))
		(row.text as Label).add_theme_color_override("font_color", VisualStyle.color("lamp") if on else DialogBox.INK)
	var talking := GameFlow.story.busy()
	_box.modulate.a = 0.0 if talking or Hilo.open else 1.0
	_alert.text = "" if talking else alert_text(now)
	_alert.visible = _alert.text != ""


## Qué botones vienen a cuento en este momento.
func context() -> Array[String]:
	var out: Array[String] = []
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or str(player.get("mode")) != "foot":
		return out
	for node in get_tree().get_nodes_in_group("criminal"):
		var body := node as Combatant
		if body == null or not body.alive() or body.global_position.distance_to(player.global_position) > 14.0:
			continue
		var crimes := get_tree().get_first_node_in_group("crimes") as Crimes
		var threat := get_tree().get_first_node_in_group("threat") as Threat
		if crimes != null and crimes.excuses() or threat != null and threat.excuses():
			out.append("pelea")
			out.append("denuncia")
			if threat != null and threat.fighting():
				out.append("tiros")
	if GameFlow.career.mark() != null:
		out.append("robar")
	if str(player.call("interact_hint")) != "":
		out.append("usar")
	return out


## Aviso grande en el centro cuando hay que actuar ya.
static func alert_text(now: Array[String]) -> String:
	if now.has("tiros"):
		return "2 y clic: disparar     F: golpear     N: avisar"
	return "F: golpear     Mayús: correr (un toque lo deja puesto)     N: denunciar" if now.has("pelea") and not now.has("usar") else ""


func _cap(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = VisualStyle.color("lamp", 0.7)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 9
	style.content_margin_right = 9
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	return style


func _build() -> void:
	var back := VisualStyle.panel(VisualStyle.color("lamp", 0.35), 10, 0.72)
	back.set_content_margin_all(12)
	_box.add_theme_stylebox_override("panel", back)
	_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.offset_right = -20
	_box.offset_bottom = -20
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 5)
	_box.add_child(grid)
	for entry: Array in KEYS:
		var cap := Label.new()
		cap.text = entry[0]
		cap.add_theme_font_size_override("font_size", 17)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(cap)
		var text := Label.new()
		text.text = entry[1]
		text.add_theme_font_size_override("font_size", 17)
		grid.add_child(text)
		_rows.append({"cap": cap, "text": text, "when": entry[2]})
	_alert.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_alert.offset_left = -420
	_alert.offset_right = 420
	_alert.offset_top = -262
	_alert.offset_bottom = -222
	_alert.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert.add_theme_font_size_override("font_size", 25)
	_alert.add_theme_color_override("font_color", VisualStyle.color("lamp").lightened(0.25))
	_alert.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_alert.add_theme_constant_override("outline_size", 7)
	_alert.visible = false
	add_child(_alert)
