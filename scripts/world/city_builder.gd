class_name CityBuilder
extends RefCounted
## Construye la malla de Solera a partir de city_layout.json.

var _trees_kit: TreeKit
var mats := MaterialLibrary.new()
var city: Dictionary = {}
var kit := BuildingKit.new()
var pavement: Pavement

func build(parent: Node3D) -> void:
	mats.setup()
	city = GameData.city
	pavement = Pavement.new(city)
	_ground(parent)
	_roads(parent)
	_roundabout(parent)
	_plaza_and_park(parent)
	_buildings(parent)
	MadridKit.new(mats).build(parent, city)
	_fountain(parent)
	_trees(parent)
	Countryside.new(mats).build(parent, city.get("countryside", {}), _grove())
	var meadow := Meadow.new()
	meadow.setup(mats, _grove())
	parent.add_child(meadow)
	_lamps(parent)
	_markings(parent)
	_signs(parent)
	_light_bank(parent)
	_avenue_props(parent)
	_signals(parent)


func _ground(parent: Node3D) -> void:
	var width := float(city.get("ground", {}).get("width", 420))
	var depth := float(city.get("ground", {}).get("depth", 380))
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, 2.0, depth)
	shape.shape = box
	shape.position = Vector3(0, -1.0, 0)
	body.add_child(shape)
	parent.add_child(body)
	_visual(parent, Vector3(0, 0, 0), Vector3(width, 0.02, depth), mats.field, 8.0)


func _roads(parent: Node3D) -> void:
	for road in city.get("roads", []):
		if (road.get("points", []) as Array).size() < 2:
			continue
		var rect := Pavement.road_rect(road, 0.0)
		var mid := Vector3(rect.get_center().x, 0.03, rect.get_center().y)
		var horizontal := rect.size.x >= rect.size.y
		# En los cruces, una calzada queda dos milímetros por debajo: a la misma altura parpadeaban.
		var lift := 0.0 if horizontal else -0.002
		_visual(parent, mid + Vector3.UP * lift, Vector3(rect.size.x, 0.04, rect.size.y), mats.asphalt, Pavement.ASPHALT)
		_roadbed(parent, mid, Vector3(rect.size.x, 0.0, rect.size.y))
		_lane(parent, rect, horizontal)
	pavement.build(parent, mats)


## La calzada también existe para la física: sin esto las ruedas y los pies se hundían en el asfalto.
func _roadbed(parent: Node3D, mid: Vector3, size: Vector3) -> void:
	const TOP := 0.07
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, 0.4, size.z)
	shape.shape = box
	body.position = Vector3(mid.x, TOP - 0.2, mid.z)
	body.add_child(shape)
	parent.add_child(body)


## Línea central a trazos, que se interrumpe en los cruces.
func _lane(parent: Node3D, rect: Rect2, horizontal: bool) -> void:
	const DASH := 3.0
	const GAP := 3.0
	var others: Array[Rect2] = []
	for road in city.get("roads", []):
		var other := Pavement.road_rect(road, 1.5)
		if (other.size.x >= other.size.y) != horizontal:
			others.append(other)
	var middle := rect.get_center()
	var size := Vector3(DASH, 0.012, 0.12) if horizontal else Vector3(0.12, 0.012, DASH)
	var spots: Array = []
	var at := (rect.position.x if horizontal else rect.position.y) + DASH
	while at < (rect.end.x if horizontal else rect.end.y) - DASH:
		var spot := Vector2(at, middle.y) if horizontal else Vector2(middle.x, at)
		if not others.any(func(other: Rect2) -> bool: return other.grow(DASH * 0.5).has_point(spot)):
			spots.append(Transform3D(Basis.IDENTITY, Vector3(spot.x, 0.068, spot.y)))
		at += DASH + GAP
	_multi(parent, MeshFactory.box(size, 1.0), spots, mats.lane, 0.0)


