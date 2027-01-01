class_name SpainKit
extends RefCounted
## Monumentos antiguos de toda España alrededor de Solera, a escala reducida y modelados desde cero.
## Se colocan en "landmarks" de data/city_layout.json. Cada tipo es una función con su mismo nombre.

var _field: Material
var _ashlar: Material ## Granito de Segovia y Ávila.
var _cream: Material ## Caliza clara.
var _ochre: Material ## Ladrillo y argamasa andaluza.
var _slate: Material
var _white := Surface.make("cal", Color(0.93, 0.92, 0.88), 0.9)
var _red := Surface.make("revoco", Color(0.62, 0.2, 0.13), 0.85)
var _ivory := Surface.make("yeso", Color(0.88, 0.79, 0.62), 0.85)
var _marble := HomeKit.paint(Color(0.74, 0.7, 0.68), 0.3)
var _dark := HomeKit.paint(Color(0.05, 0.045, 0.04), 0.8)
var _gold := Surface.make("metal", Color(0.86, 0.62, 0.2), 0.25, 0.85)
var _wood := Surface.make("madera", Color(0.3, 0.19, 0.11), 0.85)
var _thatch := Surface.make("madera", Color(0.52, 0.42, 0.24), 1.0)
var _tile := Surface.make("barro", Color(0.6, 0.27, 0.16), 0.85)


func _init(mats: MaterialLibrary) -> void:
	_field = mats.field
	_ashlar = Surface.skin("sillar", mats.stone, Color(2.1, 2.0, 1.85), 0.35)
	_cream = Surface.skin("revoco", mats.stucco, Color(1.8, 1.5, 1.08), 0.4)
	_ochre = Surface.make("ladrillo", Color(0.74, 0.55, 0.36))
	_slate = Surface.skin("sillar", mats.stone, Color(0.62, 0.75, 1.0), 0.7)


func raise(root: Node3D, spot: Dictionary) -> void:
	var m := Mason.new()
	var kind := str(spot.kind)
	if not has_method("_" + kind):
		push_warning("Monumento desconocido: " + kind)
		return
	call("_" + kind, root, m)
	m.commit(root)
	if spot.has("title"):
		_plaque(root, str(spot.title), float(root.get_meta("front", 9.0)))


