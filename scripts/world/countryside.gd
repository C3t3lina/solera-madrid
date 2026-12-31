class_name Countryside
extends RefCounted
## El campo que rodea Solera: caminos de tierra, cipreses y olivares. Datos en "countryside" de data/city_layout.json.

var _mats: MaterialLibrary


func _init(mats: MaterialLibrary) -> void:
	_mats = mats


func build(parent: Node3D, data: Dictionary, grove: TreeKit) -> void:
	if data.is_empty():
		return
	var earth := Mason.skin(_mats.stucco, Color(1.35, 1.05, 0.72), 0.3)
	var m := Mason.new()
	for path: Dictionary in data.get("paths", []):
		var points: Array = path.points
		var wide := float(path.get("width", 4.0))
		for i in points.size():
			var here := Vector3(points[i][0], 0.0, points[i][1])
			# El disco tapa la junta entre tramos; va un pelo más bajo para no parpadear.
			m.column(here, wide * 0.5, wide * 0.5, 0.034, earth, 24)
			if i > 0:
				var back := Vector3(points[i - 1][0], 0.0, points[i - 1][1])
				var run := here - back
				m.box((here + back) * 0.5, Vector3(wide, 0.04, run.length()), earth, atan2(run.x, run.z))
	for pad: Array in data.get("pads", []):
		m.box(Vector3(pad[0], 0.0, pad[1]), Vector3(pad[2], 0.03, pad[3]), earth)
	m.commit(parent)
	var spots: Array[Vector3] = []
	for row: Dictionary in data.get("cypress", []):
		var a := Vector3(row.from[0], 0, row.from[1])
		var b := Vector3(row.to[0], 0, row.to[1])
		var count := int(row.count)
		for i in count:
			spots.append(a.lerp(b, float(i) / maxi(1, count - 1)))
	_cypresses(parent, spots, grove)
	_palms(parent, data.get("palms", []))
	var turn := 900
	for field: Dictionary in data.get("groves", []):
		for x in int(field.columns):
			for z in int(field.rows):
				var step := float(field.step)
				turn += 1
				grove.plant(parent, str(field.species), Vector3(field.at[0] + x * step, 0, field.at[1] + z * step), turn, float(field.get("grow", 1.0)))


func _cypresses(parent: Node3D, spots: Array[Vector3], grove: TreeKit) -> void:
	if spots.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = _cypress(_foliage(grove))
	multi.instance_count = spots.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var body := StaticBody3D.new()
	body.collision_layer = Layers.TRUNK
	body.collision_mask = 0
	for i in spots.size():
		var size := rng.randf_range(0.8, 1.2)
		var pose := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rng.randf_range(0.85, 1.1), size, rng.randf_range(0.85, 1.1)))
		multi.set_instance_transform(i, Transform3D(pose, spots[i]))
		var tube := CylinderShape3D.new()
		tube.radius = 0.3
		tube.height = 2.4
		var shape := CollisionShape3D.new()
		shape.shape = tube
		shape.position = spots[i] + Vector3.UP * 1.2
		body.add_child(shape)
	var node := MultiMeshInstance3D.new()
	node.name = "Cipreses"
	node.multimesh = multi
	parent.add_child(node)
	parent.add_child(body)


func _foliage(grove: TreeKit) -> Material:
	var mat := grove.leaves_of("encina").duplicate() as ShaderMaterial
	mat.set_shader_parameter("tint", Color(0.5, 0.68, 0.44))
	return mat


## Un huso oscuro por dentro y ramas con hojas por fuera, que son las que se ven.
func _cypress(leaves: Material) -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var core := SurfaceTool.new()
	core.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in [[0.0, 0.16, 0.14, 1.0], [0.5, 0.2, 0.62, 1.6], [2.1, 0.62, 0.5, 3.2], [5.3, 0.5, 0.05, 3.3]]:
		var tube := CylinderMesh.new()
		tube.bottom_radius = part[1]
		tube.top_radius = part[2]
		tube.height = part[3]
		tube.radial_segments = 10
		tube.rings = 1
		core.append_from(tube, 0, Transform3D(Basis.IDENTITY, Vector3.UP * (part[0] + part[3] * 0.5)))
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.045, 0.07, 0.03)
	dark.roughness = 1.0
	core.set_material(dark)
	var mesh := core.commit()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 420
	for i in count:
		var up := pow(float(i) / count, 1.15)
		var a := i * 2.399963
		var out := Vector3(cos(a), 0, sin(a))
		var wide := 0.72 * minf(1.0, 0.45 + up * 4.0) * pow(1.0 - up, 0.55)
		var size := lerpf(0.62, 0.34, up) * rng.randf_range(0.8, 1.2)
		var base := out * wide * 0.72 + Vector3.UP * (0.45 + up * 8.0)
		var stem := (Vector3.UP + out * rng.randf_range(0.12, 0.42)).normalized() * size * 1.7
		var side := Vector3.UP.cross(out).rotated(Vector3.UP, rng.randf_range(-0.6, 0.6)) * size * 0.6
		var normal := (out + Vector3.UP * 0.35).normalized()
		var shade := Color.WHITE * rng.randf_range(0.75, 1.1)
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(Vector2(corner.x, 1.0 - corner.y))
			st.set_normal(normal)
			st.set_color(shade)
			st.add_vertex(base + side * (corner.x * 2.0 - 1.0) + stem * corner.y)
	st.set_material(leaves)
	return st.commit(mesh)


