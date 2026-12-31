class_name TaxiRide
extends Node
## Un viaje en taxi de principio a fin: lo paran, se arrima, suben, viajan, bajan y se va.
## Las medidas están en street_life.json. Si algo se tuerce, el pasajero vuelve a la acera.

const CAR_SCENE := preload("res://scenes/vehicles/car.tscn")

var phase := "call"
var car: SoleraCar
var fare: Node3D
var trip: Dictionary = {}
var age := 0.0
var _arm: ArmRaise
var _boarding := 0.0
var _from := Vector3.ZERO


static func rule(key: String) -> float:
	return float(GameData.dig(GameData.street_life, "taxi." + key))


## Recorrido para alguien de pie en esa acera, o vacío si ningún taxi podría parar a su lado.
## El taxi circula siempre con esa acera a su derecha.
static func plan(at: Vector3, city: Dictionary, ride: float, reach: float = -1.0, flexible: bool = false) -> Dictionary:
	var best := {}
	var best_gap := rule("max_kerb_distance") if reach < 0.0 else reach
	for road: Dictionary in city.get("roads", []):
		var points: Array = road.get("points", [])
		if points.size() < 2:
			continue
		var a := Vector3(float(points[0][0]), 0.0, float(points[0][1]))
		var b := Vector3(float(points[1][0]), 0.0, float(points[1][1]))
		var along := (b - a).normalized()
		var flat := Vector3(at.x, 0.0, at.z) - a
		var run := flat.dot(along)
		var side := flat - along * run
		var half := float(road.get("width", 8.0)) * 0.5
		if side.length() <= half or side.length() - half > best_gap:
			continue
		var kerb := side.normalized()
		var heading := along if along.cross(Vector3.UP).dot(kerb) > 0.0 else -along
		var length := a.distance_to(b)
		var here := run if heading == along else length - run
		if flexible:
			# Quien lo pide puede andar unos metros: se busca el sitio más cercano donde quepa.
			here = clampf(here, rule("approach") + 4.0, maxf(rule("approach") + 4.0, length - ride - 7.0))
		if here < rule("approach") + 4.0 or here + ride + 6.0 > length:
			continue
		var base := a if heading == along else b
		best_gap = side.length() - half
		best = {
			"heading": heading, "kerb": kerb, "base": base, "here": here, "drop": here + ride, "end": length - 5.0,
			"lane": minf(rule("lane"), half * 0.5), "side": half - rule("kerb_inset"),
		}
	return best


func spot(run: float, side: float) -> Vector3:
	return trip.base + trip.heading * run + trip.kerb * side


## Falso si no hay hueco junto al bordillo o la calzada está ocupada donde debe aparecer.
func start(person: Node3D, data: Dictionary) -> bool:
	if not dispatch(data):
		return false
	fare = person
	fare.call("engage", "taxi", spot(trip.here, float(trip.side) + 2.3), car.position)
	return true


## Pone el coche en marcha hacia la acera.
func dispatch(data: Dictionary) -> bool:
	trip = data
	var places := {}
	for key: String in ["here", "drop"]:
		for shift: float in [0.0, 7.0, -7.0, 13.0, -13.0]:
			var run := float(trip[key]) + shift
			if run < float(trip.end) and _clear(spot(run, trip.side)):
				places[key] = run
				break
	var from := spot(float(trip.here) - rule("approach"), trip.lane)
	if places.size() < 2 or places.drop - places.here < minf(rule("ride_min"), float(data.drop) - float(data.here) - 14.0) or not _clear(from):
		return false
	trip.merge(places, true)
	car = CAR_SCENE.instantiate() as SoleraCar
	car.model_id = "taxi"
	car.role = "service"
	car.paint = Color(str(GameData.dig(GameData.vehicles, "models.taxi.paint")))
	car.position = from + Vector3.UP * 0.5
	car.rotation.y = atan2(-trip.heading.x, -trip.heading.z)
	get_parent().add_child(car)
	car.linear_velocity = trip.heading * rule("cruise") * 0.7
	_drive_to(trip.here)
	return true


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if not is_instance_valid(car):
		_abandon()
		queue_free()
		return
	age += delta
	if phase != "leave" and phase != "gone" and (car.driver != null or car.wrecked):
		_abandon()
		_next("gone")
		return
	match phase:
		"call":
			_wait_for_car()
		"board":
			_board(delta)
		"ride":
			fare.global_position = car.global_position
			if _arrived(trip.drop) or age > rule("ride_seconds"):
				car.park()
				_next("alight")
		"alight":
			if age >= rule("pause_seconds") and fare_inside():
				_release()
			elif age >= rule("pause_seconds") * 2.0 and _may_pull_out():
				_drive_on()
				_next("leave")
		"leave":
			if _arrived(trip.end):
				car.park()
				_next("gone")
			elif age > 6.0 or car.driver != null:
				_retire()
		"gone":
			_retire()


func _wait_for_car() -> void:
	if not is_instance_valid(fare) or str(fare.get("errand")) != "taxi":
		# Se ha asustado o le ha pasado algo: el taxi sigue su camino.
		_drop_arm()
		_drive_on()
		_next("leave")
		return
	fare.set("facing", car.global_position)
	var gap := car.global_position.distance_to(fare.global_position)
	if _arm == null and gap < rule("hail_distance") and fare.call("rig") != null:
		_arm = ArmRaise.attach(fare.call("rig"))
	if _arrived(trip.here):
		car.park()
		_drop_arm()
		fare.call("engage", "taxi", _door(), car.global_position)
		_next("board")
	elif age > rule("wait_seconds"):
		_drop_arm()
		fare.call("disengage")
		_drive_on()
		_next("leave")


