class_name BuildingKit
extends RefCounted
## Levanta los edificios de Solera: huecos con fondo, balcones, tiendas, tejados y medianeras.
## Los estilos y colores están en data/buildings.json. Todo es geometría propia, sin modelos de terceros.

enum Side { STREET, COURT, PARTY }

const BODY := ["brick", "stucco", "stone", "teja", "pizarra"]
const TRIM := ["trim", "paint"]

var data: Dictionary = {}
var materials: Dictionary = {}
var glass: ShaderMaterial
var signs_used: Array[String] = []
var _recent: Array[String] = []
var _iron: Material
var _lots: Array = []
var _city: Dictionary = {}
var _rail: ArrayMesh
var _pane := QuadMesh.new()
var _mesh: MeshBatch
var _trim: MeshBatch
var _panes: Array[Transform3D] = []
var _pane_data: Array[Color] = []
var _rails: Array[Transform3D] = []
var _units: Array[Transform3D] = []
var _aerials: Array[Transform3D] = []
var _labels: Array[Label3D] = []
var _neons: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()


func build(parent: Node3D, city: Dictionary, library: MaterialLibrary) -> void:
	data = GameData.buildings
	_city = city
	_iron = library.iron
	_prepare()
	_lots = CityLayout.building_lots(city)
	var last := ""
	for i in _lots.size():
		last = _one(parent, i, last)


## Casita suelta sobre una sala ya construida: cubierta de teja, zócalo, esquinas y dos ventanas.
func cottage(parent: Node3D, center: Vector3, size: Vector3) -> void:
	_mesh = MeshBatch.new()
	_trim = MeshBatch.new()
	_panes.clear()
	_pane_data.clear()
	_rails.clear()
	_units.clear()
	_aerials.clear()
	_labels.clear()
	_neons.clear()
	_rng.seed = 11
	var rect := Rect2(center.x - size.x * 0.5, center.z - size.z * 0.5, size.x, size.z)
	var faces := _faces(rect.grow(0.02))
	var look := {"style": data.styles.casco, "wood": _tone(data.wood), "tone": 0.7}
	var trim := _color("#D8CDB6")
	for i in 4:
		var w := float(faces[i].w)
		# La cara este tiene la puerta de verdad y se deja libre.
		if i != 2:
			_mesh.quad("stucco", faces[i].o, faces[i].r * w, Vector3.UP * size.y, _color("#E8CFA0"))
			_trim.box("trim", faces[i], -0.04, w + 0.04, 0.0, 0.5, 0.0, 0.05, _color("#8E8474"))
			var hole := Rect2(w * 0.5 - 0.5, 1.0, 1.0, 1.2)
			_opening(faces[i], hole, look, 0, -0.0)
			_panes[-1].origin += faces[i].n * 0.02
			for x: float in [hole.position.x - 0.12, hole.end.x]:
				_trim.box("trim", faces[i], x, x + 0.12, hole.position.y - 0.12, hole.end.y + 0.12, 0.0, 0.09, trim)
			for y: float in [hole.position.y - 0.12, hole.end.y]:
				_trim.box("trim", faces[i], hole.position.x, hole.end.x, y, y + 0.12, 0.0, 0.09, trim)
	var open: Array[int] = [Side.STREET, Side.STREET, Side.STREET, Side.STREET]
	var across := minf(size.x, size.z) * 0.5
	_mesh.slope("teja", "stucco", _shrink(rect, open, -0.45, 0.0), size.y - 0.02, _ridge(rect, open, across), size.y + across * 0.45, _color("#B4623C"), trim)
	_flat_quad("stucco", rect.grow(0.45), size.y - 0.03, trim.darkened(0.3), true)
	var home := Node3D.new()
	home.name = "Casita"
	home.position.y = center.y
	parent.add_child(home)
	_emit(home)


# --- Un edificio -------------------------------------------------------------

func _one(parent: Node3D, index: int, previous: String) -> String:
	var lot: Dictionary = _lots[index]
	_rng.seed = int(lot.seed)
	var seed := int(lot.seed)
	var avenue := bool(lot.avenue)
	var zone := "low" if bool(lot.low) else ("avenue" if avenue else "street")
	var style_id := _pick_style(zone, previous)
	var style: Dictionary = data.styles[style_id]
	var floors := 2 + seed % 2 if zone == "low" else ((6 + seed % 4) if avenue else (4 + seed % 4))
	# Solo crece hacia el vecino: así no quedan rendijas y la acera y el patio conservan su ancho.
	var sides: Array[int] = []
	for face: Dictionary in _faces(lot.rect):
		sides.append(_side(index, face))
	var rect := _shrink(lot.rect, sides, 0.0, -float(data.grow))
	var faces := _faces(rect)
	var ground_h := float(style.ground_h)
	var floor_h := float(style.floor_h)
	var top := ground_h + float(floors - 1) * floor_h
	_mesh = MeshBatch.new()
	_trim = MeshBatch.new()
	_panes.clear()
	_pane_data.clear()
	_rails.clear()
	_units.clear()
	_aerials.clear()
	_labels.clear()
	_neons.clear()
	var look := {
		"id": style_id, "style": style, "zone": zone, "floors": floors, "ground_h": ground_h, "floor_h": floor_h, "top": top, "seed": seed,
		"wall": _tone(style.walls), "trim": _tone(style.trims), "ground": _tone(style.grounds), "wood": _tone(data.wood),
		"tone": _rng.randf(), "awning": (data.awnings as Array)[_rng.randi() % (data.awnings as Array).size()],
	}
	for i in 4:
		match sides[i]:
			Side.STREET:
				_street(faces[i], look)
			Side.COURT:
				_court(faces[i], look)
			_:
				_mesh.quad("stucco", faces[i].o, faces[i].r * faces[i].w, Vector3.UP * top, (look.wall as Color).lerp(_color("#B9AF9E"), 0.65))
	_crown(faces, sides, look)
	_roof(rect, faces, sides, look)
	var home := Node3D.new()
	home.name = "Edificio_%d" % index
	home.set_meta("style", style_id)
	home.set_meta("height", top)
	home.set_meta("enclosed", sides.count(Side.PARTY) == 4)
	parent.add_child(home)
	_collide(home, rect, top)
	_emit(home)
	return style_id