## Atril con el nombre, delante de la fachada (+Z).
func _plaque(root: Node3D, title: String, front: float) -> void:
	var stand := Node3D.new()
	stand.position = Vector3(3.0, float(root.get_meta("foot", 0.0)), front)
	root.add_child(stand)
	HomeKit.box(stand, Vector3(0, 0.45, 0), Vector3(0.1, 0.9, 0.1), _dark)
	HomeKit.box(stand, Vector3(0, 0.98, 0), Vector3(1.5, 0.05, 0.6), _dark, Vector3(0.55, 0, 0))
	var label := Label3D.new()
	label.text = title
	label.font_size = 48
	label.pixel_size = 0.0065
	label.outline_size = 10
	label.position = Vector3(0, 1.75, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color(0.97, 0.92, 0.78)
	label.visibility_range_end = 45.0
	stand.add_child(label)


## Loma suave con su colisión.
func _mound(root: Node3D, radius: float, flat: float, height: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 10
	var sides := 40
	for r in rings + 1:
		var far := lerpf(flat, radius, float(r) / rings) if r > 0 else 0.0
		var up := height if r == 0 else height * (0.5 + 0.5 * cos(PI * float(r) / rings))
		for s in sides + 1:
			var a := TAU * s / sides
			st.set_uv(Vector2(cos(a), sin(a)) * far / 8.0)
			st.add_vertex(Vector3(cos(a) * far, up - (0.05 if r == rings else 0.0), sin(a) * far))
	for r in rings:
		for s in sides:
			var i := r * (sides + 1) + s
			for index: int in [i, i + 1, i + sides + 1, i + 1, i + sides + 2, i + sides + 1]:
				st.add_index(index)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = _field
	root.add_child(node)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	var shape := CollisionShape3D.new()
	var skin := node.mesh.create_trimesh_shape()
	(skin as ConcavePolygonShape3D).backface_collision = true
	shape.shape = skin
	body.add_child(shape)
	root.add_child(body)


func _merlons(m: Mason, center: Vector3, size: Vector2, mat: Material, wide: float = 0.7, tall: float = 0.9) -> void:
	for axis in 2:
		var length := size.x if axis == 0 else size.y
		var count := maxi(2, int(length / (wide * 1.9)))
		for i in count + 1:
			var along := -length * 0.5 + length * i / count
			for side: float in [-0.5, 0.5]:
				var at := Vector3(along, 0, side * size.y) if axis == 0 else Vector3(side * size.x, 0, along)
				m.box(center + at, Vector3(wide, tall, 0.45) if axis == 0 else Vector3(0.45, tall, wide), mat)


func _round_merlons(m: Mason, center: Vector3, radius: float, count: int, mat: Material) -> void:
	for i in count:
		var a := TAU * i / count
		m.box(center + Vector3(sin(a), 0, cos(a)) * radius, Vector3(PI * radius / count, 0.85, 0.42), mat, a)


# --- Segovia --------------------------------------------------------------------

## Dos órdenes de arcos de granito sin argamasa. Corre a lo largo de X.
func _acueducto(root: Node3D, m: Mason) -> void:
	var pitch := 4.8
	var bays := 43 # Impar: así el camino pasa por un arco y no choca con un pilar.
	var poses: Array = []
	for i in bays:
		var x := (i - (bays - 1) * 0.5) * pitch
		poses.append(Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)))
		Mason.solid(root, Vector3(x - pitch * 0.5, 0, 0), Vector3(1.5, 9.4, 1.9))
	m.repeat(func(bay: Mason) -> void:
		var pier := Vector3(-pitch * 0.5, 0, 0)
		bay.battered(pier, Vector2(1.9, 2.5), Vector2(1.6, 2.0), 3.4, _ashlar)
		bay.box(pier + Vector3.UP * 3.4, Vector3(1.75, 0.28, 2.2), _ashlar)
		bay.box(pier + Vector3.UP * 3.6, Vector3(1.5, 5.8, 1.8), _ashlar)
		bay.box(pier + Vector3.UP * 7.2, Vector3(1.72, 0.24, 2.0), _ashlar)
		bay.spandrel(Vector3.ZERO, 1.65, 7.4, 9.4, 1.7, _ashlar)
		bay.box(Vector3(0, 9.4, 0), Vector3(pitch + 0.02, 0.22, 2.0), _ashlar)
		bay.box(pier + Vector3.UP * 9.6, Vector3(0.95, 3.9, 1.4), _ashlar)
		bay.spandrel(Vector3.ZERO, 1.93, 11.0, 13.5, 1.3, _ashlar)
		bay.box(Vector3(0, 13.5, 0), Vector3(pitch + 0.02, 0.55, 1.6), _ashlar), poses)
	root.set_meta("front", 7.0)
	for i in 6:
		var x := (i - 2.5) * 14.0
		Mason.uplight(root, Vector3(x, 0.4, 6.0), Vector3(x, 9.0, 0), 11.0, 20.0)


