class_name TrafficRules
extends RefCounted
## Semáforos de rejilla y frenada ante quien cruza. Sin físicas.

const PERIOD := 9.0


static func phase(time_s: float) -> String:
	return "ew" if fposmod(time_s, PERIOD * 2.0) < PERIOD else "ns"


static func axis_of(forward: Vector3) -> String:
	return "ew" if absf(forward.x) >= absf(forward.z) else "ns"


static func lane_point(from: Vector3, to: Vector3, offset: float = 1.45) -> Vector3:
	var flat := to - from
	flat.y = 0.0
	if flat.length() < 0.8:
		return to
	var right := Vector3(flat.z, 0.0, -flat.x).normalized()
	var shifted := to + right * offset
	shifted.y = to.y
	return shifted


static func holds_for_light(position: Vector3, forward: Vector3, phase_id: String, signals: Array) -> bool:
	var flat_f := Vector3(forward.x, 0.0, forward.z)
	if flat_f.length() < 0.05:
		return false
	flat_f = flat_f.normalized()
	var axis := axis_of(flat_f)
	if axis == phase_id:
		return false
	for sig in signals:
		if typeof(sig) != TYPE_DICTIONARY:
			continue
		var raw: Array = sig.get("position", [0, 0, 0])
		var at := Vector3(float(raw[0]), 0.0, float(raw[2] if raw.size() > 2 else 0.0))
		var to := at - Vector3(position.x, 0.0, position.z)
		var dist := to.length()
		if dist > 13.5 or dist < 1.0:
			continue
		if flat_f.dot(to / dist) < 0.4:
			continue
		return true
	return false


static func person_ahead(position: Vector3, forward: Vector3, people: Array, reach: float = 13.0) -> bool:
	var flat_f := Vector3(forward.x, 0.0, forward.z)
	if flat_f.length() < 0.05:
		return false
	flat_f = flat_f.normalized()
	for person in people:
		var at: Vector3 = person
		var to := Vector3(at.x - position.x, 0.0, at.z - position.z)
		var dist := to.length()
		if dist > reach or dist < 0.7:
			continue
		# Quien espera en la acera no está delante: solo cuenta el ancho del coche.
		var aside := absf(flat_f.x * to.z - flat_f.z * to.x)
		if flat_f.dot(to / dist) > 0.62 and aside < 1.9:
			return true
	return false
