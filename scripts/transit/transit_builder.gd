extends RefCounted
## Coloca vías, paradas, bocas y los tres vehículos a partir de data/transit.json.

const CARRIER := preload("res://scripts/transit/carrier.gd")


func build(parent: Node3D) -> void:
	var data: Dictionary = GameData.transit
	for line in data.get("lines", []):
		_dress(parent, line)
		var carrier := CARRIER.new()
		carrier.name = "Transit_%s" % str(line.get("id", "linea"))
		parent.add_child(carrier)
		carrier.setup(line)


func _dress(parent: Node3D, line: Dictionary) -> void:
	var kind := str(line.get("kind", "bus"))
	var stops: Array = line.get("stops", [])
	# El autobús va por la calle: no lleva vía. Antes se dibujaba una franja oscura que cruzaba manzanas.
	if stops.size() >= 2 and kind != "bus":
		_link(parent, stops, kind)
	for stop in stops:
		if bool(stop.get("pass", false)):
			continue
		_platform(parent, stop, kind)
	for mouth in line.get("mouths", []):
		_mouth(parent, mouth)


func _link(parent: Node3D, stops: Array, kind: String) -> void:
	for i in stops.size():
		var a := _vec(stops[i])
		var b := _vec(stops[(i + 1) % stops.size()])
		if kind != "bus" and i == stops.size() - 1 and stops.size() == 2:
			pass
		var mid := (a + b) * 0.5
		var flat := Vector3(b.x - a.x, 0.0, b.z - a.z)
		var length := flat.length()
		if length < 1.0:
			continue
		var rail := MeshInstance3D.new()
		var box := BoxMesh.new()
		var width := 3.2 if kind == "train" else 2.4
		if kind == "metro":
			width = 3.6
		box.size = Vector3(width, 0.12, length)
		rail.mesh = box
		rail.position = mid
		rail.rotation.y = atan2(flat.x, flat.z)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.22, 0.2, 0.18) if kind != "metro" else Color(0.16, 0.15, 0.14)
		mat.roughness = 0.8
		rail.material_override = mat
		parent.add_child(rail)
		if kind == "metro":
			_tunnel(parent, a, b, length, flat)
		if kind != "bus":
			break


func _tunnel(parent: Node3D, a: Vector3, b: Vector3, length: float, flat: Vector3) -> void:
	var mid := (a + b) * 0.5
	var yaw := atan2(flat.x, flat.z)
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color(0.48, 0.45, 0.4)
	concrete.roughness = 0.86
	var tube_w := 16.0
	var ceiling := MeshInstance3D.new()
	ceiling.name = "TechoMetro"
	var slab := BoxMesh.new()
	slab.size = Vector3(tube_w, 0.5, length + 16.0)
	ceiling.mesh = slab
	ceiling.position = mid + Vector3(0, 3.35, 0)
	ceiling.rotation.y = yaw
	ceiling.material_override = concrete
	parent.add_child(ceiling)
	var ceiling_top := ceiling.position.y + slab.size.y * 0.5
	var gap := -0.12 - ceiling_top
	if gap > 0.25:
		var lid := MeshInstance3D.new()
		lid.name = "TapaMetro"
		var fill := BoxMesh.new()
		fill.size = Vector3(tube_w, gap, length + 16.0)
		lid.mesh = fill
		lid.position = Vector3(mid.x, ceiling_top + gap * 0.5, mid.z)
		lid.rotation.y = yaw
		lid.material_override = concrete
		parent.add_child(lid)
	for side in [-7.7, 7.7]:
		var wall := MeshInstance3D.new()
		var panel := BoxMesh.new()
		panel.size = Vector3(0.4, 3.5, length + 16.0)
		wall.mesh = panel
		var lateral: Vector3 = Vector3(-flat.z, 0.0, flat.x).normalized() * side
		wall.position = mid + lateral + Vector3(0, 1.65, 0)
		wall.rotation.y = yaw
		wall.material_override = concrete
		parent.add_child(wall)
	var steps := maxi(3, int(length / 14.0))
	for i in steps:
		var t := float(i) / float(steps - 1)
		var lamp := OmniLight3D.new()
		lamp.name = "LuzTunel"
		lamp.position = a.lerp(b, t) + Vector3(0, 2.85, 0)
		lamp.light_color = Color(1.0, 0.8, 0.58)
		lamp.light_energy = 2.05
		lamp.omni_range = 16.0
		parent.add_child(lamp)


