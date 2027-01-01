class_name MoroccoKit
extends SpainKit
## El rincón de Marruecos: puerta de medina, alminar, calle azul y zoco. Modelos propios, a escala reducida,
## a partir de arquitectura tradicional. Se colocan en "landmarks", como los demás.

const KINDS := ["bab", "alminar", "chauen", "zoco", "riad"]

var _earth := Surface.make("tapial", Color(0.72, 0.45, 0.31), 0.95) ## Tapial rojizo.
var _plaster := Surface.make("cal", Color(0.8, 0.76, 0.67), 0.9)
var _blue := Surface.make("cal", Color(0.16, 0.4, 0.74), 0.9)
var _pale := Surface.make("cal", Color(0.38, 0.58, 0.78), 0.92)
var _lane := Surface.make("suelo", Color(0.24, 0.38, 0.52), 0.95)
var _slab := Surface.make("suelo", Color(0.4, 0.47, 0.52), 0.95)
var _green := Surface.make("puerta", Color(0.07, 0.36, 0.25), 0.4)
var _iron := Surface.make("metal", Color(0.08, 0.09, 0.1), 0.5, 0.6)
var _clay := Surface.make("barro", Color(0.68, 0.33, 0.2), 0.9)
var _leaf := HomeKit.paint(Color(0.16, 0.34, 0.12), 0.95)
var _petal := HomeKit.paint(Color(0.82, 0.12, 0.3), 0.8)
var _zellige_blue := Surface.tiles([Color(0.93, 0.92, 0.86), Color(0.08, 0.27, 0.62), Color(0.2, 0.55, 0.75)])
var _zellige_green := Surface.tiles([Color(0.93, 0.92, 0.84), Color(0.05, 0.38, 0.26), Color(0.85, 0.62, 0.18)])
var _lime := Surface.make("yeso", Color(0.82, 0.77, 0.68), 0.9) ## Cal cuidada, la del riad.
var _floor := Surface.tiles([Color(0.5, 0.27, 0.17), Color(0.43, 0.21, 0.13), Color(0.58, 0.36, 0.24)], 1.6, 0.7)
var _glow: StandardMaterial3D
var _mats_bark: StandardMaterial3D
var _shrub: ArrayMesh
var _shrub_leaf: ShaderMaterial


func _init(mats: MaterialLibrary) -> void:
	super(mats)
	_mats_bark = mats.bark
	_glow = HomeKit.paint(Color(0.95, 0.6, 0.2), 0.3, 0.4)
	_glow.emission_enabled = true
	_glow.emission = Color(1.0, 0.55, 0.18)
	_glow.emission_energy_multiplier = 0.8


## Almena escalonada.
func _step_merlons(m: Mason, from: Vector3, to: Vector3, mat: Material, gap: float = 1.25) -> void:
	var count := maxi(1, int(from.distance_to(to) / gap))
	for i in count + 1:
		var at := from.lerp(to, float(i) / count)
		m.box(at, Vector3(0.8, 0.45, 0.45), mat)
		m.box(at + Vector3.UP * 0.45, Vector3(0.42, 0.4, 0.45), mat)


## Geranio: hojas de verdad y cabezuelas de flores menudas en vez de bolas.
func _bloom(m: Mason, at: Vector3, wide: float, heads: int) -> void:
	if _shrub == null:
		_shrub = Meadow._bush(64, 1.0, 1.5, 0.3)
		_shrub_leaf = TreeKit.new(_mats_bark).leaves_of("olivo").duplicate() as ShaderMaterial
		_shrub_leaf.set_shader_parameter("tint", Color(0.55, 0.8, 0.42))
		_shrub_leaf.set_shader_parameter("wind", 0.012)
	m._add(_shrub, Transform3D(Basis.from_scale(Vector3.ONE * wide), at), _shrub_leaf)
	for i in heads:
		var a := i * 2.399963
		var head := at + Vector3(cos(a) * wide * 0.85, wide * (0.75 + (i % 5) * 0.28), sin(a) * wide * 0.85)
		for k in 6:
			var b := k * 2.399963
			m.column(head + Vector3(cos(b), 0.35 * (k % 2), sin(b)) * 0.022, 0.016, 0.02, 0.012, _petal, 5)


func _night_lamp(root: Node3D, at: Vector3, energy: float = 2.4, reach: float = 9.0) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = Color(1.0, 0.68, 0.36)
	lamp.omni_range = reach
	lamp.light_energy = 0.0
	lamp.visible = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 60.0
	lamp.distance_fade_length = 20.0
	lamp.set_meta("night_energy", energy)
	lamp.add_to_group("night_light")
	root.add_child(lamp)


# --- Puerta de medina, al modo de Fez ------------------------------------------------