func _palms(parent: Node3D, spots: Array) -> void:
	if spots.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = _palm()
	multi.instance_count = spots.size()
	var body := StaticBody3D.new()
	body.collision_layer = Layers.TRUNK
	body.collision_mask = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for i in spots.size():
		var at := Vector3(spots[i][0], 0, spots[i][1])
		multi.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.82, 1.2)), at))
		var tube := CylinderShape3D.new()
		tube.radius = 0.28
		tube.height = 2.4
		var shape := CollisionShape3D.new()
		shape.shape = tube
		shape.position = at + Vector3.UP * 1.2
		body.add_child(shape)
	var node := MultiMeshInstance3D.new()
	node.name = "Palmeras"
	node.multimesh = multi
	parent.add_child(node)
	parent.add_child(body)


## Tronco anillado y palmas arqueadas con sus hojuelas.
func _palm() -> Mesh:
	var m := Mason.new()
	var bark := HomeKit.paint(Color(0.36, 0.26, 0.17), 1.0)
	var top := Vector3.ZERO
	for i in 18:
		top = Vector3(0.012 * i * i * 0.1, i * 0.4, 0)
		m.column(top, 0.2 - i * 0.003, 0.25 - i * 0.004, 0.42, bark, 9)
	top += Vector3.UP * 0.4
	for i in 7:
		m.ball(top + Vector3(cos(i * 0.9) * 0.26, -0.2 - (i % 3) * 0.1, sin(i * 0.9) * 0.26), Vector3(0.1, 0.14, 0.1), HomeKit.paint(Color(0.62, 0.32, 0.08), 0.8))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for f in 26:
		var yaw := f * 2.399963
		var lift := lerpf(1.15, -0.35, f / 25.0)
		var out := Vector3(cos(yaw), 0, sin(yaw))
		var side := Vector3.UP.cross(out)
		var long := rng.randf_range(2.6, 3.2)
		var tone := Color(0.17, 0.3, 0.09).lerp(Color(0.34, 0.36, 0.14), clampf(f / 25.0, 0.0, 1.0) * 0.7)
		var spine := func(t: float) -> Vector3: return top + out * long * t * cos(lift * 0.6) + Vector3.UP * (sin(lift) * long * t - 1.5 * t * t)
		for n in 24:
			var t := (n + 1.5) / 25.0
			var root: Vector3 = spine.call(t)
			var along: Vector3 = (spine.call(t + 0.03) - root).normalized()
			var reach := 0.62 * sin(PI * clampf(t * 0.92 + 0.06, 0.0, 1.0)) + 0.1
			for s: float in [-1.0, 1.0]:
				var tip := root + (side * s + along * 0.75 + Vector3.DOWN * 0.3).normalized() * reach
				var up := (Vector3.UP + side * s * 0.4).normalized()
				st.set_color(tone * rng.randf_range(0.8, 1.2))
				for corner: Vector3 in [root - along * 0.035, tip, root + along * 0.05]:
					st.set_normal(up)
					st.add_vertex(corner)
	var green := StandardMaterial3D.new()
	green.vertex_color_use_as_albedo = true
	green.vertex_color_is_srgb = true
	green.roughness = 0.7
	green.cull_mode = BaseMaterial3D.CULL_DISABLED
	green.backlight_enabled = true
	green.backlight = Color(0.16, 0.2, 0.05)
	st.set_material(green)
	var trunk := Node3D.new()
	m.commit(trunk)
	var mesh := st.commit()
	for part: MeshInstance3D in trunk.get_children():
		var extra := SurfaceTool.new()
		extra.append_from(part.mesh, 0, Transform3D.IDENTITY)
		extra.set_material(part.material_override)
		extra.commit(mesh)
	trunk.free()
	return mesh
