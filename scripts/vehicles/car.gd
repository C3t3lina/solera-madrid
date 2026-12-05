class_name SoleraCar
extends VehicleBody3D

var model_id := "berlina"
var role := "parked"
var driver: Node = null
var pilot: TrafficPilot = null
var ai_active := false
var wrecked := false
var hull := 140.0
var paint := Color(0.45, 0.16, 0.12)
var _prev_speed := 0.0
var _hit_cooldown := 0.0

func _ready() -> void:
	add_to_group("vehicle")
	if role == "mission":
		add_to_group("mission_vehicle")
	collision_layer = Layers.VEHICLE
	collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.CHARACTER | Layers.PLAYER
	mass = GameData.num("vehicle.mass", 1400.0)
	contact_monitor = true
	max_contacts_reported = 8
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.28, 0.05)
	hull = GameData.num("vehicle.vehicle_health", 140.0)
	can_sleep = role == "parked"
	_build_body()
	_build_wheels()
	_build_camera()


func can_enter(actor: Node3D) -> bool:
	if driver != null or wrecked:
		return false
	return _flat(global_position).distance_to(_flat(actor.global_position)) <= GameData.num("vehicle.enter_distance", 2.9)


func enter(actor: Node) -> bool:
	if not (actor is Node3D) or not can_enter(actor):
		return false
	driver = actor
	ai_active = false
	can_sleep = false
	sleeping = false
	$DriveCam/Camera3D.current = true
	return true


func leave() -> Vector3:
	var door := global_position + global_transform.basis.x * 1.9 + Vector3(0, 0.2, 0)
	driver = null
	engine_force = 0.0
	brake = 6.0
	if has_node("DriveCam/Camera3D"):
		$DriveCam/Camera3D.current = false
	return door


func activate_ai(points: PackedVector3Array, start_index: int = 0) -> void:
	pilot = TrafficPilot.new()
	pilot.set_points(points)
	pilot.index = start_index % maxi(1, points.size())
	ai_active = true
	can_sleep = false
	sleeping = false


func pursue(target: Vector3) -> void:
	if pilot == null:
		pilot = TrafficPilot.new()
	var ahead := global_position.lerp(target, 0.65)
	ahead.y = global_position.y
	var pts := PackedVector3Array()
	pts.append(ahead)
	pilot.set_points(pts)
	ai_active = true
	can_sleep = false


func _physics_process(delta: float) -> void:
	_hit_cooldown = maxf(0.0, _hit_cooldown - delta)
	if wrecked:
		engine_force = 0.0
		brake = 8.0
		return
	if driver != null:
		_drive_player()
	elif ai_active and pilot != null:
		var cmd := pilot.command(global_position, -global_transform.basis.z)
		_apply_drive(float(cmd.steering), float(cmd.throttle), float(cmd.brake), false)
	else:
		engine_force = 0.0
		if linear_velocity.length() < 0.4:
			brake = 2.0
	_ram_characters()
	var speed := linear_velocity.length()
	if driver != null and _prev_speed - speed > GameData.num("vehicle.crash_speed_threshold", 9.0):
		var impact := _prev_speed - speed
		hull -= impact * 3.0
		if driver.has_method("apply_damage"):
			driver.apply_damage((impact - GameData.num("vehicle.crash_speed_threshold", 9.0)) * GameData.num("vehicle.crash_damage_factor", 5.0))
		if hull <= 0.0:
			_wreck()
	_prev_speed = speed


func _drive_player() -> void:
	var throttle := Input.get_action_strength("move_forward")
	var back := Input.get_action_strength("move_back")
	throttle = maxf(throttle, clampf(Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT), 0.0, 1.0))
	back = maxf(back, clampf(Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT), 0.0, 1.0))
	var steer_input := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
	steer_input += -Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	steer_input = clampf(steer_input, -1.0, 1.0)
	var handbrake := Input.is_action_pressed("jump")
	if back > 0.15 and linear_velocity.dot(-global_transform.basis.z) < 1.0:
		_apply_drive(steer_input, -back * 0.45, 0.0, handbrake)
	else:
		_apply_drive(steer_input, throttle, back, handbrake)


