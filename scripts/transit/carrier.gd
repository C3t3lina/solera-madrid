extends Node3D
## Tren, ómnibus o subterráneo. Para, abre puertas y acepta un pasajero.

var kind := "bus"
var line_name := ""
var stop_names: PackedStringArray = PackedStringArray()
var stops: Array = []
## Paradas en las que solo se pasa: dan forma al recorrido para no cruzar edificios.
var passing: Array[bool] = []
var index := 0
var state := "run"
var dwell_left := 0.0
var dwell_time := 3.2
var speed := 8.0
var doors_open := false
var rider: Node = null
var body_color := Color(0.2, 0.4, 0.38)
var fare_paid := false
var _hubs: Array[Node3D] = []
var _skin: ShaderMaterial
var _held := 0.0

func _ready() -> void:
	add_to_group("transit")


func setup(definition: Dictionary) -> void:
	kind = str(definition.get("kind", "bus"))
	line_name = str(definition.get("name", "Línea"))
	speed = float(definition.get("speed", 8.0))
	dwell_time = float(definition.get("dwell", 3.2))
	var tint: Array = definition.get("color", [0.2, 0.4, 0.38])
	body_color = Color(float(tint[0]), float(tint[1]), float(tint[2]))
	stops.clear()
	passing.clear()
	stop_names = PackedStringArray()
	for stop in definition.get("stops", []):
		var pos: Array = stop.get("position", [0, 0, 0])
		stops.append(Vector3(float(pos[0]), float(pos[1]), float(pos[2])))
		stop_names.append(str(stop.get("name", "")))
		passing.append(bool(stop.get("pass", false)))
	if not stops.is_empty():
		global_position = stops[0] + Vector3(-14.0, 0.0, 0.0)
	_build_body()


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if stops.size() < 2:
		return
	if state == "dwell":
		doors_open = true
		dwell_left -= delta
		if dwell_left <= 0.0:
			doors_open = false
			state = "run"
			index = (index + 1) % stops.size()
		_doors_visual()
		return
	var target: Vector3 = stops[index]
	var offset := target - global_position
	var flat := Vector3(offset.x, 0.0, offset.z)
	if flat.length() <= 1.35 and absf(offset.y) <= 1.4 and passing[index]:
		index = (index + 1) % stops.size()
		return
	if flat.length() <= 1.35 and absf(offset.y) <= 1.4:
		global_position = target
		state = "dwell"
		dwell_left = dwell_time
		if not doors_open:
			Sound.play_door(global_position)
		doors_open = true
		_doors_visual()
		return
	if kind == "bus" and _must_yield(flat.normalized(), delta):
		return
	var step := flat.normalized() * speed * delta
	if step.length() > flat.length():
		step = flat
	global_position += step
	global_position.y = move_toward(global_position.y, target.y, speed * delta)
	if flat.length() > 0.4:
		_turn(flat, delta)
	_roll(step.length())
	_doors_visual()


## Espera detrás de un coche parado en su carril. Con paciencia limitada, para no quedarse ahí para siempre.
func _must_yield(heading: Vector3, delta: float) -> bool:
	var rules: Dictionary = GameData.transit.get("yield", {})
	for node in get_tree().get_nodes_in_group("vehicle"):
		var to := (node as Node3D).global_position - global_position
		var ahead := to.dot(heading)
		var aside := absf(heading.x * to.z - heading.z * to.x)
		if ahead > 1.0 and ahead < float(rules.get("ahead", 10.5)) and aside < float(rules.get("aside", 2.1)) and absf(to.y) < 3.0:
			_held += delta
			return _held < float(rules.get("patience", 14.0))
	_held = maxf(0.0, _held - delta * 4.0)
	return false


func can_board(actor: Node3D) -> bool:
	if not doors_open or rider != null or actor == null:
		return false
	return actor.global_position.distance_to(global_position) <= 6.5


