class_name Mason
extends RefCounted
## Cantería por código: cajas, columnas, arcos y frontones que acaban en una malla por material.
## Los materiales van con textura triplanar, así que las piezas no necesitan UV.

var _parts: Dictionary = {} ## Material -> SurfaceTool.


static func skin(base: StandardMaterial3D, tint: Color, scale: float = 0.45) -> StandardMaterial3D:
	var mat := base.duplicate() as StandardMaterial3D
	mat.albedo_color = tint
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * scale
	return mat


## `at` es el centro de la base, no el del bloque.
func box(at: Vector3, size: Vector3, mat: Material, turn: float = 0.0) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add(mesh, Transform3D(Basis(Vector3.UP, turn), at + Vector3.UP * size.y * 0.5), mat)


## Barra entre dos puntos, de sección cuadrada.
func bar(a: Vector3, b: Vector3, thick: float, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(thick, a.distance_to(b), thick)
	_add(mesh, Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5), mat)


## Repite un módulo sin volver a levantarlo pieza a pieza: `make` recibe un Mason vacío.
func repeat(make: Callable, poses: Array) -> void:
	var module := Mason.new()
	make.call(module)
	for mat: Material in module._parts:
		var mesh := (module._parts[mat] as SurfaceTool).commit()
		for pose: Transform3D in poses:
			_tool(mat).append_from(mesh, 0, pose)


## Arco de dovelas alternas. `sweep` mayor que PI lo cierra en herradura.
func striped_arch(center: Vector3, half: float, spring: float, thick: float, depth: float, one: Material, two: Material, sweep: float = PI, count: int = 13) -> void:
	for i in count:
		var a := PI * 0.5 - sweep * 0.5 + sweep * (i + 0.5) / count
		var mesh := BoxMesh.new()
		mesh.size = Vector3(thick, sweep * (half + thick * 0.5) / count * 1.03, depth)
		_add(mesh, Transform3D(Basis(Vector3.BACK, a), center + Vector3(cos(a) * (half + thick * 0.5), spring + sin(a) * (half + thick * 0.5), 0)), one if i % 2 == 0 else two)


func column(at: Vector3, bottom: float, top: float, height: float, mat: Material, sides: int = 16) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	_add(mesh, Transform3D(Basis.IDENTITY, at + Vector3.UP * height * 0.5), mat)


func ball(at: Vector3, radius: Vector3, mat: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 18
	mesh.rings = 9
	_add(mesh, Transform3D(Basis.from_scale(radius), at), mat)


## Macizo sobre un arco de medio punto: del intradós hasta `top`. El hueco va a lo largo de X.
func spandrel(center: Vector3, half: float, spring: float, top: float, depth: float, mat: Material) -> void:
	var steps := 14
	for i in steps:
		var a := PI * i / steps
		var b := PI * (i + 1) / steps
		var p := Vector2(cos(a) * half, spring + sin(a) * half)
		var q := Vector2(cos(b) * half, spring + sin(b) * half)
		for side: float in [-1.0, 1.0]:
			var z := side * depth * 0.5
			var n := Vector3(0, 0, side)
			_quad(center, [Vector3(p.x, p.y, z), Vector3(q.x, q.y, z), Vector3(q.x, top, z), Vector3(p.x, top, z)], n, mat)
		var mid := (a + b) * 0.5
		_quad(center, [Vector3(p.x, p.y, -depth * 0.5), Vector3(q.x, q.y, -depth * 0.5), Vector3(q.x, q.y, depth * 0.5), Vector3(p.x, p.y, depth * 0.5)], Vector3(-cos(mid), -sin(mid), 0), mat)


## Rosca del arco: un anillo de dovelas que sobresale del muro.
func archivolt(center: Vector3, half: float, spring: float, thick: float, depth: float, mat: Material) -> void:
	for i in 13:
		var a := PI * (i + 0.5) / 13.0
		var mesh := BoxMesh.new()
		mesh.size = Vector3(thick, PI * (half + thick * 0.5) / 13.0 * 1.02, depth)
		_add(mesh, Transform3D(Basis(Vector3.BACK, a), center + Vector3(cos(a) * (half + thick * 0.5), spring + sin(a) * (half + thick * 0.5), 0)), mat)


## Frontón triangular apoyado en `at`.
func pediment(at: Vector3, width: float, height: float, depth: float, mat: Material) -> void:
	var a := Vector3(-width * 0.5, 0, 0)
	var b := Vector3(width * 0.5, 0, 0)
	var c := Vector3(0, height, 0)
	var z := Vector3(0, 0, depth * 0.5)
	_quad(at, [a + z, b + z, c + z, c + z], Vector3.BACK, mat)
	_quad(at, [a - z, b - z, c - z, c - z], Vector3.FORWARD, mat)
	_quad(at, [a - z, a + z, c + z, c - z], Vector3(-height, width * 0.5, 0).normalized(), mat)
	_quad(at, [b - z, b + z, c + z, c - z], Vector3(height, width * 0.5, 0).normalized(), mat)
	_quad(at, [a - z, a + z, b + z, b - z], Vector3.DOWN, mat)


## Bloque con las caras inclinadas (talud), como los muros egipcios.
func battered(at: Vector3, base: Vector2, top: Vector2, height: float, mat: Material) -> void:
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, -0.5)]:
		low.append(Vector3(corner.x * base.x, 0, corner.y * base.y))
		high.append(Vector3(corner.x * top.x, height, corner.y * top.y))
	for i in 4:
		var j := (i + 1) % 4
		var out := (low[i] + low[j]).normalized()
		_quad(at, [low[i], low[j], high[j], high[i]], out, mat)
	_quad(at, high, Vector3.UP, mat)
	_quad(at, low, Vector3.DOWN, mat)