## Tres arcos de herradura. Por fuera es azul; por dentro, verde.
func _bab(root: Node3D, m: Mason) -> void:
	var top := 10.5
	for x: float in [-7.95, -3.3, 3.3, 7.95]:
		var wide := 2.3 if absf(x) > 5.0 else 2.2
		m.box(Vector3(x, 0, 0), Vector3(wide, top, 3.6), _earth)
		Mason.solid(root, Vector3(x, 0, 0), Vector3(wide, top, 3.8))
		for side: Array in [[1.84, _zellige_blue], [-1.84, _zellige_green]]:
			m.box(Vector3(x, 1.1, side[0]), Vector3(wide, top - 1.1, 0.14), side[1])
			m.box(Vector3(x, 0, side[0]), Vector3(wide + 0.04, 1.1, 0.2), _plaster)
	for arch: Array in [[0.0, 2.2, 4.3], [-5.6, 1.2, 3.0], [5.6, 1.2, 3.0]]:
		var at := Vector3(arch[0], 0, 0)
		m.spandrel(at, arch[1], arch[2], top, 3.6, _earth)
		for side: Array in [[1.84, _zellige_blue, _blue], [-1.84, _zellige_green, _green]]:
			m.spandrel(at + Vector3(0, 0, side[0]), arch[1], arch[2], top, 0.14, side[1])
			m.striped_arch(at + Vector3(0, 0, side[0] * 1.05), float(arch[1]) - 0.12, arch[2], 0.4, 0.2, _plaster, side[2], PI * 1.24, 19)
	for side: float in [1.9, -1.9]:
		m.box(Vector3(0, top - 1.25, side), Vector3(18.3, 0.16, 0.2), _plaster)
		m.box(Vector3(0, top - 0.2, side), Vector3(18.5, 0.35, 0.4), _plaster)
	_step_merlons(m, Vector3(-8.8, top, 0), Vector3(8.8, top, 0), _plaster)
	# Muralla de tapial a los lados.
	for x: float in [-1.0, 1.0]:
		var mid := Vector3(x * 21.0, 0, 0)
		m.box(mid, Vector3(23.8, 6.5, 1.8), _earth)
		Mason.solid(root, mid, Vector3(23.8, 6.5, 1.8))
		_step_merlons(m, Vector3(x * 9.8, 6.5, 0), Vector3(x * 32.0, 6.5, 0), _earth)
		m.battered(Vector3(x * 34.0, 0, 0), Vector2(5.0, 5.0), Vector2(4.4, 4.4), 9.0, _earth)
		Mason.solid(root, Vector3(x * 34.0, 0, 0), Vector3(4.8, 9.0, 4.8))
		for z: float in [-1.95, 1.95]:
			_step_merlons(m, Vector3(x * 34.0 - 1.8, 9.0, z), Vector3(x * 34.0 + 1.8, 9.0, z), _earth)
		m.box(Vector3(x * 34.0, 6.6, 2.32), Vector3(2.2, 1.0, 0.12), _zellige_blue)
	root.set_meta("front", 6.5)
	for x: float in [-7.0, 7.0]:
		Mason.uplight(root, Vector3(x, 0.4, 7.5), Vector3(x * 0.4, 7.0, 0), 11.0, 18.0)
		Mason.uplight(root, Vector3(x, 0.4, -7.5), Vector3(x * 0.4, 7.0, 0), 8.0, 18.0)


# --- Alminar almohade, primo de la Giralda ----------------------------------------------

func _alminar(root: Node3D, m: Mason) -> void:
	var w := 7.6
	var tall := 23.0
	m.box(Vector3.ZERO, Vector3(w + 1.0, 0.8, w + 1.0), _ashlar)
	m.box(Vector3.ZERO, Vector3(w, tall, w), _earth)
	Mason.solid(root, Vector3.ZERO, Vector3(w + 0.4, tall, w + 0.4))
	var faces: Array = []
	for i in 4:
		faces.append(Transform3D(Basis(Vector3.UP, PI * 0.5 * i), Vector3.ZERO))
	m.repeat(func(face: Mason) -> void:
		var z := w * 0.5
		for x: float in [-z + 0.3, z - 0.3]:
			face.box(Vector3(x, 0.8, z), Vector3(0.6, tall - 0.8, 0.16), _earth)
		# Ventanas gemelas bajo arcos, cada piso con su paño.
		for h: float in [4.0, 9.6]:
			for x: float in [-0.7, 0.7]:
				face.box(Vector3(x, h, z), Vector3(0.8, 1.7, 0.08), _dark)
				face.striped_arch(Vector3(x, h, z + 0.05), 0.42, 1.7, 0.2, 0.14, _plaster, _clay, PI * 1.2, 11)
			face.box(Vector3(0, h - 0.25, z + 0.06), Vector3(3.4, 0.18, 0.2), _plaster)
		for r in 5:
			for c in 5:
				var o := Vector3((c - 2) * 1.15, 14.4 + r * 0.95, z + 0.04)
				for s: float in [-1.0, 1.0]:
					face.bar(o + Vector3(s * 0.575, 0, 0), o + Vector3(0, 0.5, 0), 0.12, _plaster)
					face.bar(o + Vector3(s * 0.575, 0.95, 0), o + Vector3(0, 0.45, 0), 0.12, _plaster)
		face.box(Vector3(0, 20.1, z), Vector3(w + 0.1, 1.9, 0.12), _zellige_green)
		face.box(Vector3(0, 19.95, z), Vector3(w + 0.2, 0.15, 0.24), _plaster)
		face.box(Vector3(0, 22.0, z), Vector3(w + 0.2, 0.2, 0.24), _plaster)
		_step_merlons(face, Vector3(-z + 0.3, tall, z - 0.2), Vector3(z - 0.3, tall, z - 0.2), _earth), faces)
	m.box(Vector3(0, tall, 0), Vector3(3.6, 5.0, 3.6), _earth)
	m.repeat(func(face: Mason) -> void:
		face.box(Vector3(0, tall + 0.8, 1.8), Vector3(1.0, 1.9, 0.08), _dark)
		face.striped_arch(Vector3(0, tall + 0.8, 1.86), 0.52, 1.9, 0.24, 0.14, _plaster, _clay, PI * 1.2, 11)
		face.box(Vector3(0, tall + 3.9, 1.82), Vector3(3.6, 0.8, 0.1), _zellige_green)
		_step_merlons(face, Vector3(-1.4, tall + 5.0, 1.6), Vector3(1.4, tall + 5.0, 1.6), _earth, 0.95), faces)
	m.ball(Vector3(0, tall + 5.2, 0), Vector3(1.35, 1.6, 1.35), _plaster)
	m.column(Vector3(0, tall + 6.6, 0), 0.06, 0.04, 3.1, _gold, 8)
	for ball: Array in [[7.3, 0.44], [8.2, 0.33], [8.9, 0.22]]:
		m.ball(Vector3(0, tall + ball[0], 0), Vector3.ONE * float(ball[1]), _gold)
	root.set_meta("front", 7.5)
	for i in 4:
		var out := Vector3(sin(PI * 0.5 * i), 0, cos(PI * 0.5 * i))
		Mason.uplight(root, out * 10.0 + Vector3.UP * 0.4, out * 2.0 + Vector3.UP * 17.0, 22.0, 32.0)


