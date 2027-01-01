class_name MadridKit
extends RefCounted
## Rincones de Madrid modelados desde cero a partir de monumentos antiguos, a escala de Solera.
## Dónde va cada uno: "landmarks" en data/city_layout.json.

var _mats: MaterialLibrary
var _granite: Material
var _lime: Material
var _sand: Material
var _brick: Material
var _slate: Material
var _spain: SpainKit
var _morocco: MoroccoKit
var _cream := Surface.make("yeso", Color(0.86, 0.82, 0.72), 0.6)


func _init(mats: MaterialLibrary) -> void:
	_mats = mats
	_granite = Surface.skin("revoco", mats.stucco, Color(1.22, 1.17, 1.08), 0.45)
	_lime = Surface.skin("revoco", mats.stucco, Color(1.75, 1.64, 1.46), 0.6)
	_sand = Surface.skin("sillar", mats.stone, Color(2.7, 2.35, 1.75), 0.5)
	_brick = Surface.skin("ladrillo", mats.brick, Color(1.9, 1.45, 1.3), 0.55)
	_slate = Surface.skin("sillar", mats.stone, Color(0.75, 0.85, 1.05), 0.8)


func build(parent: Node3D, city: Dictionary) -> void:
	for spot: Dictionary in city.get("landmarks", []):
		var root := Node3D.new()
		root.name = str(spot.kind).to_pascal_case()
		root.position = Vector3(float(spot.position[0]), float(spot.position[1]), float(spot.position[2]))
		root.rotation.y = deg_to_rad(float(spot.get("yaw", 0.0)))
		root.add_to_group("landmark")
		root.set_meta("kind", str(spot.kind))
		parent.add_child(root)
		match str(spot.kind):
			"puerta":
				_gate(root)
			"templo":
				_temple(root)
			"reloj":
				_clock_house(root)
			_ when str(spot.kind) in MoroccoKit.KINDS:
				if _morocco == null:
					_morocco = MoroccoKit.new(_mats)
				_morocco.raise(root, spot)
			_:
				if _spain == null:
					_spain = SpainKit.new(_mats)
				_spain.raise(root, spot)


