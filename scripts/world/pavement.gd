class_name Pavement
extends RefCounted
## Aceras de la ciudad: losas, bordillo, esquinas redondeadas y cortes donde pasa otra calle.
## Trocea el plano en casillas con los bordes de las calles; cada casilla es calzada, acera o suelo.

const TOP := 0.21         ## Altura de la acera.
const ROAD := 0.07        ## Altura del asfalto.
const LOW := 0.045        ## Losas a ras de suelo, entre la acera y las casas.
const RAMP := 0.45        ## Lo que ocupa la rampa invisible que deja subir andando.
const FALL := 1.0         ## Caída suave de la acera hacia las casas.
const KERB := 0.24
const CORNER := 2.4       ## Radio máximo de una esquina.
const ARC := 7            ## Tramos de cada esquina.
const ASPHALT := 7.0      ## Reparto de la textura del asfalto.
const FOOT := 7.0         ## Hasta dónde llegan las losas alrededor de una manzana.

var _roads: Array[Rect2] = []      ## Calzadas.
var _raised: Array[Rect2] = []     ## Calzadas con sus aceras.
var _around: Array[Rect2] = []
var _corners: Array[Dictionary] = []
var _xs := PackedFloat32Array()
var _zs := PackedFloat32Array()


func _init(city: Dictionary) -> void:
	for road: Dictionary in city.get("roads", []):
		if (road.get("points", []) as Array).size() < 2:
			continue
		_roads.append(road_rect(road, 0.0))
		_raised.append(road_rect(road, float(road.get("sidewalk", 2.5))))
	for block: Dictionary in city.get("blocks", []):
		_around.append(_area(block).grow(FOOT))
	for plaza: Dictionary in [city.get("plaza", {})] + (city.get("plazas", []) as Array):
		if not plaza.is_empty():
			_around.append(_area(plaza).grow(1.5))
	_find_corners()
	_find_cuts()


static func road_rect(road: Dictionary, extra: float) -> Rect2:
	var points: Array = road.get("points", [])
	var a := Vector2(float(points[0][0]), float(points[0][1]))
	var b := Vector2(float(points[1][0]), float(points[1][1]))
	var half := float(road.get("width", 10.0)) * 0.5 + extra
	var rect := Rect2(a, Vector2.ZERO).expand(b)
	return rect.grow_individual(0, half, 0, half) if absf(b.x - a.x) >= absf(b.y - a.y) else rect.grow_individual(half, 0, half, 0)


## Lo que queda de un rectángulo al quitarle las calles, aceras incluidas.
func outside_streets(rect: Rect2) -> Array[Rect2]:
	return cut(rect, _raised)


static func cut(rect: Rect2, holes: Array[Rect2]) -> Array[Rect2]:
	var pieces: Array[Rect2] = [rect]
	for hole in holes:
		var next: Array[Rect2] = []
		for piece in pieces:
			if not piece.intersects(hole):
				next.append(piece)
				continue
			var inner := piece.intersection(hole)
			_keep(next, piece.position, Vector2(piece.end.x, inner.position.y))
			_keep(next, Vector2(piece.position.x, inner.end.y), piece.end)
			_keep(next, Vector2(piece.position.x, inner.position.y), Vector2(inner.position.x, inner.end.y))
			_keep(next, Vector2(inner.end.x, inner.position.y), Vector2(piece.end.x, inner.end.y))
		pieces = next
	return pieces


## Tramos de acera, ya cortados por las calles que los cruzan y con la esquina redonda.
func slabs() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for i in _roads.size():
		var road := _roads[i]
		var full := _raised[i]
		var sides: Array[Rect2] = []
		if full.size.x == road.size.x:
			sides = [Rect2(full.position, Vector2(full.size.x, road.position.y - full.position.y)), Rect2(road.position.x, road.end.y, road.size.x, full.end.y - road.end.y)]
		else:
			sides = [Rect2(full.position, Vector2(road.position.x - full.position.x, full.size.y)), Rect2(road.end.x, road.position.y, full.end.x - road.end.x, road.size.y)]
		for side in sides:
			for piece in cut(side, _roads):
				out.append(_outline(piece))
	return out