# --- Calle azul, al modo de Chauen --------------------------------------------------------

## Corre hacia +Z desde el origen. Las casas miran a la calle.
func _chauen(root: Node3D, m: Mason) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 212
	m.box(Vector3(0, 0, 15), Vector3(7.2, 0.05, 30), _lane)
	for i in 15:
		m.box(Vector3(rng.randf_range(-0.3, 0.3), 0, 1.0 + i * 2.0), Vector3(1.9, 0.058, 1.2), _slab)
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var tall := rng.randf_range(4.2, 7.2)
			var at := Vector3(side * 7.0, 0, 3.0 + i * 6.0)
			var wall: Material = [_pale, _blue, _plaster][rng.randi() % 3] if i % 2 == 0 else _pale
			var pots := rng.randi_range(1, 3)
			if side > 0.0 and i == 2:
				continue # Aquí está la entrada del riad.
			Mason.solid(root, at, Vector3(6.8, tall, 5.96))
			m.repeat(func(house: Mason) -> void:
				house.box(Vector3.ZERO, Vector3(5.96, tall, 6.8), wall)
				house.box(Vector3(0, 0, 0.04), Vector3(5.97, 1.7, 6.8), _blue)
				house.box(Vector3(0, tall, 0), Vector3(6.1, 0.22, 7.0), _plaster)
				# Puerta con arco de herradura y clavos.
				house.box(Vector3(-0.9, 0, 3.46), Vector3(1.3, 2.1, 0.1), _wood if i % 2 == 0 else _green)
				house.striped_arch(Vector3(-0.9, 0, 3.48), 0.62, 2.0, 0.24, 0.16, _plaster, _blue, PI * 1.2, 11)
				for step in 7:
					var up := (step + 0.5) / 7.0 * 0.62
					house.box(Vector3(-0.9, 2.0 + step / 7.0 * 0.62, 3.46), Vector3(2.0 * sqrt(0.3844 - up * up), 0.0886, 0.1), _wood if i % 2 == 0 else _green)
				for row in 4:
					for nail in 3:
						house.ball(Vector3(-1.3 + nail * 0.4, 0.4 + row * 0.45, 3.52), Vector3.ONE * 0.035, _gold)
				house.box(Vector3(-0.9, 0, 3.75), Vector3(1.7, 0.16, 0.6), _pale)
				# Ventanas con reja.
				for h: float in [1.5, 3.9]:
					if h + 1.2 > tall - 0.3:
						continue
					house.box(Vector3(1.4, h, 3.42), Vector3(1.15, 1.2, 0.08), _plaster)
					house.box(Vector3(1.4, h + 0.1, 3.45), Vector3(0.9, 1.0, 0.08), _dark)
					for bar in 5:
						house.box(Vector3(1.0 + bar * 0.2, h + 0.1, 3.53), Vector3(0.03, 1.0, 0.03), _iron)
					house.box(Vector3(1.4, h + 0.55, 3.53), Vector3(0.9, 0.03, 0.03), _iron)
				for p in pots:
					var pot := Vector3(0.35 + p * 0.75, 0, 3.78)
					house.column(pot, 0.14, 0.2, 0.34, _clay, 12)
					_bloom(house, pot + Vector3.UP * 0.34, 0.2, 9)
				# Farol junto a la puerta.
				house.bar(Vector3(0.05, 2.9, 3.4), Vector3(0.05, 2.9, 3.8), 0.04, _iron)
				_lamp_body(house, Vector3(0.05, 2.62, 3.78), 1.1), [Transform3D(Basis(Vector3.UP, -side * PI * 0.5), at)])
	# Arcos que cruzan la calle.
	for z: float in [12.0, 24.0]:
		for x: float in [-3.0, 3.0]:
			m.box(Vector3(x, 0, z), Vector3(1.4, 4.9, 0.8), _blue)
			Mason.solid(root, Vector3(x, 0, z), Vector3(1.4, 4.9, 0.8))
		m.spandrel(Vector3(0, 0, z), 2.3, 2.5, 4.9, 0.8, _blue)
		for depth: float in [-0.42, 0.42]:
			m.striped_arch(Vector3(0, 0, z + depth), 2.2, 2.5, 0.3, 0.08, _plaster, _pale, PI * 1.12, 17)
	for z: float in [4.0, 16.0, 27.0]:
		_night_lamp(root, Vector3(0, 3.2, z), 4.5, 11.0)
	root.set_meta("front", -1.2)


