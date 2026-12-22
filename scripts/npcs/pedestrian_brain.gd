class_name PedestrianBrain
extends RefCounted

var state := "wander"
var route := PackedVector3Array()
var index := 0
var direction := 1
var threat := Vector3.ZERO
var flee_left := 0.0
var walk_speed := 1.35
var flee_speed := 4.6

func set_route(points: PackedVector3Array) -> void:
	route = points
	index = 0
	direction = 1


## Retoma la ruta por el punto más cercano en vez de cruzar la ciudad hasta el anterior.
func resume(at: Vector3) -> void:
	for i in route.size():
		if route[i].distance_squared_to(at) < route[index].distance_squared_to(at):
			index = i


func flee_from(origin: Vector3, seconds: float) -> void:
	state = "flee"
	threat = origin
	flee_left = maxf(flee_left, seconds)


func update(position: Vector3, delta: float, activity: String, anchors_in: Dictionary = {}) -> Dictionary:
	if state == "flee":
		flee_left -= delta
		var away := position - threat
		away.y = 0.0
		if away.length() < 0.15:
			away = Vector3.RIGHT
		if flee_left <= 0.0:
			state = "wander"
		return {"velocity": away.normalized() * flee_speed, "state": "flee"}
	var anchors: Dictionary = {}
	if anchors_in.size() > 0:
		anchors = anchors_in
	var place := _place_for(activity)
	if place != "" and anchors.has(place):
		var goal: Vector3 = anchors[place]
		var toward := goal - position
		toward.y = 0.0
		if toward.length() < 1.35:
			return {"velocity": Vector3.ZERO, "state": "idle"}
		return {"velocity": toward.normalized() * walk_speed, "state": place}
	if activity == "idle_home" or activity == "work" or activity == "eat":
		return {"velocity": Vector3.ZERO, "state": "idle"}
	if route.is_empty():
		return {"velocity": Vector3.ZERO, "state": "wander"}
	var target := route[index]
	var to := target - position
	to.y = 0.0
	if to.length() < 1.25:
		index += direction
		if index >= route.size():
			index = maxi(0, route.size() - 2)
			direction = -1
		elif index < 0:
			index = mini(1, route.size() - 1)
			direction = 1
		target = route[index]
		to = target - position
		to.y = 0.0
	if to.length() < 0.05:
		return {"velocity": Vector3.ZERO, "state": "wander"}
	return {"velocity": to.normalized() * walk_speed, "state": "wander"}


func _place_for(activity: String) -> String:
	if activity == "work":
		return "work"
	if activity == "idle_home":
		return "home"
	if activity == "eat":
		return "eat"
	return ""
