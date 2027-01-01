class_name VehicleModel
extends RefCounted
## Aspecto de coches y autobuses: malla propia, pintura, rótulos y ruedas. Los datos están en data/vehicles.json.

const FOLDER := "res://assets/models/vehicles"

## Coches de detalle, sacados con tools/adapt_cars.py. Los que no estén aquí usan la malla antigua.
const PHOTO := "res://assets/models/vehicles/foto"

static var _flat: Dictionary = {}
static var _facts: Dictionary = {}
static var _sides: Dictionary = {}


## Medidas de un coche de detalle, o vacío si no lo hay.
static func facts(id: String) -> Dictionary:
	if _facts.is_empty():
		_facts = JSON.parse_string(FileAccess.get_file_as_string(PHOTO + "/coches.json"))
	return _facts.get(id, {})


static func exists(id: String) -> bool:
	return not facts(id).is_empty() or ResourceLoader.exists("%s/%s.glb" % [FOLDER, id])


## Ficha visual. El tráfico civil elige carrocería al azar, siempre la misma para la misma semilla.
static func spec(model_id: String, role: String, seed: int) -> Dictionary:
	var looks: Dictionary = GameData.vehicles.get("looks", {})
	if role == "police":
		return looks.get("guardia", {})
	if looks.has(model_id):
		return looks[model_id]
	if model_id != "berlina" and exists(model_id):
		return {"body": model_id}
	var civil: Array = GameData.vehicles.get("civil", ["berlina"])
	var chosen := str(civil[absi(seed) % civil.size()])
	return looks[chosen] if looks.has(chosen) else {"body": chosen}


## Pinturas de la calle, de data/vehicles.json.
static func paints() -> Array[Color]:
	var out: Array[Color] = []
	for code: String in GameData.vehicles.get("paints", ["#8C2E24"]):
		out.append(Color(code))
	return out


## Devuelve el nodo "Body" con su material de carrocería en el metadato "skin", o null si falta la malla.
static func body(look: Dictionary, paint: Color) -> Node3D:
	var id := str(look.get("body", "berlina"))
	var facts := facts(id)
	var path := "%s/%s.glb" % [FOLDER if facts.is_empty() else PHOTO, id]
	if not ResourceLoader.exists(path):
		return null
	var node := (load(path) as PackedScene).instantiate() as Node3D
	node.name = "Body"
	node.set_meta("body_id", id)
	var skin := ShaderMaterial.new()
	if facts.is_empty():
		skin.shader = load("res://shaders/vehicle.gdshader")
		skin.set_shader_parameter("mask_a", load("%s/%s_a.png" % [FOLDER, id]))
		skin.set_shader_parameter("mask_b", load("%s/%s_b.png" % [FOLDER, id]))
	else:
		skin.shader = load("res://shaders/car_paint.gdshader")
		for part: String in ["color", "normal", "orm"]:
			skin.set_shader_parameter("tex_" + part, load("%s/%s_%s.webp" % [PHOTO, id, part]))
		skin.set_shader_parameter("tex_mask", load("%s/%s_mask.png" % [PHOTO, id]))
		skin.set_shader_parameter("light", float(facts.light))
	skin.set_shader_parameter("paint", Color(str(look.paint)) if look.has("paint") else paint)
	skin.set_shader_parameter("livery", int(look.get("livery", 0)))
	skin.set_shader_parameter("band", Color(str(look.get("band", "#1F6F6A"))))
	for key: String in look.get("shape", {}):
		var value: Variant = look.shape[key]
		skin.set_shader_parameter(key, Vector2(value[0], value[1]) if value is Array else value)
	_dress(node, skin)
	node.set_meta("skin", skin)
	for text: Dictionary in look.get("texts", []):
		_write(node, text)
	if bool(look.get("beacon", false)):
		_beacon(node, float(facts.get("roof", look.get("roof", 1.5))))
	return node


static func wheel(right: bool, truck: bool = false, id: String = "") -> Node3D:
	var path := "%s/%s.glb" % [FOLDER, "rueda_bus" if truck else "rueda"]
	if not facts(id).is_empty():
		path = "%s/%s_rueda.glb" % [PHOTO, id]
	if not ResourceLoader.exists(path):
		return null
	var node := (load(path) as PackedScene).instantiate() as Node3D
	node.rotation.y = 0.0 if right else PI
	_dress(node, null, id)
	return node


