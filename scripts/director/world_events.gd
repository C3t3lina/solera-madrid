extends Node3D
## Efectos en la ciudad que pide el Director. No decide nada: ejecuta y dice si ha podido.

const NOISE_RATE := 22050

var rain_left := 0.0
var arrived := 0
## Lo que has pedido y conviene encontrar en el mapa: {body, until}.
var pins: Array[Dictionary] = []
var _rain: GPUParticles3D
var _rain_sound: AudioStreamPlayer
## Hay techo encima de la cámara: piso, andén o túnel.
var _covered := false
var _look_up := 0.0
var _drops: StandardMaterial3D
var _thunder: AudioStreamPlayer
var _bolt_wait := 0.0
var _bolt := 0.0
var _flicker := 0.0
var _shadow: Decal
var _shadow_age := 0.0
var _shadow_from := Vector3.ZERO
var _shadow_step := Vector3.ZERO
var _meteor: Node3D
var _mark: MeshInstance3D
var _meteor_left := 0.0
var _meteor_side := Vector3.ZERO


func _ready() -> void:
	add_to_group("world_events")
	# Después de DayNight, que recalcula la luz en cada fotograma.
	process_priority = 20
	EventBus.game_loaded.connect(clear)


func pin(body: Node3D, seconds: float) -> void:
	pins = pins.filter(func(one: Dictionary) -> bool: return is_instance_valid(one.body) and one.body != body and Time.get_ticks_msec() < int(one.until))
	pins.append({"body": body, "until": Time.get_ticks_msec() + int(seconds * 1000.0)})


## Dónde están ahora las cosas pedidas que siguen vigentes.
func pin_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for one in pins:
		if is_instance_valid(one.body) and Time.get_ticks_msec() < int(one.until):
			out.append((one.body as Node3D).global_position)
	return out


func run(id: String, params: Dictionary) -> bool:
	var player := _player()
	if player == null:
		return false
	match id:
		"tormenta":
			rain_left = 0.0 if str(params.get("value", "")) == "stop" else float(params.get("seconds", 60.0))
			if rain_left <= 0.0:
				Weather.clear_up()
			return true
		"sol":
			rain_left = 0.0
			Weather.clear_up()
			if GameClock.hour < 10.5 or GameClock.hour > 16.5:
				GameClock.set_hour(12.0)
			return true
		"fiesta", "rina", "pareja", "gente", "vecino", "sorpresa":
			var town := get_tree().get_first_node_in_group("neighbors") as Neighbors
			return town != null and town.asked(id, str(params.get("value", "")))
		"robo":
			var crimes := get_tree().get_first_node_in_group("crimes") as Crimes
			return crimes != null and crimes.town().map.ready and crimes._quiet() and not crimes.busy() and crimes.ready_to_steal() and crimes.start_theft()
		"guardia":
			var threat := get_tree().get_first_node_in_group("threat") as Threat
			return threat != null and threat.come_here(player.global_position)
		"campanadas":
			var clock := get_tree().get_first_node_in_group("chimes") as Chimes
			if clock == null or clock.busy():
				return false
			GameClock.set_hour(0.0)
			clock.begin()
			var town := get_tree().get_first_node_in_group("neighbors") as Neighbors
			if town != null:
				town.asked("fiesta")
			return true
		"moto":
			return _park_car(player, true)
		"coche":
			return _park_car(player)
		"dinero":
			Economy.credit(60, "hilo")
			return true
		"comida":
			Needs.hunger = 100.0
			return true
		"salud":
			player.set("health", player.get("max_health"))
			player.set("stamina", player.get("max_stamina"))
			Needs.energy = 100.0
			return true
		"veloz":
			player.set("boost", 60.0)
			return true
		"servicios":
			return _services(player.global_position)
		"animales":
			return _gather(str(params.get("value", "")), player)
		"vacio":
			return _scatter(player.global_position)
		"simulacro":
			_services(player.global_position)
			return _scatter(player.global_position)
		"estampida":
			get_tree().call_group("animal", "startle", player.global_position)
			return true
		"luces":
			_flicker = _num("lights_flicker_seconds")
			return true
		"sombra":
			_fly_over(player)
			return true
		"meteorito":
			return _drop_meteor(player)
		"ataque_animal":
			return _animal_attack(player)
	return false