func _roundabout(parent: Node3D) -> void:
	var data: Dictionary = city.get("roundabout", {})
	if data.is_empty():
		return
	var center := Vector3(float(data.get("center", [0, 0])[0]), 0.05, float(data.get("center", [0, 0])[1]))
	var outer := float(data.get("outer", 20))
	var inner := float(data.get("inner", 8))
	var mesh := MeshInstance3D.new()
	mesh.mesh = MeshFactory.annulus(inner, outer, 56)
	mesh.material_override = mats.asphalt
	mesh.position = center
	parent.add_child(mesh)
	# Boca de la avenida: entre el final recto de la calle y el círculo asomaba la tierra.
	_visual(parent, Vector3(center.x - outer + 3.0, 0.006, center.z), Vector3(7.0, 0.04, outer * 1.1), mats.asphalt, Pavement.ASPHALT)
	pavement.ring(parent, mats, Vector2(center.x, center.z), outer, 4.0)
	_roadbed(parent, center, Vector3(outer * 1.42, 0.0, outer * 1.42))
	var island := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = inner - 0.4
	disc.bottom_radius = inner - 0.4
	disc.height = 0.18
	mesh = MeshInstance3D.new()
	mesh.mesh = disc
	mesh.material_override = mats.plaza
	mesh.position = center + Vector3(0, 0.12, 0)
	parent.add_child(mesh)
	var curb := StaticBody3D.new()
	curb.collision_layer = Layers.WORLD
	curb.position = center
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = inner - 0.6
	cyl.height = 0.7
	shape.shape = cyl
	shape.position.y = 0.35
	curb.add_child(shape)
	parent.add_child(curb)


func _plaza_and_park(parent: Node3D) -> void:
	var plaza: Dictionary = city.get("plaza", {})
	if not plaza.is_empty():
		_paint_plaza(parent, plaza)
	for extra_plaza in city.get("plazas", []):
		_paint_plaza(parent, extra_plaza)
	var park: Dictionary = city.get("park", {})
	if not park.is_empty():
		_paint_park(parent, park)
	for extra_park in city.get("parks", []):
		_paint_park(parent, extra_park)


func _buildings(parent: Node3D) -> void:
	kit.build(parent, city, mats)


func _light_bank(parent: Node3D) -> void:
	var bank := Node.new()
	bank.name = "LightBank"
	bank.add_to_group("light_bank")
	bank.set_meta("glass", kit.glass)
	bank.set_meta("asphalt", mats.asphalt)
	parent.add_child(bank)


func _avenue_props(parent: Node3D) -> void:
	var light_scene = load("res://assets/models/street/traffic_light.glb") if ResourceLoader.exists("res://assets/models/street/traffic_light.glb") else null
	var x := -120.0
	var n := 0
	while x < 100.0:
		for side in [-1.0, 1.0]:
			# En las bocacalles no se planta nada: había árboles en mitad del cruce.
			if not pavement.clear_sidewalk(Vector2(x - 1.6, side * 15.0), Vector2(x + 4.2, side * 15.0)):
				continue
			var pit := Vector3(x, Pavement.TOP - 0.04, side * 15.0)
			_tree_pit(parent, pit)
			_grove().plant(parent, "platano", pit, n * 2 + (1 if side > 0.0 else 0))
			if n % 2 == 0:
				_bench(parent, Vector3(x + 3.2, 0.18, side * 14.4), side > 0.0)
			else:
				_bin(parent, Vector3(x + 2.4, 0.18, side * 14.6))
		n += 1
		x += 18.0
	for stain_x in [-70.0, -20.0, 24.0, 60.0]:
		var blot := MeshInstance3D.new()
		blot.mesh = MeshFactory.quad(3.4, 1.6)
		blot.position = Vector3(stain_x, 0.06, 2.2 if stain_x < 0.0 else -1.4)
		blot.rotation.x = -PI * 0.5
		blot.material_override = mats.dirt
		parent.add_child(blot)
	_traffic_pair(parent, Vector3(-30.0, 0.0, 10.6), light_scene)
	_traffic_pair(parent, Vector3(-30.0, 0.0, -10.6), light_scene)
	_bollards(parent, Vector3(-6.0, 0.0, 0.0))
	_relay_box(parent, Vector3(-48.0, 0.0, 12.4))
	_street_camera(parent, Vector3(-36.0, 0.0, -16.2), 0.4)
	_street_camera(parent, Vector3(18.0, 0.0, 16.2), PI + 0.3)


