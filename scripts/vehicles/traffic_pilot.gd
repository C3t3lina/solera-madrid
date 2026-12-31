class_name TrafficPilot
extends RefCounted
## Sigue un bucle de puntos. El signo de la dirección es estable y se prueba sin físicas.

var points := PackedVector3Array()
var index := 0
var arrive_distance := 4.0
## Metros que se aparta del trazado. A cero cuando los puntos ya están en su carril.
var offset := 1.45

func set_points(value: PackedVector3Array) -> void:
	points = value
	index = 0


func advance(position: Vector3) -> void:
	if points.is_empty():
		return
	if position.distance_to(points[index]) <= arrive_distance:
		index = (index + 1) % points.size()


## Velocidad prudente: despacio al acercarse a una esquina y mientras gira.
func pace(position: Vector3, forward: Vector3, straight: float, corner: float, reach: float) -> float:
	if points.size() < 2:
		return straight
	var here := points[index] - position
	var next := points[(index + 1) % points.size()] - points[index]
	here.y = 0.0
	next.y = 0.0
	var turning := forward.angle_to(here) > 0.3 and here.length() > 1.0
	var bend := here.length() < reach and here.length() > 0.5 and next.length() > 0.5 and here.angle_to(next) > 0.35
	return corner if turning or bend else straight


## Tope de velocidad de quien va con prisa: apura la recta y frena a tiempo para la esquina.
func chase_pace(position: Vector3, forward: Vector3, straight: float, corner: float, slow_down: float) -> float:
	if points.is_empty():
		return straight
	var here := points[index] - position
	here.y = 0.0
	var off := Vector3(forward.x, 0.0, forward.z).angle_to(here) if here.length() > 1.0 else 0.0
	if off > 1.2:
		return corner * 0.55
	if off > 0.35:
		return corner
	if index + 1 >= points.size():
		return straight
	var next := points[index + 1] - points[index]
	next.y = 0.0
	if next.length() < 0.5 or here.length() < 0.5 or here.angle_to(next) < 0.3:
		return straight
	return minf(straight, sqrt(corner * corner + 2.0 * slow_down * maxf(0.0, here.length() - arrive_distance)))


func command(position: Vector3, forward: Vector3) -> Dictionary:
	advance(position)
	if points.is_empty():
		return {"steering": 0.0, "throttle": 0.0, "brake": 1.0}
	return command_toward(position, forward, TrafficRules.lane_point(position, points[index], offset))


static func command_toward(position: Vector3, forward: Vector3, target: Vector3) -> Dictionary:
	var to := target - position
	to.y = 0.0
	var distance := to.length()
	if distance < 0.8:
		return {"steering": 0.0, "throttle": 0.0, "brake": 1.0}
	var steer := steering_for(forward, to)
	var throttle := 0.85
	var brake := 0.0
	if absf(steer) > 0.65:
		throttle = 0.35
	if distance < 6.0:
		throttle = 0.4
	return {"steering": steer, "throttle": throttle, "brake": brake}


static func steering_for(forward: Vector3, to_target: Vector3) -> float:
	var flat_forward := Vector3(forward.x, 0.0, forward.z)
	var flat_target := Vector3(to_target.x, 0.0, to_target.z)
	if flat_forward.length() < 0.001 or flat_target.length() < 0.001:
		return 0.0
	flat_forward = flat_forward.normalized()
	flat_target = flat_target.normalized()
	# Cruce en Y positivo: el objetivo está a la izquierda. Dirección positiva = izquierda.
	return clampf(flat_forward.cross(flat_target).y * 1.35, -1.0, 1.0)