func _board(delta: float) -> void:
	if _boarding <= 0.0:
		if not is_instance_valid(fare) or str(fare.get("errand")) != "taxi" or age > 14.0:
			if is_instance_valid(fare):
				fare.call("disengage")
			_drive_on()
			_next("leave")
			return
		var to := _door() - fare.global_position
		if Vector2(to.x, to.z).length() > rule("board_reach"):
			fare.call("engage", "taxi", _door(), car.global_position)
			return
		_boarding = 0.001
		_from = fare.global_position
		fare.call("ride", true)
		Sound.play_door(car.global_position)
		return
	# Se agacha y entra por la puerta trasera derecha.
	_boarding += delta
	var ratio := clampf(_boarding / rule("board_seconds"), 0.0, 1.0)
	var seat := car.to_global(Vector3(0.38, -0.25, 0.75))
	fare.global_position = _from.lerp(seat, smoothstep(0.0, 1.0, ratio))
	var body := fare.call("rig") as NpcRealistic
	if body != null:
		body.enter("Sit" if ratio > 0.35 else "Move")
		body.global_rotation.y = lerp_angle(body.global_rotation.y, car.global_rotation.y + PI, minf(1.0, delta * 7.0))
	if ratio >= 1.0 and fare.visible:
		fare.visible = false
	if _boarding >= rule("board_seconds") + rule("pause_seconds") and _may_pull_out():
		_drive_to(trip.drop)
		_next("ride")


func fare_inside() -> bool:
	return is_instance_valid(fare) and bool(fare.get("riding"))


## Mira el retrovisor: no sale mientras venga el autobús. Al rato se cuela, como todos.
func _may_pull_out() -> bool:
	if age > 14.0:
		return true
	for node in get_tree().get_nodes_in_group("transit"):
		if str(node.get("kind")) != "bus":
			continue
		var to: Vector3 = (node as Node3D).global_position - car.global_position
		var run := to.dot(trip.heading)
		if run > -24.0 and run < 9.0 and absf(to.dot(trip.kerb)) < 5.0:
			return false
	return true


func _next(value: String) -> void:
	phase = value
	age = 0.0


## Junto a la puerta trasera del lado de la acera.
func _door() -> Vector3:
	var at := car.to_global(Vector3(1.32, 0.0, 0.75))
	at.y = fare.global_position.y
	return at


## Los puntos van por el carril y solo se arriman al final. El último queda más allá: el piloto no da la vuelta.
func _drive_to(run: float) -> void:
	var ease := rule("ease")
	var now: float = (car.global_position - trip.base).dot(trip.heading) if car.is_inside_tree() else 0.0
	var points := PackedVector3Array()
	if run - now > ease * 2.0:
		points.append(spot(now + ease, trip.lane))
	points.append(spot(run - ease, trip.lane))
	points.append(spot(run - 3.0, trip.side))
	points.append(spot(run + 12.0, trip.side))
	points.append(spot(run + 60.0, trip.side))
	car.activate_ai(points)
	car.pilot.offset = 0.0


## Mide lo que falta y va soltando el gas para llegar parado.
func _arrived(run: float) -> bool:
	var left: float = run - (car.global_position - trip.base).dot(trip.heading)
	car.cruise = clampf(sqrt(maxf(left, 0.0) * 2.0 * rule("slowdown")), 0.8, rule("cruise"))
	return left < 0.6


func _drive_on() -> void:
	_drive_to(trip.end)


func _retire() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	# Si te lo has llevado tú, el coche se queda contigo.
	if car.driver != null:
		car.cruise = INF
		queue_free()
	elif player == null or player.global_position.distance_to(car.global_position) > rule("vanish_distance") or age > rule("stay_seconds"):
		car.queue_free()
		queue_free()


## Baja a la acera, nunca a la calzada.
func _release() -> void:
	if not is_instance_valid(fare) or str(fare.get("errand")) != "taxi":
		return
	var out: Vector3 = _door() + trip.kerb * 1.2
	fare.global_position = Vector3(out.x, 0.2, out.z)
	fare.call("ride", false)
	Sound.play_door(car.global_position)


func _abandon() -> void:
	_drop_arm()
	if not is_instance_valid(fare) or str(fare.get("errand")) != "taxi":
		return
	var inside := bool(fare.get("riding"))
	if inside and is_instance_valid(car):
		_release()
	elif inside:
		fare.global_position.y = 0.2
		fare.call("ride", false)
	fare.call("disengage")
	# Le acaban de quitar el taxi: sale corriendo.
	if is_instance_valid(car):
		(fare.get("brain") as PedestrianBrain).flee_from(car.global_position, GameData.num("npc.flee_seconds", 5.5))


func _drop_arm() -> void:
	if is_instance_valid(_arm):
		_arm.lower()
	_arm = null


func _clear(at: Vector3) -> bool:
	for node in get_tree().get_nodes_in_group("vehicle"):
		var other := (node as Node3D).global_position
		if node is SoleraMoto and (node as SoleraMoto).on_pavement():
			continue
		if node != car and Vector2(other.x - at.x, other.z - at.z).length() < rule("clear"):
			return false
	return true