func _pick_style(zone: String, previous: String) -> String:
	var mix: Dictionary = data.mix[zone]
	var total := 0.0
	for key: String in mix:
		total += 0.0 if key == previous and mix.size() > 1 else float(mix[key])
	var roll := _rng.randf() * total
	for key: String in mix:
		if key == previous and mix.size() > 1:
			continue
		roll -= float(mix[key])
		if roll <= 0.0:
			return key
	return str(mix.keys()[0])


## Sur, norte, este y oeste. "o" es la esquina inferior izquierda vista desde fuera.
static func _faces(rect: Rect2) -> Array[Dictionary]:
	var a := rect.position
	var b := rect.end
	return [
		{"o": Vector3(a.x, 0, b.y), "r": Vector3.RIGHT, "n": Vector3.BACK, "w": rect.size.x},
		{"o": Vector3(b.x, 0, a.y), "r": Vector3.LEFT, "n": Vector3.FORWARD, "w": rect.size.x},
		{"o": Vector3(b.x, 0, b.y), "r": Vector3.FORWARD, "n": Vector3.RIGHT, "w": rect.size.y},
		{"o": Vector3(a.x, 0, a.y), "r": Vector3.BACK, "n": Vector3.LEFT, "w": rect.size.y},
	]


## Una cara pegada a otro edificio es medianera; la que da al centro de la manzana, patio.
func _side(index: int, face: Dictionary) -> int:
	var mid: Vector3 = face.o + face.r * (float(face.w) * 0.5)
	var close: Vector3 = mid + face.n * 0.9
	for i in _lots.size():
		if i != index and (_lots[i].rect as Rect2).grow(0.5).has_point(Vector2(close.x, close.z)):
			return Side.PARTY
	# Una plaza dentro de la manzana es calle: las casas le dan la cara.
	var near: Vector3 = mid + face.n * 3.0
	for clearing: Dictionary in _city.get("clearings", []):
		if Rect2(clearing.x, clearing.z, clearing.w, clearing.h).grow(4.0).has_point(Vector2(near.x, near.z)):
			return Side.STREET
	for road: Rect2 in CityLayout.road_rects(_city):
		if road.grow(3.0).has_point(Vector2(near.x, near.z)):
			return Side.STREET
	var inner: Vector3 = mid + face.n * 7.0
	for block: Dictionary in _city.get("blocks", []):
		if Rect2(block.x, block.z, block.w, block.h).has_point(Vector2(inner.x, inner.z)):
			return Side.COURT
	return Side.STREET


# --- Fachada a la calle ------------------------------------------------------

func _street(face: Dictionary, look: Dictionary) -> void:
	var style: Dictionary = look.style
	var bays := maxi(2, roundi(float(face.w) / float(style.bay)))
	var step := float(face.w) / bays
	_ground_floor(face, look, bays, step)
	var holes: Array[Rect2] = []
	var curtain := bool(style.get("curtain", false))
	var trim: Color = look.trim
	for f in int(look.floors) - 1:
		var base := float(look.ground_h) + f * float(look.floor_h)
		for b in bays:
			var cx := (b + 0.5) * step
			var hole: Rect2
			var balcony := _has_balcony(str(style.get("balcony", "")), f, b, int(look.seed), int(look.floors))
			if curtain:
				hole = Rect2(cx - step * 0.5 + 0.09, base + 0.5, step - 0.18, float(look.floor_h) - 0.62)
			elif style.has("door") and (balcony or not style.has("window")):
				hole = Rect2(cx - float(style.door[0]) * 0.5, base + 0.12, style.door[0], style.door[1])
			else:
				hole = Rect2(cx - float(style.window[0]) * 0.5, base + float(style.window[2]), style.window[0], style.window[1])
				if balcony:
					hole = Rect2(cx - 0.95, base + 0.12, 1.9, 2.3)
			holes.append(hole)
			_opening(face, hole, look, 4 if curtain else 0)
			if bool(style.get("surround", false)):
				_surround(face, hole, look, balcony, f)
			elif not curtain and not balcony:
				_trim.box("trim", face, hole.position.x - 0.08, hole.end.x + 0.08, hole.position.y - 0.09, hole.position.y, 0.0, 0.09, trim)
			if balcony:
				_balcony(face, look, cx, base, step, f)
			elif float(style.get("shutters", 0.0)) > 0.0 and _rng.randf() < float(style.shutters):
				for side: float in [-1.0, 1.0]:
					var x := hole.position.x - hole.size.x * 0.52 if side < 0.0 else hole.end.x + hole.size.x * 0.04
					_trim.box("paint", face, x, x + hole.size.x * 0.48, hole.position.y, hole.end.y, 0.0, 0.05, look.wood)
			if not curtain and not balcony and _rng.randf() < 0.07:
				_units.append(_pose(face, cx, hole.position.y - 0.62, 0.22))
		if bool(style.get("courses", false)) or f == 0 or f == int(look.floors) - 2 or curtain:
			_trim.box("trim", face, 0.0, face.w, base - 0.1, base + 0.1, 0.0, 0.12 if f == 0 else 0.07, trim)
	_mesh.wall(str(style.wall), face, 0.0, face.w, look.ground_h, look.top, holes, look.wall)
	for hole in holes:
		_mesh.reveal("stucco" if not curtain else "stone", face, hole, float(data.reveal), trim if bool(style.get("surround", false)) or curtain else (look.wall as Color).lightened(0.12))
	if bool(style.get("quoins", false)):
		var y := float(look.ground_h) + 0.1
		var odd := false
		while y < float(look.top) - 0.5:
			var reach := 0.62 if odd else 0.42
			_trim.box("trim", face, 0.0, reach, y, y + 0.46, 0.0, 0.05, trim)
			_trim.box("trim", face, float(face.w) - reach, face.w, y, y + 0.46, 0.0, 0.05, trim)
			y += 0.5
			odd = not odd