## Terreno que ocupan los monumentos: ahí no se plantan árboles ni hierba.
static func grounds(city: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for spot: Dictionary in city.get("landmarks", []):
		if spot.has("grounds"):
			var g: Array = spot.grounds
			out.append(Rect2(float(spot.position[0]) - float(g[0]) * 0.5, float(spot.position[2]) - float(g[1]) * 0.5, float(g[0]), float(g[1])))
	return out


## La Puerta de Alcalá (Sabatini, 1778): tres arcos, dos huecos adintelados, diez columnas y ático con el escudo.
func _gate(root: Node3D) -> void:
	var m := Mason.new()
	var deep := 2.5
	var top := 5.9
	m.box(Vector3.ZERO, Vector3(15.2, 0.22, 3.6), _granite)
	# Machones entre huecos: bordes en X de cada macizo.
	for pier: Array in [[-7.25, -6.45], [-5.15, -4.05], [-1.95, -1.05], [1.05, 1.95], [4.05, 5.15], [6.45, 7.25]]:
		var wide: float = pier[1] - pier[0]
		var x: float = (pier[0] + pier[1]) * 0.5
		m.box(Vector3(x, 0.2, 0), Vector3(wide, top - 0.2, deep), _granite)
		m.box(Vector3(x, 0.2, 0), Vector3(wide + 0.1, 0.55, deep + 0.14), _granite)
		Mason.solid(root, Vector3(x, 0, 0), Vector3(wide, top, deep))
	for x: float in [-3.0, 0.0, 3.0]:
		m.spandrel(Vector3(x, 0, 0), 1.05, 3.15, top, deep, _granite)
		m.archivolt(Vector3(x, 0, 0), 1.05, 3.15, 0.2, deep + 0.16, _lime)
		for z: float in [-1.0, 1.0]:
			# Clave con mascarón.
			m.box(Vector3(x, 4.12, z * (deep * 0.5 + 0.08)), Vector3(0.34, 0.5, 0.2), _lime)
			m.ball(Vector3(x, 4.42, z * (deep * 0.5 + 0.2)), Vector3(0.15, 0.2, 0.1), _lime)
			for side: float in [-1.05, 1.05]:
				m.box(Vector3(x + side, 3.0, z * (deep * 0.5 + 0.02)), Vector3(0.36, 0.14, 0.16), _lime)
	for x: float in [-5.8, 5.8]:
		m.box(Vector3(x, 2.75, 0), Vector3(1.3, top - 2.75, deep), _granite)
		m.box(Vector3(x, 2.75, 0), Vector3(1.62, 0.2, deep + 0.18), _lime)
		for z: float in [-1.0, 1.0]:
			# Relieve sobre el dintel: guirnalda y tarja.
			m.box(Vector3(x, 3.35, z * (deep * 0.5 + 0.03)), Vector3(1.15, 1.25, 0.1), _lime)
			m.ball(Vector3(x, 4.0, z * (deep * 0.5 + 0.09)), Vector3(0.36, 0.42, 0.1), _lime)
	for z: float in [-1.0, 1.0]:
		for x: float in [-6.85, -4.88, -4.32, -1.5, 1.5, 4.32, 4.88, 6.85]:
			_column(m, Vector3(x, 0.2, z * (deep * 0.5 + 0.26)), 0.2, top - 0.2, _lime)
	# Entablamento con dentículos.
	m.box(Vector3(0, top, 0), Vector3(14.9, 0.34, deep + 0.95), _lime)
	m.box(Vector3(0, top + 0.34, 0), Vector3(14.7, 0.36, deep + 0.8), _granite)
	for z: float in [-1.0, 1.0]:
		for i in 48:
			m.box(Vector3(-7.25 + i * 0.3085, top + 0.66, z * (deep * 0.5 + 0.47)), Vector3(0.15, 0.12, 0.12), _lime)
	m.box(Vector3(0, top + 0.78, 0), Vector3(15.5, 0.14, deep + 1.45), _lime)
	m.box(Vector3(0, top + 0.92, 0), Vector3(15.8, 0.1, deep + 1.7), _lime)
	var roof := top + 1.02
	m.box(Vector3(0, roof, 0), Vector3(14.4, 0.42, deep + 0.4), _granite)
	# Ático con la inscripción, frontón curvo partido y escudo.
	m.box(Vector3(0, roof, 0), Vector3(5.7, 1.75, deep - 0.1), _granite)
	m.box(Vector3(0, roof + 1.75, 0), Vector3(6.1, 0.2, deep + 0.25), _lime)
	m.pediment(Vector3(0, roof + 1.95, 0), 6.0, 0.95, deep - 0.2, _granite)
	for z: float in [-1.0, 1.0]:
		m.box(Vector3(0, roof + 0.32, z * (deep * 0.5 - 0.02)), Vector3(3.5, 1.15, 0.1), _lime)
		for x: float in [-2.45, 2.45]:
			m.box(Vector3(x, roof, z * (deep * 0.5)), Vector3(0.42, 1.75, 0.16), _lime)
		var words := Label3D.new()
		words.text = "REGE CAROLO III\nANNO\nMDCCLXXVIII"
		words.font_size = 64
		words.pixel_size = 0.0036
		words.outline_size = 0
		words.modulate = Color(0.2, 0.17, 0.13)
		words.shaded = true
		words.double_sided = false
		words.position = Vector3(0, roof + 0.98, z * (deep * 0.5 + 0.035))
		words.rotation.y = 0.0 if z > 0.0 else PI
		words.visibility_range_end = 70.0
		root.add_child(words)
	var crest := roof + 2.7
	m.box(Vector3(0, crest - 0.2, 0), Vector3(1.5, 0.4, 0.9), _lime)
	m.ball(Vector3(0, crest + 0.65, 0), Vector3(0.62, 0.78, 0.3), _lime)
	m.column(Vector3(0, crest + 1.3, 0), 0.32, 0.42, 0.24, _lime, 12)
	for i in 6:
		var a := TAU * i / 6.0
		m.ball(Vector3(cos(a) * 0.38, crest + 1.62, sin(a) * 0.38), Vector3(0.09, 0.13, 0.09), _lime)
	for x: float in [-1.0, 1.0]:
		# Figuras sentadas a los lados del escudo, solo sugeridas.
		m.ball(Vector3(x * 1.05, crest + 0.25, 0), Vector3(0.42, 0.5, 0.36), _lime)
		m.ball(Vector3(x * 0.92, crest + 0.82, 0), Vector3(0.25, 0.4, 0.22), _lime)
		m.ball(Vector3(x * 0.88, crest + 1.3, 0), Vector3(0.14, 0.17, 0.15), _lime)
	for x: float in [-6.4, -4.6, 4.6, 6.4]:
		# Trofeos sobre la cornisa.
		m.box(Vector3(x, roof + 0.4, 0), Vector3(0.8, 0.3, 0.8), _lime)
		m.column(Vector3(x, roof + 0.7, 0), 0.24, 0.32, 0.55, _lime, 12)
		m.ball(Vector3(x, roof + 1.42, 0), Vector3(0.22, 0.26, 0.22), _lime)
		for side: float in [-1.0, 1.0]:
			m.ball(Vector3(x + side * 0.3, roof + 0.85, 0.12), Vector3(0.2, 0.32, 0.12), _lime)
	m.commit(root)
	for z: float in [-1.0, 1.0]:
		for x: float in [-5.5, 0.0, 5.5]:
			Mason.uplight(root, Vector3(x, 0.4, z * 5.6), Vector3(x * 0.85, 5.2, 0), 7.0, 16.0)
	for x: float in [-3.0, 0.0, 3.0]:
		Mason.uplight(root, Vector3(x, 0.4, 0), Vector3(x, 5.0, 0.01), 2.2, 6.0, Color(1.0, 0.72, 0.42))


func _column(m: Mason, at: Vector3, radius: float, height: float, mat: Material) -> void:
	m.box(at, Vector3(radius * 2.7, 0.42, radius * 2.7), mat)
	m.column(at + Vector3.UP * 0.42, radius * 1.28, radius * 1.1, 0.14, mat)
	m.column(at + Vector3.UP * 0.56, radius, radius * 0.86, height - 1.0, mat)
	var head := at + Vector3.UP * (height - 0.44)
	m.column(head, radius * 0.95, radius * 1.15, 0.14, mat)
	for x: float in [-1.0, 1.0]:
		m.ball(head + Vector3(x * radius * 1.05, 0.2, 0), Vector3(radius * 0.42, radius * 0.42, radius * 1.15), mat)
	m.box(head + Vector3.UP * 0.28, Vector3(radius * 2.7, 0.17, radius * 2.7), mat)


## Templo egipcio al modo de Debod: dos portales, estanque y templo con cuatro columnas. Mira a -X.
func _temple(root: Node3D) -> void:
	var m := Mason.new()
	var length := 34.0
	# Estanque con borde de piedra.
	for z: float in [-5.2, 5.2]:
		m.box(Vector3(-3.0, 0, z), Vector3(length - 8.0, 0.34, 0.6), _granite)
		Mason.solid(root, Vector3(-3.0, 0, z), Vector3(length - 8.0, 0.34, 0.6))
	for x: float in [-16.0, 10.0]:
		m.box(Vector3(x, 0, 0), Vector3(0.6, 0.34, 11.0), _granite)
	m.box(Vector3(-3.0, 0, 0), Vector3(length - 8.0, 0.07, 10.4), _slate)
	# Pasarela central: se llega andando al templo.
	m.box(Vector3(-3.0, 0, 0), Vector3(length - 7.0, 0.24, 2.6), _sand)
	Mason.solid(root, Vector3(-3.0, 0, 0), Vector3(length - 7.0, 0.24, 2.6))
	var water := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(length - 8.4, 9.9)
	water.mesh = sheet
	water.position = Vector3(-3.0, 0.2, 0)
	var mirror := StandardMaterial3D.new()
	mirror.albedo_color = Color(0.05, 0.085, 0.09)
	mirror.metallic = 0.35
	mirror.roughness = 0.03
	water.material_override = mirror
	root.add_child(water)
	for x: float in [-11.5, -3.5]:
		_portal(root, m, Vector3(x, 0.2, 0))
	# Templo.
	var at := Vector3(13.6, 0, 0)
	m.box(at, Vector3(8.6, 0.3, 9.4), _sand)
	Mason.solid(root, at, Vector3(8.6, 0.3, 9.4))
	m.battered(at + Vector3(1.2, 0.3, 0), Vector2(5.6, 8.4), Vector2(5.2, 8.0), 4.5, _sand)
	Mason.solid(root, at + Vector3(1.2, 0.3, 0), Vector3(5.6, 4.6, 8.4))
	for z: float in [-3.75, 3.75]:
		m.battered(at + Vector3(-2.6, 0.3, z), Vector2(2.2, 0.95), Vector2(2.2, 0.7), 4.5, _sand)
		Mason.solid(root, at + Vector3(-2.6, 0.3, z), Vector3(2.2, 4.5, 0.95))
	for z: float in [-2.55, -0.95, 0.95, 2.55]:
		var foot := at + Vector3(-3.35, 0.3, z)
		m.column(foot, 0.42, 0.42, 0.18, _sand, 20)
		m.column(foot + Vector3.UP * 0.18, 0.31, 0.27, 2.9, _sand, 20)
		# Capitel de loto: campana y pétalos.
		m.column(foot + Vector3.UP * 3.08, 0.27, 0.52, 0.72, _sand, 20)
		for i in 8:
			var a := TAU * i / 8.0
			m.ball(foot + Vector3(cos(a) * 0.36, 3.5, sin(a) * 0.36), Vector3(0.12, 0.36, 0.12), _sand)
		m.box(foot + Vector3.UP * 3.8, Vector3(0.6, 0.34, 0.6), _sand)
		Mason.solid(root, foot, Vector3(0.6, 3.8, 0.6))
	# Antepechos entre columnas y arquitrabe.
	for z: float in [-1.75, 1.75]:
		m.box(at + Vector3(-3.35, 0.3, z), Vector3(0.24, 1.6, 1.05), _sand)
		Mason.solid(root, at + Vector3(-3.35, 0.3, z), Vector3(0.24, 1.6, 1.05))
	m.box(at + Vector3(-2.7, 4.42, 0), Vector3(2.1, 0.6, 8.2), _sand)
	m.box(at + Vector3(-1.55, 0.3, 0), Vector3(0.12, 2.9, 1.3), _slate)
	m.cavetto(at + Vector3(0.05, 4.9, 0), Vector2(7.6, 8.1), 0.62, 0.42, _sand)
	_winged_sun(m, at + Vector3(-4.12, 5.25, 0), 1.5)
	m.commit(root)
	for x: float in [-11.5, -3.5]:
		for z: float in [-2.6, 2.6]:
			Mason.uplight(root, Vector3(x - 3.2, 0.3, z), Vector3(x, 3.4, z * 0.4), 5.0, 9.0, Color(1.0, 0.68, 0.36))
	for z: float in [-3.4, 0.0, 3.4]:
		Mason.uplight(root, at + Vector3(-7.2, 0.3, z), at + Vector3(-2.0, 3.2, z * 0.8), 6.0, 12.0, Color(1.0, 0.68, 0.36))


func _portal(root: Node3D, m: Mason, at: Vector3) -> void:
	for z: float in [-1.0, 1.0]:
		m.battered(at + Vector3(0, 0, z * 1.62), Vector2(1.5, 1.35), Vector2(1.3, 1.15), 4.0, _sand)
		Mason.solid(root, at + Vector3(0, 0, z * 1.62), Vector3(1.5, 4.0, 1.35))
	m.box(at + Vector3.UP * 3.25, Vector3(1.36, 0.85, 3.9), _sand)
	m.cavetto(at + Vector3.UP * 4.08, Vector2(1.4, 4.3), 0.5, 0.32, _sand)
	_winged_sun(m, at + Vector3(-0.98, 4.38, 0), 0.95)


## Disco solar alado: el adorno de los dinteles egipcios.
func _winged_sun(m: Mason, at: Vector3, size: float) -> void:
	m.ball(at, Vector3(0.07, 0.2, 0.2) * size, _sand)
	for z: float in [-1.0, 1.0]:
		for i in 3:
			m.ball(at + Vector3(0.02, 0.06 - i * 0.07, z * (0.52 + i * -0.06)) * Vector3(1, size, size), Vector3(0.05, 0.055, 0.4 - i * 0.07) * size, _sand)


## Casa del Reloj, al modo de la vieja Casa de Correos de la Puerta del Sol. La fachada mira a +Z.
func _clock_house(root: Node3D) -> void:
	var m := Mason.new()
	var size := Vector3(17.0, 7.6, 8.4)
	var front := size.z * 0.5
	m.box(Vector3.ZERO, Vector3(size.x + 0.3, 0.55, size.z + 0.3), _granite)
	m.box(Vector3.ZERO, size, _brick)
	Mason.solid(root, Vector3.ZERO, size)
	m.box(Vector3(0, 0.5, 0), Vector3(size.x + 0.12, 3.0, size.z + 0.12), _granite)
	m.box(Vector3(0, 3.5, 0), Vector3(size.x + 0.4, 0.22, size.z + 0.4), _lime)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			for i in 9:
				var wide := 0.75 if i % 2 == 0 else 0.5
				m.box(Vector3(x * (size.x * 0.5 - wide * 0.5 + 0.06), 3.72 + i * 0.42, z * (front - wide * 0.5 + 0.06)), Vector3(wide, 0.38, wide), _lime)
	var glass := MadridKit._window()
	for z: float in [-1.0, 1.0]:
		for x: float in [-6.6, -4.4, -2.2, 0.0, 2.2, 4.4, 6.6]:
			var face := z * (front + 0.07)
			if x != 0.0 or z < 0.0:
				_window_at(m, Vector3(x, 1.05, face), Vector2(1.0, 1.75), z, glass)
			_window_at(m, Vector3(x, 4.25, face - z * 0.06), Vector2(1.0, 2.1), z, glass)
			if x != 0.0:
				m.box(Vector3(x, 4.05, face + z * 0.2), Vector3(1.5, 0.1, 0.5), _lime)
				_rail(m, Vector3(x, 4.15, face + z * 0.42), 1.44)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.6, 1.6]:
			_side_window(m, Vector3(x * (size.x * 0.5 + 0.07), 4.3, z), x, glass)
	# Portada y balcón corrido: aquí es donde mira todo el mundo a las doce.
	m.box(Vector3(0, 0.5, front + 0.12), Vector3(2.7, 3.0, 0.3), _lime)
	m.box(Vector3(0, 0.3, front + 0.26), Vector3(1.5, 2.55, 0.08), _mats.iron)
	m.box(Vector3(0, 3.62, front + 0.62), Vector3(5.6, 0.18, 1.2), _lime)
	_rail(m, Vector3(0, 3.8, front + 1.16), 5.5)
	m.box(Vector3(0, 7.5, 0), Vector3(size.x + 0.5, 0.2, size.z + 0.5), _lime)
	m.box(Vector3(0, 7.7, 0), Vector3(size.x + 1.0, 0.18, size.z + 1.0), _lime)
	m.pediment(Vector3(0, 7.88, front - 0.35), 6.4, 1.35, 1.1, _brick)
	m.box(Vector3(0, 7.88, 0), Vector3(size.x - 0.6, 0.5, size.z - 0.6), _slate)
	# Torre: cuerpo con las esferas, templete de la campana y bola.
	m.box(Vector3(0, 7.9, 0), Vector3(3.7, 1.5, 3.7), _granite)
	m.box(Vector3(0, 9.4, 0), Vector3(3.2, 2.9, 3.2), _brick)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			m.box(Vector3(x * 1.5, 9.4, z * 1.5), Vector3(0.44, 2.9, 0.44), _lime)
			m.column(Vector3(x * 0.85, 12.6, z * 0.85), 0.11, 0.1, 1.55, _mats.iron, 10)
	m.box(Vector3(0, 12.3, 0), Vector3(3.8, 0.3, 3.8), _lime)
	m.box(Vector3(0, 14.1, 0), Vector3(2.3, 0.14, 2.3), _mats.iron)
	m.column(Vector3(0, 14.2, 0), 1.1, 0.12, 0.95, _slate, 8)
	m.commit(root)
	var chimes := Chimes.new()
	chimes.name = "Chimes"
	chimes.position = Vector3(0, 10.85, 0)
	chimes.windows = glass
	root.add_child(chimes)
	var sign := Label3D.new()
	sign.text = "CASA DEL RELOJ"
	sign.font_size = 64
	sign.pixel_size = 0.0034
	sign.outline_size = 0
	sign.modulate = Color(0.2, 0.16, 0.12)
	sign.position = Vector3(0, 3.2, front + 0.285)
	sign.double_sided = false
	sign.visibility_range_end = 60.0
	root.add_child(sign)
	for x: float in [-6.0, -2.0, 2.0, 6.0]:
		Mason.uplight(root, Vector3(x, 0.3, front + 2.6), Vector3(x, 6.0, front), 9.0, 13.0)
	for z: float in [-1.0, 1.0]:
		Mason.uplight(root, Vector3(0, 8.2, z * 3.4), Vector3(0, 11.4, 0), 8.0, 9.0)