## Castillo sobre la loma: torre de Juan II con sus torrecillas y tejados de pizarra en punta.
func _alcazar(root: Node3D, m: Mason) -> void:
	_mound(root, 52.0, 27.0, 6.0)
	var y := 5.9
	m.box(Vector3(0, y, -4), Vector3(30, 11, 17), _cream)
	Mason.solid(root, Vector3(0, y, -4), Vector3(30, 11, 17))
	_merlons(m, Vector3(0, y + 11, -4), Vector2(30, 17), _cream)
	# Tejado a dos aguas a lo largo de X.
	m.repeat(func(roof: Mason) -> void:
		roof.pediment(Vector3.ZERO, 14.0, 7.5, 26.0, _slate), [Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, y + 11, -4))])
	# Torre del homenaje.
	var keep := Vector3(0, y, 7.5)
	m.box(keep, Vector3(15, 21, 8.5), _cream)
	Mason.solid(root, keep, Vector3(15, 21, 8.5))
	m.box(keep + Vector3.UP * 21, Vector3(16, 0.9, 9.5), _cream)
	_merlons(m, keep + Vector3.UP * 21.9, Vector2(15.5, 9.0), _cream)
	for x: float in [-7.5, -3.75, 0.0, 3.75, 7.5]:
		for z: float in [-4.3, 4.3]:
			var at := keep + Vector3(x, 0, z)
			m.column(at + Vector3.UP * 15.6, 0.3, 1.15, 1.9, _cream, 14)
			m.column(at + Vector3.UP * 17.5, 1.15, 1.15, 6.4, _cream, 14)
			_round_merlons(m, at + Vector3.UP * 23.9, 1.05, 7, _cream)
	for x: float in [-4.0, 0.0, 4.0]:
		for h: float in [6.0, 11.5]:
			m.box(keep + Vector3(x, h, 4.22), Vector3(1.3, 2.3, 0.12), _dark)
			m.box(keep + Vector3(x, h, 4.26), Vector3(0.12, 2.3, 0.12), _cream)
	m.box(keep + Vector3(0, 0, 4.24), Vector3(2.8, 4.2, 0.14), _dark)
	# Torres redondas con chapitel.
	for spot: Array in [[-15.0, 4.5, 2.6, 15.0, 8.5], [15.0, 4.5, 2.6, 15.0, 8.5], [-15.0, -12.5, 3.0, 17.0, 10.0], [15.0, -12.5, 3.0, 17.0, 10.0], [0.0, -13.5, 3.4, 20.0, 11.0]]:
		var at := Vector3(spot[0], y, spot[1])
		m.column(at, spot[2] * 1.08, spot[2], spot[3], _cream, 22)
		m.column(at + Vector3.UP * spot[3], spot[2] + 0.35, spot[2] + 0.35, 0.5, _cream, 22)
		m.column(at + Vector3.UP * (spot[3] + 0.5), spot[2] + 0.55, 0.03, spot[4], _slate, 22)
		m.column(at + Vector3.UP * (spot[3] + spot[4]), 0.05, 0.02, 1.6, _gold, 6)
		m.box(at + Vector3(0, spot[3] - 3.0, spot[2] - 0.05), Vector3(0.7, 1.6, 0.2), _dark)
		Mason.solid(root, at, Vector3(spot[2] * 1.8, spot[3], spot[2] * 1.8))
	root.set_meta("front", 20.0)
	root.set_meta("foot", 5.9)
	for x: float in [-13.0, 0.0, 13.0]:
		Mason.uplight(root, Vector3(x, 7.0, 21.0), Vector3(x * 0.7, 20.0, 5.0), 26.0, 34.0)


# --- Ávila -------------------------------------------------------------------------

## Lienzo de muralla con cubos redondos y una puerta en el centro. Los cubos miran a +Z.
func _muralla(root: Node3D, m: Mason) -> void:
	var step := 17.0
	var half := 8
	var towers: Array = []
	var spans: Array = []
	for i in range(-half, half + 1):
		var x := i * step + step * 0.5
		if i < half:
			towers.append(Transform3D(Basis.IDENTITY, Vector3(x, 0, 1.6)))
			Mason.solid(root, Vector3(x, 0, 1.6), Vector3(5.6, 10.5, 5.6))
		if i != 0:
			spans.append(Transform3D(Basis.IDENTITY, Vector3(i * step, 0, 0)))
			Mason.solid(root, Vector3(i * step, 0, 0), Vector3(step, 8.0, 2.6))
	m.repeat(func(tower: Mason) -> void:
		tower.column(Vector3.ZERO, 3.5, 3.2, 10.5, _ashlar, 20)
		_round_merlons(tower, Vector3.UP * 10.5, 3.0, 13, _ashlar), towers)
	m.repeat(func(span: Mason) -> void:
		span.box(Vector3.ZERO, Vector3(step, 8.0, 2.6), _ashlar)
		for i in 11:
			span.box(Vector3((i - 5) * 1.5, 8.0, 1.05), Vector3(0.85, 1.0, 0.5), _ashlar), spans)
	# Puerta: el camino pasa por debajo.
	for x: float in [-1.0, 1.0]:
		m.box(Vector3(x * 5.4, 0, 0), Vector3(6.2, 11.0, 3.0), _ashlar)
		Mason.solid(root, Vector3(x * 5.4, 0, 0), Vector3(6.2, 11.0, 3.0))
	m.spandrel(Vector3.ZERO, 2.3, 4.2, 11.0, 3.0, _ashlar)
	m.archivolt(Vector3.ZERO, 2.3, 4.2, 0.45, 3.3, _ashlar)
	for i in 11:
		m.box(Vector3((i - 5) * 1.6, 11.0, 1.25), Vector3(0.9, 1.0, 0.5), _ashlar)
	root.set_meta("front", 12.0)
	for i in 6:
		var x := (i - 2.5) * step
		Mason.uplight(root, Vector3(x, 0.4, 9.5), Vector3(x, 6.0, 0), 9.0, 16.0)


