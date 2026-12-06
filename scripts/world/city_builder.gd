class_name CityBuilder
extends RefCounted
## Construye la malla de Solera a partir de city_layout.json.

var mats := MaterialLibrary.new()
var city: Dictionary = {}

func build(parent: Node3D) -> void:
	mats.setup()
	city = GameData.city
	_ground(parent)
	_roads(parent)
	_roundabout(parent)
	_plaza_and_park(parent)
	_buildings(parent)
	_arch(parent)
	_fountain(parent)
	_trees(parent)
	_lamps(parent)
	_markings(parent)
	_signs(parent)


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
	_visual(parent, Vector3(0, 0, 0), Vector3(width, 0.02, depth), mats.grass, 8.0)


func _roads(parent: Node3D) -> void:
	for road in city.get("roads", []):
		var points: Array = road.get("points", [])
		if points.size() < 2:
			continue
		var a := Vector3(float(points[0][0]), 0.03, float(points[0][1]))
		var b := Vector3(float(points[1][0]), 0.03, float(points[1][1]))
		var width := float(road.get("width", 10))
		var sidewalk := float(road.get("sidewalk", 2.5))
		var along := b - a
		var length := Vector2(along.x, along.z).length()
		var mid := (a + b) * 0.5
		var horizontal := absf(b.x - a.x) >= absf(b.z - a.z)
		if horizontal:
			_visual(parent, mid, Vector3(length, 0.04, width), mats.asphalt, 4.0)
			_visual(parent, mid + Vector3(0, 0.03, width * 0.5 + sidewalk * 0.5), Vector3(length, 0.06, sidewalk), mats.sidewalk, 2.5)
			_visual(parent, mid + Vector3(0, 0.03, -(width * 0.5 + sidewalk * 0.5)), Vector3(length, 0.06, sidewalk), mats.sidewalk, 2.5)
			_lane(parent, mid + Vector3(0, 0.05, 0), length, true)
		else:
			_visual(parent, mid, Vector3(width, 0.04, length), mats.asphalt, 4.0)
			_visual(parent, mid + Vector3(width * 0.5 + sidewalk * 0.5, 0.03, 0), Vector3(sidewalk, 0.06, length), mats.sidewalk, 2.5)
			_visual(parent, mid + Vector3(-(width * 0.5 + sidewalk * 0.5), 0.03, 0), Vector3(sidewalk, 0.06, length), mats.sidewalk, 2.5)
			_lane(parent, mid + Vector3(0, 0.05, 0), length, false)


func _lane(parent: Node3D, mid: Vector3, length: float, horizontal: bool) -> void:
	var size := Vector3(length, 0.012, 0.12) if horizontal else Vector3(0.12, 0.012, length)
	_visual(parent, mid, size, mats.lane, 1.0)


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
		var size := Vector3(float(plaza.get("w", 40)), 0.05, float(plaza.get("h", 30)))
		var pos := Vector3(float(plaza.get("x", 0)) + size.x * 0.5, 0.045, float(plaza.get("z", 0)) + size.z * 0.5)
		_visual(parent, pos, size, mats.plaza, 3.0)
	var park: Dictionary = city.get("park", {})
	if not park.is_empty():
		var size := Vector3(float(park.get("w", 40)), 0.04, float(park.get("h", 30)))
		var pos := Vector3(float(park.get("x", 0)) + size.x * 0.5, 0.03, float(park.get("z", 0)) + size.z * 0.5)
		_visual(parent, pos, size, mats.grass, 6.0)
		_visual(parent, pos, Vector3(3.2, 0.05, size.z), mats.plaza, 2.0)
		_visual(parent, pos, Vector3(size.x, 0.05, 3.2), mats.plaza, 2.0)


func _buildings(parent: Node3D) -> void:
	var bases: Array = [mats.brick, mats.stucco, mats.painted, mats.stucco]
	for lot in CityLayout.building_lots(city):
		var rect: Rect2 = lot.rect
		var seed := int(lot.seed)
		var floors := (5 + (seed % 4)) if bool(lot.avenue) else (3 + (seed % 3))
		var height := float(floors) * 3.15
		var size := Vector3(rect.size.x, height, rect.size.y)
		var pos := Vector3(rect.get_center().x, 0.0, rect.get_center().y)
		var ochres := [Color(0.86, 0.62, 0.4), Color(0.72, 0.4, 0.3), Color(0.9, 0.78, 0.58), Color(0.62, 0.34, 0.28)]
		var tint: Color = ochres[seed % ochres.size()]
		var material := mats.tint(bases[seed % bases.size()], tint)
		var body := _solid(parent, pos, size, material)
		_facade(body, size, seed, floors)