func _has_balcony(kind: String, f: int, b: int, seed: int, floors: int) -> bool:
	match kind:
		"hierro":
			return f < floors - 2 or b % 2 == 0
		"corrido":
			return f == 0 or f == floors - 2 or (b + seed) % 2 == 0
		"terraza":
			return (b + seed) % 3 != 0
		"alterno":
			return f == 0 and (b + seed) % 2 == 0
	return false


func _balcony(face: Dictionary, look: Dictionary, cx: float, base: float, step: float, f: int) -> void:
	var kind := str(look.style.balcony)
	var trim: Color = look.trim
	if kind == "terraza":
		var half := step * 0.5 - 0.04
		_mesh.box("stucco", face, cx - half, cx + half, base - 0.12, base + 0.08, 0.0, 1.05, trim)
		var solid := int(look.seed) % 3 != 0
		if solid:
			_mesh.box("stucco" if int(look.seed) % 2 == 0 else str(look.style.wall), face, cx - half, cx + half, base + 0.08, base + 0.95, 0.95, 1.05, trim if int(look.seed) % 2 == 0 else look.wall, true)
			_trim.box("paint", face, cx - half, cx + half, base + 1.02, base + 1.07, 0.97, 1.03, _color("#3A3D3F"))
		else:
			_rail_at(face, cx, base + 0.08, half * 2.0, 1.0)
		if _rng.randf() < float(look.style.get("awnings", 0.0)):
			_awning(face, cx - half + 0.05, cx + half - 0.05, base + 2.62, base + 1.75, 0.0, 1.35, look.awning, 1)
		return
	var long := kind == "corrido" and (f == 0 or f == int(look.floors) - 2)
	var half := step * 0.5 if long else float(look.style.door[0]) * 0.5 + 0.32
	var reach := 0.62 if look.zone != "low" else 0.45
	_mesh.box("stone", face, cx - half, cx + half, base - 0.08, base + 0.1, 0.0, reach, trim)
	if not long:
		for side: float in [-1.0, 1.0]:
			_trim.box("trim", face, cx + side * half * 0.7 - 0.07, cx + side * half * 0.7 + 0.07, base - 0.42, base - 0.08, 0.0, reach * 0.65, trim)
	_rail_at(face, cx, base + 0.1, half * 2.0, reach - 0.04)


func _surround(face: Dictionary, hole: Rect2, look: Dictionary, balcony: bool, f: int) -> void:
	var trim: Color = look.trim
	var side := 0.15
	_trim.box("trim", face, hole.position.x - side, hole.position.x, hole.position.y, hole.end.y, 0.0, 0.05, trim)
	_trim.box("trim", face, hole.end.x, hole.end.x + side, hole.position.y, hole.end.y, 0.0, 0.05, trim)
	_trim.box("trim", face, hole.position.x - side, hole.end.x + side, hole.end.y, hole.end.y + 0.2, 0.0, 0.07, trim)
	if look.zone != "low" and f < 2:
		# Guardapolvo en las plantas nobles.
		_trim.box("trim", face, hole.position.x - side - 0.1, hole.end.x + side + 0.1, hole.end.y + 0.2, hole.end.y + 0.3, 0.0, 0.2, trim)
	if not balcony:
		_trim.box("trim", face, hole.position.x - side - 0.04, hole.end.x + side + 0.04, hole.position.y - 0.12, hole.position.y, 0.0, 0.14, trim)


