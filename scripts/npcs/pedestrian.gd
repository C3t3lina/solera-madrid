extends CharacterBody3D

var route_id := ""
var schedule_id := "peaton_centro"
var palette: Dictionary = {}
var brain := PedestrianBrain.new()
var health := 36.0
var places: Dictionary = {}
var _shock_left := 0.0
var _shock_at := Vector3.ZERO
var _absent_left := 0.0
var _think_debt := 0.0
var _last_step: Dictionary = {}
## Lo que hace fuera de su ruta: "" nada, "chat" charla, "taxi" va a subir o va dentro.
var errand := ""
var facing := Vector3.INF
var riding := false
var _spot := Vector3.INF
var _way := PackedVector3Array()
var _pace := 1.35
var _look_wait := 0.0
var _car_coming := false
var _waited := 0.0

func _ready() -> void:
	set_process(false)
	add_to_group("npc")
	add_to_group("character")
	add_to_group("witness")
	collision_layer = Layers.CHARACTER
	collision_mask = Layers.WORLD | Layers.WALKWAY | Layers.VEHICLE | Layers.CHARACTER
	health = GameData.num("npc.health", 36.0)
	brain.walk_speed = GameData.num("npc.walk_speed", 1.35)
	brain.flee_speed = GameData.num("npc.flee_speed", 4.6)
	floor_snap_length = 0.2
	# Nadie viaja encima de otra persona: al amontonarse, uno salía disparado hacia arriba.
	platform_floor_layers = Layers.WORLD | Layers.WALKWAY
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	# De los pies a la cabeza: antes acababa a 37 cm del suelo y el cuerpo se hundía.
	capsule.height = 1.65
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position = Vector3(0, 0.825, 0)
	add_child(shape)
	var body := _person()
	add_child(body)
	Humanoid.play_locomotion(body, 0.0, false)
	if rig() != null:
		if not has_meta("resident"):
			rig().vary(randi())
		rig().habits.assign([["Phone"], ["Phone"], ["Drink"], []].pick_random())
	if not EventBus.gunshot.is_connected(_on_gunshot):
		EventBus.gunshot.connect(_on_gunshot)
	set_meta("solera_ready", true)


func set_route(points: PackedVector3Array) -> void:
	brain.set_route(points)


func set_places(home: Vector3, work: Vector3, eat: Vector3) -> void:
	places = {"home": home, "work": work, "eat": eat}


func hurt(amount: float, from: Vector3, by_player: bool = true) -> void:
	if health <= 0.0:
		return
	health -= amount
	brain.flee_from(from, GameData.num("npc.flee_seconds", 5.5))
	if by_player:
		get_tree().call_group("neighbors", "witness", "agresion", global_position, self)
	if health <= 0.0:
		_collapse()
		EventBus.casualty.emit(self, by_player)
	elif rig() != null:
		rig().play_once("Hit", 0.4)


func _person() -> Node3D:
	var look := CharacterModels.dress(palette, "street")
	var entry := CharacterModels.entry_for(look)
	return Humanoid.build(look, 1.65 if str(entry.get("presents", "")) == "woman" else 1.77)


## Libre para charlar o coger un taxi: ni huye, ni está herido, ni tiene ya otro plan.
func is_free() -> bool:
	return errand in ["", "plan"] and health > 0.0 and _shock_left <= 0.0 and brain.state != "flee" and is_physics_processing()


## Va a ese sitio y se queda mirando hacia ese punto.
func engage(plan: String, at: Vector3, look: Vector3) -> void:
	if errand != plan and rig() != null and rig().state == "Attend":
		rig().release()
	errand = plan
	_way = PackedVector3Array()
	_pace = brain.walk_speed
	_spot = at
	facing = look


## Recorre un camino que ya rodea los obstáculos.
func follow(way: PackedVector3Array, pace: float) -> void:
	engage("plan", way[way.size() - 1], Vector3.INF)
	_way = way
	_pace = pace


func at_spot() -> bool:
	return errand != "" and _way.size() <= 1 and Vector2(global_position.x - _spot.x, global_position.z - _spot.z).length() < 0.35


func disengage() -> void:
	errand = ""
	_spot = Vector3.INF
	_way = PackedVector3Array()
	facing = Vector3.INF
	_last_step = {}
	if rig() != null and rig().state in ["Talk", "Listen", "Phone", "Drink", "Sit", "Attend"]:
		rig().release()


## Dentro de un vehículo no hay cuerpo que atropellar, asustar ni usar como testigo.
func ride(on: bool) -> void:
	riding = on
	set_physics_process(not on)
	collision_layer = 0
	for title: String in ["witness", "character", "npc"]:
		if on:
			remove_from_group(title)
		else:
			add_to_group(title)
	if not on:
		visible = true
		disengage()
		brain.resume(global_position)
		_become_solid()


## El motor físico mide el salto del asiento a la acera como velocidad. Si ya chocara, lanzaría el coche.
func _become_solid() -> void:
	for _i in 3:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	if not riding and health > 0.0:
		collision_layer = Layers.CHARACTER


func _on_errand(delta: float) -> Vector3:
	if _way.size() > 1:
		var next := _way[0] - global_position
		next.y = 0.0
		if next.length() < 0.6:
			_way.remove_at(0)
		return Vector3.ZERO if _waits_to_cross(next.normalized(), delta) else next.normalized() * _pace
	var to := _spot - global_position
	to.y = 0.0
	if to.length() > (0.35 if velocity.length() < 0.2 else 0.12):
		return to.normalized() * minf(_pace, to.length() * 3.0 + 0.2)
	if facing != Vector3.INF and rig() != null:
		var toward := facing - global_position
		rig().rotation.y = lerp_angle(rig().rotation.y, atan2(toward.x, toward.z), minf(1.0, delta * 6.0))
	return Vector3.ZERO


