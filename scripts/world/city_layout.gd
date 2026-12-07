class_name CityLayout
extends RefCounted
## Geometría pura de la ciudad: calzadas, solares, distritos y marcadores.

static func marker_position(city: Dictionary, marker_id: String) -> Vector3:
	for marker in city.get("markers", []):
		if str(marker.get("id", "")) == marker_id:
			var pos: Array = marker.get("position", [0, 0, 0])
			return Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	return Vector3.ZERO


static func marker_yaw(city: Dictionary, marker_id: String) -> float:
	for marker in city.get("markers", []):
		if str(marker.get("id", "")) == marker_id:
			return float(marker.get("yaw", 0.0))
	return 0.0


static func road_rects(city: Dictionary) -> Array:
	var rects: Array = []
	for road in city.get("roads", []):
		var points: Array = road.get("points", [])
		if points.size() < 2:
			continue
		var a := Vector2(float(points[0][0]), float(points[0][1]))
		var b := Vector2(float(points[1][0]), float(points[1][1]))
		var half := float(road.get("width", 8.0)) * 0.5 + float(road.get("sidewalk", 0.0))
		if absf(b.x - a.x) >= absf(b.y - a.y):
			var x0 := minf(a.x, b.x)
			var x1 := maxf(a.x, b.x)
			rects.append(Rect2(Vector2(x0, a.y - half), Vector2(x1 - x0, half * 2.0)))
		else:
			var z0 := minf(a.y, b.y)
			var z1 := maxf(a.y, b.y)
			rects.append(Rect2(Vector2(a.x - half, z0), Vector2(half * 2.0, z1 - z0)))
	return rects


static func building_lots(city: Dictionary) -> Array:
	var depth := float(city.get("lot", {}).get("depth", 12.0))
	var width := float(city.get("lot", {}).get("width", 14.0))
	var lots: Array = []
	var index := 0
	for block in city.get("blocks", []):
		var rect := Rect2(float(block.get("x", 0)), float(block.get("z", 0)), float(block.get("w", 10)), float(block.get("h", 10)))
		var avenue := bool(block.get("avenue", false))
		for lot in _perimeter(rect, depth, width):
			if _blocked(city, lot):
				continue
			lots.append({
				"rect": lot,
				"avenue": avenue,
				"low": bool(block.get("low", false)),
				"seed": int(city.get("seed", 1)) * 17 + index * 13,
			})
			index += 1
	return lots


static func district_at(city: Dictionary, x: float, z: float) -> Dictionary:
	var found := {"id": "solera", "name": str(city.get("city_name", "Solera"))}
	for district in city.get("districts", []):
		if _in_district(district, x, z):
			found = {"id": str(district.get("id", "")), "name": str(district.get("name", ""))}
	return found


static func loops(city: Dictionary) -> Array:
	var result: Array = []
	for loop in city.get("traffic_loops", []):
		var points := PackedVector3Array()
		for pair in loop.get("points", []):
			points.append(Vector3(float(pair[0]), 0.45, float(pair[1])))
		result.append({"id": str(loop.get("id", "")), "points": points})
	return result


static func _perimeter(block: Rect2, depth: float, width: float) -> Array:
	var lots: Array = []
	var x0 := block.position.x
	var z0 := block.position.y
	var x1 := block.position.x + block.size.x
	var z1 := block.position.y + block.size.y
	var cursor := x0
	while cursor + width <= x1 + 0.01:
		var lot_w := minf(width, x1 - cursor) - 0.45
		if lot_w > 6.0:
			lots.append(Rect2(cursor + 0.2, z1 - depth, lot_w, depth - 0.3))
			lots.append(Rect2(cursor + 0.2, z0 + 0.15, lot_w, depth - 0.3))
		cursor += width
	if block.size.y > depth * 2.0 + 6.0:
		var zc := z0 + depth
		while zc + width <= z1 - depth + 0.01:
			var lot_w := minf(width, (z1 - depth) - zc) - 0.45
			if lot_w > 6.0:
				lots.append(Rect2(x0 + 0.15, zc + 0.2, depth - 0.3, lot_w))
				lots.append(Rect2(x1 - depth, zc + 0.2, depth - 0.3, lot_w))
			zc += width
	return lots


static func _blocked(city: Dictionary, lot: Rect2) -> bool:
	for clearing in city.get("clearings", []):
		var rect := Rect2(float(clearing.get("x", 0)), float(clearing.get("z", 0)), float(clearing.get("w", 0)), float(clearing.get("h", 0)))
		if lot.intersects(rect):
			return true
	var roundabout: Dictionary = city.get("roundabout", {})
	if not roundabout.is_empty():
		var center := Vector2(float(roundabout.get("center", [0, 0])[0]), float(roundabout.get("center", [0, 0])[1]))
		var radius := float(roundabout.get("outer", 20.0)) + 2.0
		if lot.get_center().distance_to(center) < radius:
			return true
	for road in road_rects(city):
		if lot.intersects(road):
			return true
	return false


static func _in_district(district: Dictionary, x: float, z: float) -> bool:
	if str(district.get("shape", "rect")) == "circle":
		var center: Array = district.get("center", [0, 0])
		return Vector2(x, z).distance_to(Vector2(float(center[0]), float(center[1]))) <= float(district.get("radius", 1.0))
	var rect := Rect2(float(district.get("x", 0)), float(district.get("z", 0)), float(district.get("w", 0)), float(district.get("h", 0)))
	return rect.has_point(Vector2(x, z))