func _ground_floor(face: Dictionary, look: Dictionary, bays: int, step: float) -> void:
	var style: Dictionary = look.style
	var height := float(look.ground_h)
	var stone: Color = look.ground
	var width := float(face.w)
	var holes: Array[Rect2] = []
	var portal := (int(look.seed) / 3) % bays
	var head := height - 0.95
	var b := 0
	while b < bays:
		var x0 := b * step
		var used := 1
		if b == portal:
			var door := Rect2(x0 + step * 0.5 - 0.78, 0.0, 1.56, minf(head, 2.95))
			holes.append(door)
			_opening(face, door, look, 3, 0.5)
			_mesh.reveal("stone", face, door, 0.5, stone.lightened(0.1))
			_trim.box("trim", face, door.position.x - 0.22, door.position.x, 0.0, door.end.y + 0.22, 0.0, 0.09, look.trim)
			_trim.box("trim", face, door.end.x, door.end.x + 0.22, 0.0, door.end.y + 0.22, 0.0, 0.09, look.trim)
			_trim.box("trim", face, door.position.x - 0.32, door.end.x + 0.32, door.end.y + 0.22, door.end.y + 0.42, 0.0, 0.22, look.trim)
			_trim.box("trim", face, door.position.x, door.end.x, door.end.y, door.end.y + 0.22, 0.0, 0.05, look.trim)
		elif _rng.randf() < float(data.shop_chance[look.zone]):
			while b + used < bays and b + used != portal and used < 3 and _rng.randf() < 0.75:
				used += 1
			var hole := Rect2(x0 + 0.28, 0.12, step * used - 0.56, head - 0.12)
			holes.append(hole)
			_shop(face, hole, look, height)
		else:
			var window := Rect2(x0 + step * 0.5 - 0.5, 1.15, 1.0, minf(1.55, head - 1.2))
			holes.append(window)
			_opening(face, window, look, 0)
			_mesh.reveal("stucco", face, window, float(data.reveal), look.trim)
			_trim.box("trim", face, window.position.x - 0.12, window.end.x + 0.12, window.position.y - 0.12, window.position.y, 0.0, 0.12, look.trim)
			# Reja de planta baja.
			var bars := 7
			for i in bars:
				var x := lerpf(window.position.x + 0.04, window.end.x - 0.04, float(i) / (bars - 1))
				_trim.box("paint", face, x - 0.01, x + 0.01, window.position.y, window.end.y, 0.04, 0.06, _color("#1C1B1A"))
			for y: float in [window.position.y + 0.25, window.end.y - 0.25]:
				_trim.box("paint", face, window.position.x, window.end.x, y - 0.012, y + 0.012, 0.04, 0.065, _color("#1C1B1A"))
		b += used
	_mesh.wall(str(style.ground), face, 0.0, width, 0.0, height, holes, stone)
	# Zócalo, interrumpido en las puertas.
	var x := 0.0
	holes.sort_custom(func(one: Rect2, two: Rect2) -> bool: return one.position.x < two.position.x)
	for hole in holes:
		if hole.position.y < 0.5:
			if hole.position.x - x > 0.05:
				_mesh.box("stone", face, x, hole.position.x, 0.0, 0.6, 0.0, 0.07, stone.darkened(0.3))
			x = hole.end.x
	if width - x > 0.05:
		_mesh.box("stone", face, x, width, 0.0, 0.6, 0.0, 0.07, stone.darkened(0.3))


func _shop(face: Dictionary, hole: Rect2, look: Dictionary, height: float) -> void:
	var closed := _rng.randf() < float(data.closed_chance)
	_opening(face, hole, look, 2 if closed else 1, 0.12 if closed else 0.38)
	_mesh.reveal("stone", face, hole, 0.38, (look.ground as Color).darkened(0.15))
	var board := _tone(data.shop_boards)
	_trim.box("paint", face, hole.position.x - 0.1, hole.end.x + 0.1, hole.end.y + 0.06, hole.end.y + 0.7, 0.0, 0.14, board)
	var label := Label3D.new()
	label.text = _shop_name(face, hole, int(look.seed) + int(hole.position.x * 3.0))
	label.font_size = 64
	label.outline_size = 0
	var fit := (hole.size.x - 0.3) / maxf(1.0, label.text.length() * 0.62)
	label.pixel_size = clampf(fit, 0.16, 0.4) / 64.0
	label.modulate = Color(0.95, 0.9, 0.78)
	label.shaded = false
	label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	label.visibility_range_end = 75.0
	label.transform = _pose(face, hole.get_center().x, hole.end.y + 0.38, 0.155)
	_labels.append(label)
	if not closed:
		_neon(face, hole, label, int(look.seed) * 7 + int(hole.position.x * 3.0), str(look.zone))
	if not closed and _rng.randf() < 0.45 and height > 3.6:
		_awning(face, hole.position.x, hole.end.x, hole.end.y + 0.04, hole.end.y - 0.55, 0.05, 1.3, look.awning, 2)


## Rótulo encendido. Sale de su propia semilla: no toca `_rng`, así que la ciudad no cambia.
func _neon(face: Dictionary, hole: Rect2, label: Label3D, seed: int, zone: String) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed
	if dice.randf() > float((data.neon_chance as Dictionary).get(zone, 0.0)):
		return
	var colors: Array = data.neon_colors
	var color := str(colors[dice.randi() % colors.size()])
	var chemist := label.text.begins_with("FARMACIA")
	if chemist:
		color = str(data.neon_chemist)
	NeonKit.tint(label, _color(color))
	_neons.append(NeonKit.frame(_pose(face, hole.get_center().x, hole.end.y + 0.38, 0.17), Vector2(hole.size.x + 0.08, 0.56), color))
	_neons.append(NeonKit.lamp(_pose(face, hole.get_center().x, hole.end.y + 0.1, 1.6).origin, _color(color)))
	# Delante del vuelo de los balcones, colgado de dos brazos.
	var side := _pose(face, hole.position.x, hole.end.y + 1.0, 1.05)
	if chemist:
		_neons.append(NeonKit.cross(side, color, _iron))
	elif dice.randf() < 0.45 and zone != "low":
		_neons.append(NeonKit.blade(side, label.text.get_slice(" ", 0), color, _iron))


