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
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.1, 0.12, 0.94)
	style.border_color = Color(0.78, 0.62, 0.32)
	style.set_border_width_all(2)
	style.set_corner_radius_all(22)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var title := Label.new()
	title.text = "HILO"
	title.position = Vector2(18, 14)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.96, 0.9, 0.74))
	add_child(title)
	charge_bar = ProgressBar.new()
	charge_bar.position = Vector2(18, 46)
	charge_bar.size = Vector2(214, 10)
	charge_bar.max_value = 100
	charge_bar.show_percentage = false
	charge_bar.modulate = Color(0.86, 0.68, 0.32)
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
	detail.add_theme_font_size_override("font_size", 14)
	detail.add_theme_color_override("font_color", Color(0.9, 0.88, 0.8))
	add_child(detail)


func refresh() -> void:
	visible = Hilo.open or (Hilo.profile_text != "" and Hilo.now < Hilo.profile_until)
	if not visible:
		return
	charge_bar.max_value = Hilo.charge_max
	charge_bar.value = Hilo.charge
	for row in rows:
		var on := str(row.get_meta("kind")) == Hilo.aim_kind
		row.modulate = Color(1.0, 0.86, 0.45) if on else Color(0.78, 0.78, 0.74)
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
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.17, 0.2, 0.95)
	style.set_corner_radius_all(10)
	row.add_theme_stylebox_override("panel", style)
	var icon := PhoneIcon.new()
	icon.kind = kind
	icon.position = Vector2(8, 6)
	icon.custom_minimum_size = Vector2(34, 34)
	icon.size = Vector2(34, 34)
	row.add_child(icon)
	var label := Label.new()
	label.text = title
	label.position = Vector2(50, 12)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color(0.95, 0.93, 0.86))
	row.add_child(label)
	return row


class PhoneIcon extends Control:
	var kind := "cruce"

	func _draw() -> void:
		var c := Color(0.95, 0.86, 0.55)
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