# --- Sevilla y Córdoba ---------------------------------------------------------------

## Alminar almohade con paños de sebka y campanario renacentista encima.
func _giralda(root: Node3D, m: Mason) -> void:
	var w := 8.6
	m.box(Vector3.ZERO, Vector3(w + 1.2, 0.9, w + 1.2), _ashlar)
	m.box(Vector3.ZERO, Vector3(w, 24.0, w), _ochre)
	Mason.solid(root, Vector3.ZERO, Vector3(w + 0.6, 24.0, w + 0.6))
	var faces: Array = []
	for i in 4:
		faces.append(Transform3D(Basis(Vector3.UP, PI * 0.5 * i), Vector3.ZERO))
	m.repeat(func(face: Mason) -> void:
		var z := w * 0.5
		for x: float in [-w * 0.5 + 0.35, -1.35, 1.35, w * 0.5 - 0.35]:
			face.box(Vector3(x, 0.9, z), Vector3(0.36, 22.8, 0.2), _ivory)
		# Rombos de sebka en los paños laterales.
		for side: float in [-1.0, 1.0]:
			for panel: float in [9.0, 16.2]:
				var mid := side * 2.65
				for r in 6:
					for c in 3:
						var o := Vector3(mid - 0.72 + c * 0.72, panel + r * 1.05, z + 0.05)
						face.bar(o + Vector3(-0.36, 0, 0), o + Vector3(0, 0.55, 0), 0.09, _ivory)
						face.bar(o + Vector3(0.36, 0, 0), o + Vector3(0, 0.55, 0), 0.09, _ivory)
						face.bar(o + Vector3(-0.36, 1.05, 0), o + Vector3(0, 0.5, 0), 0.09, _ivory)
						face.bar(o + Vector3(0.36, 1.05, 0), o + Vector3(0, 0.5, 0), 0.09, _ivory)
		# Balcones con arcos gemelos en la calle central.
		for h: float in [4.0, 9.6, 15.0, 20.0]:
			for x: float in [-0.48, 0.48]:
				face.box(Vector3(x, h, z + 0.02), Vector3(0.72, 1.7, 0.1), _dark)
				face.striped_arch(Vector3(x, h, z + 0.08), 0.36, 1.7, 0.14, 0.14, _ivory, _red, PI, 7)
			face.box(Vector3(0, h - 0.2, z + 0.25), Vector3(2.2, 0.16, 0.5), _ivory)
			face.box(Vector3(0, h + 0.55, z + 0.46), Vector3(2.2, 0.08, 0.08), _ivory)
		# Cuerpo de campanas: cinco huecos por lado.
		face.box(Vector3(0, 24.0, z + 0.1), Vector3(w + 0.5, 0.5, 0.5), _ivory)
		for i in 6:
			face.box(Vector3((i - 2.5) * 1.62, 24.5, z - 0.35), Vector3(0.5, 4.2, 0.7), _ochre)
		for i in 5:
			var at := Vector3((i - 2) * 1.62, 24.5, z - 0.35)
			face.spandrel(at, 0.56, 2.7, 4.2, 0.6, _ochre)
			face.ball(at + Vector3(0, 2.2, 0), Vector3(0.34, 0.42, 0.34), _gold)
		face.box(Vector3(0, 28.7, z - 0.1), Vector3(w + 0.7, 0.5, 0.9), _ivory)
		for i in 11:
			face.box(Vector3((i - 5) * 0.82, 29.2, z), Vector3(0.14, 0.8, 0.14), _ivory)
		face.box(Vector3(0, 30.0, z), Vector3(w + 0.1, 0.14, 0.24), _ivory)
		for x: float in [-1.0, 1.0]:
			face.column(Vector3(x * w * 0.5, 30.1, z), 0.16, 0.3, 0.7, _dark, 10), faces)
	m.box(Vector3(0, 24.0, 0), Vector3(4.6, 5.2, 4.6), _ochre)
	# Cuerpos menguantes hasta el Giraldillo.
	m.box(Vector3(0, 29.0, 0), Vector3(5.4, 4.0, 5.4), _ochre)
	m.box(Vector3(0, 33.0, 0), Vector3(6.0, 0.35, 6.0), _ivory)
	m.repeat(func(face: Mason) -> void:
		for x: float in [-1.3, 0.0, 1.3]:
			face.box(Vector3(x, 30.0, 2.68), Vector3(0.7, 2.2, 0.1), _dark), faces)
	m.column(Vector3(0, 33.3, 0), 1.9, 1.9, 2.6, _ochre, 18)
	m.column(Vector3(0, 35.9, 0), 2.2, 2.2, 0.28, _ivory, 18)
	m.column(Vector3(0, 36.2, 0), 1.25, 1.25, 1.6, _ochre, 16)
	m.ball(Vector3(0, 37.8, 0), Vector3(1.3, 1.1, 1.3), _ivory)
	m.ball(Vector3(0, 39.1, 0), Vector3(0.42, 0.42, 0.42), _gold)
	m.column(Vector3(0, 39.4, 0), 0.34, 0.14, 1.7, _gold, 10)
	m.ball(Vector3(0, 41.3, 0), Vector3(0.17, 0.21, 0.17), _gold)
	m.box(Vector3(0.5, 39.9, 0), Vector3(0.75, 1.15, 0.06), _gold)
	root.set_meta("front", 9.0)
	for i in 4:
		var a := PI * 0.5 * i
		var out := Vector3(sin(a), 0, cos(a))
		Mason.uplight(root, out * 11.0 + Vector3.UP * 0.4, out * 3.0 + Vector3.UP * 20.0, 26.0, 36.0)