## Toldo a rayas con faldón. "stripes" 1 es liso.
func _awning(face: Dictionary, x0: float, x1: float, high: float, low: float, d0: float, d1: float, colors: Array, stripes: int) -> void:
	var o: Vector3 = face.o
	var r: Vector3 = face.r
	var n: Vector3 = face.n
	var count := 1 if stripes == 1 else maxi(3, int((x1 - x0) / 0.3))
	for i in count:
		var a := lerpf(x0, x1, float(i) / count)
		var b := lerpf(x0, x1, float(i + 1) / count)
		var color := _color(str(colors[i % 2 if stripes == 2 else 0]))
		var bottom: Vector3 = o + r * a + Vector3.UP * low + n * d1
		var back: Vector3 = n * (d0 - d1) + Vector3.UP * (high - low)
		_trim.quad("paint", bottom, r * (b - a), back, color)
		# Cara inferior: desde la acera se ve el toldo por debajo.
		_trim.quad("paint", bottom + r * (b - a), r * (a - b), back, color.darkened(0.35))
		_trim.quad("paint", bottom - Vector3.UP * 0.2, r * (b - a), Vector3.UP * 0.2, color)
		_trim.quad("paint", bottom + r * (b - a) - Vector3.UP * 0.2, r * (a - b), Vector3.UP * 0.2, color.darkened(0.3))


# --- Patio de manzana --------------------------------------------------------

func _court(face: Dictionary, look: Dictionary) -> void:
	var tone := (look.wall as Color).lerp(_color("#D9D1C0"), 0.7)
	var bays := maxi(2, int(float(face.w) / 3.4))
	var step := float(face.w) / bays
	var holes: Array[Rect2] = []
	for f in int(look.floors):
		var base := 0.0 if f == 0 else float(look.ground_h) + (f - 1) * float(look.floor_h)
		for b in bays:
			var hole := Rect2((b + 0.5) * step - 0.5, base + 1.05, 1.0, 1.25)
			holes.append(hole)
			_opening(face, hole, look, 0)
			_mesh.reveal("stucco", face, hole, 0.2, tone)
			if _rng.randf() < 0.2:
				_units.append(_pose(face, (b + 0.5) * step, hole.position.y - 0.62, 0.22))
	_mesh.wall("stucco", face, 0.0, face.w, 0.0, look.top, holes, tone)


# --- Coronación y tejado -----------------------------------------------------

func _crown(faces: Array[Dictionary], sides: Array[int], look: Dictionary) -> void:
	var top := float(look.top)
	var low := str(look.zone) == "low"
	for i in 4:
		if sides[i] != Side.STREET:
			continue
		var w := float(faces[i].w)
		if look.id == "oficina" or look.id == "moderno":
			_trim.box("trim", faces[i], -0.1, w + 0.1, top - 0.18, top + 0.1, 0.0, 0.14, look.trim)
			continue
		var steps := [[0.5, 0.3, 0.1], [0.3, 0.12, 0.24], [0.12, -0.12, 0.42]] if not low else [[0.24, 0.1, 0.1], [0.1, -0.04, 0.2]]
		for item: Array in steps:
			_trim.box("trim", faces[i], -float(item[2]), w + float(item[2]), top - float(item[0]), top - float(item[1]), 0.0, item[2], look.trim)
		if not low:
			var x := 0.35
			while x < w - 0.2:
				_trim.box("trim", faces[i], x - 0.07, x + 0.07, top - 0.62, top - 0.3, 0.0, 0.26, look.trim)
				x += 0.62


func _roof(rect: Rect2, faces: Array[Dictionary], sides: Array[int], look: Dictionary) -> void:
	var kinds: Array = look.style.roof
	var kind := str(kinds[_rng.randi() % kinds.size()])
	var top := float(look.top)
	var wall_key := str(look.style.wall)
	match kind:
		"teja":
			var low := _shrink(rect, sides, -0.5, 0.0)
			var across := minf(rect.size.x, rect.size.y) * 0.5
			var high := _ridge(rect, sides, across)
			var rise := across * 0.42
			var clay := _color(["#B4623C", "#A9573A", "#C07A4E"][_rng.randi() % 3])
			_mesh.slope("teja", "stucco", low, top - 0.05, high, top + rise, clay, look.wall)
			_flat_quad("stucco", low, top - 0.06, (look.trim as Color).darkened(0.25), true)
			_chimneys(rect, top + rise * 0.35, look, 1 + _rng.randi() % 2, rise * 0.65 + 0.7)
		"mansarda":
			var low := _shrink(rect, sides, 0.12, 0.0)
			var high := _shrink(rect, sides, 1.5, 0.0)
			var rise := 2.7
			_flat_quad("stone", rect, top, look.trim, false)
			_mesh.slope("pizarra", "stucco", low, top, high, top + rise, _color("#4E555C"), look.wall)
			_flat_quad("stone", high, top + rise, _color("#7C7A75"), false)
			for i in 4:
				if sides[i] == Side.STREET:
					_dormers(faces[i], look, top)
			_chimneys(rect, top + rise - 0.1, look, 2, 1.6)
			_clutter(high, top + rise, false)
		_:
			_flat_quad("stone", rect, top, _color("#9A938A"), false)
			for i in 4:
				_mesh.box(wall_key if sides[i] == Side.STREET else "stucco", faces[i], 0.0, faces[i].w, top, top + 0.95, -0.24, 0.0, look.wall, true)
				_trim.box("trim", faces[i], -0.03, float(faces[i].w) + 0.03, top + 0.95, top + 1.05, -0.29, 0.05, look.trim, true)
			_attic(rect, sides, look)


