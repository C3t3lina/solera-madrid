class_name MotoModel
extends Node3D
## Moto naked inventada, hecha entera con mallas de código: chasis, motor, depósito, horquilla y ruedas.
## El morro mira a -Z y el suelo está en Y = 0.

const AXLE := 0.7
const R := 0.31

static var _plain: Dictionary = {}

## Todo lo que se tumba en las curvas.
var lean := Node3D.new()
var seat := Vector3(0, 0.86, 0.22)
var _fork := Node3D.new()
var _front := Node3D.new()
var _rear := Node3D.new()
var _stand := Node3D.new()
var _paint: StandardMaterial3D
var _head: StandardMaterial3D
var _tail: StandardMaterial3D
var _parts: Dictionary = {}


func build(color: Color, seed: int) -> void:
	add_child(lean)
	_paint = MaterialLibrary.new().car_paint(color)
	_paint.metallic = 0.45
	_head = _lamp(Color(1.0, 0.96, 0.88))
	_tail = _lamp(Color(1.0, 0.06, 0.04))
	_chassis()
	_commit(lean)
	_fork.position = Vector3(0, 0.0, 0.0)
	lean.add_child(_fork)
	_steering()
	_commit(_fork)
	_front.position = Vector3(0, R, -AXLE)
	_fork.add_child(_front)
	_wheel(0.062, 0.14)
	_commit(_front)
	_rear.position = Vector3(0, R, AXLE)
	lean.add_child(_rear)
	_wheel(0.085, 0.11)
	_commit(_rear)
	_stand.position = Vector3(-0.11, 0.42, 0.2)
	lean.add_child(_stand)
	_tube(Vector3.ZERO, Vector3(-0.11, -0.4, 0.04), 0.012, "steel")
	_commit(_stand)
	_plate(seed)


func move(spin: float, turn: float, tilt: float, parked: bool) -> void:
	_front.rotate_object_local(Vector3.RIGHT, -spin)
	_rear.rotate_object_local(Vector3.RIGHT, -spin)
	# La dirección gira alrededor de la pipa, inclinada hacia atrás.
	var axis := Vector3(0, 0.92, 0.39).normalized()
	var pivot := Vector3(0, 0.92, -0.45)
	var swing := Basis(axis, clampf(turn, -0.5, 0.5))
	_fork.transform = Transform3D(swing, pivot - swing * pivot)
	lean.rotation.z = tilt
	_stand.rotation.x = 0.0 if parked else -1.35


func shine(brake: bool, on: bool) -> void:
	_tail.emission_energy_multiplier = 5.0 if brake else (1.2 if on else 0.0)
	_head.emission_energy_multiplier = 3.0 if on else 0.0


func burn() -> void:
	_paint.albedo_color = Color(0.05, 0.05, 0.05)
	_paint.roughness = 0.95
	_paint.metallic = 0.0
	_paint.clearcoat_enabled = false


## Puño izquierdo (1) o derecho (-1) visto por quien conduce. El esqueleto llama izquierda a +X mirando a +Z.
func grip(way: float) -> Vector3:
	return _fork.global_transform * Vector3(-way * 0.33, 1.045, -0.27)


## La muñeca queda detrás y por encima del puño.
func wrist(way: float) -> Vector3:
	return grip(way) + lean.global_basis * Vector3(0, 0.055, 0.062)


func peg(way: float) -> Vector3:
	return lean.global_transform * Vector3(-way * 0.2, 0.43, 0.26)


static func helmet() -> Node3D:
	var root := Node3D.new()
	var shell := MeshInstance3D.new()
	shell.mesh = _loft([[-0.16, 0.10, 0.045, 0.06, 2.2], [-0.13, 0.10, 0.10, 0.115, 2.2], [-0.05, 0.11, 0.133, 0.15, 2.2], [0.05, 0.105, 0.135, 0.152, 2.3], [0.12, 0.085, 0.115, 0.13, 2.4], [0.165, 0.06, 0.07, 0.085, 2.4]])
	shell.material_override = _mat("shell")
	root.add_child(shell)
	var visor := MeshInstance3D.new()
	visor.mesh = _loft([[0.02, 0.112, 0.141, 0.05, 2.6], [0.08, 0.112, 0.137, 0.055, 2.6], [0.125, 0.11, 0.121, 0.055, 2.6], [0.162, 0.106, 0.086, 0.05, 2.6], [0.182, 0.104, 0.04, 0.036, 2.4]])
	visor.material_override = _mat("visor")
	root.add_child(visor)
	return root