## Alcorque: tierra con hojas y un marco de granito.
func _tree_pit(parent: Node3D, at: Vector3) -> void:
	const SIDE := 1.5
	_visual(parent, at, Vector3(SIDE, 0.046, SIDE), mats.grass, 4.0)
	for turn in 2:
		for way: float in [-1.0, 1.0]:
			var off := Vector3(way * SIDE * 0.5, 0, 0) if turn == 0 else Vector3(0, 0, way * SIDE * 0.5)
			var size := Vector3(0.12, 0.062, SIDE + 0.12) if turn == 0 else Vector3(SIDE - 0.12, 0.062, 0.12)
			_visual(parent, at + off, size, mats.kerb, 1.0)


func _bench(parent: Node3D, at: Vector3, flip: bool) -> void:
	var root := Node3D.new()
	root.position = at
	if flip:
		root.rotation.y = PI
	parent.add_child(root)
	_visual(root, Vector3(0, 0.42, 0), Vector3(1.5, 0.08, 0.42), mats.painted, 1.0)
	_visual(root, Vector3(0, 0.78, -0.16), Vector3(1.5, 0.42, 0.08), mats.painted, 1.0)
	_visual(root, Vector3(-0.68, 0.2, 0), Vector3(0.08, 0.4, 0.4), mats.iron, 1.0)
	_visual(root, Vector3(0.68, 0.2, 0), Vector3(0.08, 0.4, 0.4), mats.iron, 1.0)


func _bin(parent: Node3D, at: Vector3) -> void:
	_visual(parent, at + Vector3(0, 0.35, 0), Vector3(0.42, 0.7, 0.42), mats.iron, 1.0)


func _signals(parent: Node3D) -> void:
	for sig in city.get("signals", []):
		var raw: Array = sig.get("position", [0, 0, 0])
		var at := Vector3(float(raw[0]), 0.0, float(raw[2] if raw.size() > 2 else 0.0))
		var node := Node3D.new()
		node.position = at
		node.add_to_group("signal")
		node.set_meta("open", str(sig.get("open", "ew")))
		parent.add_child(node)
		_visual(node, Vector3(2.2, 1.7, 0), Vector3(0.1, 3.4, 0.1), mats.iron, 1.0)
		var bulb := MeshInstance3D.new()
		bulb.name = "Bulb"
		var sphere := SphereMesh.new()
		sphere.radius = 0.16
		bulb.mesh = sphere
		bulb.position = Vector3(2.45, 3.05, 0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.9, 0.15, 0.08)
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 2.2
		bulb.material_override = mat
		node.add_child(bulb)


func _traffic_pair(parent: Node3D, at: Vector3, packed) -> void:
	var node := _gadget(parent, at + Vector3(0, 0.0, 0), "cruce", "Cruce")
	if packed is PackedScene:
		var model := (packed as PackedScene).instantiate()
		model.scale = Vector3.ONE * 1.2
		node.add_child(model)
	else:
		_visual(node, Vector3(0, 1.6, 0), Vector3(0.12, 3.2, 0.12), mats.iron, 1.0)
		_visual(node, Vector3(0.35, 2.9, 0), Vector3(0.28, 0.7, 0.22), mats.iron, 1.0)


func _bollards(parent: Node3D, at: Vector3) -> void:
	var node := _gadget(parent, at, "pilon", "Pilón")
	for i in 4:
		var post := MeshInstance3D.new()
		post.mesh = MeshFactory.box(Vector3(0.28, 0.15, 0.28), 1.0)
		post.position = Vector3(0, 0.02, -1.6 + float(i) * 1.05)
		post.material_override = mats.iron
		post.name = "Post%d" % i
		node.add_child(post)
	node.set_meta("posts", 4)


func _relay_box(parent: Node3D, at: Vector3) -> void:
	var node := _gadget(parent, at, "manzana", "Caja de la manzana")
	_visual(node, Vector3(0, 1.15, 0), Vector3(0.16, 2.3, 0.16), mats.iron, 1.0)
	_visual(node, Vector3(0, 1.7, 0.12), Vector3(0.46, 0.62, 0.22), mats.painted, 1.0)


func _street_camera(parent: Node3D, at: Vector3, yaw: float) -> void:
	var node := _gadget(parent, at, "ojo", "Ojo de calle")
	node.rotation.y = yaw
	_visual(node, Vector3(0, 2.4, 0), Vector3(0.1, 4.6, 0.1), mats.iron, 1.0)
	_visual(node, Vector3(0, 4.5, 0.2), Vector3(0.28, 0.18, 0.42), mats.iron, 1.0)
	var cam := Camera3D.new()
	cam.name = "View"
	cam.position = Vector3(0, 4.45, 0.35)
	cam.current = false
	cam.fov = 48.0
	node.add_child(cam)