## Ático retranqueado con su terraza, muy de Madrid.
func _attic(rect: Rect2, sides: Array[int], look: Dictionary) -> void:
	var top := float(look.top)
	var inner := _shrink(rect, sides, 2.1, 0.3)
	if inner.size.x < 5.0 or inner.size.y < 5.0 or look.id == "oficina":
		_clutter(rect.grow(-2.0), top, true)
		return
	var high := 2.8
	var faces := _faces(inner)
	for i in 4:
		var face := faces[i]
		face.o += Vector3.UP * top
		var holes: Array[Rect2] = []
		if sides[i] == Side.STREET:
			var count := maxi(1, int(float(face.w) / 3.2))
			for b in count:
				var cx := (b + 0.5) * float(face.w) / count
				var hole := Rect2(cx - 1.0, 0.1, 2.0, 2.15)
				holes.append(hole)
				_opening(face, hole, look, 0)
				_mesh.reveal("stucco", face, hole, 0.2, look.trim)
			if _rng.randf() < 0.6:
				_awning(face, 0.3, float(face.w) - 0.3, 2.55, 2.05, 0.02, 1.5, look.awning, 1)
		_mesh.wall("stucco", face, 0.0, face.w, 0.0, high, holes, (look.trim as Color).darkened(0.06))
		_trim.box("trim", face, -0.15, float(face.w) + 0.15, high - 0.05, high + 0.14, 0.0, 0.15, look.trim)
	_flat_quad("stone", inner.grow(0.15), top + high + 0.14, _color("#9A938A"), false)
	_clutter(inner.grow(-0.8), top + high + 0.14, false)


func _dormers(face: Dictionary, look: Dictionary, top: float) -> void:
	var count := maxi(1, int(float(face.w) / 3.4))
	for b in count:
		var cx := (b + 0.5) * float(face.w) / count
		var front := {"o": face.o + face.n * -0.32 + Vector3.UP * top, "r": face.r, "n": face.n, "w": face.w}
		var hole := Rect2(cx - 0.45, 0.55, 0.9, 1.25)
		_mesh.box("pizarra", front, cx - 0.68, cx + 0.68, 0.2, 2.0, -1.4, 0.0, _color("#565D64"))
		_opening(front, hole, look, 0, -0.03)
		_trim.box("trim", front, cx - 0.6, cx - 0.45, 0.45, 1.95, 0.0, 0.07, look.trim)
		_trim.box("trim", front, cx + 0.45, cx + 0.6, 0.45, 1.95, 0.0, 0.07, look.trim)
		_trim.box("trim", front, cx - 0.6, cx + 0.6, 0.4, 0.55, 0.0, 0.12, look.trim)
		_trim.box("trim", front, cx - 0.78, cx + 0.78, 1.8, 2.02, -1.0, 0.16, look.trim)


func _chimneys(rect: Rect2, y: float, look: Dictionary, count: int, height: float) -> void:
	for _i in count:
		var at := Vector3(_rng.randf_range(rect.position.x + 1.8, rect.end.x - 1.8), y, rect.get_center().y + _rng.randf_range(-1.4, 1.4))
		_mesh.block("brick", at, Vector3(0.7, height, 0.55), _color("#A8664A"))
		_mesh.block("stone", at + Vector3.UP * height, Vector3(0.86, 0.12, 0.7), look.trim)


func _clutter(rect: Rect2, y: float, hut: bool) -> void:
	if rect.size.x < 1.5 or rect.size.y < 1.5:
		return
	if hut:
		var at := Vector3(rect.get_center().x, y, rect.get_center().y)
		_mesh.block("stucco", at, Vector3(minf(3.4, rect.size.x), 2.5, minf(2.8, rect.size.y)), _color("#CFC8BA"))
		_mesh.block("stone", at + Vector3.UP * 2.5, Vector3(minf(3.7, rect.size.x + 0.2), 0.15, minf(3.1, rect.size.y + 0.2)), _color("#A79F92"))
	for _i in 2 + _rng.randi() % 3:
		_units.append(Transform3D(Basis(Vector3.UP, PI * 0.5 * (_rng.randi() % 4)), Vector3(_rng.randf_range(rect.position.x, rect.end.x), y, _rng.randf_range(rect.position.y, rect.end.y))))
	for _i in 1 + _rng.randi() % 2:
		_aerials.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(_rng.randf_range(rect.position.x, rect.end.x), y, _rng.randf_range(rect.position.y, rect.end.y))))