## Al cargar partida el tiempo vuelve a estar despejado.
func clear() -> void:
	rain_left = 0.0
	Weather.clear()
	_flicker = 0.0
	_end_shadow()
	_end_meteor()


func _process(delta: float) -> void:
	_weather(delta)
	_lights(delta)
	_move_shadow(delta)
	_move_meteor(delta)


## Deja un coche libre junto al bordillo más cercano.
func _park_car(player: Node3D, bike: bool = false) -> bool:
	var plan := TaxiRide.plan(player.global_position, GameData.city, 20.0, 70.0, true)
	if plan.is_empty():
		return false
	for shift: float in [0.0, 7.0, -7.0, 14.0, -14.0]:
		var at: Vector3 = plan.base + plan.heading * (float(plan.here) + shift) + plan.kerb * float(plan.side)
		if get_tree().get_nodes_in_group("vehicle").any(func(node: Node) -> bool: return not (node is SoleraMoto and node.on_pavement()) and (node as Node3D).global_position.distance_to(at) < 6.0):
			continue
		var car := (load("res://scenes/vehicles/%s.tscn" % ("moto" if bike else "car")) as PackedScene).instantiate() as SoleraCar
		car.model_id = "berlina"
		car.role = "gift"
		car.paint = Color.from_hsv(randf(), 0.5, 0.6)
		car.position = at + Vector3.UP * 0.5
		car.rotation.y = atan2(-plan.heading.x, -plan.heading.z)
		get_parent().add_child(car)
		pin(car, 180.0)
		return true
	return false


# --- Gente, servicios y animales ---------------------------------------------

func _services(at: Vector3) -> bool:
	var response := get_tree().get_first_node_in_group("response")
	if response == null or response.call("_spawn_road_point", at) == Vector3.INF:
		return false
	response.call("dispatch", at, response.call("is_night", GameClock.hour))
	return true


func _scatter(at: Vector3) -> bool:
	for node in get_tree().get_nodes_in_group("npc"):
		if node.get("brain") is PedestrianBrain and (node as Node3D).global_position.distance_to(at) <= _num("scatter_radius_m"):
			(node.get("brain") as PedestrianBrain).flee_from(at, _num("scatter_seconds"))
	return true


## Trae animales nuevos delante del jugador. Si ya hay demasiados, se van los más antiguos.
func _gather(species: String, player: Node3D) -> bool:
	arrived = 0
	if not Animal.can_spawn(species):
		return false
	var wanted := int((GameData.dig(GameData.director, "effects.gather_count") as Dictionary).get(species, 4))
	var guests := get_tree().get_nodes_in_group("animal_guest")
	for i in maxi(0, guests.size() + wanted - int(_num("gather_extra_max"))):
		if i < guests.size():
			guests[i].queue_free()
	for _i in wanted:
		var spot := _free_spot(player, _num("gather_ring_m"), 0.9)
		if spot == Vector3.INF:
			continue
		var animal := Animal.new()
		animal.species = species
		animal.position = spot
		animal.rotation.y = randf() * TAU
		get_parent().add_child(animal)
		animal.visit(spot)
		arrived += 1
	return arrived > 0


func _animal_attack(player: Node3D) -> bool:
	var sent := 0
	for node in get_tree().get_nodes_in_group("animal"):
		var animal := node as Animal
		var spot := Vector3.INF
		if animal.global_position.distance_to(player.global_position) > _num("mob_far_m"):
			spot = _free_spot(player, _num("mob_ring_m"))
			if spot == Vector3.INF:
				continue
		animal.mob(spot)
		sent += 1
	return sent > 0


