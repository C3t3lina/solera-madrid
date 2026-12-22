class_name CityBuilder
extends RefCounted
## Construye la malla de Solera a partir de city_layout.json.

var mats := MaterialLibrary.new()
var city: Dictionary = {}
var kit := BuildingKit.new()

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
			_roadbed(parent, mid, Vector3(length, 0.0, width))
			_visual(parent, mid + Vector3(0, 0.02, width * 0.5 + sidewalk * 0.5), Vector3(length, 0.16, sidewalk), mats.sidewalk, 2.5)
			_walkway(parent, mid + Vector3(0, 0.02, width * 0.5 + sidewalk * 0.5), Vector3(length, 0.16, sidewalk))
			_visual(parent, mid + Vector3(0, 0.02, -(width * 0.5 + sidewalk * 0.5)), Vector3(length, 0.16, sidewalk), mats.sidewalk, 2.5)
			_walkway(parent, mid + Vector3(0, 0.02, -(width * 0.5 + sidewalk * 0.5)), Vector3(length, 0.16, sidewalk))
			_visual(parent, mid + Vector3(0, 0.02, width * 0.5), Vector3(length, 0.14, 0.18), mats.stone, 1.4)
			_visual(parent, mid + Vector3(0, 0.02, -width * 0.5), Vector3(length, 0.14, 0.18), mats.stone, 1.4)
			_lane(parent, mid + Vector3(0, 0.05, 0), length, true)
		else:
			_visual(parent, mid, Vector3(width, 0.04, length), mats.asphalt, 4.0)
			_roadbed(parent, mid, Vector3(width, 0.0, length))
			_visual(parent, mid + Vector3(width * 0.5 + sidewalk * 0.5, 0.02, 0), Vector3(sidewalk, 0.16, length), mats.sidewalk, 2.5)
			_walkway(parent, mid + Vector3(width * 0.5 + sidewalk * 0.5, 0.02, 0), Vector3(sidewalk, 0.16, length))
			_visual(parent, mid + Vector3(-(width * 0.5 + sidewalk * 0.5), 0.02, 0), Vector3(sidewalk, 0.16, length), mats.sidewalk, 2.5)
			_walkway(parent, mid + Vector3(-(width * 0.5 + sidewalk * 0.5), 0.02, 0), Vector3(sidewalk, 0.16, length))
			_visual(parent, mid + Vector3(width * 0.5, 0.02, 0), Vector3(0.18, 0.14, length), mats.stone, 1.4)
			_visual(parent, mid + Vector3(-width * 0.5, 0.02, 0), Vector3(0.18, 0.14, length), mats.stone, 1.4)
			_lane(parent, mid + Vector3(0, 0.05, 0), length, false)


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
	var tree_scene = load("res://assets/models/street/tree1.glb") if ResourceLoader.exists("res://assets/models/street/tree1.glb") else null
	var tree_b = load("res://assets/models/street/tree2.glb") if ResourceLoader.exists("res://assets/models/street/tree2.glb") else null
	var light_scene = load("res://assets/models/street/traffic_light.glb") if ResourceLoader.exists("res://assets/models/street/traffic_light.glb") else null
	var x := -120.0
	var n := 0
	while x < 100.0:
		for side in [-1.0, 1.0]:
			var pit := Vector3(x, 0.16, side * 15.2)
			_visual(parent, pit, Vector3(1.35, 0.04, 1.35), mats.dirt, 1.0)
			var packed = tree_scene if n % 2 == 0 else tree_b
			if packed is PackedScene:
				var tree := (packed as PackedScene).instantiate()
				tree.position = pit + Vector3(0, 0.05, 0)
				tree.scale = Vector3.ONE * 1.35
				parent.add_child(tree)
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


func _paint_plaza(parent: Node3D, plaza: Dictionary) -> void:
	var size := Vector3(float(plaza.get("w", 40)), 0.05, float(plaza.get("h", 30)))
	var pos := Vector3(float(plaza.get("x", 0)) + size.x * 0.5, 0.045, float(plaza.get("z", 0)) + size.z * 0.5)
	_visual(parent, pos, size, mats.plaza, 3.0)
	_walkway(parent, pos, size)


func _paint_park(parent: Node3D, park: Dictionary) -> void:
	var size := Vector3(float(park.get("w", 40)), 0.04, float(park.get("h", 30)))
	var pos := Vector3(float(park.get("x", 0)) + size.x * 0.5, 0.03, float(park.get("z", 0)) + size.z * 0.5)
	_visual(parent, pos, size, mats.grass, 6.0)
	_visual(parent, pos, Vector3(3.2, 0.05, size.z), mats.plaza, 2.0)
	_visual(parent, pos, Vector3(size.x, 0.05, 3.2), mats.plaza, 2.0)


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
			z += step
		x += step
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.18
	trunk_mesh.bottom_radius = 0.28
	trunk_mesh.height = 2.4
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 1.7
	crown_mesh.height = 3.2
	_multi(parent, trunk_mesh, trunks, mats.bark, 140.0)
	_multi(parent, crown_mesh, crowns, mats.leaf, 140.0)


func _lamps(parent: Node3D) -> void:
	var x := -140.0
	while x < 120.0:
		for side in [-1.0, 1.0]:
			var pos := Vector3(x, 0, side * 16.4)
			_visual(parent, pos, Vector3(0.12, 4.6, 0.12), mats.metal, 1.0)
			var bulb := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.22
			sphere.height = 0.44
			bulb.mesh = sphere
			bulb.position = pos + Vector3(0, 4.7, 0)
			bulb.material_override = mats.lamp
			bulb.add_to_group("lamp_bulb")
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


func _markings(parent: Node3D) -> void:
	# Paso de cebra frente a la plaza, en el borde sur de la avenida.
	var x := -42.0
	while x < -18.0:
		_visual(parent, Vector3(x, 0.08, 9.2), Vector3(0.7, 0.015, 3.4), mats.lane, 1.0)
		x += 1.5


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
