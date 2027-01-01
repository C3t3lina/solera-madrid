class_name Meadow
extends Node3D
## El campo vivo: hierba que acompaña a la cámara, matorral, piedras y lomas más allá del mapa.
## Dónde crece lo dice assets/textures/ground/prado.png (tools/bake_ground_mask.gd).

const MASK := "res://assets/textures/ground/prado.png"
const CELL := 9.0
## [distancia, matas por metro cuadrado, briznas por mata, tamaño]
const RINGS := [[15.0, 19.0, 9, 0.95], [34.0, 6.0, 9, 1.15], [76.0, 1.7, 7, 1.75]]
const KINDS := 3
const SCRUB_CELL := 40.0

var _mask: Image
var _size := Vector2i(640, 640)
var _density := -1.0
var _rings: Array = [] # Por anillo: {nodes, meshes, reach}
var _home := Vector2i(99999, 99999)
var _grass: ShaderMaterial
var _bushes: Array = []


func setup(mats: MaterialLibrary, grove: TreeKit) -> void:
	name = "Prado"
	add_to_group("meadow")
	var picture := load(MASK) as Texture2D
	if picture == null:
		return
	_mask = picture.get_image()
	_size = _mask.get_size()
	_grass = ShaderMaterial.new()
	_grass.shader = load("res://shaders/meadow.gdshader")
	_grass.set_shader_parameter("mask", picture)
	_grass.set_shader_parameter("field_size", Vector2(_size))
	for key: String in ["blades", "stains", "lush", "dry", "thirst"]:
		var value: Variant = mats.field.get_shader_parameter(key)
		if value != null:
			_grass.set_shader_parameter(key, value)
	mats.field.set_shader_parameter("mask", picture)
	mats.field.set_shader_parameter("field_size", Vector2(_size))
	mats.field.set_shader_parameter("wild", 1.0)
	_scatter(mats, grove)
	_hills(mats, grove)


## Zonas sin choque que tampoco son campo: caminos de tierra, explanadas y el parque regado.
static func closed(city: Dictionary) -> Array:
	var out: Array = []
	var land: Dictionary = city.get("countryside", {})
	for path: Dictionary in land.get("paths", []):
		for i in range(1, path.points.size()):
			out.append([Vector2(path.points[i - 1][0], path.points[i - 1][1]), Vector2(path.points[i][0], path.points[i][1]), float(path.width) * 0.5 + 0.3])
	for pad: Array in land.get("pads", []):
		out.append([Rect2(pad[0] - pad[2] * 0.5, pad[1] - pad[3] * 0.5, pad[2], pad[3]).grow(0.3)])
	var ring: Dictionary = city.get("roundabout", {})
	if not ring.is_empty():
		var hub := Vector2(ring.center[0], ring.center[1])
		out.append([hub, hub + Vector2(0.01, 0.0), float(ring.outer) + 5.0])
	# El zoco y la calle azul están empedrados de lado a lado.
	for spot: Dictionary in city.get("landmarks", []):
		var paved: Array = {"zoco": [30.0, -13.0, 13.0], "chauen": [26.0, -4.0, 38.0], "riad": [16.0, -8.0, 8.0]}.get(str(spot.kind), [])
		if not paved.is_empty():
			out.append([Rect2(spot.position[0] - paved[0] * 0.5, spot.position[2] + paved[1], paved[0], paved[2] - paved[1])])
	for key: String in ["park", "plaza"]:
		var area: Dictionary = city.get(key, {})
		if not area.is_empty():
			out.append([Rect2(area.x, area.z, area.w, area.h)])
	for area: Dictionary in city.get("parks", []):
		var rect := Rect2(area.x, area.z, area.w, area.h)
		out.append([Rect2(rect.get_center().x - 1.7, rect.position.y, 3.4, rect.size.y)])
		out.append([Rect2(rect.position.x, rect.get_center().y - 1.7, rect.size.x, 3.4)])
	return out


## `zone` es [rectángulo] o [desde, hasta, radio].
static func inside(zone: Array, at: Vector2) -> bool:
	if zone.size() == 1:
		return (zone[0] as Rect2).has_point(at)
	return Geometry2D.get_closest_point_to_segment(at, zone[0], zone[1]).distance_to(at) < float(zone[2])


func open_at(at: Vector2) -> bool:
	var x := floori(at.x + _size.x * 0.5)
	var z := floori(at.y + _size.y * 0.5)
	return _mask != null and x >= 0 and z >= 0 and x < _size.x and z < _size.y and _mask.get_pixel(x, z).r > 0.5