## Hay acera entre esos dos puntos, sin ninguna calle por medio.
func clear_sidewalk(from: Vector2, to: Vector2) -> bool:
	for i in 9:
		if _kind(from.lerp(to, i / 8.0)) != 2:
			return false
	return true


func build(parent: Node3D, mats: MaterialLibrary) -> void:
	var top := SurfaceTool.new()
	var edge := SurfaceTool.new()
	var road := SurfaceTool.new()
	for st: SurfaceTool in [top, edge, road]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ix in _xs.size() - 1:
		for iz in _zs.size() - 1:
			var cell := Rect2(_xs[ix], _zs[iz], _xs[ix + 1] - _xs[ix], _zs[iz + 1] - _zs[iz])
			var kind := _kind(cell.get_center())
			if kind == 1:
				_floor(top, cell, LOW)
			elif kind == 2 and _corner_at(cell.get_center()).is_empty():
				_floor(top, cell, TOP)
				_border(parent, top, edge, cell)
	for corner in _corners:
		_round(top, edge, road, corner)
	_show(parent, top, mats.sidewalk)
	_show(parent, edge, mats.kerb)
	_show(parent, road, mats.asphalt)
	for slab in slabs():
		parent.add_child(_steps(slab))


## Anillo de acera alrededor de una glorieta, abierto por donde entran las calles.
func ring(parent: Node3D, mats: MaterialLibrary, center: Vector2, inner: float, width: float) -> void:
	const PARTS := 72
	var top := SurfaceTool.new()
	var edge := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PARTS:
		var a := Vector2.from_angle(TAU * float(i) / PARTS)
		var b := Vector2.from_angle(TAU * float(i + 1) / PARTS)
		var points := PackedVector2Array([center + a * inner, center + a * (inner + width), center + b * (inner + width), center + b * inner])
		if Array(points).any(_on_road):
			continue
		_fan(top, points, TOP)
		_kerb(edge, points[0], points[3], (a + b).normalized(), inner * TAU / PARTS * float(i))
		var far := inner + width + FALL
		var fall := [points[1], points[2], center + b * far, center + a * far]
		_quad(top, [Vector3(fall[0].x, TOP, fall[0].y), Vector3(fall[1].x, TOP, fall[1].y), Vector3(fall[2].x, LOW - 0.004, fall[2].y), Vector3(fall[3].x, LOW - 0.004, fall[3].y)], Vector3.UP, [])
		parent.add_child(_steps(points))
	_show(parent, top, mats.sidewalk)
	_show(parent, edge, mats.kerb)


static func _keep(out: Array[Rect2], from: Vector2, to: Vector2) -> void:
	if to.x - from.x > 0.01 and to.y - from.y > 0.01:
		out.append(Rect2(from, to - from))


func _area(data: Dictionary) -> Rect2:
	return Rect2(float(data.get("x", 0)), float(data.get("z", 0)), float(data.get("w", 10)), float(data.get("h", 10)))


func _on_road(at: Vector2) -> bool:
	return _roads.any(func(rect: Rect2) -> bool: return rect.has_point(at))


## 0 nada, 1 losas a ras de suelo, 2 acera, 3 calzada.
func _kind(at: Vector2) -> int:
	if _on_road(at):
		return 3
	if _raised.any(func(rect: Rect2) -> bool: return rect.has_point(at)):
		return 2
	return 1 if _around.any(func(rect: Rect2) -> bool: return rect.has_point(at)) else 0


