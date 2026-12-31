class_name Pursuit
extends RefCounted
## Una patrulla en plena persecución. Una te sigue; las demás dan la vuelta a la manzana y te esperan delante.
## Las cuentas (dónde cortar, por dónde ir) son funciones estáticas y se prueban sin físicas.

const NONE := Vector3.INF

var car: SoleraCar
## "seguir" o "cortar".
var task := "seguir"
## Cruce que tiene asignado para cortar el paso.
var post := NONE
var state := "ruta"
var _repath := 0.0
var _stuck := 0.0
var _hold := 0.0
var _search := NONE
var _routed := NONE
var _age := 0.0
var _anchor := NONE
var _idle := 0.0


func _init(from: SoleraCar, kind: String) -> void:
	car = from
	task = kind


## `chase`: at, velocity, seen, driving. `posts`: cruces que ya tienen otras patrullas.
func tick(delta: float, graph: RoadGraph, chase: Dictionary, posts: Array) -> void:
	var at: Vector3 = chase.at
	var here := car.global_position
	_unstick(delta)
	if state != "ruta" or _anchor == NONE or here.distance_to(_anchor) > 4.0:
		_anchor = here
		_idle = 0.0
	_idle += delta
	_hold = maxf(0.0, _hold - delta)
	var gap := _flat(at - here).length()
	# Se planea desde donde estará el coche en un momento, no desde donde está.
	var front := here - car.global_basis.z * clampf(car.linear_velocity.length() * 0.5, 3.0, 12.0)
	if bool(chase.seen) and not bool(chase.driving) and gap < _rule("stop_distance", 9.0):
		# A pie te detienen los agentes; el coche se queda al lado, no te pasa por encima.
		_stop("parada")
		return
	if state == "corte":
		if _hold > 0.0 and _still_coming(at, chase.velocity, here):
			return
		post = NONE
		state = "ruta"
	if task == "cortar" and state == "ruta" and bool(chase.seen) and _ahead_of(at, chase.velocity, here):
		# Ya está delante y en tu misma calle: no hace falta llegar al cruce exacto.
		post = here
		_hold = _rule("block_seconds", 14.0)
		_stop("corte")
		car.steering = 0.5
		return
	_repath -= delta
	if _repath > 0.0 and car.ai_active:
		if post != NONE and _flat(post - here).length() < 7.0:
			_hold = _rule("block_seconds", 14.0)
			_stop("corte")
			car.steering = 0.5
		return
	_repath = _rule("repath_seconds", 0.9)
	state = "ruta"
	if not bool(chase.seen):
		post = NONE
		if _search == NONE or _flat(_search - here).length() < 10.0:
			_search = search_point(graph, at, randf())
		car.follow_route(route(graph, front, _search, NONE))
		return
	_search = NONE
	if task == "seguir":
		_routed = NONE
	if task == "cortar":
		if post == NONE or not _still_coming(at, chase.velocity, post):
			post = intercept(graph, here, at, chase.velocity, posts)
			_routed = NONE
		if post != NONE:
			# Con el mismo cruce asignado sigue su ruta: cambiarla en plena curva acaba en la acera.
			_age += _rule("repath_seconds", 0.9)
			if _routed != post or _age > 5.0 or not car.ai_active:
				_routed = post
				_age = 0.0
				car.follow_route(route(graph, front, post, at))
			return
	else:
		post = NONE
	var way := route(graph, front, at, NONE)
	var push := _flat(chase.velocity)
	if push.length() > 3.0:
		# Un punto más allá: así no frena justo cuando te alcanza.
		way.append(at + push.normalized() * 15.0)
	car.follow_route(way)


## Cruce por delante del fugitivo al que la patrulla puede llegar. Vector3.INF si no lo hay.
static func intercept(graph: RoadGraph, from: Vector3, at: Vector3, velocity: Vector3, taken: Array) -> Vector3:
	var heading := _flat(velocity)
	if heading.length() < 3.0:
		return NONE
	var speed := heading.length()
	heading = heading.normalized()
	var best := NONE
	var best_cost := INF
	for node in graph.nodes:
		var to := _flat(node - at)
		if to.length() < 24.0 or to.length() > 170.0 or to.dot(heading) < 0.0 or absf(to.cross(heading).y) > 13.0:
			continue
		if taken.any(func(other: Vector3) -> bool: return _flat(other - node).length() < 20.0):
			continue
		# Tiene que llegar antes que tú; entre los cruces a tiempo, el más cercano a ti.
		var late := _flat(node - from).length() * 1.35 / 14.0 + 1.0 - to.length() / speed
		var cost := to.length() + maxf(0.0, late) * 40.0
		if cost < best_cost:
			best_cost = cost
			best = node
	return best


## Camino por las calles. Con `avoid`, rodea al fugitivo en vez de ir por su misma calle.
static func route(graph: RoadGraph, from: Vector3, goal: Vector3, avoid: Vector3) -> PackedVector3Array:
	var way := graph.path(from, goal, avoid, 16.0)
	# El primer nodo suele quedar atrás: se salta para no dar media vuelta.
	while way.size() > 1 and _flat(way[1] - from).length() < _flat(way[1] - way[0]).length() + 1.0:
		way.remove_at(0)
	return _corners(way)


## Solo las esquinas: con un punto cada diez metros el coche ve la curva demasiado tarde.
static func _corners(way: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in way.size():
		if i > 0 and i < way.size() - 1:
			var into := _flat(way[i] - way[i - 1])
			var from := _flat(way[i + 1] - way[i])
			if into.length() < 0.5 or into.angle_to(from) < 0.12:
				continue
		out.append(way[i])
	return out


## Un cruce cualquiera alrededor de donde se te vio por última vez.
static func search_point(graph: RoadGraph, at: Vector3, dice: float) -> Vector3:
	var near: Array[Vector3] = []
	for node in graph.nodes:
		var gap := _flat(node - at).length()
		if gap > 12.0 and gap < 60.0:
			near.append(node)
	return at if near.is_empty() else near[int(dice * near.size()) % near.size()]


## Delante, en la misma calle y con tiempo de frenar y cruzarse.
static func _ahead_of(at: Vector3, velocity: Vector3, place: Vector3) -> bool:
	var heading := _flat(velocity)
	if heading.length() < 3.0:
		return false
	var time := _flat(place - at).dot(heading) / heading.length_squared()
	return time > 1.6 and time < 6.0 and absf(_flat(place - at).cross(heading.normalized()).y) < 6.0


static func _still_coming(at: Vector3, velocity: Vector3, place: Vector3) -> bool:
	var to := _flat(place - at)
	return to.length() < 180.0 and to.dot(_flat(velocity)) > 0.0


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Encajada sin remedio (subida a un bordillo, contra un árbol): el director manda otra.
func is_lost() -> bool:
	return _idle > _rule("lost_seconds", 7.0)


func _stop(next: String) -> void:
	state = next
	_repath = 0.0
	_stuck = 0.0
	car.park()


## Contra una pared o un coche: marcha atrás con el volante girado y a intentarlo otra vez.
func _unstick(delta: float) -> void:
	if not car.ai_active or car.backing > 0.0 or car.linear_velocity.length() > 0.8:
		_stuck = 0.0
		return
	_stuck += delta
	if _stuck > _rule("stuck_seconds", 2.0):
		_stuck = 0.0
		car.backing = _rule("back_seconds", 1.4)


static func _rule(key: String, fallback: float) -> float:
	return GameData.num("pursuit." + key, fallback)
