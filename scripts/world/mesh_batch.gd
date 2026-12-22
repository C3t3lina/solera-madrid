class_name MeshBatch
extends RefCounted
## Junta caras por material y las entrega en una sola malla. Un edificio entero son tres o cuatro superficies.

const UP := Vector3.UP

var _parts: Dictionary = {}


class Part:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()


## Cara plana: esquina inferior izquierda vista desde fuera, vector a la derecha y vector hacia arriba.
func quad(key: String, at: Vector3, right: Vector3, up: Vector3, color: Color) -> void:
	poly(key, at, at + right, at + right + up, at + up, right.cross(up).normalized(), color)


func poly(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, color: Color) -> void:
	var part: Part = _parts.get(key)
	if part == null:
		part = Part.new()
		_parts[key] = part
	var base := part.verts.size()
	part.verts.append_array([a, b, c, d])
	part.normals.append_array([normal, normal, normal, normal])
	part.colors.append_array([color, color, color, color])
	part.index.append_array([base, base + 2, base + 1, base, base + 3, base + 2])


## Caja pegada a una fachada. d0 y d1 son la distancia al plano del muro.
func box(key: String, face: Dictionary, x0: float, x1: float, y0: float, y1: float, d0: float, d1: float, color: Color, back: bool = false) -> void:
	var o: Vector3 = face.o
	var r: Vector3 = face.r
	var n: Vector3 = face.n
	var right := r * (x1 - x0)
	var up := UP * (y1 - y0)
	var out := n * (d1 - d0)
	var near := o + r * x0 + UP * y0 + n * d1
	var far := o + r * x0 + UP * y0 + n * d0
	quad(key, near, right, up, color)
	quad(key, far, out, up, color)
	quad(key, near + right, -out, up, color)
	quad(key, near + up, right, -out, color)
	quad(key, far, right, out, color)
	if back:
		quad(key, far + right, -right, up, color)


## Muro con huecos de verdad: se parte en bandas y solo se levantan los tramos macizos.
func wall(key: String, face: Dictionary, x0: float, x1: float, y0: float, y1: float, holes: Array[Rect2], color: Color) -> void:
	var cuts: Array[float] = [y0, y1]
	for hole in holes:
		for y: float in [hole.position.y, hole.end.y]:
			if y > y0 and y < y1 and not cuts.has(y):
				cuts.append(y)
	cuts.sort()
	for i in cuts.size() - 1:
		var low := cuts[i]
		var high := cuts[i + 1]
		var mid := (low + high) * 0.5
		var row: Array[Rect2] = holes.filter(func(hole: Rect2) -> bool: return hole.position.y < mid and hole.end.y > mid)
		row.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
		var x := x0
		for hole in row:
			_strip(key, face, x, hole.position.x, low, high, color)
			x = hole.end.x
		_strip(key, face, x, x1, low, high, color)


## Las cuatro caras interiores de un hueco: es lo que da grosor al muro.
func reveal(key: String, face: Dictionary, hole: Rect2, depth: float, color: Color) -> void:
	var r: Vector3 = face.r
	var n: Vector3 = face.n
	var low: Vector3 = face.o + r * hole.position.x + UP * hole.position.y
	var right := r * hole.size.x
	var up := UP * hole.size.y
	quad(key, low, -n * depth, up, color)
	quad(key, low + right - n * depth, n * depth, up, color)
	quad(key, low + up - n * depth, right, n * depth, color)
	quad(key, low, right, -n * depth, color)


## Caja suelta sobre un punto de apoyo.
func block(key: String, at: Vector3, size: Vector3, color: Color) -> void:
	var face := {"o": at + Vector3(-size.x * 0.5, 0, size.z * 0.5), "r": Vector3.RIGHT, "n": Vector3.BACK}
	box(key, face, 0.0, size.x, 0.0, size.y, -size.z, 0.0, color, true)


## Tronco entre dos rectángulos (x, z): mansardas, faldones a cuatro aguas o a dos.
func slope(key: String, gable_key: String, low: Rect2, y0: float, high: Rect2, y1: float, color: Color, gable: Color) -> void:
	var a := [Vector3(low.position.x, y0, low.end.y), Vector3(low.end.x, y0, low.end.y), Vector3(low.end.x, y0, low.position.y), Vector3(low.position.x, y0, low.position.y)]
	var b := [Vector3(high.position.x, y1, high.end.y), Vector3(high.end.x, y1, high.end.y), Vector3(high.end.x, y1, high.position.y), Vector3(high.position.x, y1, high.position.y)]
	for i in 4:
		var k := (i + 1) % 4
		var normal: Vector3 = ((a[k] - a[i]) as Vector3).cross(b[i] - a[i])
		if normal.length() < 0.001:
			normal = ((a[k] - a[i]) as Vector3).cross(b[k] - a[k])
		normal = normal.normalized()
		var steep := absf(normal.y) < 0.02
		poly(gable_key if steep else key, a[i], a[k], b[k], b[i], normal, gable if steep else color)


func commit(materials: Dictionary, keys: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for key: String in keys:
		if not _parts.has(key):
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = (_parts[key] as Part).verts
		arrays[Mesh.ARRAY_NORMAL] = (_parts[key] as Part).normals
		arrays[Mesh.ARRAY_COLOR] = (_parts[key] as Part).colors
		arrays[Mesh.ARRAY_INDEX] = (_parts[key] as Part).index
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, materials[key])
	return mesh if mesh.get_surface_count() > 0 else null


func _strip(key: String, face: Dictionary, x0: float, x1: float, y0: float, y1: float, color: Color) -> void:
	if x1 - x0 > 0.001:
		quad(key, (face.o as Vector3) + (face.r as Vector3) * x0 + UP * y0, (face.r as Vector3) * (x1 - x0), UP * (y1 - y0), color)
