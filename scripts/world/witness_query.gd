class_name WitnessQuery
extends RefCounted

static func any_within(distances: Array, radius: float) -> bool:
	for distance in distances:
		if float(distance) <= radius:
			return true
	return false


static func theft_is_illegal(role: String, mission_active_for_vehicle: bool) -> bool:
	if role == "mission" and mission_active_for_vehicle:
		return false
	return true


static func crime_for_vehicle(role: String) -> String:
	if role == "police":
		return "police_theft"
	return "theft"