# --- Zoco ------------------------------------------------------------------------------------

func _zoco(root: Node3D, m: Mason) -> void:
	m.box(Vector3.ZERO, Vector3(30, 0.05, 24), _floor)
	# Fuente de azulejo en el centro.
	m.column(Vector3.ZERO, 2.3, 2.3, 0.75, _zellige_blue, 8)
	m.column(Vector3.UP * 0.75, 2.42, 2.42, 0.1, _plaster, 8)
	m.column(Vector3.UP * 0.82, 2.0, 2.0, 0.05, HomeKit.paint(Color(0.1, 0.36, 0.42), 0.05, 0.2), 8)
	m.column(Vector3.UP * 0.8, 0.2, 0.16, 0.9, _plaster, 8)
	m.column(Vector3.UP * 1.6, 0.25, 0.8, 0.25, _zellige_blue, 16)
	Mason.solid(root, Vector3.ZERO, Vector3(4.2, 0.9, 4.2))
	var goods := ["especias", "alfombras", "tajines", "faroles", "babuchas"]
	for i in goods.size():
		var side := -1.0 if i < 3 else 1.0
		var at := Vector3(side * 11.0, 0, -7.0 + (i if i < 3 else i - 3) * 7.0)
		var stand := Node3D.new()
		stand.position = at
		stand.rotation.y = -side * PI * 0.5
		root.add_child(stand)
		_shop(stand, str(goods[i]), i)
		_night_lamp(root, at + Vector3(-side * 0.8, 2.1, 0), 5.5, 10.0)
	_night_lamp(root, Vector3(0, 3.0, -3.4), 4.0, 12.0)
	root.set_meta("front", -9.5)


## Puesto de cuatro metros. El género mira a +Z.
func _shop(stand: Node3D, goods: String, turn: int) -> void:
	var m := Mason.new()
	for x: float in [-1.95, 1.95]:
		for z: float in [-1.1, 1.1]:
			m.column(Vector3(x, 0, z), 0.06, 0.05, 2.7 if z < 0.0 else 2.35, _wood, 8)
	m.box(Vector3(0, 0, 0.3), Vector3(3.9, 0.75, 1.3), _wood)
	m.box(Vector3(0, 0.75, 0.3), Vector3(4.0, 0.06, 1.4), _clay)
	Mason.solid(stand, Vector3(0, 0, 0.0), Vector3(4.0, 1.2, 2.2))
	var cloth := ShaderMaterial.new()
	cloth.shader = preload("res://shaders/stripes.gdshader")
	cloth.set_shader_parameter("color_a", [Color(0.78, 0.3, 0.12), Color(0.6, 0.1, 0.16), Color(0.1, 0.42, 0.4), Color(0.8, 0.56, 0.12), Color(0.16, 0.34, 0.62)][turn])
	HomeKit.box(stand, Vector3(0, 2.58, 0), Vector3(4.4, 0.04, 2.7), cloth, Vector3(0.16, 0, 0))
	var counter := 0.81
	var tones := [Color(0.85, 0.5, 0.06), Color(0.65, 0.12, 0.05), Color(0.46, 0.28, 0.1), Color(0.86, 0.7, 0.14), Color(0.3, 0.4, 0.14), Color(0.75, 0.33, 0.1)]
	match goods:
		"especias":
			for i in 10:
				var spot := Vector3(-1.6 + (i % 5) * 0.8, counter, 0.02 + (i / 5) * 0.62)
				m.column(spot, 0.24, 0.29, 0.2, HomeKit.paint(Color(0.74, 0.64, 0.46), 0.95), 14)
				m.column(spot + Vector3.UP * 0.19, 0.27, 0.01, 0.36, HomeKit.paint(tones[i % 6], 1.0), 18)
		"alfombras":
			for i in 3:
				var rug := Surface.tiles([tones[1], [Color(0.12, 0.16, 0.36), Color(0.75, 0.6, 0.36), Color(0.1, 0.32, 0.3)][i], tones[3]], 1.7, 1.0, true)
				m.box(Vector3(-1.3 + i * 1.3, 0.75, -1.15), Vector3(1.15, 1.75, 0.04), rug)
				m.box(Vector3(-1.25 + i * 1.25, counter, 0.3), Vector3(1.05, 0.1 + i * 0.07, 0.9), rug)
		"tajines":
			var glaze := [Color(0.1, 0.3, 0.6), Color(0.72, 0.3, 0.14), Color(0.08, 0.42, 0.3), Color(0.86, 0.66, 0.2), Color(0.9, 0.88, 0.8)]
			for i in 9:
				var spot := Vector3(-1.6 + (i % 5) * 0.8 + (i / 5) * 0.4, counter, 0.0 + (i / 5) * 0.6)
				var mat := HomeKit.paint(glaze[i % 5], 0.18)
				m.column(spot, 0.2, 0.27, 0.09, mat, 18)
				m.column(spot + Vector3.UP * 0.09, 0.24, 0.05, 0.28, mat, 18)
				m.ball(spot + Vector3.UP * 0.4, Vector3.ONE * 0.055, mat)
		"faroles":
			for i in 7:
				var hang := Vector3(-1.6 + i * 0.53, 1.75 + (i % 3) * 0.14, 0.75 - (i % 2) * 0.5)
				m.bar(hang, hang + Vector3.UP * 0.5, 0.015, _iron)
				_lamp_body(m, hang, 0.9)
				m.column(Vector3(hang.x, counter, 0.35), 0.12, 0.08, 0.28, _gold, 8)
		"babuchas":
			for i in 24:
				var spot := Vector3(-1.7 + (i % 8) * 0.48, counter, -0.1 + (i / 8) * 0.36)
				var hide := HomeKit.paint([Color(0.86, 0.66, 0.1), Color(0.7, 0.12, 0.12), Color(0.1, 0.3, 0.55), Color(0.92, 0.9, 0.84)][(i + i / 8) % 4], 0.6)
				for foot: float in [-0.07, 0.07]:
					m.ball(spot + Vector3(foot, 0.05, 0), Vector3(0.052, 0.045, 0.14), hide)
	m.commit(stand)