func _process(_delta: float) -> void:
	if _mask == null:
		return
	var wanted := float(GraphicsSettings.current.get("meadow", 0.6))
	if not is_equal_approx(wanted, _density):
		_grow(wanted)
	var view := get_viewport().get_camera_3d()
	if view == null or _rings.is_empty():
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		_grass.set_shader_parameter("walker", player.global_position)
	var here := Vector2i(floori(view.global_position.x / CELL), floori(view.global_position.z / CELL))
	if here != _home:
		follow(here)


## Coloca las parcelas alrededor de una casilla. Cada casilla del mundo lleva siempre la misma hierba.
func follow(here: Vector2i) -> int:
	_home = here
	var shown := 0
	for ring: Dictionary in _rings:
		var used := 0
		for step: Vector2i in ring.steps:
			var cell: Vector2i = here + step
			if not _any_open(cell):
				continue
			var node: MultiMeshInstance3D = ring.nodes[used]
			node.multimesh = ring.meshes[posmod(cell.x * 7 + cell.y * 13, KINDS)]
			node.position = Vector3((cell.x + 0.5) * CELL, 0.0, (cell.y + 0.5) * CELL)
			node.visible = true
			used += 1
		for i in range(used, ring.nodes.size()):
			(ring.nodes[i] as Node3D).visible = false
		shown += used
	return shown


func _any_open(cell: Vector2i) -> bool:
	for a in 4:
		for b in 4:
			if open_at((Vector2(cell) + Vector2(a + 0.5, b + 0.5) / 4.0) * CELL):
				return true
	return false


func _grow(density: float) -> void:
	_density = density
	for ring: Dictionary in _rings:
		for node: Node in ring.nodes:
			node.queue_free()
	_rings = []
	_home = Vector2i(99999, 99999)
	for node: GeometryInstance3D in _bushes:
		node.visible = density > 0.0
	if density <= 0.0:
		return
	var inner := 0.0
	for n in RINGS.size():
		var spec: Array = RINGS[n]
		var outer := float(spec[0]) * lerpf(0.75, 1.25, clampf(density / 1.6, 0.0, 1.0))
		var ring := {"nodes": [], "meshes": [], "steps": []}
		var tuft := _tuft(int(spec[2]), n)
		for kind in KINDS:
			ring.meshes.append(_patch(tuft, int(CELL * CELL * float(spec[1]) * density), float(spec[3]), n * 10 + kind))
		var span := ceili(outer / CELL)
		for x in range(-span, span + 1):
			for z in range(-span, span + 1):
				var far := Vector2(x, z).length() * CELL
				if far <= outer and (n == 0 or far > inner - CELL):
					ring.steps.append(Vector2i(x, z))
		for _i in ring.steps.size():
			var node := MultiMeshInstance3D.new()
			node.material_override = _grass
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			node.visible = false
			node.set_instance_shader_parameter("near_edge", 0.0 if n == 0 else inner)
			node.set_instance_shader_parameter("far_edge", outer - CELL * 0.7)
			add_child(node)
			ring.nodes.append(node)
		_rings.append(ring)
		inner = outer - CELL * 0.7


func _patch(tuft: Mesh, count: int, size: float, seed: int) -> MultiMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 400 + seed
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = tuft
	multi.instance_count = count
	multi.custom_aabb = AABB(Vector3(-CELL * 0.6, -0.1, -CELL * 0.6), Vector3(CELL * 1.2, 1.1, CELL * 1.2))
	for i in count:
		var scale := size * rng.randf_range(0.65, 1.2)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(scale, scale * rng.randf_range(0.7, 1.25), scale))
		multi.set_instance_transform(i, Transform3D(basis, Vector3(rng.randf_range(-0.5, 0.5) * CELL, 0, rng.randf_range(-0.5, 0.5) * CELL)))
	return multi


## Briznas curvadas. UV.x lleva el lado (-1 a 1) y UV.y la altura: el grosor lo pone el sombreador según la distancia.
func _tuft(blades: int, seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 50 + seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in blades:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * (float(i) + rng.randf()) / blades)
		var side := out.cross(Vector3.UP)
		var root := out * rng.randf_range(0.02, 0.17)
		var tall := rng.randf_range(0.14, 0.34)
		var lean := rng.randf_range(0.25, 0.75)
		var tone := rng.randf()
		var spine := func(t: float) -> Vector3: return root + out * tall * lean * t * t + Vector3.UP * tall * (t - 0.22 * lean * t * t)
		var levels := [0.0, 0.5, 1.0]
		for k in 2:
			var a := float(levels[k])
			var b := float(levels[k + 1])
			var corners := [[a, -1.0], [a, 1.0], [b, 1.0], [a, -1.0], [b, 1.0], [b, -1.0]] if k == 0 else [[a, -1.0], [a, 1.0], [b, 0.0]]
			for corner: Array in corners:
				st.set_uv(Vector2(corner[1], corner[0]))
				st.set_uv2(Vector2(tone, 0.0))
				st.set_normal(side)
				st.add_vertex(spine.call(corner[0]))
	return st.commit()