## Suelo libre alrededor del jugador y a la vista: nadie aparece dentro de un edificio.
func _free_spot(player: Node3D, ring: float, spread: float = PI) -> Vector3:
	var space := get_world_3d().direct_space_state
	var eye := player.global_position + Vector3.UP * 1.2
	for _try in 12:
		# Con un abanico estrecho, aparecen donde mira el jugador y se ven llegar.
		var angle := float(player.get("yaw")) + randf_range(-spread, spread)
		var there := eye + Vector3(-sin(angle), 0, -cos(angle)) * ring * randf_range(0.65, 1.3)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, there, Layers.WORLD)).is_empty():
			continue
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(there, there + Vector3.DOWN * 3.0, Layers.WORLD | Layers.WALKWAY))
		if not ground.is_empty():
			return (ground.position as Vector3) + Vector3.UP * 0.05
	return Vector3.INF


# --- Lluvia ------------------------------------------------------------------

func _weather(delta: float) -> void:
	rain_left = maxf(0.0, rain_left - delta)
	_bolt = maxf(0.0, _bolt - delta * 3.5)
	var storm := minf(rain_left / 4.0, 1.0)
	Weather.tick(delta, storm)
	var level := maxf(storm, Weather.rain)
	var raining := level > 0.02
	if raining and _rain == null:
		_build_rain()
	if _rain == null:
		return
	_rain.emitting = raining
	if _rain_sound.playing != raining:
		_rain_sound.playing = raining
	if not raining:
		return
	var view := get_viewport().get_camera_3d()
	if view != null:
		_rain.global_position = view.global_position + Vector3.UP * 7.0
		_check_roof(view, delta)
	_rain.visible = not _covered
	# Las gotas no tienen luz propia: de noche apenas se ven.
	_drops.albedo_color.a = lerpf(0.4, 0.16, DayCycle.night_amount(GameClock.hour))
	_rain.amount_ratio = lerpf(0.3, 1.0, level)
	_rain_sound.volume_db = lerpf(-30.0, -20.0, level) - (12.0 if _covered else 0.0)
	# Un chubasco corriente no trae rayos: son cosa de la tormenta pedida.
	_bolt_wait -= delta
	if _bolt_wait <= 0.0 and storm > 0.0:
		var span: Array = GameData.dig(GameData.director, "effects.lightning_seconds")
		_bolt_wait = randf_range(float(span[0]), float(span[1]))
		_bolt = 1.0
		_thunder.play()
	# La entrada y la salida son graduales: nada de encender y apagar el cielo.
	var dim := lerpf(1.0, _num("rain_dim"), level)
	var sun := get_tree().get_first_node_in_group("sun") as DirectionalLight3D
	if sun != null:
		sun.light_energy = sun.light_energy * dim + _bolt * 1.6
	var world := get_tree().get_first_node_in_group("world_environment") as WorldEnvironment
	if world != null:
		# De noche las nubes devuelven la luz de la ciudad: el cielo aclara en vez de apagarse.
		var sky := lerpf(1.0, lerpf(_num("rain_sky_day"), _num("rain_sky_night"), DayCycle.night_amount(GameClock.hour)), level)
		world.environment.background_energy_multiplier = world.environment.background_energy_multiplier * sky + _bolt * 0.8


## Bajo techo no caen gotas y la lluvia suena apagada.
func _check_roof(view: Camera3D, delta: float) -> void:
	_look_up -= delta
	if _look_up > 0.0:
		return
	_look_up = 0.25
	var eye := view.global_position
	_covered = not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + Vector3.UP * 60.0, Layers.WORLD)).is_empty()


func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.amount = int(_num("rain_drops"))
	_rain.lifetime = 0.9
	_rain.preprocess = 0.9
	_rain.local_coords = false
	_rain.visibility_aabb = AABB(Vector3(-16, -18, -16), Vector3(32, 26, 32))
	var fall := ParticleProcessMaterial.new()
	fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fall.emission_box_extents = Vector3(11, 1, 11)
	fall.direction = Vector3(0.06, -1, 0.03)
	fall.spread = 1.5
	fall.initial_velocity_min = 15.0
	fall.initial_velocity_max = 19.0
	fall.gravity = Vector3.ZERO
	_rain.process_material = fall
	var drop := QuadMesh.new()
	drop.size = Vector2(0.011, 0.6)
	var water := StandardMaterial3D.new()
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.72, 0.8, 0.9, 0.4)
	_drops = water
	water.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	# Las gotas pegadas a la cámara se desvanecen: si no, parecen barrotes.
	water.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	water.distance_fade_min_distance = 1.5
	water.distance_fade_max_distance = 7.0
	drop.material = water
	_rain.draw_pass_1 = drop
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rain)
	_rain_sound = _speaker(_noise(1.6, 0.55, true), -20.0)
	_thunder = _speaker(_noise(2.8, 0.03, false), -4.0)