## Torre albarrana de doce lados con linterna y cúpula dorada.
func _oro(root: Node3D, m: Mason) -> void:
	for level: Array in [[0.0, 5.4, 12.0], [12.0, 2.9, 5.2], [17.2, 1.6, 2.4]]:
		m.column(Vector3(0, level[0], 0), level[1], level[1], level[2], _ochre, 12)
		m.column(Vector3(0, level[0] + level[2] - 0.7, 0), level[1] + 0.14, level[1] + 0.14, 0.24, _ivory, 12)
		if level[1] > 2.0:
			_round_merlons(m, Vector3(0, level[0] + level[2], 0), level[1] - 0.25, 12 if level[1] < 4.0 else 24, _ochre)
	Mason.solid(root, Vector3.ZERO, Vector3(9.6, 12.0, 9.6))
	m.ball(Vector3(0, 19.6, 0), Vector3(1.6, 1.25, 1.6), _gold)
	m.column(Vector3(0, 20.8, 0), 0.07, 0.03, 1.2, _gold, 6)
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		var out := Vector3(sin(a), 0, cos(a))
		m.box(out * 5.2 + Vector3.UP * 7.6, Vector3(0.7, 1.5, 0.2), _dark, a)
		m.box(out * 5.2 + Vector3.UP * 3.4, Vector3(0.3, 1.1, 0.2), _dark, a)
		m.box(out * 2.8 + Vector3.UP * 13.4, Vector3(0.6, 1.8, 0.14), _ivory, a)
	m.box(Vector3(sin(PI / 12.0), 0, cos(PI / 12.0)) * 5.2, Vector3(1.6, 2.8, 0.24), _wood, PI / 12.0)
	root.set_meta("front", 8.5)
	for i in 3:
		var a := TAU * i / 3.0
		Mason.uplight(root, Vector3(sin(a), 0, cos(a)) * 11.0 + Vector3.UP * 0.4, Vector3(0, 10.0, 0), 13.0, 22.0)