func _facade(body: StaticBody3D, size: Vector3, seed: int, floors: int) -> void:
	var glass_xf: Array = []
	var glow_xf: Array = []
	var frame_xf: Array = []
	var balcony_xf: Array = []
	var rail_xf: Array = []
	var shop_xf: Array = []
	for face in 4:
		var span := size.x if face < 2 else size.z
		var count := maxi(1, int(span / 2.15))
		for i in count:
			var along := -span * 0.5 + (float(i) + 0.5) * (span / float(count))
			shop_xf.append(_face_xf(face, size, along, 1.55, 0.06))
		for floor_i in range(1, floors):
			for i in count:
				var along := -span * 0.5 + (float(i) + 0.5) * (span / float(count))
				var y := float(floor_i) * 3.15 + 1.25
				var xf := _face_xf(face, size, along, y, 0.06)
				frame_xf.append(_face_xf(face, size, along, y, 0.03))
				if (seed + floor_i * 3 + i) % 4 == 0:
					glow_xf.append(xf)
				else:
					glass_xf.append(xf)
				if floor_i % 2 == 1 and i % 2 == 0:
					var slab := _face_xf(face, size, along, float(floor_i) * 3.15 + 0.08, 0.42)
					balcony_xf.append(slab)
					rail_xf.append(_face_xf(face, size, along, float(floor_i) * 3.15 + 0.55, 0.68))
	var frame_mat := mats.stucco.duplicate() as StandardMaterial3D
	frame_mat.albedo_color = Color(0.93, 0.88, 0.78)
	_multi(body, MeshFactory.quad(1.05, 1.55), frame_xf, frame_mat)
	_multi(body, MeshFactory.quad(0.82, 1.25), glass_xf, mats.glass)
	var glow := mats.glass.duplicate() as StandardMaterial3D
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.72, 0.38)
	glow.emission_energy_multiplier = 1.4
	_multi(body, MeshFactory.quad(0.82, 1.25), glow_xf, glow)
	var shop := mats.glass.duplicate() as StandardMaterial3D
	shop.albedo_color = Color(0.15, 0.18, 0.2, 0.72)
	shop.emission_enabled = true
	shop.emission = Color(0.95, 0.78, 0.45)
	shop.emission_energy_multiplier = 0.35
	_multi(body, MeshFactory.quad(1.35, 2.15), shop_xf, shop)
	_multi(body, MeshFactory.box(Vector3(1.35, 0.09, 0.78), 1.0), balcony_xf, mats.painted)
	_multi(body, MeshFactory.box(Vector3(1.35, 0.55, 0.06), 1.0), rail_xf, mats.metal)
	var base := MeshInstance3D.new()
	base.mesh = MeshFactory.box(Vector3(size.x + 0.08, 0.55, size.z + 0.08), 1.6)
	base.material_override = mats.tint(mats.painted, Color(0.35, 0.28, 0.24))
	body.add_child(base)
	var belt := MeshInstance3D.new()
	belt.mesh = MeshFactory.box(Vector3(size.x + 0.22, 0.28, size.z + 0.22), 1.4)
	belt.position = Vector3(0, 3.15, 0)
	belt.material_override = mats.stucco
	body.add_child(belt)
	var cornice := MeshInstance3D.new()
	cornice.mesh = MeshFactory.box(Vector3(size.x + 0.55, 0.62, size.z + 0.55), 2.0)
	cornice.position = Vector3(0, size.y - 0.15, 0)
	cornice.material_override = mats.stucco
	body.add_child(cornice)
	var parapet := MeshInstance3D.new()
	parapet.mesh = MeshFactory.box(Vector3(size.x + 0.2, 0.7, size.z + 0.2), 2.0)
	parapet.position = Vector3(0, size.y + 0.35, 0)
	parapet.material_override = mats.brick
	body.add_child(parapet)


func _face_xf(face: int, size: Vector3, along: float, y: float, push: float) -> Transform3D:
	match face:
		0:
			return Transform3D(Basis.IDENTITY, Vector3(along, y, size.z * 0.5 + push))
		1:
			return Transform3D(Basis(Vector3.UP, PI), Vector3(along, y, -size.z * 0.5 - push))
		2:
			return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(size.x * 0.5 + push, y, along))
		_:
			return Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-size.x * 0.5 - push, y, along))