func _speaker(stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var node := AudioStreamPlayer.new()
	node.stream = stream
	node.volume_db = volume
	add_child(node)
	return node


## Ruido filtrado propio: lluvia (claro y en bucle) o trueno (grave y con caída).
func _noise(seconds: float, brightness: float, loop: bool) -> AudioStreamWAV:
	var count := int(seconds * NOISE_RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var level := 0.0
	var gain := 1.0 / sqrt(brightness)
	for i in count:
		level = lerpf(level, randf_range(-1.0, 1.0), brightness)
		var life := float(i) / count
		var shape := 1.0 if loop else minf(life / 0.04, 1.0) * pow(1.0 - life, 1.8)
		bytes.encode_s16(i * 2, int(clampf(level * gain * shape * 0.6, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = NOISE_RATE
	stream.data = bytes
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
	return stream


# --- Farolas -----------------------------------------------------------------

func _lights(delta: float) -> void:
	if _flicker <= 0.0:
		return
	_flicker -= delta
	var on := 1.0 if sin(_flicker * 23.0) + sin(_flicker * 9.0) > 0.0 else 0.05
	for node in get_tree().get_nodes_in_group("night_light"):
		if node is Light3D:
			(node as Light3D).visible = on > 0.5
			(node as Light3D).light_energy = float(node.get_meta("night_energy", 1.2)) * on
	var bulb := get_tree().get_first_node_in_group("lamp_bulb") as MeshInstance3D
	if bulb != null and bulb.material_override is StandardMaterial3D:
		(bulb.material_override as StandardMaterial3D).emission_energy_multiplier = VisualStyle.num("light.bulb_emission", 3.4) * on


# --- Sombra ------------------------------------------------------------------

## Se ve la sombra, no la criatura: el juego nunca enseña lo que no existe.
func _fly_over(player: Node3D) -> void:
	_end_shadow()
	_shadow = Decal.new()
	var span := _num("shadow_span_m")
	_shadow.size = Vector3(span, 40.0, span)
	_shadow.texture_albedo = _silhouette()
	_shadow.albedo_mix = 0.86
	_shadow.upper_fade = 0.001
	_shadow.lower_fade = 0.001
	add_child(_shadow)
	var angle := randf() * TAU
	var path := Vector3(cos(angle), 0, sin(angle)) * _num("shadow_path_m")
	_shadow_from = player.global_position - path * 0.5
	_shadow_step = path
	_shadow.rotation.y = atan2(-path.x, -path.z)
	_shadow_age = 0.0
	Sound.play_roar(player.global_position + Vector3.UP * 12.0, _num("roar_pitch"))
	_move_shadow(0.0)
	get_tree().call_group("animal", "startle", player.global_position)


func _move_shadow(delta: float) -> void:
	if _shadow == null:
		return
	_shadow_age += delta
	var life := _shadow_age / _num("shadow_seconds")
	if life >= 1.0:
		_end_shadow()
		return
	_shadow.global_position = _shadow_from + _shadow_step * life
	# El aleteo: las alas se recogen y se abren.
	_shadow.size.x = _num("shadow_span_m") * (0.86 + 0.14 * sin(_shadow_age * 5.0))


func _end_shadow() -> void:
	if _shadow != null:
		_shadow.queue_free()
	_shadow = null


## Silueta propia dibujada por código: cuerpo, cola y dos alas dentadas.
static func _silhouette() -> ImageTexture:
	const SIDE := 128
	var image := Image.create(SIDE, SIDE, true, Image.FORMAT_RGBA8)
	for y in SIDE:
		for x in SIDE:
			var u := absf((x + 0.5) / SIDE * 2.0 - 1.0)
			var v := (y + 0.5) / SIDE * 2.0 - 1.0
			var front := -0.3 + 0.55 * u * u - 0.25 * sin(u * PI)
			var back := 0.12 + 0.16 * absf(sin(u * PI * 2.5)) - 0.1 * u
			var wing := minf(minf(v - front, back - v), 0.97 - u)
			var torso := (0.1 * sqrt(maxf(0.0, 1.0 - v * v * 1.3)) if v < 0.0 else 0.1 * (1.0 - v)) - u
			var alpha := clampf(maxf(wing, torso) / 0.05, 0.0, 1.0)
			image.set_pixel(x, y, Color(0.01, 0.01, 0.02, alpha))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


# --- Meteorito ---------------------------------------------------------------

func _drop_meteor(player: Node3D) -> bool:
	if _meteor != null:
		return false
	_meteor_left = _num("meteor_warning_seconds")
	_mark = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.outer_radius = _num("meteor_radius_m")
	ring.inner_radius = ring.outer_radius - 0.25
	_mark.mesh = ring
	_mark.scale.y = 0.15
	_mark.material_override = _glow(Color(1.0, 0.28, 0.1), 2.5)
	add_child(_mark)
	_mark.global_position = player.global_position
	_meteor = Node3D.new()
	var rock := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.9
	ball.height = 1.8
	ball.radial_segments = 9
	ball.rings = 5
	rock.mesh = ball
	rock.material_override = _glow(Color(1.0, 0.45, 0.14), 4.0)
	_meteor.add_child(rock)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.25)
	light.light_energy = 6.0
	light.omni_range = 18.0
	_meteor.add_child(light)
	add_child(_meteor)
	# Llega de frente, por donde mira la cámara, para que se vea venir.
	var view := get_viewport().get_camera_3d()
	var ahead := -view.global_basis.z if view != null else Vector3.FORWARD
	_meteor_side = Vector3(ahead.x, 0, ahead.z).normalized() * 1.7
	_move_meteor(0.0)
	return true


func _move_meteor(delta: float) -> void:
	if _meteor == null:
		return
	_meteor_left -= delta
	var player := _player()
	# Persigue hasta el último instante y entonces se fija: siempre se puede esquivar.
	if player != null and _meteor_left > _num("meteor_lock_seconds"):
		_mark.global_position = player.global_position + Vector3.UP * 0.06
	var height := maxf(0.0, _meteor_left) * 16.0
	_meteor.global_position = _mark.global_position + (Vector3.UP + _meteor_side) * height
	if _meteor_left > 0.0:
		return
	var at := _mark.global_position
	_end_meteor()
	Sound.play_gun(at)
	_dust(at)
	# Solo puede alcanzar al jugador, y con aviso. Nadie más sale herido.
	if player != null and player.global_position.distance_to(at) <= _num("meteor_radius_m"):
		player.call("apply_damage", _num("meteor_damage"))
	get_tree().call_group("animal", "startle", at)
	_scatter(at)


func _end_meteor() -> void:
	if _meteor != null:
		_meteor.queue_free()
		_mark.queue_free()
	_meteor = null
	_mark = null


func _dust(at: Vector3) -> void:
	var cloud := GPUParticles3D.new()
	cloud.one_shot = true
	cloud.explosiveness = 0.95
	cloud.amount = 60
	cloud.lifetime = 1.8
	var burst := ParticleProcessMaterial.new()
	burst.direction = Vector3.UP
	burst.spread = 75.0
	burst.initial_velocity_min = 3.0
	burst.initial_velocity_max = 9.0
	burst.scale_min = 0.5
	burst.scale_max = 1.4
	cloud.process_material = burst
	var bit := SphereMesh.new()
	bit.radius = 0.12
	bit.height = 0.24
	bit.radial_segments = 6
	bit.rings = 3
	var dirt := StandardMaterial3D.new()
	dirt.albedo_color = Color(0.3, 0.24, 0.2)
	bit.material = dirt
	cloud.draw_pass_1 = bit
	add_child(cloud)
	cloud.global_position = at
	cloud.finished.connect(cloud.queue_free)
	cloud.emitting = true


func _glow(tint: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = energy
	return material


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _num(key: String) -> float:
	return float(GameData.dig(GameData.director, "effects." + key))