## Bosque de columnas con arcos dobles de herradura, rojos y blancos.
func _mezquita(root: Node3D, m: Mason) -> void:
	var pitch := 3.2
	var across := 6
	var rows := 6
	var size := Vector3(across * pitch + 1.4, 0.3, rows * pitch + 1.0)
	m.box(Vector3.ZERO, size, _ivory)
	Mason.solid(root, Vector3.ZERO, size)
	var bays: Array = []
	var posts: Array = []
	for r in rows + 1:
		for c in across + 1:
			var at := Vector3((c - across * 0.5) * pitch, 0.3, (r - rows * 0.5) * pitch)
			posts.append(Transform3D(Basis.IDENTITY, at))
			Mason.solid(root, at, Vector3(0.45, 3.0, 0.45))
			if c < across:
				bays.append(Transform3D(Basis.IDENTITY, at + Vector3(pitch * 0.5, 0, 0)))
	m.repeat(func(post: Mason) -> void:
		post.column(Vector3.ZERO, 0.26, 0.22, 0.16, _marble, 14)
		post.column(Vector3.UP * 0.16, 0.17, 0.15, 2.2, _marble, 14)
		post.column(Vector3.UP * 2.36, 0.16, 0.32, 0.42, _ivory, 10)
		post.box(Vector3.UP * 2.78, Vector3(0.62, 0.16, 0.62), _ivory)
		post.box(Vector3.UP * 2.94, Vector3(0.46, 2.0, 0.46), _ivory), posts)
	m.repeat(func(bay: Mason) -> void:
		bay.striped_arch(Vector3.ZERO, 1.12, 3.3, 0.36, 0.4, _red, _ivory, PI * 1.28, 15)
		bay.striped_arch(Vector3.ZERO, 1.3, 4.7, 0.4, 0.46, _red, _ivory, PI, 15)
		bay.spandrel(Vector3.ZERO, 1.6, 4.7, 6.7, 0.42, _ivory), bays)
	m.box(Vector3(0, 7.0, 0), Vector3(size.x, 0.3, size.z), _wood)
	m.box(Vector3(0, 7.3, 0), Vector3(size.x + 0.5, 0.3, size.z + 0.5), _tile)
	root.set_meta("front", size.z * 0.5 + 3.0)
	for x: float in [-4.8, 4.8]:
		for z: float in [-4.8, 4.8]:
			Mason.uplight(root, Vector3(x, 0.5, z), Vector3(x, 6.0, z + 0.01), 7.0, 9.0, Color(1.0, 0.72, 0.42))
			Mason.uplight(root, Vector3(x, 6.6, z), Vector3(x, 0.0, z + 0.01), 5.0, 9.0, Color(1.0, 0.72, 0.42))


# --- Norte, La Mancha y Levante ----------------------------------------------------------