## Tomillos, retamas y piedras: sitios fijos, agrupados por parcelas grandes.
func _scatter(mats: MaterialLibrary, grove: TreeKit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2811
	var thyme := grove.leaves_of("olivo").duplicate() as ShaderMaterial
	thyme.set_shader_parameter("tint", Color(0.8, 0.78, 0.68))
	thyme.set_shader_parameter("through", Color(0.3, 0.33, 0.16))
	thyme.set_shader_parameter("wind", 0.02)
	thyme.set_shader_parameter("clear_near", 0.3)
	thyme.set_shader_parameter("clear_far", 0.9)
	var broom := thyme.duplicate() as ShaderMaterial
	broom.set_shader_parameter("tint", Color(0.62, 0.7, 0.42))
	var rock := StandardMaterial3D.new()
	rock.albedo_texture = load("res://assets/textures/stone/color.jpg")
	rock.normal_enabled = true
	rock.normal_texture = load("res://assets/textures/stone/normal.jpg")
	rock.uv1_triplanar = true
	rock.uv1_world_triplanar = true
	rock.uv1_scale = Vector3.ONE * 0.6
	rock.albedo_color = Color(1.18, 1.22, 1.2)
	rock.roughness = 0.95
	# [malla, material, por hectárea, tamaño mínimo, máximo, alcance]
	var things := [
		[_bush(26, 0.42, 0.4, 0.2), thyme, 95.0, 0.7, 1.5, 95.0],
		[_bush(46, 0.55, 1.0, 0.34), broom, 22.0, 0.8, 1.5, 150.0],
		[_rock(3), rock, 60.0, 0.12, 0.42, 70.0],
		[_rock(8), rock, 7.0, 0.5, 1.0, 150.0],
	]
	for x in ceili(_size.x / SCRUB_CELL):
		for z in ceili(_size.y / SCRUB_CELL):
			var corner := Vector2(x, z) * SCRUB_CELL - Vector2(_size) * 0.5
			for thing: Array in things:
				var poses: Array[Transform3D] = []
				for _i in roundi(float(thing[2]) * SCRUB_CELL * SCRUB_CELL / 10000.0):
					var at := corner + Vector2(rng.randf(), rng.randf()) * SCRUB_CELL
					var scale := rng.randf_range(thing[3], thing[4])
					var turn := rng.randf() * TAU
					var squash := rng.randf_range(0.75, 1.15)
					var room := scale * 0.9 + 0.6
					if not [Vector2.ZERO, Vector2(room, 0), Vector2(-room, 0), Vector2(0, room), Vector2(0, -room)].all(func(d: Vector2) -> bool: return open_at(at + d)):
						continue
					poses.append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(scale, scale * squash, scale)), Vector3(at.x - corner.x, 0.0, at.y - corner.y)))
				if poses.is_empty():
					continue
				var multi := MultiMesh.new()
				multi.transform_format = MultiMesh.TRANSFORM_3D
				multi.mesh = thing[0]
				multi.instance_count = poses.size()
				for i in poses.size():
					multi.set_instance_transform(i, poses[i])
				var node := MultiMeshInstance3D.new()
				node.multimesh = multi
				node.material_override = thing[1]
				node.position = Vector3(corner.x, 0, corner.y)
				# La distancia se mide al centro de la parcela.
				node.visibility_range_end = float(thing[5]) + SCRUB_CELL * 0.5
				add_child(node)
				_bushes.append(node)
				if float(thing[4]) >= 1.0 and thing[1] == rock:
					_solid(poses, node.position)