# --- Piezas -------------------------------------------------------------------

func _chassis() -> void:
	# Depósito y colín pintados; asiento en negro.
	_shape([[-0.42, 0.86, 0.05, 0.05, 2.2], [-0.38, 0.89, 0.115, 0.085, 2.4], [-0.24, 0.915, 0.155, 0.115, 2.5], [-0.1, 0.905, 0.15, 0.115, 2.4], [0.03, 0.865, 0.105, 0.085, 2.3], [0.1, 0.83, 0.075, 0.05, 2.2]], "paint")
	_shape([[0.02, 0.815, 0.09, 0.035, 2.4], [0.1, 0.81, 0.125, 0.04, 2.6], [0.28, 0.805, 0.145, 0.04, 2.8], [0.42, 0.835, 0.13, 0.045, 2.7], [0.52, 0.88, 0.11, 0.045, 2.6], [0.68, 0.905, 0.085, 0.035, 2.5], [0.76, 0.91, 0.03, 0.015, 2.2]], "seat")
	_shape([[0.22, 0.735, 0.07, 0.045, 2.6], [0.4, 0.765, 0.105, 0.05, 2.8], [0.58, 0.83, 0.1, 0.04, 2.7], [0.76, 0.875, 0.07, 0.03, 2.5], [0.83, 0.885, 0.035, 0.018, 2.3]], "paint")
	_box(Vector3(0, 0.868, 0.835), Vector3(0.11, 0.032, 0.02), "tail")
	# Tapas laterales del radiador.
	for way: float in [-1.0, 1.0]:
		_shape([[-0.47, 0.72, 0.012, 0.06, 2.2], [-0.38, 0.74, 0.024, 0.1, 2.4], [-0.24, 0.76, 0.02, 0.075, 2.3], [-0.14, 0.77, 0.008, 0.03, 2.0]], "paint", Vector3(way * 0.15, 0, 0))
	# Chasis de tubo.
	for way: float in [-1.0, 1.0]:
		_tube(Vector3(way * 0.035, 0.84, -0.44), Vector3(way * 0.13, 0.66, -0.1), 0.02, "frame")
		_tube(Vector3(way * 0.13, 0.66, -0.1), Vector3(way * 0.12, 0.44, 0.2), 0.02, "frame")
		_tube(Vector3(way * 0.035, 0.76, -0.43), Vector3(way * 0.11, 0.42, -0.3), 0.017, "frame")
		_tube(Vector3(way * 0.13, 0.66, -0.1), Vector3(way * 0.09, 0.8, 0.55), 0.015, "frame")
		_tube(Vector3(way * 0.12, 0.46, 0.18), Vector3(way * 0.09, 0.76, 0.45), 0.013, "frame")
		# Basculante, amortiguador y estriberas.
		_tube(Vector3(way * 0.1, 0.42, 0.2), Vector3(way * 0.115, R, AXLE), 0.026, "steel")
		_tube(Vector3(way * 0.11, 0.42, 0.24), Vector3(way * 0.235, 0.41, 0.25), 0.012, "rubber")
	_tube(Vector3(0, 0.44, 0.36), Vector3(0, 0.72, 0.28), 0.032, "spring")
	_tube(Vector3(-0.14, R, AXLE), Vector3(0.14, R, AXLE), 0.016, "steel")
	# Motor: cárter, dos tapas redondas y cilindros con aletas.
	_shape([[-0.24, 0.4, 0.1, 0.09, 3.0], [-0.16, 0.4, 0.13, 0.125, 3.2], [0.08, 0.41, 0.135, 0.125, 3.2], [0.2, 0.43, 0.1, 0.09, 3.0]], "engine")
	_tube(Vector3(-0.165, 0.4, 0.05), Vector3(0.165, 0.4, 0.05), 0.088, "cover", 20)
	_tube(Vector3(-0.15, 0.4, -0.13), Vector3(0.15, 0.4, -0.13), 0.062, "cover", 18)
	for i in 7:
		_box(Vector3(0, 0.535 + i * 0.027, -0.17 - i * 0.006), Vector3(0.27, 0.012, 0.2), "engine")
	_box(Vector3(0, 0.62, -0.185), Vector3(0.23, 0.2, 0.15), "cover")
	_box(Vector3(0, 0.6, -0.4), Vector3(0.24, 0.24, 0.035), "seat")
	# Escape por la derecha.
	for way: float in [-0.06, 0.06]:
		_tube(Vector3(way, 0.58, -0.27), Vector3(way, 0.42, -0.36), 0.021, "pipe")
		_tube(Vector3(way, 0.42, -0.36), Vector3(way, 0.27, -0.24), 0.021, "pipe")
		_tube(Vector3(way, 0.27, -0.24), Vector3(0.1, 0.25, 0.14), 0.021, "pipe")
	_tube(Vector3(0.1, 0.25, 0.14), Vector3(0.165, 0.33, 0.32), 0.025, "pipe")
	_tube(Vector3(0.165, 0.33, 0.32), Vector3(0.18, 0.47, 0.76), 0.05, "steel", 18)
	_tube(Vector3(0.18, 0.468, 0.755), Vector3(0.181, 0.475, 0.78), 0.03, "rubber")
	# Cadena, guardabarros trasero y soporte de matrícula.
	_tube(Vector3(-0.1, 0.46, 0.18), Vector3(-0.1, R + 0.09, AXLE), 0.008, "rubber")
	_tube(Vector3(-0.1, 0.36, 0.18), Vector3(-0.1, R - 0.09, AXLE), 0.008, "rubber")
	_arc(AXLE, 0.345, 0.085, -0.25, 1.05, "seat")
	_tube(Vector3(0, 0.83, 0.78), Vector3(0, 0.62, 0.99), 0.014, "seat")