static func _dress(root: Node3D, skin: Material, photo: String = "") -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		# Una rueda a 150 metros no se distingue; un coche entero, a 380.
		mesh.visibility_range_end = 380.0 if skin != null else 150.0
		for i in mesh.mesh.get_surface_count():
			var id := mesh.mesh.surface_get_material(i).resource_name
			if skin != null and id == "black":
				mesh.set_surface_override_material(i, _dark(skin))
				continue
			if id == "tyre":
				mesh.set_surface_override_material(i, _tyre(photo))
				continue
			mesh.set_surface_override_material(i, skin if id == "body" and skin != null else _plain(id))


static func _dark(skin: Material) -> ShaderMaterial:
	if skin.has_meta("dark"):
		return skin.get_meta("dark")
	var dark := ShaderMaterial.new()
	dark.shader = load("res://shaders/vehicle_dark.gdshader")
	skin.set_meta("dark", dark)
	return dark


static func _tyre(id: String) -> StandardMaterial3D:
	var key := "tyre_" + id
	if not _flat.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_texture = load("%s/%s_color.webp" % [PHOTO, id])
		material.normal_enabled = true
		material.normal_texture = load("%s/%s_normal.webp" % [PHOTO, id])
		var orm := load("%s/%s_orm.webp" % [PHOTO, id]) as Texture2D
		material.roughness_texture = orm
		material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		material.metallic = 1.0
		material.metallic_texture = orm
		material.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		_flat[key] = material
	return _flat[key]


static func _plain(id: String) -> StandardMaterial3D:
	if _flat.has(id):
		return _flat[id]
	var table := {
		"rubber": [Color(0.035, 0.035, 0.037), 0.88, 0.0], "rim": [Color(0.62, 0.63, 0.65), 0.28, 0.95], "disc": [Color(0.35, 0.35, 0.36), 0.4, 0.9],
		"chrome": [Color(0.8, 0.8, 0.8), 0.15, 1.0], "mirror": [Color(0.5, 0.55, 0.6), 0.04, 1.0],
	}
	var data: Array = table.get(id, [Color(0.02, 0.02, 0.02), 0.8, 0.0])
	var material := StandardMaterial3D.new()
	material.albedo_color = data[0]
	material.roughness = data[1]
	material.metallic = data[2]
	_flat[id] = material
	return material


## Hasta dónde sale la chapa a esa altura y en ese punto del costado, para que el rótulo quede pegado.
static func _side(root: Node3D, y: float, z: float, fallback: float) -> float:
	var id := str(root.get_meta("body_id", ""))
	if facts(id).is_empty():
		return fallback
	var key := "%s %.2f %.2f" % [id, y, z]
	if not _sides.has(key):
		var wide := 0.0
		for node in root.find_children("*", "MeshInstance3D", true, false):
			for at: Vector3 in (node as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				if absf(at.y - y) < 0.1 and absf(at.z - z) < 0.45:
					wide = maxf(wide, absf(at.x))
		_sides[key] = wide + 0.006 if wide > 0.3 else fallback
	return _sides[key]


static func _write(root: Node3D, data: Dictionary) -> void:
	var at: Array = data.at
	var out := _side(root, float(at[1]), float(at[2]), float(at[0])) if float(at[0]) > 0.0 else 0.0
	for side: float in [-1.0, 1.0]:
		var label := Label3D.new()
		label.text = str(data.text)
		label.font_size = 64
		label.outline_size = 0
		label.pixel_size = float(data.get("size", 0.2)) / 64.0
		label.modulate = Color(str(data.get("color", "#1B2A4A")))
		label.shaded = true
		label.visibility_range_end = 60.0
		if bool(data.get("ends", false)):
			label.position = Vector3(0, at[1], float(at[2]) * side)
			label.rotation.y = 0.0 if side > 0.0 else PI
		else:
			label.position = Vector3(out * side, at[1], at[2])
			label.rotation.y = PI * 0.5 * side
		root.add_child(label)


## Puente de luces azul de los servicios.
static func _beacon(root: Node3D, roof: float) -> void:
	var bar := MeshInstance3D.new()
	bar.name = "Beacon"
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 0.09, 0.22)
	bar.mesh = box
	bar.position = Vector3(0, roof + 0.05, 0.25)
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color(0.05, 0.14, 0.5)
	blue.roughness = 0.12
	blue.emission_enabled = true
	blue.emission = Color(0.1, 0.3, 1.0)
	blue.emission_energy_multiplier = 0.4
	bar.material_override = blue
	root.add_child(bar)