## Las piedras grandes no se atraviesan. Van en la capa de los troncos: así el mapa del prado no depende de ellas.
func _solid(poses: Array[Transform3D], at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.TRUNK
	body.collision_mask = 0
	body.position = at
	for pose in poses:
		var tube := CylinderShape3D.new()
		tube.radius = pose.basis.x.length() * 0.8
		tube.height = pose.basis.y.length() * 1.4
		var shape := CollisionShape3D.new()
		shape.shape = tube
		shape.position = pose.origin
		body.add_child(shape)
	add_child(body)


## Mata redonda de ramilletes: `wide` y `tall` en metros.
static func _bush(sprigs: int, wide: float, tall: float, leaf: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sprigs
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sprigs:
		var a := i * 2.399963
		var up := (float(i) + 0.5) / sprigs
		var out := Vector3(cos(a), 0, sin(a))
		var base := out * wide * sqrt(1.0 - up * 0.8) * rng.randf_range(0.35, 0.75) + Vector3.UP * tall * up * 0.72
		var stem := (Vector3.UP * lerpf(0.5, 1.4, up) + out * rng.randf_range(0.4, 0.9)).normalized() * leaf * 1.9
		var side := stem.cross(Vector3(out.z, 0.3, -out.x)).normalized() * leaf * 0.75
		if i % 2 == 0:
			side = Vector3.UP.cross(out).normalized() * leaf * 0.75
		var normal := (out * 0.8 + Vector3.UP * (0.4 + up)).normalized()
		var shade := Color(lerpf(0.35, 1.0, up) * rng.randf_range(0.85, 1.0), rng.randf(), 1.0)
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(Vector2(corner.x, 1.0 - corner.y))
			st.set_normal(normal)
			st.set_color(shade)
			st.add_vertex(base + side * (corner.x * 2.0 - 1.0) + stem * corner.y)
	return st.commit()


## Canto de granito, medio enterrado.
func _rock(seed: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.frequency = 0.75
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 14
	ball.rings = 8
	var st := SurfaceTool.new()
	st.create_from(ball, 0)
	var data := MeshDataTool.new()
	data.create_from_surface(st.commit(), 0)
	for i in data.get_vertex_count():
		var at := data.get_vertex(i)
		# Caras planas: el granito rompe en lascas, no en bolas.
		var cut := maxf(absf(at.x + at.y * 0.4), maxf(absf(at.z - at.x * 0.3), absf(at.y + at.z * 0.2)))
		at *= (0.86 / maxf(cut, 0.62)) * (0.85 + noise.get_noise_3dv(at) * 0.5)
		data.set_vertex(i, Vector3(at.x, at.y * 0.62 + 0.12, at.z * 0.82))
	var rough := ArrayMesh.new()
	data.commit_to_surface(rough)
	var out := SurfaceTool.new()
	out.create_from(rough, 0)
	out.generate_normals()
	return out.commit()


## Lomas alrededor del mapa. Empiezan a ras de suelo en el borde y suben hacia fuera, con olivares en hileras.
func _hills(mats: MaterialLibrary, grove: TreeKit) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 71
	noise.frequency = 0.0042
	noise.fractal_octaves = 3
	const AROUND := 144
	var reach := [0.0, 14.0, 34.0, 62.0, 98.0, 145.0, 205.0, 280.0, 370.0, 480.0]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in AROUND + 1:
		for far: float in reach:
			var at := _rim(float(i % AROUND) / AROUND, far)
			st.set_uv(Vector2(at.x, at.y) * 0.1)
			st.add_vertex(Vector3(at.x, _lift(noise, at, far), at.y))
	for i in AROUND:
		for r in reach.size() - 1:
			var a := i * reach.size() + r
			var b := a + reach.size()
			for index: int in [a, a + 1, b, b, a + 1, b + 1]:
				st.add_index(index)
	st.generate_normals()
	var land := MeshInstance3D.new()
	land.name = "Lomas"
	land.mesh = st.commit()
	land.material_override = mats.field
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(land)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90
	# Olivares: manchas en hileras repartidas por las laderas, con la malla sencilla.
	for n in 14:
		var poses: Array[Transform3D] = []
		var turn := (n + rng.randf_range(-0.3, 0.3)) / 14.0
		var middle := _rim(fposmod(turn, 1.0), rng.randf_range(70.0, 190.0))
		var tilt := rng.randf() * TAU
		var species := "olivo" if n % 4 != 0 else "encina"
		for x in 9:
			for z in 6:
				var step := Vector2((x - 4) * 10.0, (z - 2.5) * 11.0).rotated(tilt) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * (1.0 if species == "olivo" else 5.0)
				var at := middle + step
				var far := _beyond(at)
				if far < 12.0:
					continue
				var scale := rng.randf_range(0.85, 1.25)
				poses.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale), Vector3(at.x, _lift(noise, at, far) - 0.15, at.y)))
		if poses.is_empty():
			continue
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = grove._mesh(species, 1 + n % 2, true)
		multi.instance_count = poses.size()
		for i in poses.size():
			multi.set_instance_transform(i, poses[i])
		var node := MultiMeshInstance3D.new()
		node.name = "Olivar%d" % n
		node.multimesh = multi
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


## Punto a `far` metros por fuera del borde cuadrado del mapa; `turn` va de 0 a 1 dando la vuelta.
func _rim(turn: float, far: float) -> Vector2:
	var way := Vector2.from_angle(turn * TAU)
	var square := way / maxf(absf(way.x), absf(way.y))
	return square * (Vector2(_size) * 0.5 - Vector2(1.5, 1.5)) + way.lerp(square, 0.4) * far


func _beyond(at: Vector2) -> float:
	return maxf(absf(at.x) - _size.x * 0.5, absf(at.y) - _size.y * 0.5)


func _lift(noise: FastNoiseLite, at: Vector2, far: float) -> float:
	var rise := smoothstep(0.0, 150.0, far)
	return rise * (4.5 + noise.get_noise_2dv(at) * 17.0 + far * 0.012) + 0.005
