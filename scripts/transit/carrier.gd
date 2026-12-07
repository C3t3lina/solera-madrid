extends Node3D
## Tren, ómnibus o subterráneo. Para, abre puertas y acepta un pasajero.

var kind := "bus"
var line_name := ""
var stop_names: PackedStringArray = PackedStringArray()
var stops: Array = []
var index := 0
var state := "run"
var dwell_left := 0.0
var dwell_time := 3.2
var speed := 8.0
var doors_open := false
var rider: Node = null
var body_color := Color(0.2, 0.4, 0.38)
var fare_paid := false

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
	stop_names = PackedStringArray()
	for stop in definition.get("stops", []):
		var pos: Array = stop.get("position", [0, 0, 0])
		stops.append(Vector3(float(pos[0]), float(pos[1]), float(pos[2])))
		stop_names.append(str(stop.get("name", "Parada")))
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
	if flat.length() <= 1.35 and absf(offset.y) <= 1.4:
		global_position = target
		state = "dwell"
		dwell_left = dwell_time
		doors_open = true
		_doors_visual()
		return
	var step := flat.normalized() * speed * delta
	if step.length() > flat.length():
		step = flat
	global_position += step
	global_position.y = move_toward(global_position.y, target.y, speed * delta)
	if flat.length() > 0.4:
		look_at(global_position + Vector3(flat.x, 0.0, flat.z), Vector3.UP)
	_doors_visual()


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
	return stop_names[index]


func hud_line() -> String:
	var door := " · puertas abiertas" if doors_open else ""
	return "%s · %s%s" % [line_name, current_stop_name(), door]


func _doors_visual() -> void:
	var door := get_node_or_null("Door") as MeshInstance3D
	if door == null:
		return
	door.position.x = 1.15 if doors_open else 0.72


func _build_body() -> void:
	var length := 11.0 if kind == "train" else 7.2
	if kind == "metro":
		length = 9.0
	var height := 2.5 if kind != "bus" else 2.7
	var width := 2.35
	var shell := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, height, length)
	shell.mesh = box
	shell.position = Vector3(0, height * 0.5, 0)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = body_color
	paint.roughness = 0.45
	paint.metallic = 0.15
	shell.material_override = paint
	add_child(shell)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.65, 0.78, 0.84, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	var window := MeshInstance3D.new()
	var pane := BoxMesh.new()
	pane.size = Vector3(width + 0.05, 0.7, length * 0.72)
	window.mesh = pane
	window.position = Vector3(0, height * 0.62, 0)
	window.material_override = glass
	add_child(window)
	var door := MeshInstance3D.new()
	door.name = "Door"
	var slab := BoxMesh.new()
	slab.size = Vector3(0.12, 1.7, 1.15)
	door.mesh = slab
	door.position = Vector3(0.72, 1.05, length * 0.18)
	var door_mat := StandardMaterial3D.new()
	door_mat.albedo_color = body_color.lightened(0.25)
	door.material_override = door_mat
	add_child(door)
	var sign := Label3D.new()
	sign.text = line_name
	sign.font_size = 42
	sign.pixel_size = 0.01
	sign.position = Vector3(0, height + 0.15, 0)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = Color(0.97, 0.93, 0.82)
	add_child(sign)