# --- Riad de Khadija -------------------------------------------------------------------------

## Patio con galería de arcos y azotea. El origen es la fuente; se entra por -X, desde la calle azul.
func _riad(root: Node3D, m: Mason) -> void:
	const HALF := 8.0
	const INNER := 4.9
	const ROOF := 3.6
	const TOP := 3.9
	m.box(Vector3.ZERO, Vector3(HALF * 2.0, 0.05, HALF * 2.0), _floor)
	m.box(Vector3.ZERO, Vector3(8.6, 0.06, 8.6), _zellige_green)
	# Muros, con zócalo de azulejo por dentro.
	for side: float in [-1.0, 1.0]:
		_wall(root, m, Vector3(0, 0, side * (HALF - 0.15)), Vector3(HALF * 2.0, 5.0, 0.3))
		m.box(Vector3(0, 0, side * (HALF - 0.32)), Vector3(HALF * 2.0 - 0.6, 1.5, 0.04), _zellige_blue)
		m.box(Vector3(0, 1.5, side * (HALF - 0.33)), Vector3(HALF * 2.0 - 0.6, 0.09, 0.06), _green)
		var piece := (HALF - 1.0)
		_wall(root, m, Vector3(-HALF + 0.15, 0, side * (1.0 + piece * 0.5)), Vector3(0.3, 5.0, piece))
		m.box(Vector3(-HALF + 0.32, 0, side * (1.0 + piece * 0.5)), Vector3(0.04, 1.5, piece - 0.3), _zellige_blue)
	_wall(root, m, Vector3(HALF - 0.15, 0, 0), Vector3(0.3, 5.0, HALF * 2.0))
	m.box(Vector3(HALF - 0.32, 0, 0), Vector3(0.04, 1.5, HALF * 2.0 - 0.6), _zellige_blue)
	m.box(Vector3(HALF - 0.33, 1.5, 0), Vector3(0.06, 0.09, HALF * 2.0 - 0.6), _green)
	_wall(root, m, Vector3(-HALF + 0.15, 2.6, 0), Vector3(0.3, 2.4, 2.0))
	_step_merlons(m, Vector3(-HALF + 0.3, 5.0, HALF - 0.2), Vector3(HALF - 0.3, 5.0, HALF - 0.2), _lime)
	_step_merlons(m, Vector3(-HALF + 0.3, 5.0, -HALF + 0.2), Vector3(HALF - 0.3, 5.0, -HALF + 0.2), _lime)
	# Arcadas del patio.
	var turns: Array = []
	for i in 4:
		turns.append(Transform3D(Basis(Vector3.UP, i * PI * 0.5), Vector3.ZERO))
	m.repeat(func(face: Mason) -> void:
		for i in 3:
			var x := (i - 1) * INNER * 2.0 / 3.0
			face.spandrel(Vector3(x, 0, INNER), 1.38, 1.95, ROOF, 0.3, _lime)
			for depth: float in [-0.17, 0.17]:
				face.striped_arch(Vector3(x, 0, INNER + depth), 1.3, 1.95, 0.24, 0.06, _green, _lime, PI * 1.14, 15)
			face.column(Vector3(x - INNER / 3.0, 0, INNER), 0.17, 0.15, 1.75, _lime, 12)
			face.box(Vector3(x - INNER / 3.0, 0, INNER), Vector3(0.44, 0.22, 0.44), _zellige_green)
			face.box(Vector3(x - INNER / 3.0, 1.75, INNER), Vector3(0.5, 0.24, 0.42), _wood)
		# Alero de teja verde y pretil de la azotea.
		face.box(Vector3(0, ROOF, INNER - 0.22), Vector3(INNER * 2.0 - 0.1, 0.1, 0.55), _wood)
		for i in 28:
			face.bar(Vector3(-INNER + 0.2 + i * 0.35, ROOF + 0.14, INNER - 0.5), Vector3(-INNER + 0.2 + i * 0.35, ROOF + 0.42, INNER + 0.02), 0.2, _green)
		face.box(Vector3(0, TOP, INNER + 0.1), Vector3(INNER * 2.0 + 0.4, 0.95, 0.2), _lime)
		face.box(Vector3(0, TOP + 0.95, INNER + 0.1), Vector3(INNER * 2.0 + 0.5, 0.07, 0.3), _zellige_blue), turns)
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI * 0.5)
		for x: float in [-INNER, -INNER / 3.0, INNER / 3.0]:
			Mason.solid(root, turn * Vector3(x, 0, INNER), Vector3(0.4, ROOF, 0.4))
		var rail := (turn * Vector3(INNER * 2.0 + 0.4, 0, 0.2)).abs()
		Mason.solid(root, turn * Vector3(0, TOP, INNER + 0.1), Vector3(maxf(rail.x, 0.2), 1.0, maxf(rail.z, 0.2)))
	# Azotea transitable, con techo de cedro por debajo. Al fondo queda el hueco de la escalera.
	var wide := HALF - 0.3
	var deep := wide - INNER
	for slab: Array in [
		[Vector3(0, ROOF, INNER + deep * 0.5), Vector3(wide * 2.0, 0.3, deep)],
		[Vector3(-INNER - deep * 0.5, ROOF, 0), Vector3(deep, 0.3, INNER * 2.0)],
		[Vector3(INNER + deep * 0.5, ROOF, 0), Vector3(deep, 0.3, INNER * 2.0)],
		[Vector3(0, ROOF, -INNER - 0.75), Vector3(wide * 2.0, 0.3, 1.5)],
		[Vector3(-3.1, ROOF, -INNER - 1.5 - (deep - 1.5) * 0.5), Vector3(wide * 2.0 - 6.2, 0.3, deep - 1.5)],
	]:
		m.box(slab[0], slab[1], _clay)
		m.box(slab[0] - Vector3.UP * 0.05, slab[1] * Vector3(1, 0.17, 1), _wood)
		Mason.solid(root, slab[0], slab[1])
	var lane := -INNER - 1.5 - (deep - 1.5) * 0.5
	var foot := Vector3(7.1, 0, lane)
	var head := Vector3(1.5, TOP, lane)
	const STEPS := 20
	for i in STEPS:
		var t := (i + 0.5) / STEPS
		m.box(Vector3(lerpf(foot.x, head.x, t), 0, lane), Vector3((foot.x - head.x) / STEPS + 0.01, TOP * (i + 1) / STEPS, deep - 1.5), _lime)
		m.box(Vector3(lerpf(foot.x, head.x, t) + (foot.x - head.x) / STEPS * 0.5, TOP * i / STEPS, lane), Vector3(0.03, TOP / STEPS - 0.02, deep - 1.52), _zellige_blue if i % 2 == 0 else _zellige_green)
	_ramp(root, foot, head, deep - 1.5)
	# Costado liso de la escalera.
	var cheek := lane + (deep - 1.5) * 0.5 + 0.012
	m._quad(Vector3.ZERO, [Vector3(foot.x, 0, cheek), Vector3(head.x - 0.02, 0, cheek), Vector3(head.x - 0.02, TOP, cheek), Vector3(head.x - 0.02, TOP, cheek)], Vector3.BACK, _lime)
	# Antepecho del hueco.
	m.box(Vector3(4.6, TOP, -INNER - 1.46), Vector3(6.0, 0.9, 0.1), _lime)
	Mason.solid(root, Vector3(4.6, TOP, -INNER - 1.46), Vector3(6.0, 1.0, 0.1))
	_riad_door(root, m, HALF)
	_riad_things(root, m, TOP)
	root.set_meta("front", -40.0)