## El faro romano de A Coruña, con la banda en espiral.
func _hercules(root: Node3D, m: Mason) -> void:
	_mound(root, 36.0, 9.0, 5.0)
	var y := 4.95
	var w := 7.6
	m.box(Vector3(0, y, 0), Vector3(12, 1.4, 12), _ashlar)
	Mason.solid(root, Vector3(0, y, 0), Vector3(12, 1.4, 12))
	m.box(Vector3(0, y + 1.4, 0), Vector3(w, 21.0, w), _ashlar)
	Mason.solid(root, Vector3(0, y + 1.4, 0), Vector3(w, 21.0, w))
	for i in 12:
		# La rampa exterior, hoy solo una franja que sube girando.
		var face := Basis(Vector3.UP, PI * 0.5 * (i % 4))
		var low := y + 2.2 + i * 1.62
		m.bar(face * Vector3(-w * 0.5, 0, w * 0.5) + Vector3.UP * low, face * Vector3(w * 0.5, 0, w * 0.5) + Vector3.UP * (low + 1.62), 0.42, _cream)
		if i % 2 == 0:
			var way := face * Vector3(0, 0, w * 0.5)
			m.box(way + Vector3.UP * (low + 2.4), Vector3(0.9, 1.5, 0.14), _dark, PI * 0.5 * (i % 4))
	m.box(Vector3(0, y + 22.4, 0), Vector3(w + 0.8, 0.6, w + 0.8), _cream)
	m.column(Vector3(0, y + 23.0, 0), 2.7, 2.7, 3.4, _ashlar, 8)
	m.column(Vector3(0, y + 26.4, 0), 3.0, 3.0, 0.35, _cream, 8)
	m.column(Vector3(0, y + 26.7, 0), 1.7, 1.7, 2.6, _ashlar, 8)
	m.column(Vector3(0, y + 29.3, 0), 1.0, 1.0, 1.4, _marble, 12)
	m.ball(Vector3(0, y + 30.9, 0), Vector3(1.05, 0.6, 1.05), _dark)
	root.set_meta("front", 8.0)
	root.set_meta("foot", y)
	for i in 4:
		var a := PI * 0.5 * i
		Mason.uplight(root, Vector3(sin(a), 0, cos(a)) * 8.6 + Vector3.UP * (y + 0.4), Vector3(0, y + 17.0, 0), 18.0, 32.0)
	# La linterna sí alumbra.
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, y + 30.2, 0)
	lamp.light_color = Color(1.0, 0.93, 0.75)
	lamp.omni_range = 26.0
	lamp.light_energy = 0.0
	lamp.visible = false
	lamp.set_meta("night_energy", 5.0)
	lamp.add_to_group("night_light")
	root.add_child(lamp)


func _molino(root: Node3D, m: Mason) -> void:
	_mound(root, 17.0, 5.0, 2.6)
	var y := 2.55
	m.column(Vector3(0, y, 0), 3.2, 2.8, 6.8, _white, 26)
	m.column(Vector3(0, y, 0), 3.26, 3.24, 0.7, HomeKit.paint(Color(0.16, 0.3, 0.52), 0.85), 26)
	Mason.solid(root, Vector3(0, y, 0), Vector3(4.8, 6.8, 4.8))
	m.column(Vector3(0, y + 6.8, 0), 3.15, 0.05, 2.9, _wood, 26)
	m.box(Vector3(0, y, 3.05), Vector3(1.2, 2.2, 0.25), _wood)
	for i in 8:
		var a := TAU * i / 8.0
		m.box(Vector3(sin(a), 0, cos(a)) * 2.86 + Vector3.UP * (y + 5.6), Vector3(0.42, 0.5, 0.2), _dark, a)
	m.bar(Vector3(0, y + 7.5, 1.5), Vector3(0, y + 7.8, 4.0), 0.36, _wood)
	# Palo de gobierno: con él se encara el molino al viento.
	m.bar(Vector3(0, y + 7.0, -2.4), Vector3(0, y, -7.0), 0.2, _wood)
	var sails := Sails.new()
	sails.position = Vector3(0, y + 7.8, 4.05)
	sails.rotation.z = randf() * TAU
	root.add_child(sails)
	var arms := Mason.new()
	for i in 4:
		var turn := Basis(Vector3.BACK, PI * 0.5 * i)
		arms.bar(Vector3.ZERO, turn * Vector3(0, 6.6, 0), 0.17, _wood)
		for side: float in [-0.75, 0.75]:
			arms.bar(turn * Vector3(side, 1.5, 0), turn * Vector3(side, 6.5, 0), 0.07, _wood)
		for r in 11:
			arms.bar(turn * Vector3(-0.75, 1.5 + r * 0.5, 0), turn * Vector3(0.75, 1.5 + r * 0.5, 0), 0.06, _wood)
	arms.commit(sails)
	root.set_meta("front", 7.5)
	root.set_meta("foot", 1.2)
	Mason.uplight(root, Vector3(3.0, y - 0.6, 8.0), Vector3(0, y + 6.0, 0), 7.0, 17.0)


