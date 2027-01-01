class_name SoleraCar
extends VehicleBody3D

var model_id := "berlina"
var role := "parked"
var driver: Node = null
var pilot: TrafficPilot = null
var _people: Array = []
var _people_wait := 0.0
var _blocked := false
var _queued := 0.0
var ai_active := false
## Segundos que le quedan dando marcha atrás.
var backing := 0.0
## La patrulla está de servicio: suena la sirena aunque esté parada cortando la calle.
var on_call := false
var _u_turn := 0.0
var damage := CarDamage.new()
var _last_velocity := Vector3.ZERO
var _dent_wait := 0.0
var _full_hull := 140.0
## Media anchura y media longitud de la carrocería.
var half_size := Vector2(0.95, 2.25)
## Tope de velocidad del piloto en m/s. Lo baja quien necesita pararse en un sitio.
var cruise := INF
var wrecked := false
var hull := 140.0
var paint := Color(0.45, 0.16, 0.12)
var skin: ShaderMaterial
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
	mass = tune("mass", 1400.0)
	contact_monitor = true
	max_contacts_reported = 8
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.28, 0.05)
	hull = GameData.num("vehicle.vehicle_health", 140.0)
	_full_hull = hull
	can_sleep = role == "parked"
	var used_model := _build_body()
	_build_wheels(not used_model)
	_build_lights()
	_build_audio()
	_build_camera()


## Cifra de manejo. La moto tiene las suyas en "moto" de difficulty.json.
func tune(key: String, fallback: float) -> float:
	return GameData.num("vehicle." + key, fallback)


func can_enter(actor: Node3D) -> bool:
	if driver != null or wrecked:
		return false
	return _flat(global_position).distance_to(_flat(actor.global_position)) <= GameData.num("vehicle.enter_distance", 2.9) or gap_to(actor.global_position) <= GameData.num("vehicle.enter_gap", 1.2)


## Metros hasta la chapa, no hasta el centro: junto al morro también estás al lado.
func gap_to(at: Vector3) -> float:
	var here := to_local(at)
	return Vector2(maxf(0.0, absf(here.x) - half_size.x), maxf(0.0, absf(here.z) - half_size.y)).length()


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
	var door := global_position + global_transform.basis.x * (half_size.x + 0.95) + Vector3(0, 0.2, 0)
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
	brake = tune("brake_force", 16.0)


## Persecución: ruta por las calles, por la derecha.
func follow_route(points: PackedVector3Array) -> void:
	if pilot == null:
		pilot = TrafficPilot.new()
		pilot.offset = -1.6
		pilot.arrive_distance = 6.0
	pilot.set_points(points)
	ai_active = true
	can_sleep = false
	sleeping = false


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
	elif ai_active and backing > 0.0:
		backing -= delta
		_apply_drive(-clampf(pilot.command(global_position, -global_transform.basis.z).steering * 2.0, -1.0, 1.0) if pilot != null else 0.0, -0.55, 0.0, false)
	elif ai_active and pilot != null:
		var forward := -global_transform.basis.z
		var cmd := pilot.command(global_position, forward)
		if role == "police" and not pilot.points.is_empty():
			# El objetivo queda detrás: volante a tope para dar la vuelta dentro de la calle.
			var to := pilot.points[pilot.index] - global_position
			if forward.dot(to) < 0.0 and to.length() < 13.0 and pilot.index + 1 < pilot.points.size():
				# Se ha pasado el punto por poco: al siguiente, sin dar vueltas en redondo.
				pilot.index += 1
			elif forward.dot(to) < 0.0:
				cmd["steering"] = 1.0 if forward.cross(to).y > 0.0 else -1.0
				# Y si no cabe, maniobra: un poco adelante, un poco atrás.
				_u_turn += delta
				if _u_turn > 1.5 and linear_velocity.length() < 6.0:
					_u_turn = 0.0
					backing = 1.3
			else:
				_u_turn = 0.0
		_people_wait -= delta
		if _people_wait <= 0.0:
			_people_wait = 0.2
			_people = _people_near()
		var phase := TrafficRules.phase(float(Time.get_ticks_msec()) / 1000.0)
		var signals: Array = GameData.city.get("signals", [])
		# Con la sirena puesta no se para en rojo, pero sí por la gente.
		if role != "police" and TrafficRules.holds_for_light(global_position, forward, phase, signals) or TrafficRules.person_ahead(global_position, forward, _people):
			cmd["throttle"] = 0.0
			cmd["brake"] = 1.0
		var speed := linear_velocity.length()
		var limit := cruise
		if role == "traffic":
			var rules: Dictionary = GameData.street_life.get("traffic", {})
			limit = minf(cruise, pilot.pace(global_position, forward, float(rules.cruise), float(rules.corner), float(rules.corner_distance)))
		elif role == "police":
			limit = minf(cruise, pilot.chase_pace(global_position, forward, GameData.num("pursuit.cruise", 23.0), GameData.num("pursuit.corner", 8.5), GameData.num("pursuit.slow_down", 5.0)))
		if role in ["traffic", "service"] and _queue(forward, speed, delta):
			cmd["throttle"] = 0.0
			cmd["brake"] = 1.0
		if speed > limit:
			cmd["throttle"] = 0.0
			cmd["brake"] = maxf(float(cmd.brake), clampf((speed - limit) * 0.5, 0.0, 2.2 if role == "police" else 1.0))
		_apply_drive(float(cmd.steering), float(cmd.throttle), float(cmd.brake), false)
	else:
		engine_force = 0.0
		if linear_velocity.length() < 0.4:
			brake = 2.0
	_ram_characters()
	_update_audio()