func _apply_drive(steer_input: float, throttle: float, brake_input: float, handbrake: bool) -> void:
	var kmh := linear_velocity.length() * 3.6
	var top := GameData.num("vehicle.top_speed_kmh", 104.0)
	steering = steer_input * GameData.num("vehicle.max_steer", 0.52) * clampf(1.0 - kmh / 180.0, 0.32, 1.0)
	# En Godot el motor positivo empuja hacia +Z. El morro del coche mira a -Z.
	if throttle >= 0.0 and kmh >= top:
		engine_force = 0.0
	else:
		engine_force = -throttle * GameData.num("vehicle.engine_force", 4300.0)
	brake = brake_input * GameData.num("vehicle.brake_force", 16.0)
	if handbrake:
		brake = maxf(brake, GameData.num("vehicle.handbrake_force", 28.0))


func _ram_characters() -> void:
	if _hit_cooldown > 0.0:
		return
	if linear_velocity.length() < GameData.num("vehicle.hit_ped_speed", 5.5):
		return
	for body in get_colliding_bodies():
		if body == null or not body.is_in_group("character"):
			continue
		if body.has_method("hurt"):
			body.hurt(GameData.num("vehicle.hit_ped_damage", 30.0), global_position)
		_hit_cooldown = 0.6
		if driver != null and driver.has_method("report_vehicle_hit"):
			driver.report_vehicle_hit(global_position)
		break


func _wreck() -> void:
	wrecked = true
	ai_active = false
	engine_force = 0.0
	if has_node("Body"):
		$Body.material_override = MaterialLibrary.new().car_paint(Color(0.08, 0.08, 0.08))
	if driver != null and driver.has_method("force_exit"):
		driver.force_exit()


func _build_body() -> void:
	var lib := MaterialLibrary.new()
	lib.setup()
	var paint_mat := lib.car_paint(paint)
	if role == "police":
		paint_mat = lib.car_paint(Color(0.85, 0.86, 0.88))
	var shell := MeshInstance3D.new()
	shell.name = "Body"
	shell.mesh = MeshFactory.box(Vector3(1.72, 0.72, 4.35), 2.0)
	shell.position = Vector3(0, 0.38, 0)
	shell.material_override = paint_mat
	add_child(shell)
	var cabin := MeshInstance3D.new()
	cabin.mesh = MeshFactory.box(Vector3(1.55, 0.58, 2.05), 1.5)
	cabin.position = Vector3(0, 1.02, 0.15)
	cabin.material_override = paint_mat
	add_child(cabin)
	var glass := MeshInstance3D.new()
	glass.mesh = MeshFactory.box(Vector3(1.42, 0.42, 1.85), 1.0)
	glass.position = Vector3(0, 1.08, 0.12)
	glass.material_override = lib.glass
	add_child(glass)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.7, 0.85, 4.3)
	shape.shape = box
	shape.position = Vector3(0, 0.7, 0)
	add_child(shape)
	if role == "police":
		var mark := Label3D.new()
		mark.text = "GUARDIA"
		mark.font_size = 48
		mark.pixel_size = 0.006
		mark.position = Vector3(0, 1.15, 1.12)
		mark.modulate = Color(0.1, 0.18, 0.45)
		add_child(mark)


func _build_wheels() -> void:
	_wheel(-0.72, 0.48, -1.38, true)
	_wheel(0.72, 0.48, -1.38, true)
	_wheel(-0.72, 0.48, 1.28, false)
	_wheel(0.72, 0.48, 1.28, false)


func _wheel(x: float, y: float, z: float, steers: bool) -> void:
	var wheel := VehicleWheel3D.new()
	wheel.position = Vector3(x, y, z)
	wheel.use_as_steering = steers
	wheel.use_as_traction = true
	wheel.wheel_radius = 0.34
	wheel.wheel_rest_length = 0.2
	wheel.suspension_travel = 0.16
	wheel.suspension_stiffness = 46.0
	wheel.suspension_max_force = 16000.0
	wheel.damping_compression = 0.88
	wheel.damping_relaxation = 1.35
	wheel.wheel_friction_slip = 2.6
	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.34
	cyl.bottom_radius = 0.34
	cyl.height = 0.24
	mesh.mesh = cyl
	mesh.rotation.z = PI * 0.5
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.08, 0.08, 0.09)
	rubber.roughness = 0.9
	mesh.material_override = rubber
	wheel.add_child(mesh)
	add_child(wheel)


func _build_camera() -> void:
	# El morro mira a -Z, así que la cámara va detrás, en +Z, mirando hacia delante.
	var mount := Node3D.new()
	mount.name = "DriveCam"
	mount.position = Vector3(0, 3.4, 10.5)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.current = false
	cam.fov = 68.0
	cam.rotation.x = -0.22
	mount.add_child(cam)
	add_child(mount)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