## Granero de madera sobre pegollos, para que no suban los ratones.
func _horreo(root: Node3D, m: Mason) -> void:
	for x: float in [-2.3, 2.3]:
		for z: float in [-2.3, 2.3]:
			m.battered(Vector3(x, 0, z), Vector2(0.75, 0.75), Vector2(0.42, 0.42), 1.9, _ashlar)
			m.box(Vector3(x, 1.9, z), Vector3(1.15, 0.16, 1.15), _ashlar)
			Mason.solid(root, Vector3(x, 0, z), Vector3(0.7, 2.0, 0.7))
	m.box(Vector3(0, 2.06, 0), Vector3(6.6, 0.24, 6.6), _wood)
	m.box(Vector3(0, 2.3, 0), Vector3(5.2, 2.3, 5.2), _wood)
	Mason.solid(root, Vector3(0, 2.06, 0), Vector3(6.6, 2.6, 6.6))
	for i in 22:
		var along := -2.55 + i * 0.243
		for side: float in [-1.0, 1.0]:
			m.box(Vector3(along, 2.3, side * 2.62), Vector3(0.05, 2.3, 0.06), _dark)
			m.box(Vector3(side * 2.62, 2.3, along), Vector3(0.06, 2.3, 0.05), _dark)
	m.box(Vector3(0, 2.3, 2.66), Vector3(1.0, 1.9, 0.08), _tile)
	m.battered(Vector3(0, 4.6, 0), Vector2(7.6, 7.6), Vector2(0.2, 0.2), 2.4, _tile)
	for side: float in [-3.1, 3.1]:
		for i in 14:
			m.box(Vector3(-3.1 + i * 0.477, 2.3, side), Vector3(0.06, 0.85, 0.06), _wood)
		m.box(Vector3(0, 3.15, side), Vector3(6.4, 0.08, 0.1), _wood)
	for i in 6:
		m.box(Vector3(0, 0, 4.9 - i * 0.28), Vector3(1.4, 0.3 * (i + 1), 0.28), _ashlar)
	root.set_meta("front", 7.0)
	Mason.uplight(root, Vector3(2.5, 0.3, 7.5), Vector3(0, 3.6, 0), 5.0, 12.0)


## Casa de huerta: paredes encaladas y cubierta de paja muy empinada.
func _barraca(root: Node3D, m: Mason) -> void:
	for x: float in [-4.6, 4.6]:
		m.box(Vector3(x, 0, 0), Vector3(5.6, 2.5, 9.0), _white)
		Mason.solid(root, Vector3(x, 0, 0), Vector3(5.6, 4.0, 9.0))
		m.pediment(Vector3(x, 2.5, 0), 5.6, 4.7, 8.7, _white)
		m.pediment(Vector3(x, 2.35, 0), 6.7, 5.5, 8.3, _thatch)
		m.box(Vector3(x, 7.6, 0), Vector3(0.5, 0.34, 8.8), _white)
		m.box(Vector3(x + 0.9, 0, 4.5), Vector3(1.1, 2.1, 0.12), HomeKit.paint(Color(0.1, 0.32, 0.5), 0.7))
		m.box(Vector3(x - 1.2, 1.0, 4.5), Vector3(0.8, 0.9, 0.12), _dark)
		m.box(Vector3(x, 4.2, 4.38), Vector3(0.7, 0.8, 0.1), _dark)
		m.bar(Vector3(x, 7.7, 4.1), Vector3(x, 9.2, 4.1), 0.09, _wood)
		m.bar(Vector3(x - 0.4, 8.7, 4.1), Vector3(x + 0.4, 8.7, 4.1), 0.09, _wood)
	# Emparrado delante.
	for x: float in [-4.6, 0.0, 4.6]:
		m.bar(Vector3(x, 0, 7.4), Vector3(x, 2.5, 7.4), 0.13, _wood)
	m.bar(Vector3(-5.2, 2.5, 7.4), Vector3(5.2, 2.5, 7.4), 0.12, _wood)
	for i in 12:
		m.bar(Vector3(-5.0 + i * 0.91, 2.56, 4.4), Vector3(-5.0 + i * 0.91, 2.56, 7.8), 0.07, _wood)
	root.set_meta("front", 9.5)
	Mason.uplight(root, Vector3(0, 0.3, 11.0), Vector3(0, 4.0, 3.0), 7.0, 16.0)