func _gadget(parent: Node3D, at: Vector3, kind: String, label: String) -> Node3D:
	var node := preload("res://scripts/world/city_gadget.gd").new()
	node.kind = kind
	node.label_text = label
	node.position = at
	node.name = "Gadget_%s" % kind
	parent.add_child(node)
	return node


func _fountain(parent: Node3D) -> void:
	var spot: Array = city.get("plaza", {}).get("fountain", [-30, 40])
	var pos := Vector3(float(spot[0]), 0.0, float(spot[1]))
	var basin := CylinderMesh.new()
	basin.top_radius = 3.2
	basin.bottom_radius = 3.4
	basin.height = 0.7
	var mesh := MeshInstance3D.new()
	mesh.mesh = basin
	mesh.position = pos + Vector3(0, 0.4, 0)
	mesh.material_override = mats.painted
	parent.add_child(mesh)
	var water := CylinderMesh.new()
	water.top_radius = 2.7
	water.bottom_radius = 2.7
	water.height = 0.12
	mesh = MeshInstance3D.new()
	mesh.mesh = water
	mesh.position = pos + Vector3(0, 0.72, 0)
	mesh.material_override = mats.water
	parent.add_child(mesh)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.position = pos
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 3.3
	cyl.height = 0.9
	shape.shape = cyl
	shape.position.y = 0.45
	body.add_child(shape)
	parent.add_child(body)


func _paint_plaza(parent: Node3D, plaza: Dictionary) -> void:
	var size := Vector3(float(plaza.get("w", 40)), 0.05, float(plaza.get("h", 30)))
	var pos := Vector3(float(plaza.get("x", 0)) + size.x * 0.5, 0.045, float(plaza.get("z", 0)) + size.z * 0.5)
	for piece in pavement.outside_streets(Rect2(pos.x - size.x * 0.5, pos.z - size.z * 0.5, size.x, size.z)):
		_patch(parent, piece, pos.y, size.y, mats.plaza, 3.0)
		_walkway(parent, Vector3(piece.get_center().x, pos.y, piece.get_center().y), Vector3(piece.size.x, size.y, piece.size.y))


func _paint_park(parent: Node3D, park: Dictionary) -> void:
	var size := Vector3(float(park.get("w", 40)), 0.04, float(park.get("h", 30)))
	var pos := Vector3(float(park.get("x", 0)) + size.x * 0.5, 0.03, float(park.get("z", 0)) + size.z * 0.5)
	# La dehesa es campo: hierba seca y rala. El parque de la ciudad se riega.
	var wild := str(park.get("species", "olivo")) == "encina"
	var lawn := Lawn.new()
	var paths: Array[Rect2] = [Rect2(pos.x - 1.6, pos.z - size.z * 0.5, 3.2, size.z), Rect2(pos.x - size.x * 0.5, pos.z - 1.6, size.x, 3.2)]
	paths.append_array(MadridKit.grounds(city))
	for piece in pavement.outside_streets(Rect2(pos.x - size.x * 0.5, pos.z - size.z * 0.5, size.x, size.z)):
		_patch(parent, piece, pos.y, size.y, mats.field if wild else mats.lawn, 6.0)
		for green in Pavement.cut(piece, paths):
			lawn.plant(parent, green, pos.y + size.y, 1.2 if wild else 3.5, mats.tuft_dry if wild else mats.tuft, int(green.position.x * 31.0 + green.position.y))
	for piece in pavement.outside_streets(Rect2(pos.x - 1.6, pos.z - size.z * 0.5, 3.2, size.z)):
		_patch(parent, piece, pos.y, 0.05, mats.plaza, 2.0)
	for piece in pavement.outside_streets(Rect2(pos.x - size.x * 0.5, pos.z - 1.6, size.x, 3.2)):
		_patch(parent, piece, pos.y, 0.05, mats.plaza, 2.0)


func _patch(parent: Node3D, piece: Rect2, y: float, height: float, material: Material, tile: float) -> void:
	_visual(parent, Vector3(piece.get_center().x, y, piece.get_center().y), Vector3(piece.size.x, height, piece.size.y), material, tile)


