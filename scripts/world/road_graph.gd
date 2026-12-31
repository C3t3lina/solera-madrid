class_name RoadGraph
extends RefCounted
## Grafo de calzada para policía y comprobaciones. No depende de NavigationMesh.

var nodes := PackedVector3Array()
var edges: Array = []

func clear() -> void:
	nodes = PackedVector3Array()
	edges = []


func build_from_city(city: Dictionary) -> void:
	clear()
	for road in city.get("roads", []):
		var points: Array = road.get("points", [])
		if points.size() < 2:
			continue
		var a := Vector3(float(points[0][0]), 0.2, float(points[0][1]))
		var b := Vector3(float(points[1][0]), 0.2, float(points[1][1]))
		var length := a.distance_to(b)
		var steps := maxi(1, int(length / 10.0))
		var ids: Array = []
		for i in steps + 1:
			ids.append(_add(a.lerp(b, float(i) / float(steps))))
		for i in ids.size() - 1:
			_link(ids[i], ids[i + 1])
	var roundabout: Dictionary = city.get("roundabout", {})
	if not roundabout.is_empty():
		var center: Array = roundabout.get("center", [0, 0])
		var radius := (float(roundabout.get("outer", 18.0)) + float(roundabout.get("inner", 8.0))) * 0.5
		var first := -1
		var prev := -1
		for i in 16:
			var angle := TAU * float(i) / 16.0
			var id := _add(Vector3(float(center[0]) + cos(angle) * radius, 0.2, float(center[1]) + sin(angle) * radius))
			if first < 0:
				first = id
			if prev >= 0:
				_link(prev, id)
			prev = id
		if prev >= 0 and first >= 0:
			_link(prev, first)
	for i in nodes.size():
		for j in range(i + 1, nodes.size()):
			if nodes[i].distance_to(nodes[j]) <= 12.0:
				_link(i, j)


func nearest(point: Vector3) -> int:
	var best := 0
	var best_d := INF
	for i in nodes.size():
		var dist := nodes[i].distance_to(point)
		if dist < best_d:
			best_d = dist
			best = i
	return best


## Con `avoid`, busca un camino que no pase a menos de `gap` metros de ese punto, si lo hay.
func path(start: Vector3, goal: Vector3, avoid: Vector3 = Vector3.INF, gap: float = 0.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	if nodes.is_empty():
		out.append(goal)
		return out
	var from_id := nearest(start)
	var to_id := nearest(goal)
	var ids: Array = []
	if avoid != Vector3.INF:
		var shut := {}
		for i in nodes.size():
			if i != from_id and i != to_id and nodes[i].distance_to(avoid) < gap:
				shut[i] = true
		ids = _astar(from_id, to_id, shut)
		if ids.size() == 1 and from_id != to_id:
			ids = []
	if ids.is_empty():
		ids = _astar(from_id, to_id)
	for id in ids:
		out.append(nodes[id])
	out.append(goal)
	return out


func _add(point: Vector3) -> int:
	var id := nodes.size()
	nodes.append(point)
	edges.append([])
	return id


func _link(a: int, b: int) -> void:
	if a == b:
		return
	if not edges[a].has(b):
		edges[a].append(b)
	if not edges[b].has(a):
		edges[b].append(a)


func _astar(from_id: int, to_id: int, shut: Dictionary = {}) -> Array:
	var frontier: Array = [from_id]
	var came := Dictionary()
	var score := Dictionary()
	var estimate := Dictionary()
	score[from_id] = 0.0
	estimate[from_id] = nodes[from_id].distance_to(nodes[to_id])
	while not frontier.is_empty():
		var current := int(frontier[0])
		var best := float(estimate.get(current, INF))
		for candidate in frontier:
			var value := float(estimate.get(candidate, INF))
			if value < best:
				best = value
				current = int(candidate)
		if current == to_id:
			return _rebuild(came, current)
		frontier.erase(current)
		var neighbors: Array = edges[current]
		for neighbor in neighbors:
			if shut.has(neighbor):
				continue
			var step := float(score.get(current, INF)) + nodes[current].distance_to(nodes[int(neighbor)])
			if step < float(score.get(neighbor, INF)):
				came[neighbor] = current
				score[neighbor] = step
				estimate[neighbor] = step + nodes[int(neighbor)].distance_to(nodes[to_id])
				if not frontier.has(neighbor):
					frontier.append(neighbor)
	return [from_id]


func _rebuild(came: Dictionary, current: int) -> Array:
	var path := [current]
	while came.has(current):
		current = int(came[current])
		path.push_front(current)
	return path