func _arch(parent: Node3D) -> void:
	var data: Dictionary = city.get("roundabout", {})
	var center := Vector3(float(data.get("center", [150, 0])[0]), 0.0, float(data.get("center", [0, 0])[1]))
	var root := Node3D.new()
	root.position = center
	parent.add_child(root)
	_solid(root, Vector3(-3.5, 0, 0), Vector3(1.6, 7.6, 2.6), mats.stucco)
	_solid(root, Vector3(3.5, 0, 0), Vector3(1.6, 7.6, 2.6), mats.stucco)
	for i in 7:
		var t := float(i) / 6.0
		var angle := PI * t
		var x := cos(angle) * 2.55
		var y := sin(angle) * 2.35 + 5.15
		var voussoir := MeshInstance3D.new()
		voussoir.mesh = MeshFactory.box(Vector3(0.72, 0.55, 2.45), 1.5)
		voussoir.position = Vector3(x, y, 0)
		voussoir.rotation.z = angle - PI * 0.5
		voussoir.material_override = mats.stucco
		root.add_child(voussoir)
	_visual(root, Vector3(0, 8.15, 0), Vector3(8.8, 0.9, 2.7), mats.painted, 2.0)
	_visual(root, Vector3(0, 9.15, 0), Vector3(9.4, 1.15, 2.95), mats.stucco, 2.0)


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


func _trees(parent: Node3D) -> void:
	var park: Dictionary = city.get("park", {})
	if park.is_empty():
		return
	var x0 := float(park.get("x", 0))
	var z0 := float(park.get("z", 0))
	var x1 := x0 + float(park.get("w", 10))
	var z1 := z0 + float(park.get("h", 10))
	var trunks: Array = []
	var crowns: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(city.get("seed", 1))
	var x := x0 + 6.0
	while x < x1 - 4.0:
		var z := z0 + 6.0
		while z < z1 - 4.0:
			if absf(x - (x0 + x1) * 0.5) > 3.0 and absf(z - (z0 + z1) * 0.5) > 3.0:
				var jitter := Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
				var at := Vector3(x, 0, z) + jitter
				trunks.append(Transform3D(Basis.IDENTITY, at))
				crowns.append(Transform3D(Basis.IDENTITY, at + Vector3(0, 3.3, 0)))
			z += 9.0
		x += 9.0
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.18
	trunk_mesh.bottom_radius = 0.28
	trunk_mesh.height = 2.4
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 1.7
	crown_mesh.height = 3.2
	_multi(parent, trunk_mesh, trunks, mats.bark)
	_multi(parent, crown_mesh, crowns, mats.leaf)


func _lamps(parent: Node3D) -> void:
	var x := -140.0
	while x < 120.0:
		for side in [-1.0, 1.0]:
			var pos := Vector3(x, 0, side * 16.4)
			_visual(parent, pos, Vector3(0.12, 4.6, 0.12), mats.metal, 1.0)
			var bulb := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.22
			bulb.mesh = sphere
			bulb.position = pos + Vector3(0, 4.7, 0)
			bulb.material_override = mats.lamp
			bulb.add_to_group("lamp_bulb")
			parent.add_child(bulb)
			var lamp := OmniLight3D.new()
			lamp.position = bulb.position
			lamp.light_color = Color(1.0, 0.82, 0.55)
			lamp.omni_range = 16.0
			lamp.shadow_enabled = false
			lamp.light_energy = 0.0
			lamp.visible = false
			lamp.set_meta("night_energy", 1.8)
			lamp.add_to_group("night_light")
			parent.add_child(lamp)
		x += 24.0


func _markings(parent: Node3D) -> void:
	# Paso de cebra frente a la plaza, en el borde sur de la avenida.
	var x := -42.0
	while x < -18.0:
		_visual(parent, Vector3(x, 0.08, 9.2), Vector3(0.7, 0.015, 3.4), mats.lane, 1.0)
		x += 1.5


func _signs(parent: Node3D) -> void:
	for sign in GameData.signs.get("signs", []):
		var label := Label3D.new()
		label.text = str(sign.get("text", ""))
		label.font_size = 64
		label.pixel_size = 0.008
		label.position = Vector3(float(sign.get("x", 0)), float(sign.get("y", 3)), float(sign.get("z", 0)))
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = Color(0.96, 0.9, 0.78)
		label.outline_modulate = Color(0.12, 0.08, 0.05)
		label.outline_size = 12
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
	parent.add_child(body)
	return body


func _visual(parent: Node3D, pos: Vector3, size: Vector3, material: Material, tile: float) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = MeshFactory.box(size, tile)
	mesh.material_override = material
	mesh.position = pos
	parent.add_child(mesh)
	return mesh


func _multi(parent: Node, mesh: Mesh, transforms: Array, material: Material) -> void:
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
	parent.add_child(node)