func _platform(parent: Node3D, stop: Dictionary, kind: String) -> void:
	var at := _vec(stop)
	var pad := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(4.2, 0.28, 10.0) if kind != "bus" else Vector3(1.4, 0.18, 3.2)
	pad.mesh = box
	pad.position = at + Vector3(0, 0.12, 2.2)
	if kind == "bus":
		# En la acera: antes quedaba en mitad del carril y frenaba en seco a los coches.
		var place := CityLayout.beside_road(GameData.city, at, 1.3)
		pad.position = Vector3(place.at.x, 0.16, place.at.z)
		pad.rotation.y = atan2(place.along.x, place.along.z)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.68, 0.6) if kind != "metro" else Color(0.55, 0.5, 0.42)
	pad.material_override = mat if kind != "bus" else MaterialLibrary.paving(Color(0.86, 0.5, 0.4))
	parent.add_child(pad)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD if kind != "bus" else Layers.WALKWAY
	body.collision_mask = 0
	body.position = pad.position
	body.rotation = pad.rotation
	var shape := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = box.size
	shape.shape = solid
	body.add_child(shape)
	parent.add_child(body)
	var sign := Label3D.new()
	sign.text = str(stop.get("name", "Parada"))
	sign.font_size = 48
	sign.pixel_size = 0.012
	sign.position = at + Vector3(0, 2.4, 2.4) if kind != "bus" else pad.position + Vector3.UP * 2.6
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# De cerca ocuparía media pantalla.
	sign.visibility_range_begin = 6.0
	sign.visibility_range_end = 90.0
	sign.modulate = Color(0.96, 0.9, 0.72)
	parent.add_child(sign)
	if kind == "metro":
		var lamp := OmniLight3D.new()
		lamp.position = at + Vector3(0, 2.2, 1.5)
		lamp.light_color = Color(1.0, 0.8, 0.58)
		lamp.light_energy = 1.25
		lamp.omni_range = 12.0
		parent.add_child(lamp)


func _mouth(parent: Node3D, mouth: Dictionary) -> void:
	var at := _vec(mouth)
	HomeKit.mouth(parent, at)
	var sign := Label3D.new()
	sign.text = str(mouth.get("name", "Boca"))
	sign.font_size = 40
	sign.pixel_size = 0.012
	sign.position = at + Vector3(0, 3.3, 0)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# De cerca ocuparía media pantalla.
	sign.visibility_range_begin = 6.0
	sign.visibility_range_end = 90.0
	parent.add_child(sign)
	var depth := 8
	for step in depth:
		var t := float(step) / float(depth - 1)
		var stair := StaticBody3D.new()
		stair.collision_layer = Layers.WORLD
		stair.collision_mask = 0
		stair.position = at + Vector3(0, -t * 8.0, -t * 12.0)
		var shape := CollisionShape3D.new()
		var solid := BoxShape3D.new()
		solid.size = Vector3(2.4, 0.35, 1.6)
		shape.shape = solid
		stair.add_child(shape)
		parent.add_child(stair)
		var mesh := MeshInstance3D.new()
		var step_box := BoxMesh.new()
		step_box.size = solid.size
		mesh.mesh = step_box
		mesh.position = stair.position
		var stone := StandardMaterial3D.new()
		stone.albedo_color = Color(0.62, 0.58, 0.5)
		mesh.material_override = stone
		parent.add_child(mesh)


func _vec(stop: Dictionary) -> Vector3:
	var pos: Array = stop.get("position", [0, 0, 0])
	return Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