func _wall(root: Node3D, m: Mason, at: Vector3, size: Vector3) -> void:
	m.box(at, size, _lime)
	Mason.solid(root, at, size)


## Rampa invisible bajo los peldaños: se sube andando, sin saltos.
func _ramp(root: Node3D, foot: Vector3, head: Vector3, wide: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for z: float in [-wide * 0.5, wide * 0.5]:
		points.append_array([foot + Vector3(0.3, -0.05, z), Vector3(head.x, -0.05, head.z + z), head + Vector3(0, 0, z)])
	hull.points = points
	shape.shape = hull
	body.add_child(shape)
	root.add_child(body)


## Zaguán: atraviesa la hilera de casas de la calle azul.
func _riad_door(root: Node3D, m: Mason, half: float) -> void:
	var from := -half - 6.8
	var middle := -half - 3.4
	for side: float in [-1.0, 1.0]:
		m.box(Vector3(middle, 0, side * 2.005), Vector3(6.8, 5.6, 2.01), _pale)
		m.box(Vector3(middle - 0.02, 0, side * 2.015), Vector3(6.81, 1.7, 2.0), _blue)
		m.box(Vector3(middle, 0, side * 0.985), Vector3(6.7, 1.5, 0.04), _zellige_blue)
		m.box(Vector3(middle, 1.5, side * 0.98), Vector3(6.7, 0.08, 0.06), _green)
		Mason.solid(root, Vector3(middle, 0, side * 2.005), Vector3(6.8, 5.6, 2.01))
		# Hojas abiertas contra la pared, claveteadas.
		m.box(Vector3(from + 0.75, 0.06, side * 0.92), Vector3(1.1, 2.3, 0.07), _green)
		for row in 5:
			for nail in 4:
				m.ball(Vector3(from + 0.35 + nail * 0.27, 0.4 + row * 0.42, side * 0.875), Vector3.ONE * 0.03, _gold)
		m.column(Vector3(from - 0.35, 0, side * 1.5), 0.2, 0.27, 0.45, _clay, 12)
		_bloom(m, Vector3(from - 0.35, 0.43, side * 1.5), 0.3, 16)
	m.box(Vector3(middle, 2.65, 0), Vector3(6.8, 2.95, 2.0), _pale)
	Mason.solid(root, Vector3(middle, 2.65, 0), Vector3(6.8, 2.95, 2.0))
	m.box(Vector3(middle, 5.6, 0), Vector3(7.0, 0.22, 6.1), _lime)
	m.box(Vector3(middle, 2.6, 0), Vector3(6.7, 0.06, 1.96), _wood)
	m.box(Vector3(middle, 0, 0), Vector3(6.9, 0.055, 1.96), _floor)
	m.repeat(func(face: Mason) -> void:
		face.box(Vector3(0, 2.62, 0.03), Vector3(2.7, 0.9, 0.06), _zellige_green)
		face.box(Vector3(0, 3.52, 0.06), Vector3(2.9, 0.1, 0.14), _gold)
		for x: float in [-1.14, 1.14]:
			face.box(Vector3(x, 0, 0.05), Vector3(0.26, 2.62, 0.1), _zellige_green)
		for i in 7:
			face.box(Vector3(-1.2 + i * 0.4, 3.75, 0.25), Vector3(0.38, 0.09, 0.5), _green), [Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(from, 0, 0))])
	_night_lamp(root, Vector3(middle, 2.3, 0), 3.0, 7.0)
	_lantern(m, Vector3(middle, 2.05, 0), 0.5)
	m.box(Vector3(from - 0.08, 2.86, 0), Vector3(0.06, 0.44, 1.9), _green)
	m.box(Vector3(from - 0.07, 2.82, 0), Vector3(0.05, 0.52, 1.98), _gold)
	var sign := Label3D.new()
	sign.text = "Riad Khadija"
	sign.font_size = 56
	sign.pixel_size = 0.0045
	sign.modulate = Color(0.98, 0.92, 0.74)
	sign.outline_size = 8
	sign.position = Vector3(from - 0.13, 3.08, 0)
	sign.rotation.y = -PI * 0.5
	sign.visibility_range_end = 40.0
	root.add_child(sign)


