extends CanvasLayer

const MAP_SIZE := Vector2(250, 150)
const MAP_MARGIN := 20.0

var health_bar: ProgressBar
var stamina_bar: ProgressBar
var money_label: Label
var needs_bars: Array[ProgressBar] = []
var hilo_link: Control
var prompt_label: Label
var bond_label: Label
var bond_bar: Control
var phone: Control
var speed_label: Label
var ammo_label: Label
var objective_label: Label
var district_label: Label
var clock_label: Label
var toast_label: Label
var stars: Control
var minimap: Control
var fps_label: Label
var start_label: Label
var mood_label: Label
var _toast_time := 0.0
var _flash := 0.0

func _ready() -> void:
	layer = 10
	add_to_group("hud")
	_build()
	EventBus.toast_requested.connect(_toast)
	EventBus.player_damaged.connect(func(_a): _flash = 0.35)


func _process(delta: float) -> void:
	_toast_time = maxf(0.0, _toast_time - delta)
	_flash = maxf(0.0, _flash - delta)
	toast_label.visible = _toast_time > 0.0
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	health_bar.max_value = player.max_health
	health_bar.value = player.health
	stamina_bar.max_value = player.max_stamina
	stamina_bar.value = player.stamina
	money_label.text = Economy.format_money()
	if Needs.flat_locked:
		# La deuda del piso ya se veía aquí: no debe perderse con el nuevo diseño.
		money_label.text += " · Canon %d" % Needs.arrears
	var needs: Array[float] = [Needs.hunger, Needs.energy, Needs.hygiene, Needs.mood]
	for i in needs.size():
		needs_bars[i].value = needs[i]
	var hint := ""
	if player.has_method("interact_hint") and str(player.mode) == "foot":
		hint = str(player.interact_hint())
	prompt_label.text = hint
	prompt_label.visible = hint != ""
	bond_label.text = Bonds.hud_line()
	bond_label.visible = bond_label.text != ""
	bond_bar.queue_redraw()
	bond_bar.visible = bond_label.visible
	phone.refresh()
	hilo_link.refresh()
	var riding := str(player.mode) == "transit" and player.carrier != null and is_instance_valid(player.carrier)
	if riding:
		speed_label.visible = true
		speed_label.text = str(player.carrier.hud_line())
	var driving := str(player.mode) == "driving" and player.car != null and is_instance_valid(player.car)
	if driving:
		var kmh := int(player.car.linear_velocity.length() * 3.6)
		speed_label.text = "%d %s" % [kmh, GameData.t("kmh")]
		speed_label.visible = true
	elif not riding:
		speed_label.visible = false
	if str(player.weapon) == "pistol":
		ammo_label.visible = true
		ammo_label.text = "%s %d / %d" % [GameData.t("ammo"), player.ammo_mag, player.ammo_reserve]
	else:
		ammo_label.visible = false
	objective_label.text = MissionManager.primary_objective()
	var district := CityLayout.district_at(GameData.city, player.global_position.x, player.global_position.z)
	district_label.text = str(district.get("name", ""))
	clock_label.text = GameClock.clock_text()
	start_label.visible = not GameFlow.got_input and not Engine.has_meta("solera_capture")
	var talking := GameFlow.story.busy()
	for line: Control in [prompt_label, toast_label, objective_label, start_label]:
		line.visible = line.visible and not talking
	if not talking:
		objective_label.visible = objective_label.text != ""
	stars.visible = Wanted.level > 0
	stars.queue_redraw()
	minimap.queue_redraw()
	if Input.is_action_just_pressed("debug_fps"):
		fps_label.visible = not fps_label.visible
	mood_label.text = GameFlow.story.mood_line()
	mood_label.visible = mood_label.text != ""
	var fps := Engine.get_frames_per_second()
	fps_label.text = "%d %s" % [fps, GameData.t("fps")]
	fps_label.add_theme_color_override("font_color", Color(0.5, 0.85, 0.5) if fps >= 45 else (VisualStyle.color("lamp") if fps >= 28 else VisualStyle.color("danger")))
	$Flash.color.a = _flash


func _toast(text: String) -> void:
	if text == "":
		return
	toast_label.text = text
	_toast_time = 3.2


