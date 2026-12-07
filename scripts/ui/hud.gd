extends CanvasLayer

var health_bar: ProgressBar
var stamina_bar: ProgressBar
var money_label: Label
var needs_label: Label
var needs_bars: Control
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
var _toast_time := 0.0
var _flash := 0.0

func _ready() -> void:
	layer = 10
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
	needs_label.text = Needs.hud_text()
	needs_bars.queue_redraw()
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
	stars.queue_redraw()
	minimap.queue_redraw()
	if Input.is_action_just_pressed("debug_fps"):
		fps_label.visible = not fps_label.visible
	fps_label.text = "%d %s" % [Engine.get_frames_per_second(), GameData.t("fps")]
	$Flash.color.a = _flash


func _toast(text: String) -> void:
	if text == "":
		return
	toast_label.text = text
	_toast_time = 3.2


func _build() -> void:
	var flash := ColorRect.new()
	flash.name = "Flash"
	flash.color = Color(0.7, 0.05, 0.05, 0.0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	health_bar = _bar(root, Vector2(24, 22), Color(0.72, 0.22, 0.18))
	stamina_bar = _bar(root, Vector2(24, 48), Color(0.78, 0.62, 0.28))
	money_label = _label(root, Vector2(24, 78), 22)
	needs_label = _label(root, Vector2(24, 104), 15)
	needs_bars = NeedsBars.new()
	needs_bars.position = Vector2(24, 128)
	needs_bars.custom_minimum_size = Vector2(220, 28)
	needs_bars.size = Vector2(220, 28)
	root.add_child(needs_bars)
	bond_label = _label(root, Vector2(24, 160), 15)
	bond_bar = BondBar.new()
	bond_bar.position = Vector2(110, 166)
	bond_bar.custom_minimum_size = Vector2(130, 8)
	bond_bar.size = Vector2(130, 8)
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
	ammo_label = _label(root, Vector2(24, 188), 18)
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
	minimap = Minimap.new()
	minimap.custom_minimum_size = Vector2(190, 190)
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	minimap.offset_left = 20
	minimap.offset_top = -210
	minimap.offset_right = 210
	minimap.offset_bottom = -20
	root.add_child(minimap)
	fps_label = _label(root, Vector2(24, 140), 14)
	fps_label.visible = false


func _bar(parent: Control, at: Vector2, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.position = at
	bar.custom_minimum_size = Vector2(220, 16)
	bar.size = Vector2(220, 16)
	bar.show_percentage = false
	bar.modulate = color
	parent.add_child(bar)
	return bar


func _label(parent: Control, at: Vector2, size: int) -> Label:
	var label := Label.new()
	label.position = at
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
	label.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03))
	label.add_theme_constant_override("outline_size", 6)
	parent.add_child(label)
	return label


class BondBar:
	extends Control

	func _draw() -> void:
		if Bonds.focus_id == "":
			return
		draw_rect(Rect2(0, 0, size.x, 6), Color(0.12, 0.09, 0.07, 0.72))
		var amount := clampf(float(Bonds.score_of(Bonds.focus_id)) / 100.0, 0.0, 1.0)
		draw_rect(Rect2(0, 0, size.x * amount, 6), Color(0.72, 0.55, 0.86))


class NeedsBars:
	extends Control

	func _draw() -> void:
		var rows := [
			[Needs.hunger, Color(0.86, 0.46, 0.22)],
			[Needs.energy, Color(0.46, 0.62, 0.86)],
			[Needs.hygiene, Color(0.38, 0.7, 0.62)],
			[Needs.mood, Color(0.78, 0.48, 0.62)],
		]
		for i in rows.size():
			var y := float(i) * 7.0
			draw_rect(Rect2(0, y, 220, 5), Color(0.12, 0.09, 0.07, 0.72))
			var amount := clampf(float(rows[i][0]) / 100.0, 0.0, 1.0)
			draw_rect(Rect2(0, y, 220.0 * amount, 5), rows[i][1] as Color)


class Stars:
	extends Control

	func _draw() -> void:
		var level := Wanted.level
		for i in 5:
			var center := Vector2(18 + i * 40, 16)
			var active := i < level
			_star(center, 14.0, Color(0.93, 0.72, 0.28) if active else Color(0.25, 0.22, 0.18, 0.7))

	func _star(center: Vector2, radius: float, color: Color) -> void:
		var points := PackedVector2Array()
		for i in 10:
			var angle := -PI * 0.5 + float(i) * PI / 5.0
			var r := radius if i % 2 == 0 else radius * 0.42
			points.append(center + Vector2(cos(angle), sin(angle)) * r)
		draw_colored_polygon(points, color)


class Minimap:
	extends Control

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.16, 0.12, 0.09, 0.72))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.86, 0.7, 0.42, 0.9), false, 2.0)
		var city: Dictionary = GameData.city
		var bounds := Rect2(-170, -150, 360, 300)
		for road in CityLayout.road_rects(city):
			draw_rect(_map_rect(road, bounds), Color(0.35, 0.33, 0.3), true)
		var player := get_tree().get_first_node_in_group("player") as Node3D
		if player != null:
			var p := _map_point(Vector2(player.global_position.x, player.global_position.z), bounds)
			draw_circle(p, 4.5, Color(0.95, 0.55, 0.25))
		for point in MissionManager.active_marker_positions():
			var m := _map_point(Vector2(point.x, point.z), bounds)
			draw_circle(m, 4.0, Color(0.2, 0.85, 0.78))

	func _map_point(world: Vector2, bounds: Rect2) -> Vector2:
		var u := (world.x - bounds.position.x) / bounds.size.x
		var v := (world.y - bounds.position.y) / bounds.size.y
		return Vector2(u * size.x, v * size.y)

	func _map_rect(world: Rect2, bounds: Rect2) -> Rect2:
		var a := _map_point(world.position, bounds)
		var b := _map_point(world.position + world.size, bounds)
		return Rect2(a, b - a)