func _steering() -> void:
	for way: float in [-1.0, 1.0]:
		_tube(Vector3(way * 0.095, R, -AXLE), Vector3(way * 0.095, 0.58, -0.585), 0.03, "steel")
		_tube(Vector3(way * 0.095, 0.56, -0.593), Vector3(way * 0.095, 0.99, -0.41), 0.021, "gold")
		# Manillar ancho con puños, manetas y retrovisores.
		_tube(Vector3(way * 0.05, 1.0, -0.4), Vector3(way * 0.17, 1.045, -0.35), 0.012, "frame")
		_tube(Vector3(way * 0.17, 1.045, -0.35), Vector3(way * 0.27, 1.045, -0.3), 0.012, "frame")
		_tube(Vector3(way * 0.27, 1.045, -0.3), Vector3(way * 0.39, 1.043, -0.235), 0.018, "rubber")
		_tube(Vector3(way * 0.24, 1.035, -0.35), Vector3(way * 0.37, 1.03, -0.3), 0.006, "steel")
		_tube(Vector3(way * 0.22, 1.05, -0.33), Vector3(way * 0.29, 1.2, -0.36), 0.006, "frame")
		_shape([[-0.4, 1.22, 0.03, 0.02, 2.4], [-0.38, 1.22, 0.065, 0.04, 2.6], [-0.36, 1.22, 0.067, 0.042, 2.6]], "seat", Vector3(way * 0.31, 0, 0))
		_shape([[-0.361, 1.22, 0.06, 0.036, 2.6], [-0.357, 1.22, 0.06, 0.036, 2.6]], "mirror", Vector3(way * 0.31, 0, 0))
		_box(Vector3(way * 0.17, 0.83, -0.55), Vector3(0.09, 0.022, 0.03), "amber")
	_tube(Vector3(-0.05, 1.0, -0.4), Vector3(0.05, 1.0, -0.4), 0.012, "frame")
	_box(Vector3(0, 0.985, -0.42), Vector3(0.23, 0.03, 0.07), "frame")
	_box(Vector3(0, 0.79, -0.5), Vector3(0.23, 0.03, 0.07), "frame")
	_tube(Vector3(0, 0.76, -0.45), Vector3(0, 0.98, -0.36), 0.03, "frame")
	# Faro redondo y cuadro.
	_shape([[-0.5, 0.88, 0.05, 0.05, 2.0], [-0.55, 0.88, 0.09, 0.09, 2.0], [-0.64, 0.88, 0.105, 0.105, 2.0], [-0.655, 0.88, 0.1, 0.1, 2.0]], "seat")
	_shape([[-0.652, 0.88, 0.094, 0.094, 2.0], [-0.67, 0.88, 0.075, 0.075, 2.0], [-0.678, 0.88, 0.03, 0.03, 2.0]], "head")
	_box(Vector3(0, 1.035, -0.49), Vector3(0.15, 0.085, 0.025), "visor")
	_arc(-AXLE, 0.34, 0.065, -0.95, 0.75, "paint")
	_tube(Vector3(-0.12, R, -AXLE), Vector3(0.12, R, -AXLE), 0.014, "steel")
	_box(Vector3(0.09, R + 0.13, -AXLE + 0.055), Vector3(0.045, 0.085, 0.05), "gold")