func board(actor: Node3D) -> bool:
	if not can_board(actor):
		return false
	var fare := 2
	if is_instance_valid(Economy) and Economy.balance >= fare:
		Economy.debit(fare, "billete_" + kind)
		fare_paid = true
	actor.reparent(self)
	actor.position = Vector3(0.0, 1.05, 0.2)
	actor.rotation = Vector3.ZERO
	rider = actor
	if actor.get("mode") != null:
		actor.mode = "transit"
		actor.set("carrier", self)
	if actor.get("collision_layer") != null:
		actor.collision_layer = 0
		actor.collision_mask = 0
	return true


func can_alight() -> bool:
	return rider != null and doors_open


func alight_spot() -> Vector3:
	if stops.is_empty():
		return global_position + Vector3(2.5, 0.3, 0.0)
	var stop: Vector3 = stops[index]
	return stop + Vector3(0.0, 0.35, 3.2)


func current_stop_name() -> String:
	if index < 0 or index >= stop_names.size():
		return ""
	for ahead in stop_names.size():
		var i := (index + ahead) % stop_names.size()
		if not passing[i]:
			return stop_names[i]
	return ""


func hud_line() -> String:
	var door := " · puertas abiertas" if doors_open else ""
	return "%s · %s%s" % [line_name, current_stop_name(), door]


func _doors_visual() -> void:
	var door := get_node_or_null("Door") as MeshInstance3D
	if door == null:
		return
	door.position.x = 1.15 if doors_open else 0.72


func _build_body() -> void:
	if kind == "train" and _use_model("res://assets/models/transit/train/train_city.glb", 4.4, PI):
		pass
	elif kind == "metro" and _use_model("res://assets/models/transit/train/train_subway.glb", 2.8, PI):
		pass
	elif kind == "bus" and _use_bus():
		pass
	else:
		_build_box(7.0, 2.5)
	if _hubs.is_empty():
		_add_sign(3.4)


## Autobús urbano propio, con ruedas que giran y el nombre de la línea en el letrero luminoso.
func _use_bus() -> bool:
	var look := VehicleModel.spec("autobus", "", 0)
	look["band"] = "#" + body_color.to_html(false)
	var model := VehicleModel.body(look, Color.WHITE)
	if model == null:
		return false
	# Las paradas están a medio metro del suelo; las ruedas, en la calzada.
	model.position.y = -0.44
	_skin = model.get_meta("skin")
	for side: float in [-1.0, 1.0]:
		for z: float in [-2.75, 2.65]:
			var hub := Node3D.new()
			hub.position = Vector3(side * 1.05, 0.48, z)
			hub.add_child(VehicleModel.wheel(side > 0.0, true))
			model.add_child(hub)
			_hubs.append(hub)
	for front: bool in [true, false]:
		var sign := Label3D.new()
		sign.text = line_name.to_upper()
		sign.font_size = 48
		sign.outline_size = 0
		sign.pixel_size = 0.0034
		sign.modulate = Color(1.0, 0.62, 0.12)
		sign.position = Vector3(0, 2.72, -4.86 if front else 5.12)
		sign.rotation.y = PI if front else 0.0
		sign.visibility_range_end = 60.0
		model.add_child(sign)
	add_child(model)
	return true


func _roll(meters: float) -> void:
	for hub in _hubs:
		hub.rotate_x(-meters / 0.48)
	if _skin != null:
		var night := DayCycle.night_amount(GameClock.hour)
		_skin.set_shader_parameter("headlight", night)
		_skin.set_shader_parameter("cabin_light", night)
		_skin.set_shader_parameter("brake", 1.0 if state == "dwell" else 0.0)


## Gira poco a poco: un autobús de diez metros no cambia de rumbo de golpe.
func _turn(flat: Vector3, delta: float) -> void:
	var yaw := atan2(-flat.x, -flat.z)
	rotation = Vector3(0, lerp_angle(rotation.y, yaw, minf(1.0, delta * 2.2)) if kind == "bus" and delta < 0.2 else yaw, 0)