func _trees(parent: Node3D) -> void:
	var areas: Array = []
	var main_park: Dictionary = city.get("park", {})
	if not main_park.is_empty():
		areas.append(main_park)
	for extra in city.get("parks", []):
		areas.append(extra)
	for park in areas:
		_trees_in(parent, park)


func _trees_in(parent: Node3D, park: Dictionary) -> void:
	var x0 := float(park.get("x", 0))
	var z0 := float(park.get("z", 0))
	var x1 := x0 + float(park.get("w", 10))
	var z1 := z0 + float(park.get("h", 10))
	var step := float(park.get("spacing", 9.0))
	var species := str(park.get("species", "olivo"))
	var taken := MadridKit.grounds(city)
	var count := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(city.get("seed", 1))
	var x := x0 + 6.0
	while x < x1 - 4.0:
		var z := z0 + 6.0
		while z < z1 - 4.0:
			if absf(x - (x0 + x1) * 0.5) > 3.0 and absf(z - (z0 + z1) * 0.5) > 3.0:
				var jitter := Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
				var at := Vector3(x, 0, z) + jitter
				if not taken.any(func(ground: Rect2) -> bool: return ground.grow(2.0).has_point(Vector2(at.x, at.z))):
					_grove().plant(parent, species, at, 100 + count)
				count += 1
			z += step
		x += step


func _grove() -> TreeKit:
	if _trees_kit == null:
		_trees_kit = TreeKit.new(mats.bark)
	return _trees_kit


func _lamps(parent: Node3D) -> void:
	var x := -140.0
	# Vidrio de cuatro caras, más ancho arriba.
	var glass := CylinderMesh.new()
	glass.bottom_radius = 0.17
	glass.top_radius = 0.28
	glass.height = 0.46
	glass.radial_segments = 4
	glass.rings = 1
	var poses: Array = []
	while x < 120.0:
		for side in [-1.0, 1.0]:
			var pos := Vector3(x, 0, side * 16.4)
			poses.append(Transform3D(Basis.IDENTITY, pos))
			var bulb := MeshInstance3D.new()
			bulb.mesh = glass
			bulb.position = pos + Vector3(0, 4.7, 0)
			bulb.material_override = mats.lamp
			bulb.add_to_group("lamp_bulb")
			bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # La luz va dentro.
			parent.add_child(bulb)
			var lamp := OmniLight3D.new()
			lamp.position = bulb.position
			lamp.light_color = VisualStyle.color("lamp")
			lamp.omni_range = VisualStyle.num("light.lamp_range", 16.0)
			lamp.shadow_enabled = false
			lamp.light_energy = 0.0
			lamp.visible = false
			lamp.set_meta("night_energy", VisualStyle.num("light.lamp_energy", 1.8))
			lamp.add_to_group("night_light")
			parent.add_child(lamp)
		x += 24.0
	var m := Mason.new()
	m.repeat(_lamp_post, poses)
	m.commit(parent)


## Farola de fundición con farol de cuatro caras, como las del centro de Madrid. El vidrio queda a 4,7 m.
func _lamp_post(m: Mason) -> void:
	var iron := Surface.make("metal", Color(0.075, 0.1, 0.085), 0.55, 0.35)
	m.box(Vector3(0, 0.07, 0), Vector3(0.44, 0.2, 0.44), iron)
	m.column(Vector3(0, 0.27, 0), 0.19, 0.12, 0.34, iron, 8)
	m.column(Vector3(0, 0.61, 0), 0.14, 0.14, 0.06, iron, 20)
	m.column(Vector3(0, 0.67, 0), 0.105, 0.085, 0.75, iron, 8)
	m.column(Vector3(0, 1.42, 0), 0.115, 0.115, 0.05, iron, 20)
	m.column(Vector3(0, 1.47, 0), 0.068, 0.045, 2.55, iron, 12)
	for i in 8:
		var way := Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0))
		m.bar(way * 0.066 + Vector3.UP * 1.47, way * 0.043 + Vector3.UP * 4.02, 0.014, iron)
	m.column(Vector3(0, 4.02, 0), 0.085, 0.085, 0.05, iron, 20)
	m.bar(Vector3(-0.34, 3.86, 0), Vector3(0.34, 3.86, 0), 0.03, iron)
	for x: float in [-0.34, 0.34]:
		m.ball(Vector3(x, 3.86, 0), Vector3.ONE * 0.032, iron)
	m.column(Vector3(0, 4.07, 0), 0.05, 0.12, 0.38, iron, 12)
	m.column(Vector3(0, 4.43, 0), 0.19, 0.19, 0.04, iron, 4)
	for i in 4:
		var way := Vector3(sin(i * TAU / 4.0), 0, cos(i * TAU / 4.0))
		m.bar(way * 0.175 + Vector3.UP * 4.46, way * 0.288 + Vector3.UP * 4.94, 0.024, iron)
	m.column(Vector3(0, 4.93, 0), 0.34, 0.33, 0.04, iron, 4)
	m.column(Vector3(0, 4.97, 0), 0.32, 0.1, 0.2, iron, 4)
	m.column(Vector3(0, 5.17, 0), 0.1, 0.07, 0.07, iron, 12)
	m.ball(Vector3(0, 5.3, 0), Vector3(0.045, 0.07, 0.045), iron)