func _window_at(m: Mason, at: Vector3, size: Vector2, way: float, glass: Material) -> void:
	m.box(at, Vector3(size.x + 0.34, size.y + 0.3, 0.12), _lime)
	m.box(at + Vector3(0, 0.12, way * 0.035), Vector3(size.x, size.y, 0.1), glass)
	m.box(at + Vector3(0, 0.12, way * 0.05), Vector3(0.06, size.y, 0.1), _cream)
	m.box(at + Vector3(0, size.y * 0.62, way * 0.05), Vector3(size.x, 0.06, 0.1), _cream)


func _side_window(m: Mason, at: Vector3, way: float, glass: Material) -> void:
	m.box(at, Vector3(0.12, 2.3, 1.3), _lime)
	m.box(at + Vector3(way * 0.035, 0.12, 0), Vector3(0.1, 2.0, 1.0), glass)


func _rail(m: Mason, at: Vector3, wide: float) -> void:
	m.box(at + Vector3.UP * 0.85, Vector3(wide, 0.05, 0.05), _mats.iron)
	var bars := int(wide / 0.14)
	for i in bars + 1:
		m.box(at + Vector3(-wide * 0.5 + wide * i / bars, 0, 0), Vector3(0.022, 0.86, 0.022), _mats.iron)


static func _window() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.06, 0.07)
	mat.roughness = 0.08
	mat.metallic = 0.3
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.72, 0.4)
	mat.emission_energy_multiplier = 0.0 # Chimes la sube de noche.
	return mat
