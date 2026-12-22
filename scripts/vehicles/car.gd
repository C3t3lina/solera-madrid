class_name SoleraCar
extends VehicleBody3D

var model_id := "berlina"
var role := "parked"
var driver: Node = null
var pilot: TrafficPilot = null
var _people: Array = []
var _people_wait := 0.0
var ai_active := false
var wrecked := false
var hull := 140.0
var paint := Color(0.45, 0.16, 0.12)
var _prev_speed := 0.0
var _hit_cooldown := 0.0
var engine_audio: AudioStreamPlayer3D
var siren_audio: AudioStreamPlayer3D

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
	var used_model := _build_body()
	_build_wheels(not used_model)
	_build_lights()
	_build_audio()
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


## Fin del recorrido: suelta el piloto y clava el freno.
func park() -> void:
	ai_active = false
	engine_force = 0.0
	brake = GameData.num("vehicle.brake_force", 16.0)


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
	if has_meta("forced_engine"):
		engine_force = float(get_meta("forced_engine"))
		brake = 0.0
		steering = 0.0
		return
	if _hack_override():
		return
	_hit_cooldown = maxf(0.0, _hit_cooldown - delta)
	if wrecked:
		engine_force = 0.0
		brake = 8.0
		return
	if driver != null:
		_drive_player()
	elif ai_active and pilot != null:
		var forward := -global_transform.basis.z
		var cmd := pilot.command(global_position, forward)
		_people_wait -= delta
		if _people_wait <= 0.0:
			_people_wait = 0.2
			_people = _people_near()
		var phase := TrafficRules.phase(float(Time.get_ticks_msec()) / 1000.0)
		var signals: Array = GameData.city.get("signals", [])
		if TrafficRules.holds_for_light(global_position, forward, phase, signals) or TrafficRules.person_ahead(global_position, forward, _people):
			cmd["throttle"] = 0.0
			cmd["brake"] = 1.0
		_apply_drive(float(cmd.steering), float(cmd.throttle), float(cmd.brake), false)
	else:
		engine_force = 0.0
		if linear_velocity.length() < 0.4:
			brake = 2.0
	_ram_characters()
	_update_audio()


func _people_near() -> Array:
	var found: Array = []
	for node in get_tree().get_nodes_in_group("npc"):
		if not node is Node3D or node.is_in_group("police"):
			continue
		if global_position.distance_to((node as Node3D).global_position) > 10.0:
			continue
		found.append((node as Node3D).global_position)
		if found.size() >= 6:
			break
	return found


func _update_audio() -> void:
	var kmh := linear_velocity.length() * 3.6
	if engine_audio:
		engine_audio.volume_db = -5.0 if driver != null else -18.0
		engine_audio.pitch_scale = clampf(0.8 + kmh / 85.0, 0.75, 2.2)
	if siren_audio:
		var active := role == "police" and (ai_active or driver != null)
		siren_audio.volume_db = -2.0 if active else -80.0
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
	steering = DriveFeel.steer_radians(steer_input, kmh, handbrake, GameData.num("vehicle.max_steer", 0.52))
	# En Godot el motor positivo empuja hacia +Z. El morro del coche mira a -Z.
	if throttle >= 0.0 and kmh >= top:
		engine_force = 0.0
	else:
		engine_force = -throttle * GameData.num("vehicle.engine_force", 4300.0)
	brake = brake_input * GameData.num("vehicle.brake_force", 16.0)
	if handbrake:
		brake = maxf(brake, GameData.num("vehicle.handbrake_force", 28.0))
	_set_rear_grip(handbrake)
	_set_brake_lights(DriveFeel.brake_lights(brake_input, handbrake))
	_pull_camera(kmh)