## Mira antes de bajar a la calzada. Si nadie le deja pasar, al rato cruza igual.
func _waits_to_cross(heading: Vector3, delta: float) -> bool:
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = 0.25
		_car_coming = false
		if CityLayout.on_carriageway(GameData.city, global_position + heading * 0.9) and not CityLayout.on_carriageway(GameData.city, global_position - heading * 0.4):
			for node in get_tree().get_nodes_in_group("vehicle"):
				var car := node as VehicleBody3D
				if car == null or car.linear_velocity.length() < 2.0:
					continue
				var to := global_position + heading * 4.0 - car.global_position
				if to.length() < 24.0 and to.dot(car.linear_velocity) > 0.0:
					_car_coming = true
					break
	_waited = _waited + delta if _car_coming else maxf(0.0, _waited - delta * 0.5)
	return _car_coming and _waited < 9.0


func rig() -> NpcRealistic:
	return get_node_or_null("Visual") as NpcRealistic


## Testigo: se queda clavado mirando, grita y después huye.
func witness_scream(at: Vector3, seconds: float) -> void:
	_shock_left = seconds
	_shock_at = at
	if rig() != null:
		rig().play_once("Scream", seconds)
		rig().set_expression("scream", 1.0)


func _physics_process(delta: float) -> void:
	# Un vecino con iniciativa no sigue horarios: si no tiene plan, espera donde está.
	var own := has_meta("resident")
	var activity := "idle_home" if own else GameClock.activity(schedule_id)
	# Lejos de la cámara decide menos veces por segundo, pero sigue avanzando igual.
	_think_debt += delta
	if _last_step.is_empty() or rig() == null or _think_debt >= rig().ai_interval:
		_last_step = brain.update(global_position, _think_debt, activity, {} if own else places)
		_think_debt = 0.0
	var step := _last_step
	var wish: Vector3 = step.get("velocity", Vector3.ZERO)
	if _shock_left > 0.0:
		wish = Vector3.ZERO
		_shock_left -= delta
		var toward := _shock_at - global_position
		if rig() != null:
			rig().rotation.y = lerp_angle(rig().rotation.y, atan2(toward.x, toward.z), minf(1.0, delta * 10.0))
		if _shock_left <= 0.0:
			if rig() != null:
				rig().set_expression("scream", 0.0)
			brain.flee_from(_shock_at, GameData.num("npc.flee_seconds", 5.5))
	if errand != "" and (brain.state == "flee" or _shock_left > 0.0):
		disengage()
	elif errand != "":
		wish = _on_errand(delta)
	velocity.x = wish.x
	velocity.z = wish.z
	if not is_on_floor():
		velocity.y = minf(velocity.y, 0.0) - float(ProjectSettings.get_setting("physics/3d/default_gravity")) * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	var visual := get_node_or_null("Visual")
	Humanoid.play_locomotion(visual, wish.length(), false)
	if wish.length() > 0.2 and visual:
		visual.rotation.y = atan2(wish.x, wish.z)
		var swing := sin(Time.get_ticks_msec() * 0.01) * 0.45
		for side in ["Left", "Right"]:
			var leg := get_node_or_null("Visual/%sLeg" % side)
			if leg:
				leg.rotation.x = swing if side == "Left" else -swing


func _on_gunshot(origin: Vector3) -> void:
	if global_position.distance_to(origin) <= GameData.num("npc.hear_gunshot_radius", 28.0):
		brain.flee_from(origin, GameData.num("npc.flee_seconds", 5.5))


func _collapse() -> void:
	_shock_left = 0.0
	errand = ""
	# También sale de "npc": el tráfico ya no se atasca detrás de un cuerpo.
	for title: String in ["witness", "character", "npc"]:
		remove_from_group(title)
	collision_layer = 0
	set_physics_process(false)
	if rig() != null:
		rig().enter("Death")
	else:
		rotation.z = 1.25
	_absent_left = GameData.num("response.corpse_seconds", 40.0)
	set_process(true)


## Pasado un tiempo, otra persona ocupa su ruta, siempre lejos del jugador.
func _process(delta: float) -> void:
	_absent_left -= delta
	if _absent_left > 0.0:
		return
	var threat := get_tree().get_first_node_in_group("threat") as Threat
	if threat != null and threat.fighting():
		# En pleno ataque nadie sale a la calle a ocupar el sitio de quien ha caído.
		return
	var home: Vector3 = places.get("home", brain.route[0] if not brain.route.is_empty() else global_position)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var far := GameData.num("response.return_distance", 38.0)
	if player != null and (player.global_position.distance_to(home) < far or player.global_position.distance_to(global_position) < far * 0.5):
		_absent_left = 2.0
		return
	_newcomer(home)


func _newcomer(home: Vector3) -> void:
	set_process(false)
	var old := get_node_or_null("Visual")
	if old != null:
		remove_child(old)
		old.queue_free()
	var palettes: Array = GameData.crowd.get("palettes", [])
	if not palettes.is_empty():
		palette = palettes[randi() % palettes.size()]
	add_child(_person())
	rotation.z = 0.0
	health = GameData.num("npc.health", 36.0)
	brain.state = "wander"
	brain.flee_left = 0.0
	global_position = home + Vector3(0, 0.1, 0)
	collision_layer = Layers.CHARACTER
	for title: String in ["witness", "character", "npc"]:
		add_to_group(title)
	set_physics_process(true)
