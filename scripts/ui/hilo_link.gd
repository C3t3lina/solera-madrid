extends Control
## Une con una línea de 1 px el objeto apuntado y su tarjeta. No decide nada: lee Hilo.

const CARD_SIZE := Vector2(248, 104)

var card: Panel
var _title: Label
var _body: Label
var _anchor := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	card = Panel.new()
	card.size = CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", VisualStyle.panel(VisualStyle.color("tech"), 12))
	add_child(card)
	_title = _line(Vector2(14, 9), 15, VisualStyle.color("tech"))
	_body = _line(Vector2(14, 33), 12, VisualStyle.color("text"))
	_body.size = CARD_SIZE - Vector2(28, 40)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	visible = false


func refresh() -> void:
	visible = Hilo.open and Hilo.aim_kind != "" and _place()
	if not visible:
		return
	_title.text = Hilo.aim_label.to_upper()
	_body.text = body_text()
	var ready := block_reason(Hilo.aim_kind) == ""
	_body.add_theme_color_override("font_color", VisualStyle.color("text" if ready else "danger"))
	queue_redraw()


## Motivo por el que el nudo no se puede usar ahora. Vacío si está listo.
static func block_reason(kind: String) -> String:
	var wait := float(Hilo.cooldowns.get(kind, 0.0)) - Hilo.now
	if wait > 0.0:
		return "Enfriando %d s" % ceili(wait)
	if Hilo.charge < float(Hilo.COSTS.get(kind, 0.0)):
		return "Sin carga"
	return ""


static func body_text() -> String:
	# La ficha leída solo se enseña junto a la persona a la que pertenece.
	if Hilo.aim_kind == "ficha" and Hilo.profile_id == Hilo.aim_id and Hilo.now < Hilo.profile_until:
		return Hilo.profile_text
	var action := VisualStyle.text("hilo_actions." + Hilo.aim_kind, Hilo.aim_label)
	var blocked := block_reason(Hilo.aim_kind)
	return "%s\nCarga %d\n%s" % [action, int(Hilo.COSTS.get(Hilo.aim_kind, 0.0)), "E  Ejecutar" if blocked == "" else blocked]


func _place() -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var height := VisualStyle.num("hud.anchor_height." + Hilo.aim_kind, 1.0)
	var point := Hilo.aim_at + Vector3.UP * height
	if camera.is_position_behind(point):
		return false
	_anchor = camera.unproject_position(point)
	if not Rect2(Vector2.ZERO, size).has_point(_anchor):
		return false
	var offset: Array = GameData.dig(GameData.visual, "hud.card_offset")
	var side := 1.0
	# El móvil ocupa la derecha: allí la tarjeta se abre hacia la izquierda.
	if _anchor.x + float(offset[0]) + CARD_SIZE.x > size.x - 300.0:
		side = -1.0
	var at := _anchor + Vector2(float(offset[0]) * side, float(offset[1]))
	if side < 0.0:
		at.x -= CARD_SIZE.x
	card.position = at.clamp(Vector2(16, 80), size - CARD_SIZE - Vector2(16, 90)).round()
	return true


func _draw() -> void:
	var tint := VisualStyle.color("tech")
	var joint := card.position + Vector2(0.0, 22.0)
	if card.position.x < _anchor.x:
		joint.x += CARD_SIZE.x
	var elbow := Vector2(lerpf(_anchor.x, joint.x, 0.55), joint.y)
	draw_polyline(PackedVector2Array([_anchor, elbow, joint]), tint, 1.0)
	# Rombo hueco sobre el objeto.
	var r := 7.0
	var mark := PackedVector2Array([_anchor + Vector2(0, -r), _anchor + Vector2(r, 0), _anchor + Vector2(0, r), _anchor + Vector2(-r, 0), _anchor + Vector2(0, -r)])
	draw_polyline(mark, tint, 1.0)


func _line(at: Vector2, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.position = at
	VisualStyle.style_label(label, font_size, tint)
	card.add_child(label)
	return label