## Esquinas de manzana entre dos calles: `at` es el vértice y `into` apunta hacia la acera.
func _find_corners() -> void:
	for i in _roads.size():
		for j in range(i + 1, _roads.size()):
			var hit := _roads[i].intersection(_roads[j])
			if not hit.has_area():
				continue
			for into: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var at := Vector2(hit.position.x if into.x < 0.0 else hit.end.x, hit.position.y if into.y < 0.0 else hit.end.y)
				var radius := minf(CORNER, minf(_width(i), _width(j)))
				# Sólo si las dos calles siguen por ese lado: si no, no hay esquina.
				if _kind(at + into * 0.1) == 2 and _on_road(at + into * Vector2(0.1, -0.1)) and _on_road(at + into * Vector2(-0.1, 0.1)):
					_corners.append({"at": at, "into": into, "radius": radius})


func _width(i: int) -> float:
	return maxf(_raised[i].size.x - _roads[i].size.x, _raised[i].size.y - _roads[i].size.y) * 0.5


func _corner_at(at: Vector2) -> Dictionary:
	for corner in _corners:
		var gap: Vector2 = (at - corner.at) * corner.into
		if gap.x > 0.0 and gap.y > 0.0 and gap.x < corner.radius and gap.y < corner.radius:
			return corner
	return {}


func _find_cuts() -> void:
	var xs := {}
	var zs := {}
	for rect: Rect2 in _roads + _raised + _around:
		for at: Vector2 in [rect.position, rect.end]:
			xs[snappedf(at.x, 0.01)] = true
			zs[snappedf(at.y, 0.01)] = true
	for corner in _corners:
		var far: Vector2 = corner.at + corner.into * corner.radius
		xs[snappedf(far.x, 0.01)] = true
		zs[snappedf(far.y, 0.01)] = true
	_xs = PackedFloat32Array(xs.keys())
	_zs = PackedFloat32Array(zs.keys())
	_xs.sort()
	_zs.sort()


## Contorno de un tramo, con el arco en las esquinas que dan a un cruce.
func _outline(rect: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var around := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		var at: Vector2 = around[i]
		var found := {}
		for corner in _corners:
			if at.distance_to(corner.at) < 0.02:
				found = corner
		if found.is_empty():
			out.append(at)
			continue
		var arc := _arc(found)
		if arc[0].distance_squared_to(around[(i + 3) % 4]) > arc[-1].distance_squared_to(around[(i + 3) % 4]):
			arc.reverse()
		out.append_array(arc)
	return out


func _arc(corner: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	var middle: Vector2 = corner.at + corner.into * corner.radius
	for i in ARC + 1:
		var turn := PI * 0.5 * float(i) / ARC
		out.append(middle - corner.into * Vector2(cos(turn), sin(turn)) * corner.radius)
	return out


func _round(top: SurfaceTool, edge: SurfaceTool, road: SurfaceTool, corner: Dictionary) -> void:
	var middle: Vector2 = corner.at + corner.into * corner.radius
	var arc := _arc(corner)
	var run := 0.0
	for i in ARC:
		_fan(top, PackedVector2Array([middle, arc[i], arc[i + 1]]), TOP)
		_fan(road, PackedVector2Array([corner.at, arc[i], arc[i + 1]]), ROAD, 1.0 / ASPHALT)
		_kerb(edge, arc[i], arc[i + 1], arc[i].lerp(arc[i + 1], 0.5).direction_to(middle), run)
		run += arc[i].distance_to(arc[i + 1])


## Bordillo donde la casilla da a la calzada; caída suave donde da al suelo.
func _border(parent: Node3D, top: SurfaceTool, edge: SurfaceTool, cell: Rect2) -> void:
	var p := cell.position
	var e := cell.end
	var around := [
		[p, Vector2(e.x, p.y), Vector2.DOWN],
		[Vector2(p.x, e.y), e, Vector2.UP],
		[p, Vector2(p.x, e.y), Vector2.RIGHT],
		[Vector2(e.x, p.y), e, Vector2.LEFT],
	]
	for line: Array in around:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var into: Vector2 = line[2]
		var beyond := _kind(a.lerp(b, 0.5) - into * 0.05)
		if beyond == 3:
			_kerb(edge, a, b, into, a.x if into.x == 0.0 else a.y)
		elif beyond != 2:
			_slope(top, a, b, -into)
			parent.add_child(_steps(PackedVector2Array(), [Vector3(a.x, TOP, a.y), Vector3(b.x, TOP, b.y), Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x - into.x * FALL, LOW, b.y - into.y * FALL), Vector3(a.x - into.x * FALL, LOW, a.y - into.y * FALL)]))


func _kerb(st: SurfaceTool, a: Vector2, b: Vector2, into: Vector2, run: float) -> void:
	const LIP := 0.012
	var u0 := run
	var u1 := run + a.distance_to(b)
	var face := [Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y), Vector3(b.x, TOP + LIP, b.y), Vector3(a.x, TOP + LIP, a.y)]
	_quad(st, face, Vector3(-into.x, 0.0, -into.y), [Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.22), Vector2(u0, 0.22)])
	var c := b + into * KERB
	var d := a + into * KERB
	var lid := [Vector3(a.x, TOP + LIP, a.y), Vector3(b.x, TOP + LIP, b.y), Vector3(c.x, TOP + LIP, c.y), Vector3(d.x, TOP + LIP, d.y)]
	_quad(st, lid, Vector3.UP, [Vector2(u0, 0.22), Vector2(u1, 0.22), Vector2(u1, 0.46), Vector2(u0, 0.46)])