## Rueda centrada en su eje. `fat` es el radio del neumático a lo ancho; `disc`, el del freno.
func _wheel(fat: float, disc: float) -> void:
	_ring(R - 0.05, 0.05, fat, "rubber")
	_ring(R - 0.098, 0.014, fat * 0.85, "rim")
	_tube(Vector3(-fat * 0.8, 0, 0), Vector3(fat * 0.8, 0, 0), 0.035, "rim", 14)
	for i in 5:
		var way := Vector3(0, cos(TAU * i / 5.0), sin(TAU * i / 5.0))
		for side: float in [-1.0, 1.0]:
			var skew := Vector3(0, -way.z, way.y) * 0.035 * side
			_tube(way * 0.025 + skew * 0.5, way * (R - 0.095) + skew, 0.0085, "rim", 6)
	_tube(Vector3(0.068, 0, 0), Vector3(0.073, 0, 0), disc, "steel", 28)


func _plate(seed: int) -> void:
	var board := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.2, 0.15, 0.008)
	board.mesh = box
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.92, 0.91, 0.86)
	board.material_override = white
	board.position = Vector3(0, 0.63, 1.0)
	board.rotation.x = -0.35
	var label := Label3D.new()
	label.text = "%04d\nSOL" % ((seed * 37) % 10000)
	label.font_size = 32
	label.outline_size = 0
	label.line_spacing = -10.0
	label.pixel_size = 0.0019
	label.position.z = 0.006
	label.modulate = Color(0.08, 0.09, 0.12)
	label.visibility_range_end = 20.0
	board.add_child(label)
	lean.add_child(board)


# --- Mallas ---------------------------------------------------------------------

func _surface(id: String) -> SurfaceTool:
	if not _parts.has(id):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_parts[id] = st
	return _parts[id]


## Vuelca lo acumulado en una malla por material.
func _commit(parent: Node3D) -> void:
	for id: String in _parts:
		var node := MeshInstance3D.new()
		node.mesh = (_parts[id] as SurfaceTool).commit()
		node.material_override = {"paint": _paint, "head": _head, "tail": _tail}.get(id, _mat(id))
		node.visibility_range_end = 160.0
		parent.add_child(node)
	_parts = {}


func _box(at: Vector3, size: Vector3, id: String) -> void:
	var box := BoxMesh.new()
	box.size = size
	_surface(id).append_from(box, 0, Transform3D(Basis.IDENTITY, at))


func _tube(a: Vector3, b: Vector3, radius: float, id: String, sides: int = 10) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = a.distance_to(b)
	tube.radial_segments = sides
	tube.rings = 0
	_surface(id).append_from(tube, 0, Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5))


func _shape(rows: Array, id: String, at: Vector3 = Vector3.ZERO) -> void:
	_surface(id).append_from(_loft(rows), 0, Transform3D(Basis.IDENTITY, at))


## Anillo alrededor del eje X: `ring` al centro del tubo, `tall` y `wide` su media sección.
func _ring(ring: float, tall: float, wide: float, id: String) -> void:
	var rows: Array = []
	for i in 37:
		var angle := TAU * i / 36.0
		var out := Vector3(0, cos(angle), sin(angle))
		var row: Array = []
		for j in 13:
			var turn := TAU * j / 12.0
			row.append(out * (ring + cos(turn) * tall) + Vector3.RIGHT * sin(turn) * wide)
		rows.append(row)
	_surface(id).append_from(_skin(rows), 0, Transform3D.IDENTITY)


## Guardabarros: una tira curva sobre la rueda, con algo de grosor. Ángulos desde la vertical.
func _arc(axle: float, radius: float, wide: float, from: float, to: float, id: String) -> void:
	var rows: Array = []
	for i in 15:
		var angle := lerpf(from, to, i / 14.0)
		var out := Vector3(0, cos(angle), sin(angle))
		var half := wide * (0.7 + 0.3 * sin(PI * i / 14.0))
		var row: Array = []
		for j in 13:
			var turn := TAU * j / 12.0
			row.append(Vector3(0, R, axle) + out * (radius + cos(turn) * 0.006 - 0.022 * pow(absf(sin(turn)), 3.0)) + Vector3.RIGHT * sin(turn) * half)
		rows.append(row)
	_surface(id).append_from(_skin(rows), 0, Transform3D.IDENTITY)