func _lantern(m: Mason, at: Vector3, drop: float) -> void:
	m.bar(at + Vector3.UP * 0.2, at + Vector3.UP * (0.2 + drop), 0.015, _iron)
	_lamp_body(m, at)


## Farol de ocho caras: vidrio dentro, nervios y remates de latón.
func _lamp_body(m: Mason, at: Vector3, size: float = 1.0) -> void:
	m.column(at - Vector3.UP * 0.15 * size, 0.095 * size, 0.12 * size, 0.3 * size, _glow, 8)
	for i in 8:
		var way := Vector3(sin(i * TAU / 8.0), 0, cos(i * TAU / 8.0))
		m.bar(at + way * 0.1 * size - Vector3.UP * 0.16 * size, at + way * 0.126 * size + Vector3.UP * 0.16 * size, 0.014 * size, _gold)
	for band: float in [-0.05, 0.05]:
		m.column(at + Vector3.UP * (band - 0.006) * size, 0.116 * size, 0.118 * size, 0.012 * size, _gold, 8)
	m.column(at + Vector3.UP * 0.15 * size, 0.15 * size, 0.05 * size, 0.1 * size, _gold, 8)
	m.column(at + Vector3.UP * 0.25 * size, 0.05 * size, 0.015 * size, 0.09 * size, _gold, 8)
	m.column(at - Vector3.UP * 0.19 * size, 0.06 * size, 0.115 * size, 0.045 * size, _gold, 8)
	m.column(at - Vector3.UP * 0.26 * size, 0.008 * size, 0.03 * size, 0.07 * size, _gold, 8)