func _markings(parent: Node3D) -> void:
	# Paso de cebra frente a la plaza, de acera a acera y por donde cruzan los vecinos (WalkMap).
	var stripes: Array = []
	var z := -10.0
	while z <= 10.0:
		stripes.append(Transform3D(Basis.IDENTITY, Vector3(-30.0, 0.066, z)))
		z += 1.0
	_multi(parent, MeshFactory.box(Vector3(4.4, 0.012, 0.5), 1.0), stripes, mats.lane, 0.0)


## Rótulos de calle y de lugar. Los de tiendas ya están en su fachada (BuildingKit).
func _signs(parent: Node3D) -> void:
	for sign in GameData.signs.get("signs", []):
		var text := str(sign.get("text", ""))
		if kit.signs_used.has(text) or (GameData.signs.get("shops", []) as Array).has(text):
			continue
		var label := Label3D.new()
		label.text = text
		label.font_size = 64
		label.pixel_size = 0.0045
		label.position = Vector3(float(sign.get("x", 0)), float(sign.get("y", 3)), float(sign.get("z", 0)))
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = Color(0.96, 0.9, 0.78)
		label.outline_modulate = Color(0.12, 0.08, 0.05)
		label.outline_size = 12
		label.visibility_range_begin = 7.0
		label.visibility_range_end = 70.0
		parent.add_child(label)


func _solid(parent: Node3D, pos: Vector3, size: Vector3, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = pos
	var mesh := MeshInstance3D.new()
	mesh.mesh = MeshFactory.box(size, 2.4)
	mesh.material_override = material
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0, size.y * 0.5, 0)
	body.add_child(shape)
	if size.y > 2.5:
		var occ := OccluderInstance3D.new()
		var box_occ := BoxOccluder3D.new()
		box_occ.size = size
		occ.occluder = box_occ
		occ.position = Vector3(0, size.y * 0.5, 0)
		body.add_child(occ)
	parent.add_child(body)
	return body


func _visual(parent: Node3D, pos: Vector3, size: Vector3, material: Material, tile: float) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = MeshFactory.box(size, tile)
	mesh.material_override = material
	mesh.position = pos
	parent.add_child(mesh)
	return mesh


## Suelo pisable con bordes en rampa: se sube a la acera andando, sin escalón.
func _walkway(parent: Node3D, pos: Vector3, size: Vector3) -> void:
	const RAMP := 0.45
	var top := pos.y + size.y
	var points := PackedVector3Array()
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			points.append(Vector3(x * size.x, top, z * size.z))
			points.append(Vector3(x * (size.x + RAMP * 2.0), 0.0, z * (size.z + RAMP * 2.0)))
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var shape := CollisionShape3D.new()
	shape.shape = hull
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WALKWAY
	body.collision_mask = 0
	body.position = Vector3(pos.x, 0.0, pos.z)
	body.add_child(shape)
	parent.add_child(body)


func _multi(parent: Node, mesh: Mesh, transforms: Array, material: Material, view_end: float = 82.0) -> void:
	if transforms.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for i in transforms.size():
		multi.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = material
	if view_end > 0.0:
		node.visibility_range_end = view_end
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(node)