func _use_model(path: String, model_scale: float, yaw: float) -> bool:
	if not ResourceLoader.exists(path):
		_build_box(8.0, 2.6)
		return false
	var packed := load(path) as PackedScene
	if packed == null:
		_build_box(8.0, 2.6)
		return false
	var model := packed.instantiate()
	model.name = "Body"
	# look_at del vehículo apunta su -Z hacia la marcha. Cada GLB trae el morro en otro eje.
	model.rotation.y = yaw
	model.scale = Vector3.ONE * model_scale
	_touch_pbr(model)
	add_child(model)
	return true


func _touch_pbr(model: Node) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		var existing := mesh_node.get_active_material(0)
		if not existing is StandardMaterial3D:
			continue
		var mat := (existing as StandardMaterial3D).duplicate() as StandardMaterial3D
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			mat.roughness = minf(mat.roughness, 0.08)
			mat.metallic = maxf(mat.metallic, 0.04)
		else:
			mat.roughness = clampf(mat.roughness, 0.28, 0.72)
			mat.metallic = maxf(mat.metallic, 0.12)
			mat.clearcoat_enabled = true
			mat.clearcoat = 0.35
			mat.clearcoat_roughness = 0.22
		mesh_node.material_override = mat


func _build_bus() -> void:
	var paint := _paint(body_color, 0.42)
	var dark := _paint(body_color.darkened(0.18), 0.55)
	_mesh(Vector3(2.28, 0.32, 6.8), Vector3(0, 0.5, 0), dark)
	_mesh(Vector3(2.22, 1.45, 4.7), Vector3(0, 1.4, -0.35), paint)
	_mesh(Vector3(2.05, 0.72, 1.45), Vector3(0, 0.95, -3.05), paint)
	var glass := _glass_mat()
	_mesh(Vector3(1.85, 0.62, 0.06), Vector3(0, 1.55, -3.72), glass)
	for z in [-1.7, -0.45, 0.8]:
		_mesh(Vector3(0.05, 0.5, 0.85), Vector3(1.12, 1.65, z), glass)
		_mesh(Vector3(0.05, 0.5, 0.85), Vector3(-1.12, 1.65, z), glass)
	_add_door(1.16, 1.7, -1.55)
	_axles("res://assets/models/transit/road/van.glb")


func _axles(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	for z in [-2.15, 2.05]:
		var van := packed.instantiate()
		van.scale = Vector3.ONE * 1.45
		van.position = Vector3(0, 0.02, z)
		add_child(van)
		var body := van.find_child("body", true, false)
		if body is Node3D:
			(body as Node3D).visible = false


func _build_box(length: float, height: float) -> void:
	_mesh(Vector3(2.35, height, length), Vector3(0, height * 0.5, 0), _paint(body_color, 0.45))
	_add_door(1.2, height * 0.7, 0.4)


func _add_door(x: float, height: float, z: float) -> void:
	var door := MeshInstance3D.new()
	door.name = "Door"
	var slab := BoxMesh.new()
	slab.size = Vector3(0.08, height, 1.05)
	door.mesh = slab
	door.position = Vector3(x, height * 0.55 + 0.35, z)
	door.material_override = _paint(Color(0.93, 0.9, 0.8), 0.4)
	add_child(door)


func _add_sign(height: float) -> void:
	var sign := Label3D.new()
	sign.text = line_name
	sign.font_size = 42
	sign.pixel_size = 0.01
	sign.position = Vector3(0, height, 0)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = Color(0.97, 0.93, 0.82)
	add_child(sign)


func _mesh(size: Vector3, at: Vector3, material: Material) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	node.mesh = box
	node.position = at
	node.material_override = material
	add_child(node)


func _paint(color: Color, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic = 0.12
	return mat


func _glass_mat() -> StandardMaterial3D:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.62, 0.78, 0.86, 0.38)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.04
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return glass