func _ram_characters() -> void:
	if _hit_cooldown > 0.0:
		return
	# Un taxi o unos sanitarios que acuden a ayudar no atropellan a nadie.
	if role == "service" and driver == null:
		return
	if linear_velocity.length() < GameData.num("vehicle.hit_ped_speed", 5.5):
		return
	for body in get_colliding_bodies():
		if body == null or not body.is_in_group("character"):
			continue
		if body.has_method("hurt"):
			body.hurt(GameData.num("vehicle.hit_ped_damage", 30.0), global_position, driver != null)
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


func _build_body() -> bool:
	var model_path := "res://assets/models/cars/sedan.glb"
	if role == "police":
		model_path = "res://assets/models/cars/police.glb"
	elif model_id == "taxi":
		model_path = "res://assets/models/cars/taxi.glb"
	elif model_id in ["oficial_regional", "vtc", "sanitarios"]:
		model_path = "res://assets/models/cars/sedan.glb"
	elif int(global_position.x) % 2 == 0:
		model_path = "res://assets/models/cars/taxi.glb"
	if ResourceLoader.exists(model_path):
		var packed := load(model_path) as PackedScene
		if packed:
			var visual := packed.instantiate()
			visual.name = "Body"
			# Kenney: el morro mira a +Z y el coche mide ~2,55 m. El nuestro mira a -Z y ~4,2 m.
			visual.rotation.y = PI
			visual.scale = Vector3.ONE * 1.62
			add_child(visual)
			_paint_model(visual)
			_build_hull()
			return true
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
	_build_hull()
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
	if role == "police":
		var mark := Label3D.new()
		mark.text = "GUARDIA"
		mark.font_size = 48
		mark.pixel_size = 0.006
		mark.position = Vector3(0, 1.15, 1.12)
		mark.modulate = Color(0.1, 0.18, 0.45)
		add_child(mark)
	return false


func _hack_override() -> bool:
	var order := Hilo.order_for(global_position, role)
	if order == "brake":
		engine_force = 0.0
		brake = 22.0
		steering = 0.0
		return true
	if order == "rush":
		_apply_drive(0.2, 1.0, 0.0, false)
		return true
	return false


func _paint_model(visual: Node) -> void:
	var lifted := paint.lerp(Color.WHITE, 0.42)
	for node in visual.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		var mat := StandardMaterial3D.new()
		var existing := mesh_node.get_active_material(0)
		if existing is StandardMaterial3D:
			mat = (existing as StandardMaterial3D).duplicate() as StandardMaterial3D
		if str(mesh_node.name).to_lower().contains("wheel"):
			mat.albedo_color = Color(0.08, 0.08, 0.09)
			mat.metallic = 0.05
			mat.roughness = 0.86
			mat.clearcoat_enabled = false
		else:
			if mat.albedo_texture == null:
				mat.albedo_color = lifted
			else:
				mat.albedo_color = paint.lerp(Color.WHITE, 0.35)
			mat.metallic = 0.62
			mat.roughness = 0.3
			mat.clearcoat_enabled = true
			mat.clearcoat = 1.0
			mat.clearcoat_roughness = 0.12
			mat.rim_enabled = true
			mat.rim = 0.16
		mesh_node.material_override = mat
	_glass_and_plate(visual)


func _glass_and_plate(visual: Node) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.55, 0.7, 0.78, 0.28)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.04
	glass.metallic = 0.05
	glass.clearcoat_enabled = true
	glass.clearcoat = 1.0
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cabin := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.28, 0.46, 1.45)
	cabin.mesh = box
	cabin.position = Vector3(0, 1.02, 0.05)
	cabin.material_override = glass
	visual.add_child(cabin)
	var plate := MeshInstance3D.new()
	var board := BoxMesh.new()
	board.size = Vector3(0.46, 0.12, 0.03)
	plate.mesh = board
	plate.position = Vector3(0, 0.52, -1.22)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.92, 0.9, 0.82)
	white.roughness = 0.45
	plate.material_override = white
	visual.add_child(plate)
	var label := Label3D.new()
	var serial := absi(int(global_position.x * 3.0) + int(global_position.z)) % 9000 + 1000
	label.text = "SOL %d" % serial
	label.font_size = 28
	label.pixel_size = 0.004
	label.position = plate.position + Vector3(0, 0, -0.02)
	label.rotation.y = PI
	label.modulate = Color(0.12, 0.14, 0.18)
	visual.add_child(label)