## Carrocería por secciones a lo largo de Z: [z, y del centro, media anchura, media altura, redondez].
static func _loft(rows: Array) -> ArrayMesh:
	var rings: Array = []
	for row: Array in rows:
		var ring: Array = []
		for j in 25:
			var angle := TAU * j / 24.0
			var bow := 2.0 / float(row[4])
			ring.append(Vector3(signf(sin(angle)) * pow(absf(sin(angle)), bow) * float(row[2]), float(row[1]) + signf(cos(angle)) * pow(absf(cos(angle)), bow) * float(row[3]), float(row[0])))
		rings.append(ring)
	# Tapas: un anillo sin radio en cada punta.
	for tip: int in [0, rows.size() - 1]:
		var cap: Array = []
		cap.resize(25)
		cap.fill(Vector3(0, float(rows[tip][1]), float(rows[tip][0])))
		if tip == 0:
			rings.push_front(cap)
		else:
			rings.push_back(cap)
	return _skin(rings)


## Cose filas de puntos con normales suaves. La cara de fuera la decide el centro de cada fila.
static func _skin(rows: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide: int = rows[0].size()
	var middle := Vector3.ZERO
	for point: Vector3 in rows[rows.size() / 2]:
		middle += point / float(wide)
	var probe: Vector3 = rows[rows.size() / 2][0]
	var u: Vector3 = rows[rows.size() / 2][1] - probe
	var v: Vector3 = rows[rows.size() / 2 + (1 if rows.size() / 2 + 1 < rows.size() else 0)][0] - rows[rows.size() / 2 - 1][0]
	var flip := u.cross(v).dot(probe - middle) < 0.0
	for i in rows.size():
		for j in wide:
			var before := j - 1 if j > 0 else wide - 2
			var after := j + 1 if j < wide - 1 else 1
			var across: Vector3 = rows[i][after] - rows[i][before]
			var along: Vector3 = rows[mini(i + 1, rows.size() - 1)][j] - rows[maxi(i - 1, 0)][j]
			var normal := across.cross(along) * (-1.0 if flip else 1.0)
			if normal.length_squared() < 1e-12:
				normal = (rows[i][j] as Vector3) - (rows[1 if i == 0 else rows.size() - 2][0] as Vector3)
				normal = Vector3(0, 0, signf(normal.z))
			st.set_normal(normal.normalized())
			st.set_uv(Vector2(float(j) / (wide - 1), float(i) / (rows.size() - 1)))
			st.add_vertex(rows[i][j])
	for i in rows.size() - 1:
		for j in wide - 1:
			var a := i * wide + j
			var quad := [a, a + 1, a + wide, a + 1, a + wide + 1, a + wide]
			if not flip:
				quad.reverse()
			for index: int in quad:
				st.add_index(index)
	return st.commit()


static func _lamp(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color.darkened(0.25)
	mat.roughness = 0.12
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.0
	return mat


static func _mat(id: String) -> StandardMaterial3D:
	if _plain.has(id):
		return _plain[id]
	var table := {
		"rubber": [Color(0.035, 0.035, 0.037), 0.88, 0.0], "seat": [Color(0.045, 0.045, 0.05), 0.62, 0.0], "frame": [Color(0.05, 0.052, 0.058), 0.4, 0.6],
		"steel": [Color(0.62, 0.63, 0.65), 0.28, 0.95], "rim": [Color(0.08, 0.08, 0.085), 0.35, 0.8], "engine": [Color(0.17, 0.17, 0.18), 0.5, 0.75],
		"cover": [Color(0.42, 0.42, 0.44), 0.36, 0.9], "pipe": [Color(0.6, 0.52, 0.44), 0.24, 1.0], "gold": [Color(0.72, 0.55, 0.24), 0.28, 0.95],
		"spring": [Color(0.55, 0.1, 0.07), 0.45, 0.3], "mirror": [Color(0.5, 0.55, 0.6), 0.04, 1.0], "amber": [Color(0.85, 0.4, 0.06), 0.25, 0.0],
		"shell": [Color(0.86, 0.85, 0.8), 0.18, 0.1], "visor": [Color(0.02, 0.022, 0.028), 0.06, 0.5],
	}
	var data: Array = table.get(id, [Color(0.1, 0.1, 0.1), 0.8, 0.0])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = data[0]
	mat.roughness = data[1]
	mat.metallic = data[2]
	_plain[id] = mat
	return mat
