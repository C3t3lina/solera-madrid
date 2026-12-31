class_name SoleraMoto
extends SoleraCar
## Moto. Por dentro lleva cuatro ruedas muy juntas que no se ven; por fuera, dos, y se tumba en las curvas.

const BASE := 1.4 # Distancia entre ejes.
const RADIUS := 0.31

var visual: MotoModel
var rider: Node3D
var _lean := 0.0
var _turn := 0.0
var _kerb := 0.0
var _probe := 0.0


func _ready() -> void:
	model_id = "moto"
	half_size = Vector2(0.4, 1.05)
	super()
	center_of_mass = Vector3(0, 0.22, 0.02)


func tune(key: String, fallback: float) -> float:
	return GameData.num("moto." + key, super(key, fallback))


## Aparcada en la acera: no quita el sitio a un taxi ni a un coche.
func on_pavement() -> bool:
	return driver == null and not ai_active and not CityLayout.on_carriageway(GameData.city, global_position)


## Alguien del barrio al manillar, para el tráfico.
func seat_someone(seed: int) -> void:
	var palettes: Array = GameData.crowd.get("palettes", [])
	if palettes.is_empty():
		return
	_mount(Humanoid.build(CharacterModels.dress(palettes[seed % palettes.size()], "civilian"), 1.74))


func enter(actor: Node) -> bool:
	if not super(actor):
		return false
	if actor.has_method("build_double"):
		_mount(actor.call("build_double"))
	return true


func leave() -> Vector3:
	if rider != null:
		rider.queue_free()
		rider = null
	return super()


func _mount(body: Node3D) -> void:
	if rider != null:
		rider.queue_free()
	rider = body
	visual.lean.add_child(rider)
	rider.rotation.y = PI # La gente mira a +Z y la moto a -Z.
	rider.position = Vector3(0, 0.1, 0.25)
	if rider is NpcRealistic:
		RidePose.attach(rider, visual)


func _physics_process(delta: float) -> void:
	super(delta)
	_balance()
	_show_motion(delta)


## Se mantiene en pie sola: corrige el vuelco, pero deja libres el cabeceo y el giro.
func _balance() -> void:
	if sleeping:
		return
	var axis := global_basis.z
	var roll := asin(clampf(global_basis.x.y, -1.0, 1.0))
	apply_torque(axis * (-roll * mass * 5.5 - angular_velocity.dot(axis) * mass * 0.9))


func _show_motion(delta: float) -> void:
	var speed := linear_velocity.dot(-global_basis.z)
	var goal := DriveFeel.bike_lean(speed, angular_velocity.y)
	if absf(speed) < 1.0:
		# Parada: pata de cabra, o recta con el pie en el suelo.
		goal = 0.0 if rider != null else 0.15
	_lean = lerpf(_lean, goal, 1.0 - exp(-delta * 7.0))
	_turn = lerpf(_turn, steering, 1.0 - exp(-delta * 12.0))
	# Los vehículos no pisan la acera por física: aquí se levanta la malla para que no se hunda.
	_probe -= delta
	if _probe <= 0.0:
		_probe = 0.1
		var from := global_position + Vector3.UP * 0.9
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.1, Layers.WALKWAY))
		_kerb = 0.0 if hit.is_empty() else clampf(hit.position.y - global_position.y - 0.05, 0.0, 0.35)
	visual.position.y = move_toward(visual.position.y, 0.05 + _kerb, delta * 1.6)
	visual.move(speed / RADIUS * delta, _turn, _lean, rider == null and absf(speed) < 1.0)


func _steer(input: float, kmh: float, _handbrake: bool) -> float:
	return DriveFeel.bike_steer(input, kmh / 3.6, BASE, tune("max_steer", 0.6), tune("side_hold", 8.5) * Weather.grip())


## Un choque fuerte te tira de la moto.
func _crash(impact: float) -> void:
	super(impact)
	if driver != null and driver.has_method("force_exit"):
		driver.force_exit()


func _shed_smoke() -> void:
	damage.smoke(self, hull / _full_hull, Vector3(0, 0.6, -0.1))


func _wreck() -> void:
	super()
	visual.burn()


func _build_body() -> bool:
	visual = MotoModel.new()
	visual.name = "Body"
	visual.build(paint, absi(int(position.x * 7.0) + int(position.z * 13.0)))
	visual.position.y = 0.05 # Lo que cede la suspensión con el peso.
	add_child(visual)
	_build_hull()
	return true


func _build_hull() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.52, 0.62, 1.95)
	shape.shape = box
	shape.position = Vector3(0, 0.68, 0)
	add_child(shape)


func _build_wheels(_show_mesh: bool) -> void:
	for x: float in [-0.2, 0.2]:
		for z: float in [-BASE * 0.5, BASE * 0.5]:
			var wheel := VehicleWheel3D.new()
			wheel.position = Vector3(x, 0.44, z)
			wheel.use_as_steering = z < 0.0
			wheel.use_as_traction = z > 0.0
			wheel.wheel_radius = RADIUS
			wheel.wheel_rest_length = 0.16
			wheel.suspension_travel = 0.12
			wheel.suspension_stiffness = 52.0
			wheel.suspension_max_force = 6000.0
			wheel.damping_compression = 0.9
			wheel.damping_relaxation = 1.3
			wheel.wheel_roll_influence = 0.05
			wheel.wheel_friction_slip = 2.6
			wheel.set_meta("base_slip", 2.6)
			if z > 0.0:
				wheel.add_to_group("rear_wheel")
			add_child(wheel)


func _build_lights() -> void:
	var spot := SpotLight3D.new()
	spot.position = Vector3(0, 0.86, -0.75)
	spot.spot_range = 30.0
	spot.spot_angle = 30.0
	spot.light_color = Color(1.0, 0.95, 0.84)
	spot.light_energy = 0.0
	spot.light_specular = 0.25
	spot.visible = false
	spot.shadow_enabled = false
	spot.set_meta("night_energy", 7.0)
	spot.add_to_group("night_light")
	add_child(spot)


func _set_brake_lights(on: bool) -> void:
	visual.shine(on, driver != null or ai_active)


func _update_audio() -> void:
	super()
	if engine_audio and driver != null:
		# Motor pequeño: más agudo que el de un coche.
		engine_audio.pitch_scale = clampf(1.15 + linear_velocity.length() * 3.6 / 62.0, 1.1, 3.0)


func _pull_camera(kmh: float) -> void:
	var mount := get_node_or_null("DriveCam") as Node3D
	if mount == null or driver == null:
		return
	mount.position = Vector3(0.0, 2.35, DriveFeel.camera_pull(5.6, kmh))
	mount.rotation.z = _lean * 0.22


func _build_camera() -> void:
	super()
	$DriveCam.position = Vector3(0, 2.35, 5.6)