## Verdadero si hay un vehículo justo delante. Tras un rato esperando insiste, para que no se forme un tapón eterno.
func _queue(forward: Vector3, speed: float, delta: float) -> bool:
	var rules: Dictionary = GameData.street_life.get("traffic", {})
	if _people_wait >= 0.2:
		_blocked = false
		var reach := float(rules.gap) + 1.0 + speed * float(rules.gap_seconds)
		for group: String in ["vehicle", "transit"]:
			for node in get_tree().get_nodes_in_group(group):
				if node == self:
					continue
				var to := (node as Node3D).global_position - global_position
				var ahead := to.dot(forward)
				# El autobús mide más del doble: su cola queda más cerca que su centro.
				var length := 4.0 if group == "transit" else 0.0
				if ahead > 1.5 and ahead < reach + length and absf(to.y) < 3.0 and absf(forward.x * to.z - forward.z * to.x) < float(rules.aside):
					_blocked = true
	if not _blocked:
		_queued = maxf(0.0, _queued - delta)
		return false
	_queued += delta
	if _queued > float(rules.patience) + float(rules.insist):
		_queued = 0.0
	return _queued < float(rules.patience)


func _people_near() -> Array:
	var found: Array = []
	for node in get_tree().get_nodes_in_group("npc"):
		if not node is Node3D or node.is_in_group("police"):
			continue
		if global_position.distance_to((node as Node3D).global_position) > 14.0:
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
		var active := role == "police" and (ai_active or on_call or driver != null)
		siren_audio.volume_db = -2.0 if active else -80.0
	var speed := linear_velocity.length()
	if driver != null and _prev_speed - speed > GameData.num("vehicle.crash_speed_threshold", 9.0):
		var impact := _prev_speed - speed
		_crash(impact)
	_prev_speed = speed


func _crash(impact: float) -> void:
	if driver.has_method("apply_damage"):
		driver.apply_damage((impact - GameData.num("vehicle.crash_speed_threshold", 9.0)) * GameData.num("vehicle.crash_damage_factor", 5.0))


## Cada tirón brusco con algo tocando la carrocería deja marca donde ha pegado.
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var lost := (state.linear_velocity - _last_velocity).length()
	_last_velocity = state.linear_velocity
	_dent_wait -= state.step
	if lost < GameData.num("damage.min_hit", 1.8) or _dent_wait > 0.0 or wrecked:
		return
	var at := Vector3.ZERO
	var count := 0
	var by_player := false
	for i in state.get_contact_count():
		var place := state.transform.affine_inverse() * state.get_contact_local_position(i)
		# Los bajos rozando un bordillo no cuentan.
		if place.y > 0.34 and not _is_person(state.get_contact_collider_object(i)):
			at += place
			var other := state.get_contact_collider_object(i) as SoleraCar
			by_player = by_player or other != null and other.driver != null
			count += 1
	if count == 0:
		return
	_dent_wait = 0.25
	take_hit.call_deferred(at / count, lost, by_player)


func _is_person(what: Object) -> bool:
	return what is Node and (what as Node).is_in_group("character")


## `at` en ejes del vehículo; `force` en m/s perdidos de golpe.
func take_hit(at: Vector3, force: float, by_player: bool = false) -> void:
	damage.hit(at, force, half_size, skin)
	for i in CarDamage.MAX_DENTS:
		# Con un buen golpe se cae la matrícula de ese lado.
		if damage.dents[i].w > 0.16 and damage.pushes[i].z != 0.0 and has_node("Body"):
			for plate in $Body.get_children():
				if plate.is_in_group("plate") and bool(plate.get_meta("front")) == (damage.pushes[i].z > 0.0):
					plate.hide()
	# Una patrulla aguanta sus propios roces: lo que la tumba es chocar contigo.
	var share := 0.3 if role == "police" and driver == null and not by_player else 1.0
	hull -= (force - 1.0) * GameData.num("damage.per_speed", 3.4) * share
	if driver == null and role != "police":
		# El tráfico sale abollado, pero no se queda muerto en medio de la calle.
		hull = maxf(hull, _full_hull * 0.3)
	_shed_smoke()
	Sound.play_crash(global_position, clampf(force / 12.0, 0.15, 1.0))
	if hull <= 0.0 and not wrecked:
		_wreck()