func _riad_things(root: Node3D, m: Mason, top: float) -> void:
	# Fuente, con pétalos en el agua.
	m.column(Vector3.ZERO, 1.25, 1.25, 0.5, _zellige_blue, 8)
	m.column(Vector3.UP * 0.5, 1.33, 1.33, 0.08, _lime, 8)
	m.column(Vector3.UP * 0.55, 1.08, 1.08, 0.05, HomeKit.paint(Color(0.08, 0.34, 0.38), 0.04, 0.2), 8)
	m.column(Vector3.UP * 0.5, 0.14, 0.1, 0.65, _lime, 8)
	m.column(Vector3.UP * 1.1, 0.12, 0.5, 0.18, _zellige_green, 16)
	for i in 34:
		var a := i * 2.399963
		m.ball(Vector3(cos(a), 0, sin(a)) * (0.3 + 0.72 * sqrt(i / 34.0)) + Vector3.UP * 0.605, Vector3(0.05, 0.008, 0.035), _petal)
	Mason.solid(root, Vector3.ZERO, Vector3(2.3, 0.9, 2.3))
	# Naranjos en las esquinas.
	var foliage := Meadow._bush(110, 0.95, 1.15, 0.2)
	var green := TreeKit.new(_mats_bark).leaves_of("olivo").duplicate() as ShaderMaterial
	green.set_shader_parameter("tint", Color(0.5, 0.72, 0.36))
	green.set_shader_parameter("wind", 0.015)
	var orange := HomeKit.paint(Color(0.95, 0.46, 0.05), 0.55)
	for x: float in [-3.3, 3.3]:
		for z: float in [-3.3, 3.3]:
			var at := Vector3(x, 0, z)
			m.box(at, Vector3(1.1, 0.42, 1.1), _zellige_blue)
			m.box(at + Vector3.UP * 0.4, Vector3(0.95, 0.04, 0.95), _dark)
			m.column(at + Vector3.UP * 0.4, 0.07, 0.05, 1.5, _wood, 8)
			var crown := MeshInstance3D.new()
			crown.mesh = foliage
			crown.material_override = green
			crown.position = at + Vector3.UP * 1.35
			crown.rotation.y = x + z * 2.0
			crown.visibility_range_end = 90.0
			root.add_child(crown)
			for i in 9:
				var a := i * 2.399963
				m.ball(at + Vector3(cos(a) * 0.5, 1.72 + (i % 5) * 0.16, sin(a) * 0.5), Vector3.ONE * 0.055, orange)
			Mason.solid(root, at, Vector3(1.1, 1.6, 1.1))
	# Salón bajo la galería del fondo: sofá corrido, cojines, mesa de latón y alfombra.
	var seat := Surface.make("tela", Color(0.5, 0.1, 0.14), 0.95)
	var pillows := [Surface.make("tela", Color(0.86, 0.6, 0.16), 0.95), Surface.make("tela", Color(0.1, 0.36, 0.4), 0.95), Surface.make("tela", Color(0.88, 0.84, 0.74), 0.95)]
	_couch(root, m, Vector3(7.2, 0.05, 0), Vector3(0.9, 0.42, 5.2), seat)
	_couch(root, m, Vector3(6.1, 0.05, 2.75), Vector3(1.3, 0.42, 0.85), seat)
	_couch(root, m, Vector3(6.1, 0.05, -2.75), Vector3(1.3, 0.42, 0.85), seat)
	for i in 7:
		m.cushion(Vector3(7.36, 0.7, -2.2 + i * 0.73), 0.5, Vector3(-1.0, 0.35, sin(i * 2.3) * 0.25), pillows[i % 3])
	var rug := Surface.tiles([Color(0.55, 0.12, 0.1), Color(0.1, 0.14, 0.32), Color(0.82, 0.62, 0.3)], 1.5, 1.0, true)
	m.box(Vector3(5.9, 0.05, 0), Vector3(1.7, 0.02, 3.6), rug)
	m.column(Vector3(6.1, 0.05, 0), 0.1, 0.22, 0.38, _wood, 8)
	m.column(Vector3(6.1, 0.43, 0), 0.52, 0.52, 0.03, _gold, 24)
	m.column(Vector3(6.1, 0.46, 0.05), 0.09, 0.07, 0.13, _gold, 12)
	m.column(Vector3(6.1, 0.59, 0.05), 0.07, 0.01, 0.07, _gold, 12)
	m.bar(Vector3(6.02, 0.5, 0.05), Vector3(5.88, 0.6, 0.05), 0.025, _gold)
	for i in 4:
		m.column(Vector3(6.1 + cos(i * 1.5 + 0.7) * 0.33, 0.46, sin(i * 1.5 + 0.7) * 0.33), 0.03, 0.036, 0.085, _zellige_green, 10)
	Mason.solid(root, Vector3(6.1, 0, 0), Vector3(0.9, 0.5, 0.9))
	for spot: Vector3 in [Vector3(6.4, 2.6, 0), Vector3(-6.4, 2.6, 3.2), Vector3(-6.4, 2.6, -3.2), Vector3(0, 2.6, 6.4), Vector3(0, 2.6, -5.7)]:
		_lantern(m, spot, 0.8)
		_night_lamp(root, spot - Vector3.UP * 0.3, 3.4, 7.5)
	_night_lamp(root, Vector3(0, 1.9, 0), 2.6, 7.0)
	# Azotea: alfombra, cojines y faroles de suelo.
	m.box(Vector3(5.9, top, 5.9), Vector3(2.6, 0.03, 2.6), rug)
	for i in 5:
		m.cushion(Vector3(5.0 + (i % 3) * 0.9, top + 0.16, 6.9 - (i / 3) * 1.8), 0.7, Vector3(sin(i) * 0.1, 1, cos(i) * 0.1), pillows[i % 3])
	m.column(Vector3(5.9, top + 0.03, 5.9), 0.3, 0.36, 0.26, _gold, 16)
	for spot: Vector3 in [Vector3(4.4, top + 0.28, 7.2), Vector3(7.2, top + 0.28, 4.6), Vector3(-6.8, top + 0.28, 6.8), Vector3(-6.8, top + 0.28, -4.0)]:
		_lamp_body(m, spot, 1.2)
	_night_lamp(root, Vector3(5.9, top + 1.2, 5.9), 2.4, 8.0)


func _couch(root: Node3D, m: Mason, at: Vector3, size: Vector3, cloth: Material) -> void:
	m.box(at, size * Vector3(1, 0.5, 1), _wood)
	m.box(at + Vector3.UP * size.y * 0.5, size * Vector3(1, 0.5, 1), cloth)
	Mason.solid(root, at, size)