func _slope(st: SurfaceTool, a: Vector2, b: Vector2, out: Vector2) -> void:
	var c := b + out * FALL
	var d := a + out * FALL
	_quad(st, [Vector3(a.x, TOP, a.y), Vector3(b.x, TOP, b.y), Vector3(c.x, LOW - 0.004, c.y), Vector3(d.x, LOW - 0.004, d.y)], Vector3(out.x * (TOP - LOW), FALL, out.y * (TOP - LOW)).normalized(), [])


func _floor(st: SurfaceTool, cell: Rect2, height: float) -> void:
	_fan(st, PackedVector2Array([cell.position, Vector2(cell.end.x, cell.position.y), cell.end, Vector2(cell.position.x, cell.end.y)]), height)


func _fan(st: SurfaceTool, points: PackedVector2Array, height: float, scale: float = 1.0) -> void:
	for i in range(1, points.size() - 1):
		var three := [points[0], points[i], points[i + 1]]
		# En Godot la cara buena es la que gira como las agujas del reloj.
		if (three[1] - three[0]).cross(three[2] - three[0]) < 0.0:
			three = [points[0], points[i + 1], points[i]]
		for at: Vector2 in three:
			st.set_normal(Vector3.UP)
			st.set_uv(at * scale)
			st.add_vertex(Vector3(at.x, height, at.y))


func _quad(st: SurfaceTool, four: Array, normal: Vector3, uvs: Array) -> void:
	var order := [0, 1, 2, 0, 2, 3]
	if ((four[1] - four[0]) as Vector3).cross(four[2] - four[0]).dot(normal) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for i: int in order:
		st.set_normal(normal)
		st.set_uv(uvs[i] if not uvs.is_empty() else Vector2.ZERO)
		st.add_vertex(four[i])


func _show(parent: Node3D, st: SurfaceTool, material: Material) -> void:
	st.index()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = material
	node.add_to_group("pavement")
	parent.add_child(node)


## Suelo pisable con bordes en rampa: se sube a la acera andando, sin escalón.
static func _steps(outline: PackedVector2Array, extra: Array = []) -> StaticBody3D:
	var points := PackedVector3Array(extra)
	for at in outline:
		points.append(Vector3(at.x, TOP, at.y))
	for wide in Geometry2D.offset_polygon(outline, RAMP, Geometry2D.JOIN_MITER) if outline.size() > 2 else []:
		for at: Vector2 in wide:
			points.append(Vector3(at.x, 0.0, at.y))
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var shape := CollisionShape3D.new()
	shape.shape = hull
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WALKWAY
	body.collision_mask = 0
	body.add_child(shape)
	return body
