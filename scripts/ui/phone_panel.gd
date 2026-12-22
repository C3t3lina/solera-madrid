extends Control
## Teléfono HILO. Panel propio: lista vertical, iconos geométricos, sin copiar otras interfaces.

var charge_bar: ProgressBar
var rows: Array = []
var detail: Label

const KINDS := ["cruce", "ojo", "manzana", "pilon", "ficha"]
const TITLES := ["Cruce", "Ojo", "Manzana", "Pilón", "Ficha"]


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(250, 420)
	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", VisualStyle.panel(VisualStyle.color("tech"), 16))
	add_child(panel)
	var title := Label.new()
	title.text = "HILO"
	title.position = Vector2(18, 14)
	VisualStyle.style_label(title, 20, VisualStyle.color("tech"))
	add_child(title)
	charge_bar = VisualStyle.bar(VisualStyle.color("tech"))
	charge_bar.position = Vector2(18, 46)
	charge_bar.size = Vector2(222, 4)
	charge_bar.max_value = 100
	add_child(charge_bar)
	for i in KINDS.size():
		var row := _row(TITLES[i], KINDS[i])
		row.position = Vector2(14, 68 + i * 52)
		add_child(row)
		rows.append(row)
	detail = Label.new()
	detail.position = Vector2(16, 336)
	detail.size = Vector2(218, 72)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	VisualStyle.style_label(detail, 12, VisualStyle.color("text"))
	add_child(detail)


func refresh() -> void:
	visible = Hilo.open or (Hilo.profile_text != "" and Hilo.now < Hilo.profile_until)
	if not visible:
		return
	charge_bar.max_value = Hilo.charge_max
	charge_bar.value = Hilo.charge
	for row in rows:
		var on := str(row.get_meta("kind")) == Hilo.aim_kind
		row.modulate = Color.WHITE if on else Color(1, 1, 1, 0.55)
		(row.get_theme_stylebox("panel") as StyleBoxFlat).border_color = VisualStyle.color("tech", 1.0 if on else 0.18)
	if Hilo.profile_text != "" and Hilo.now < Hilo.profile_until:
		detail.text = Hilo.profile_text
	elif Hilo.status_line != "":
		detail.text = Hilo.status_line
	elif Hilo.aim_label != "":
		detail.text = "E  " + Hilo.aim_label
	else:
		detail.text = "Apunta a un nudo"


func _row(title: String, kind: String) -> Control:
	var row := Panel.new()
	row.custom_minimum_size = Vector2(222, 46)
	row.size = Vector2(222, 46)
	row.set_meta("kind", kind)
	row.add_theme_stylebox_override("panel", VisualStyle.panel(VisualStyle.color("tech", 0.18), 8, 0.35))
	var icon := PhoneIcon.new()
	icon.kind = kind
	icon.position = Vector2(8, 6)
	icon.custom_minimum_size = Vector2(34, 34)
	icon.size = Vector2(34, 34)
	row.add_child(icon)
	var label := Label.new()
	label.text = title
	label.position = Vector2(50, 12)
	VisualStyle.style_label(label, 15, VisualStyle.color("text"))
	row.add_child(label)
	return row


class PhoneIcon extends Control:
	var kind := "cruce"

	func _draw() -> void:
		var c := VisualStyle.color("tech")
		match kind:
			"cruce":
				draw_rect(Rect2(12, 2, 10, 30), Color(0.15, 0.15, 0.16))
				draw_circle(Vector2(17, 8), 3.2, Color(0.85, 0.22, 0.18))
				draw_circle(Vector2(17, 17), 3.2, Color(0.9, 0.72, 0.2))
				draw_circle(Vector2(17, 26), 3.2, Color(0.25, 0.7, 0.32))
			"ojo":
				draw_arc(Vector2(17, 17), 12, 0, TAU, 24, c, 2.0)
				draw_circle(Vector2(17, 17), 4.0, c)
			"manzana":
				draw_line(Vector2(17, 28), Vector2(17, 8), c, 2.0)
				draw_circle(Vector2(17, 7), 4.0, Color(0.95, 0.9, 0.6))
				draw_line(Vector2(6, 26), Vector2(28, 6), Color(0.8, 0.3, 0.22), 2.0)
			"pilon":
				draw_rect(Rect2(4, 16, 6, 16), c)
				draw_rect(Rect2(14, 10, 6, 22), c)
				draw_rect(Rect2(24, 16, 6, 16), c)
			_:
				draw_rect(Rect2(6, 4, 22, 26), c, false, 2.0)
				draw_line(Vector2(10, 12), Vector2(24, 12), c, 1.5)
				draw_line(Vector2(10, 18), Vector2(22, 18), c, 1.5)
				draw_line(Vector2(10, 24), Vector2(18, 24), c, 1.5)