func _build() -> void:
	var flash := ColorRect.new()
	flash.name = "Flash"
	flash.color = VisualStyle.color("danger", 0.0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# Bloque inferior izquierdo: minimapa y, encima, seis barras compactas en dos columnas.
	health_bar = _gauge(root, 0, 0, GameData.t("health"), "health")
	stamina_bar = _gauge(root, 1, 0, GameData.t("stamina"), "stamina")
	needs_bars = [
		_gauge(root, 0, 1, GameData.t("hunger"), "hunger"),
		_gauge(root, 1, 1, GameData.t("energy"), "energy"),
		_gauge(root, 0, 2, GameData.t("hygiene"), "hygiene"),
		_gauge(root, 1, 2, GameData.t("mood"), "mood"),
	]
	bond_label = _label(root, Vector2(24, 22), 14)
	bond_bar = BondBar.new()
	bond_bar.position = Vector2(24, 46)
	bond_bar.size = Vector2(130, 3)
	root.add_child(bond_bar)
	prompt_label = _label(root, Vector2(0, 0), 26)
	prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_label.offset_left = -280
	prompt_label.offset_top = -210
	prompt_label.offset_right = 280
	prompt_label.offset_bottom = -172
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	phone = preload("res://scripts/ui/phone_panel.gd").new()
	phone.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	phone.offset_left = -274
	phone.offset_top = -460
	phone.offset_right = -16
	phone.offset_bottom = -28
	root.add_child(phone)
	hilo_link = preload("res://scripts/ui/hilo_link.gd").new()
	root.add_child(hilo_link)
	district_label = _label(root, Vector2(0, 22), 20)
	district_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	district_label.offset_left = -360
	district_label.offset_right = -24
	district_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	clock_label = _label(root, Vector2(0, 50), 18)
	clock_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	clock_label.offset_left = -360
	clock_label.offset_right = -24
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money_label = _corner_label(root, 74, 18, VisualStyle.color("text"))
	ammo_label = _corner_label(root, 100, 15, VisualStyle.color("text"))
	stars = Stars.new()
	stars.position = Vector2(700, 16)
	stars.custom_minimum_size = Vector2(220, 36)
	stars.set_anchors_preset(Control.PRESET_CENTER_TOP)
	stars.offset_left = -110
	stars.offset_top = 16
	stars.offset_right = 110
	stars.offset_bottom = 52
	root.add_child(stars)
	objective_label = _label(root, Vector2(0, 0), 20)
	objective_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	objective_label.offset_left = -420
	objective_label.offset_top = -78
	objective_label.offset_right = 420
	objective_label.offset_bottom = -40
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_label = _label(root, Vector2(0, 0), 28)
	speed_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	speed_label.offset_left = -120
	speed_label.offset_top = -120
	speed_label.offset_right = 120
	speed_label.offset_bottom = -84
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label = _label(root, Vector2(0, 0), 20)
	toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_label.offset_left = -420
	toast_label.offset_top = -168
	toast_label.offset_right = 420
	toast_label.offset_bottom = -128
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.offset_left = -300
	toast_label.offset_right = 300
	toast_label.add_theme_stylebox_override("normal", _toast_box())
	minimap = Minimap.new()
	minimap.clip_contents = true
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	minimap.offset_left = MAP_MARGIN
	minimap.offset_top = -MAP_MARGIN - MAP_SIZE.y
	minimap.offset_right = MAP_MARGIN + MAP_SIZE.x
	minimap.offset_bottom = -MAP_MARGIN
	root.add_child(minimap)
	start_label = _label(root, Vector2.ZERO, 24)
	start_label.text = GameData.t("click_to_play")
	start_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	start_label.offset_left = -380
	start_label.offset_right = 380
	start_label.offset_top = -60
	start_label.offset_bottom = 60
	start_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	start_label.add_theme_stylebox_override("normal", _toast_box())
	# A la vista desde el principio: en muchos teclados de Mac F3 no llega al juego.
	fps_label = _corner_label(root, 124, 26, VisualStyle.color("text"))
	mood_label = _label(root, Vector2.ZERO, 15)
	mood_label.add_theme_color_override("font_color", VisualStyle.color("mood").lightened(0.35))
	# Fondo oscuro: sobre el suelo claro, a pleno sol, las letras no se leían.
	mood_label.add_theme_stylebox_override("normal", _shade())
	objective_label.add_theme_stylebox_override("normal", _shade())
	fps_label.add_theme_stylebox_override("normal", _shade())
	_pin_bottom_left(mood_label, Rect2(MAP_MARGIN, -MAP_MARGIN - MAP_SIZE.y - 106.0, 340, 22))


## Barra de 4 px con su rótulo, colocada sobre el minimapa.
func _gauge(parent: Control, column: int, row: int, title: String, color_key: String) -> ProgressBar:
	var width := (MAP_SIZE.x - 12.0) * 0.5
	var left := MAP_MARGIN + float(column) * (width + 12.0)
	var top := -MAP_MARGIN - MAP_SIZE.y - 76.0 + float(row) * 24.0
	var caption := _label(parent, Vector2.ZERO, 10)
	caption.text = title.to_upper()
	_pin_bottom_left(caption, Rect2(left, top, width, 14))
	var gauge := VisualStyle.bar(VisualStyle.color(color_key))
	parent.add_child(gauge)
	_pin_bottom_left(gauge, Rect2(left, top + 15.0, width, 4))
	return gauge


func _pin_bottom_left(node: Control, rect: Rect2) -> void:
	node.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	node.offset_left = rect.position.x
	node.offset_top = rect.position.y
	node.offset_right = rect.end.x
	node.offset_bottom = rect.end.y


func _corner_label(parent: Control, top: float, font_size: int, tint: Color) -> Label:
	var label := _label(parent, Vector2(0, top), font_size)
	label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	label.offset_left = -360
	label.offset_right = -24
	label.offset_top = top
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_color_override("font_color", tint)
	return label


func _shade() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = VisualStyle.color("panel", 0.62)
	box.set_corner_radius_all(6)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	return box


func _toast_box() -> StyleBoxFlat:
	var box := VisualStyle.panel(VisualStyle.color("lamp", 0.7), 8)
	box.set_content_margin_all(8)
	return box


func _label(parent: Control, at: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = at
	VisualStyle.style_label(label, font_size, VisualStyle.color("text"))
	parent.add_child(label)
	return label


class BondBar:
	extends Control

	func _draw() -> void:
		if Bonds.focus_id == "":
			return
		draw_rect(Rect2(Vector2.ZERO, size), VisualStyle.color("panel", 0.8))
		var amount := clampf(float(Bonds.score_of(Bonds.focus_id)) / 100.0, 0.0, 1.0)
		draw_rect(Rect2(0, 0, size.x * amount, size.y), VisualStyle.color("bond"))


class Stars:
	extends Control

	func _draw() -> void:
		var level := Wanted.level
		for i in 5:
			var center := Vector2(18 + i * 40, 16)
			var active := i < level
			_star(center, 14.0, VisualStyle.color("danger") if active else VisualStyle.color("text_dim", 0.35))

	func _star(center: Vector2, radius: float, color: Color) -> void:
		var points := PackedVector2Array()
		for i in 10:
			var angle := -PI * 0.5 + float(i) * PI / 5.0
			var r := radius if i % 2 == 0 else radius * 0.42
			points.append(center + Vector2(cos(angle), sin(angle)) * r)
		draw_colored_polygon(points, color)


class Minimap:
	extends Control
	## Recorte del plano centrado en el jugador. Norte siempre arriba.

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), VisualStyle.color("panel", 0.82))
		var player := get_tree().get_first_node_in_group("player") as Node3D
		if player != null:
			var centre := Vector2(player.global_position.x, player.global_position.z)
			var pixels := size.x / VisualStyle.num("hud.minimap_span_m", 210.0)
			for road: Rect2 in CityLayout.road_rects(GameData.city):
				draw_rect(Rect2(_to_map(road.position, centre, pixels), road.size * pixels), VisualStyle.color("road"))
			for point: Vector3 in MissionManager.active_marker_positions():
				# Un encargo lejano se queda en el borde para que se vea hacia dónde ir.
				var at := _to_map(Vector2(point.x, point.z), centre, pixels).clamp(Vector2(7, 7), size - Vector2(7, 7))
				_diamond(at, 5.0, VisualStyle.color("lamp"))
			var asked := get_tree().get_first_node_in_group("world_events")
			if asked != null:
				for point: Vector3 in asked.call("pin_spots"):
					_diamond(_to_map(Vector2(point.x, point.z), centre, pixels).clamp(Vector2(7, 7), size - Vector2(7, 7)), 5.0, VisualStyle.color("tech"))
			_arrow(size * 0.5, float(player.get("yaw")))
		var alert := Wanted.level > 0
		draw_rect(Rect2(0.5, 0.5, size.x - 1.0, size.y - 1.0), VisualStyle.color("danger") if alert else VisualStyle.color("text_dim"), false, 1.0)

	func _to_map(world: Vector2, centre: Vector2, pixels: float) -> Vector2:
		return (world - centre) * pixels + size * 0.5

	func _diamond(at: Vector2, r: float, tint: Color) -> void:
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), tint)

	func _arrow(at: Vector2, yaw: float) -> void:
		var shape := PackedVector2Array()
		for corner: Vector2 in [Vector2(0, -7), Vector2(5, 6), Vector2(0, 3), Vector2(-5, 6)]:
			shape.append(at + corner.rotated(-yaw))
		draw_colored_polygon(shape, VisualStyle.color("text"))