## Encoge solo por los lados que dan a la calle o al patio: contra el vecino no hay alero.
static func _shrink(rect: Rect2, sides: Array[int], by: float, party: float) -> Rect2:
	var south := by if sides[0] != Side.PARTY else party
	var north := by if sides[1] != Side.PARTY else party
	var east := by if sides[2] != Side.PARTY else party
	var west := by if sides[3] != Side.PARTY else party
	return Rect2(rect.position.x + west, rect.position.y + north, rect.size.x - west - east, rect.size.y - north - south)


## Cumbrera: paralela a la calle, con hastial donde toca con el vecino.
static func _ridge(rect: Rect2, sides: Array[int], across: float) -> Rect2:
	var mid := rect.get_center()
	var along_x := sides[2] == Side.PARTY or sides[3] == Side.PARTY or (rect.size.x >= rect.size.y and sides[0] != Side.PARTY and sides[1] != Side.PARTY)
	if along_x:
		var x0 := rect.position.x + (0.0 if sides[3] == Side.PARTY else across)
		var x1 := rect.end.x - (0.0 if sides[2] == Side.PARTY else across)
		return Rect2(minf(x0, mid.x), mid.y, maxf(x1, mid.x) - minf(x0, mid.x), 0.0)
	var z0 := rect.position.y + (0.0 if sides[1] == Side.PARTY else across)
	var z1 := rect.end.y - (0.0 if sides[0] == Side.PARTY else across)
	return Rect2(mid.x, minf(z0, mid.y), 0.0, maxf(z1, mid.y) - minf(z0, mid.y))


func _flat_quad(key: String, rect: Rect2, y: float, color: Color, under: bool) -> void:
	if under:
		_mesh.quad(key, Vector3(rect.position.x, y, rect.position.y), Vector3.RIGHT * rect.size.x, Vector3.BACK * rect.size.y, color)
	else:
		_mesh.quad(key, Vector3(rect.position.x, y, rect.end.y), Vector3.RIGHT * rect.size.x, Vector3.FORWARD * rect.size.y, color)


# --- Piezas comunes ----------------------------------------------------------

func _opening(face: Dictionary, hole: Rect2, look: Dictionary, kind: int, depth: float = -1.0) -> void:
	var back := float(data.reveal) if depth < -0.5 else depth
	var mid := hole.get_center()
	var r: Vector3 = face.r
	var n: Vector3 = face.n
	_panes.append(Transform3D(Basis(r * hole.size.x, Vector3.UP * hole.size.y, n), face.o + r * mid.x + Vector3.UP * mid.y - n * back))
	var drop := 0.0
	if kind == 0 and _rng.randf() < float(look.style.get("blinds", 0.0)):
		drop = [0.12, 0.25, 0.4, 0.6, 1.0][_rng.randi() % 5]
	_pane_data.append(Color(_rng.randf(), float(kind), drop, look.tone))


func _rail_at(face: Dictionary, cx: float, y: float, width: float, reach: float) -> void:
	var r: Vector3 = face.r
	var n: Vector3 = face.n
	_rails.append(Transform3D(Basis(r * width, Vector3.UP, n * reach), face.o + r * cx + Vector3.UP * y))


static func _pose(face: Dictionary, x: float, y: float, out: float) -> Transform3D:
	return Transform3D(Basis(face.r, Vector3.UP, face.n), face.o + face.r * x + Vector3.UP * y + face.n * out)


## Si hay un rótulo con nombre propio en ese tramo de fachada, la tienda es esa.
func _shop_name(face: Dictionary, hole: Rect2, seed: int) -> String:
	for sign: Dictionary in GameData.signs.get("signs", []):
		var local: Vector3 = Vector3(float(sign.get("x", 0)), 0, float(sign.get("z", 0))) - face.o
		var along := local.dot(face.r)
		if not signs_used.has(str(sign.text)) and absf(local.dot(face.n)) < 3.0 and along > hole.position.x - 1.0 and along < hole.end.x + 1.0:
			signs_used.append(str(sign.text))
			return str(sign.text)
	var names: Array = GameData.signs.get("shops", [])
	if names.is_empty():
		return "COMERCIO SOLERA"
	# Ni el mismo nombre dos veces seguidas ni uno que ya tiene su sitio.
	for i in names.size():
		var name := str(names[(absi(seed) + i) % names.size()])
		if not _recent.has(name) and (i > 8 or not signs_used.has(name)):
			_recent.append(name)
			if _recent.size() > 5:
				_recent.pop_front()
			return name
	return str(names[absi(seed) % names.size()])


