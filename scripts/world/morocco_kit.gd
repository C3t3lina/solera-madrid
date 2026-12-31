class_name MoroccoKit
extends SpainKit
## El rincón de Marruecos: puerta de medina, alminar, calle azul y zoco. Modelos propios, a escala reducida,
## a partir de arquitectura tradicional. Se colocan en "landmarks", como los demás.

const KINDS := ["bab", "alminar", "chauen", "zoco"]

var _earth := HomeKit.paint(Color(0.72, 0.45, 0.31), 0.95) ## Tapial rojizo.
var _plaster := HomeKit.paint(Color(0.8, 0.76, 0.67), 0.9)
var _blue := HomeKit.paint(Color(0.16, 0.4, 0.74), 0.9)
var _pale := HomeKit.paint(Color(0.38, 0.58, 0.78), 0.92)
var _lane := HomeKit.paint(Color(0.24, 0.38, 0.52), 0.95)
var _slab := HomeKit.paint(Color(0.4, 0.47, 0.52), 0.95)
var _green := HomeKit.paint(Color(0.07, 0.36, 0.25), 0.4)
var _iron := HomeKit.paint(Color(0.08, 0.09, 0.1), 0.5, 0.6)
var _clay := HomeKit.paint(Color(0.68, 0.33, 0.2), 0.9)
var _leaf := HomeKit.paint(Color(0.16, 0.34, 0.12), 0.95)
var _petal := HomeKit.paint(Color(0.82, 0.12, 0.3), 0.8)
var _zellige_blue := zellige([Color(0.93, 0.92, 0.86), Color(0.08, 0.27, 0.62), Color(0.2, 0.55, 0.75)])
var _zellige_green := zellige([Color(0.93, 0.92, 0.84), Color(0.05, 0.38, 0.26), Color(0.85, 0.62, 0.18)])
var _floor := zellige([Color(0.66, 0.4, 0.27), Color(0.58, 0.33, 0.22), Color(0.74, 0.52, 0.38)], 0.8)
var _glow: StandardMaterial3D


func _init(mats: MaterialLibrary) -> void:
	super(mats)
	_glow = HomeKit.paint(Color(0.95, 0.6, 0.2), 0.3, 0.4)
	_glow.emission_enabled = true
	_glow.emission = Color(1.0, 0.55, 0.18)
	_glow.emission_energy_multiplier = 1.3


## Azulejo de estrellas de ocho puntas (dos cuadrados girados), dibujado una vez al arrancar.
static func zellige(tones: Array, scale: float = 1.1) -> StandardMaterial3D:
	const SIZE := 96
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for x in SIZE:
		for y in SIZE:
			var u := absf((x + 0.5) / SIZE * 2.0 - 1.0)
			var v := absf((y + 0.5) / SIZE * 2.0 - 1.0)
			var star := minf(maxf(u, v), (u + v) / sqrt(2.0))
			var corner := minf(maxf(1.0 - u, 1.0 - v), (2.0 - u - v) / sqrt(2.0))
			var tone: Color = tones[0]
			if star < 0.26 or corner < 0.3:
				tone = tones[2]
			elif star < 0.58 and star > 0.32:
				tone = tones[1]
			elif star > 0.66 and corner > 0.37:
				tone = tones[1] if u > v else (tones[1] as Color).lerp(tones[2], 0.5)
			image.set_pixel(x, y, tone)
	image.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * scale
	mat.roughness = 0.32
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


## Almena escalonada.
func _step_merlons(m: Mason, from: Vector3, to: Vector3, mat: Material, gap: float = 1.25) -> void:
	var count := maxi(1, int(from.distance_to(to) / gap))
	for i in count + 1:
		var at := from.lerp(to, float(i) / count)
		m.box(at, Vector3(0.8, 0.45, 0.45), mat)
		m.box(at + Vector3.UP * 0.45, Vector3(0.42, 0.4, 0.45), mat)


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
					house.ball(pot + Vector3.UP * 0.55, Vector3(0.28, 0.3, 0.28), _leaf)
					for f in 5:
						house.ball(pot + Vector3(cos(f * 1.3) * 0.22, 0.6 + (f % 3) * 0.1, sin(f * 1.3) * 0.22), Vector3.ONE * 0.06, _petal)
				# Farol junto a la puerta.
				house.bar(Vector3(0.05, 2.9, 3.4), Vector3(0.05, 2.9, 3.8), 0.04, _iron)
				house.ball(Vector3(0.05, 2.68, 3.78), Vector3(0.12, 0.18, 0.12), _glow), [Transform3D(Basis(Vector3.UP, -side * PI * 0.5), at)])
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
				var rug := zellige([tones[1], [Color(0.12, 0.16, 0.36), Color(0.75, 0.6, 0.36), Color(0.1, 0.32, 0.3)][i], tones[3]], 1.7)
				rug.roughness = 1.0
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
				m.ball(hang, Vector3(0.13, 0.17, 0.13), _glow)
				m.column(hang + Vector3.UP * 0.14, 0.09, 0.01, 0.12, _gold, 10)
				m.column(Vector3(hang.x, counter, 0.35), 0.12, 0.08, 0.28, _gold, 8)
		"babuchas":
			for i in 24:
				var spot := Vector3(-1.7 + (i % 8) * 0.48, counter, -0.1 + (i / 8) * 0.36)
				var hide := HomeKit.paint([Color(0.86, 0.66, 0.1), Color(0.7, 0.12, 0.12), Color(0.1, 0.3, 0.55), Color(0.92, 0.9, 0.84)][(i + i / 8) % 4], 0.6)
				for foot: float in [-0.07, 0.07]:
					m.ball(spot + Vector3(foot, 0.05, 0), Vector3(0.052, 0.045, 0.14), hide)
	m.commit(stand)
