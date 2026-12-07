class_name TrafficPilot
extends RefCounted
## Sigue un bucle de puntos. El signo de la dirección es estable y se prueba sin físicas.

var points := PackedVector3Array()
var index := 0
var arrive_distance := 4.0

func set_points(value: PackedVector3Array) -> void:
	points = value
	index = 0


func advance(position: Vector3) -> void:
	if points.is_empty():
		return
	if position.distance_to(points[index]) <= arrive_distance:
		index = (index + 1) % points.size()


func command(position: Vector3, forward: Vector3) -> Dictionary:
	advance(position)
	if points.is_empty():
		return {"steering": 0.0, "throttle": 0.0, "brake": 1.0}
	return command_toward(position, forward, TrafficRules.lane_point(position, points[index]))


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