func _collide(home: Node3D, rect: Rect2, top: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(rect.size.x, top, rect.size.y)
	shape.shape = box
	body.position = Vector3(rect.get_center().x, top * 0.5, rect.get_center().y)
	body.add_child(shape)
	# Algo menor que el muro: así no tapa las ventanas, que están hundidas.
	var occluder := OccluderInstance3D.new()
	var solid := BoxOccluder3D.new()
	solid.size = Vector3(rect.size.x - 1.2, top - 0.6, rect.size.y - 1.2)
	occluder.occluder = solid
	body.add_child(occluder)
	home.add_child(body)


func _emit(home: Node3D) -> void:
	var shell := MeshInstance3D.new()
	shell.name = "Muros"
	shell.mesh = _mesh.commit(materials, BODY)
	home.add_child(shell)
	var trims := _trim.commit(materials, TRIM)
	if trims != null:
		var node := MeshInstance3D.new()
		node.name = "Molduras"
		node.mesh = trims
		node.visibility_range_end = float(data.detail_range) * 2.0
		node.visibility_range_end_margin = 10.0
		home.add_child(node)
	var panes := _multi(home, _pane, _panes, glass, 0.0, _pane_data)
	if panes != null:
		panes.name = "Huecos"
		panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_multi(home, _rail, _rails, _iron, float(data.detail_range))
	_multi(home, _unit_mesh, _units, _unit_material, float(data.detail_range))
	_multi(home, _aerial_mesh, _aerials, _iron, float(data.detail_range))
	for label in _labels:
		home.add_child(label)
	for neon in _neons:
		home.add_child(neon)


func _multi(parent: Node3D, mesh: Mesh, poses: Array[Transform3D], material: Material, reach: float, custom: Array[Color] = []) -> MultiMeshInstance3D:
	if poses.is_empty():
		return null
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = not custom.is_empty()
	multi.mesh = mesh
	multi.instance_count = poses.size()
	for i in poses.size():
		multi.set_instance_transform(i, poses[i])
		if not custom.is_empty():
			multi.set_instance_custom_data(i, custom[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = material
	node.visibility_range_end = reach
	parent.add_child(node)
	return node


# --- Materiales y piezas repetidas -------------------------------------------

var _unit_mesh: ArrayMesh
var _unit_material: StandardMaterial3D
var _aerial_mesh: ArrayMesh


func _prepare() -> void:
	materials = {
		"brick": _facade("brick", 1.3, 0.092, 0.42, 1.0, 0.3), "stucco": _facade("stucco", 3.2, 0.257, 0.7, 0.55, 0.5),
		"stone": _facade("stone", 1.9, 0.088, 0.6, 0.9, 0.4), "trim": _facade("stucco", 2.4, 0.257, 0.5, 0.35, 0.3),
		"teja": _roofing(false), "pizarra": _roofing(true), "paint": _paint(),
	}
	glass = ShaderMaterial.new()
	glass.shader = load("res://shaders/window.gdshader")
	var lit: Dictionary = data.lit
	glass.set_shader_parameter("lit_home", lit.home)
	glass.set_shader_parameter("lit_office", lit.office)
	glass.set_shader_parameter("lit_shop", lit.shop)
	var plain := {"iron": null}
	var rail := MeshBatch.new()
	var front := {"o": Vector3(-0.5, 0, 0), "r": Vector3.RIGHT, "n": Vector3.BACK}
	var bars := 13
	for i in bars:
		var x := float(i) / (bars - 1)
		rail.box("iron", front, x - 0.006, x + 0.006, 0.0, 0.95, 0.975, 1.0, Color.WHITE, true)
	for y: float in [0.06, 0.95]:
		rail.box("iron", front, -0.01, 1.01, y - 0.02, y + 0.02, 0.96, 1.01, Color.WHITE, true)
	for x: float in [0.0, 1.0]:
		for i in 4:
			var d := float(i) / 4.0
			rail.box("iron", front, x - 0.006, x + 0.006, 0.0, 0.95, d, d + 0.03, Color.WHITE, true)
		rail.box("iron", front, x - 0.01, x + 0.01, 0.93, 0.97, 0.0, 1.0, Color.WHITE, true)
	_rail = rail.commit(plain, ["iron"])
	var unit := MeshBatch.new()
	unit.block("iron", Vector3.ZERO, Vector3(0.85, 0.58, 0.32), Color(0.8, 0.8, 0.77))
	unit.block("iron", Vector3(-0.12, 0.06, 0.02), Vector3(0.46, 0.46, 0.31), Color(0.16, 0.17, 0.17))
	_unit_mesh = unit.commit(plain, ["iron"])
	_unit_material = StandardMaterial3D.new()
	_unit_material.vertex_color_use_as_albedo = true
	_unit_material.roughness = 0.6
	var aerial := MeshBatch.new()
	aerial.block("iron", Vector3.ZERO, Vector3(0.05, 3.0, 0.05), Color.WHITE)
	aerial.block("iron", Vector3(0, 2.75, 0), Vector3(1.3, 0.03, 0.03), Color.WHITE)
	for i in 6:
		aerial.block("iron", Vector3(-0.55 + i * 0.2, 2.75, 0), Vector3(0.02, 0.02, 0.75 - i * 0.07), Color.WHITE)
	_aerial_mesh = aerial.commit(plain, ["iron"])


static func _facade(folder: String, tile: float, average: float, contrast: float, bump: float, grime: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/facade.gdshader")
	for pair: Array in [["tex_color", "color"], ["tex_normal", "normal"], ["tex_rough", "roughness"]]:
		var path := "res://assets/textures/%s/%s.jpg" % [folder, pair[1]]
		if ResourceLoader.exists(path):
			material.set_shader_parameter(pair[0], load(path))
	material.set_shader_parameter("tile", tile)
	material.set_shader_parameter("average", average)
	material.set_shader_parameter("contrast", contrast)
	material.set_shader_parameter("bump", bump)
	material.set_shader_parameter("grime", grime)
	return material


static func _roofing(slate: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/roof.gdshader")
	material.set_shader_parameter("slate", slate)
	return material


static func _paint() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.72
	return material


func _tone(list: Array) -> Color:
	return _color(str(list[_rng.randi() % list.size()]))


## Los colores de vértice llegan al sombreador tal cual: se pasan ya en lineal.
static func _color(hex: String) -> Color:
	return Color(hex).srgb_to_linear()