func _shed_smoke() -> void:
	damage.smoke(self, hull / _full_hull, Vector3(0, 0.95, -half_size.y * 0.72))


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
	var top := tune("top_speed_kmh", 104.0)
	steering = _steer(steer_input, kmh, handbrake)
	# En Godot el motor positivo empuja hacia +Z. El morro del coche mira a -Z.
	if throttle >= 0.0 and kmh >= top:
		engine_force = 0.0
	else:
		# Un motor tocado empuja menos.
		engine_force = -throttle * tune("engine_force", 4300.0) * lerpf(0.55, 1.0, clampf(hull / _full_hull * 1.6, 0.0, 1.0))
	brake = brake_input * tune("brake_force", 16.0)
	if handbrake:
		brake = maxf(brake, tune("handbrake_force", 28.0))
	_set_grip(handbrake)
	_set_brake_lights(DriveFeel.brake_lights(brake_input, handbrake))
	_pull_camera(kmh)


func _steer(input: float, kmh: float, handbrake: bool) -> float:
	return DriveFeel.steer_radians(input, kmh, handbrake, tune("max_steer", 0.52))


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
	if skin != null:
		skin.set_shader_parameter("paint", Color(0.05, 0.05, 0.05))
		skin.set_shader_parameter("livery", 0)
		skin.set_shader_parameter("dust", 1.0)
	elif has_node("Body"):
		$Body.material_override = MaterialLibrary.new().car_paint(Color(0.08, 0.08, 0.08))
	if driver != null and driver.has_method("force_exit"):
		driver.force_exit()


func _build_body() -> bool:
	var seed := int(position.x * 7.0) + int(position.z * 13.0)
	var visual := VehicleModel.body(VehicleModel.spec(model_id, role, seed), paint)
	if visual != null:
		visual.position.y = 0.03
		add_child(visual)
		skin = visual.get_meta("skin")
		_plates(visual, seed)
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


## Matrícula inventada, delante y detrás.
func _plates(visual: Node3D, seed: int) -> void:
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.92, 0.91, 0.86)
	white.roughness = 0.45
	var bounds := AABB()
	for node in visual.find_children("*", "MeshInstance3D", true, false):
		bounds = bounds.merge((node as MeshInstance3D).get_aabb())
	for front: bool in [true, false]:
		var plate := MeshInstance3D.new()
		var board := BoxMesh.new()
		board.size = Vector3(0.5, 0.11, 0.02)
		plate.mesh = board
		plate.visibility_range_end = 60.0
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plate.material_override = white
		plate.position = Vector3(0, 0.5 if front else 0.72, bounds.position.z + 0.0 if front else bounds.end.z + 0.0)
		plate.rotation.y = PI if front else 0.0
		var label := Label3D.new()
		label.text = "%04d SOL" % (absi(seed * 37) % 10000)
		label.font_size = 32
		label.outline_size = 0
		label.pixel_size = 0.0026
		label.position.z = 0.012
		label.modulate = Color(0.08, 0.09, 0.12)
		label.visibility_range_end = 25.0
		plate.add_child(label)
		visual.add_child(plate)
		plate.set_meta("front", front)
		plate.add_to_group("plate")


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
		spot.light_specular = 0.25 # Con el suelo mojado quemaba la imagen.
		spot.visible = false
		spot.set_meta("night_energy", 6.0)
		spot.add_to_group("night_light")
		add_child(spot)
	if skin != null:
		return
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
		var body_id := str($Body.get_meta("body_id", "")) if has_node("Body") else ""
		var detailed := not VehicleModel.facts(body_id).is_empty()
		var tire := VehicleModel.wheel(x > 0.0, false, body_id)
		if tire != null:
			tire.position.x = 0.0 if detailed else 0.05 * signf(x)
			tire.scale = Vector3.ONE * 0.94 # Radio real con la suspensión cargada.
			wheel.add_child(tire)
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


## El freno de mano suelta solo las ruedas de atrás; el suelo mojado, las cuatro.
func _set_grip(handbrake: bool) -> void:
	for node in get_children():
		if not node is VehicleWheel3D:
			continue
		var wheel := node as VehicleWheel3D
		var base := float(wheel.get_meta("base_slip", 2.6)) * Weather.grip()
		wheel.wheel_friction_slip = DriveFeel.rear_slip(handbrake and wheel.is_in_group("rear_wheel"), base)


func _set_brake_lights(on: bool) -> void:
	if skin != null:
		skin.set_shader_parameter("brake", 1.0 if on else 0.0)
		skin.set_shader_parameter("headlight", DayCycle.night_amount(GameClock.hour) if ai_active or driver != null else 0.0)
		return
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