## Cornisa curva egipcia (gola) alrededor de un bloque de `size`.
func cavetto(at: Vector3, size: Vector2, height: float, flare: float, mat: Material) -> void:
	for i in 5:
		var out := flare * (1.0 - cos(PI * 0.5 * (i + 1) / 5.0))
		box(at + Vector3.UP * height * i / 5.0, Vector3(size.x + out * 2.0, height / 5.0 + 0.002, size.y + out * 2.0), mat)
	box(at + Vector3.UP * height, Vector3(size.x + flare * 2.0, height * 0.22, size.y + flare * 2.0), mat)


func commit(parent: Node3D, reach: float = 0.0) -> void:
	for mat: Material in _parts:
		var node := MeshInstance3D.new()
		node.mesh = (_parts[mat] as SurfaceTool).commit()
		node.material_override = mat
		if reach > 0.0:
			node.visibility_range_end = reach
		parent.add_child(node)
	_parts = {}


static func solid(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = at + Vector3.UP * size.y * 0.5
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	parent.add_child(body)


## Foco de suelo que baña la piedra de noche. DayNight lo enciende con las farolas.
static func uplight(parent: Node3D, at: Vector3, toward: Vector3, energy: float, reach: float, color: Color = Color(1.0, 0.8, 0.55)) -> void:
	var light := SpotLight3D.new()
	light.light_color = color
	light.spot_range = reach
	light.spot_angle = 48.0
	light.light_energy = 0.0
	light.visible = false
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 110.0
	light.distance_fade_length = 30.0
	light.set_meta("night_energy", energy)
	light.add_to_group("night_light")
	var way := (toward - at).normalized()
	light.transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT), at)
	parent.add_child(light)


func _tool(mat: Material) -> SurfaceTool:
	if not _parts.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_parts[mat] = st
	return _parts[mat]


func _add(mesh: Mesh, pose: Transform3D, mat: Material) -> void:
	_tool(mat).append_from(mesh, 0, pose)


func _quad(at: Vector3, points: Array, normal: Vector3, mat: Material) -> void:
	var p: Array = points.duplicate()
	# Godot dibuja la cara cuyos vértices van en el sentido de las agujas vistos desde fuera.
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(normal) > 0.0:
		p.reverse()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	for point: Vector3 in p:
		vertices.append(at + point)
		normals.append(normal)
		uvs.append(Vector2.ZERO)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_add(mesh, Transform3D.IDENTITY, mat)