func _build_hull() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.7, 0.85, 4.3)
	shape.shape = box
	shape.position = Vector3(0, 0.7, 0)
	add_child(shape)


func _build_wheels(show_mesh: bool) -> void:
	_wheel(-0.72, 0.48, -1.38, true, show_mesh)
	_wheel(0.72, 0.48, -1.38, true, show_mesh)
	_wheel(-0.72, 0.48, 1.28, false, show_mesh)
	_wheel(0.72, 0.48, 1.28, false, show_mesh)


func _build_lights() -> void:
	for x in [-0.55, 0.55]:
		var spot := SpotLight3D.new()
		spot.position = Vector3(x, 0.7, -2.05)
		spot.spot_range = 28.0
		spot.spot_angle = 28.0
		spot.light_color = Color(1.0, 0.95, 0.82)
		spot.shadow_enabled = false
		spot.light_energy = 0.0
		spot.visible = false
		spot.set_meta("night_energy", 6.0)
		spot.add_to_group("night_light")
		add_child(spot)
	for x in [-0.62, 0.62]:
		var lamp := MeshInstance3D.new()
		lamp.name = "BrakeLamp"
		var box := BoxMesh.new()
		box.size = Vector3(0.28, 0.1, 0.06)
		lamp.mesh = box
		lamp.position = Vector3(x, 0.72, 2.12)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.35, 0.05, 0.04)
		mat.emission_enabled = true
		mat.emission = Color(0.95, 0.08, 0.05)
		mat.emission_energy_multiplier = 0.0
		lamp.material_override = mat
		lamp.add_to_group("brake_lamp")
		add_child(lamp)


func _build_audio() -> void:
	if Sound.engine_stream():
		engine_audio = Sound.make_loop(Sound.engine_stream(), self, -8.0)
		if engine_audio:
			engine_audio.unit_size = 4.0
	if role == "police" and Sound.siren_stream():
		siren_audio = Sound.make_loop(Sound.siren_stream(), self, -2.0)
		if siren_audio:
			siren_audio.unit_size = 8.0
			siren_audio.max_distance = 80.0


func _wheel(x: float, y: float, z: float, steers: bool, show_mesh: bool) -> void:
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
	wheel.set_meta("base_slip", 2.6)
	if not steers:
		wheel.add_to_group("rear_wheel")
	if not show_mesh:
		add_child(wheel)
		return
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


func _set_rear_grip(handbrake: bool) -> void:
	for node in get_tree().get_nodes_in_group("rear_wheel"):
		if node.get_parent() != self or not node is VehicleWheel3D:
			continue
		var wheel := node as VehicleWheel3D
		var base := float(wheel.get_meta("base_slip", 2.6))
		wheel.wheel_friction_slip = DriveFeel.rear_slip(handbrake, base)


func _set_brake_lights(on: bool) -> void:
	for node in get_children():
		if not node.is_in_group("brake_lamp") or not node is MeshInstance3D:
			continue
		var mat := (node as MeshInstance3D).material_override as StandardMaterial3D
		if mat == null:
			continue
		mat.emission_energy_multiplier = 4.2 if on else 0.0
		mat.albedo_color = Color(0.95, 0.12, 0.08) if on else Color(0.35, 0.05, 0.04)


func _pull_camera(kmh: float) -> void:
	var mount := get_node_or_null("DriveCam") as Node3D
	if mount == null or driver == null:
		return
	var pull := DriveFeel.camera_pull(10.5, kmh)
	mount.position = Vector3(0.0, 3.15 + (pull - 10.5) * 0.12, pull)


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
