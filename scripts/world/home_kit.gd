class_name HomeKit
extends RefCounted
## Muebles del piso, puestos de la calle y bocas del subterráneo, hechos con piezas sencillas.

static var _cache: Dictionary = {}


static func paint(color: Color, roughness: float = 0.75, metallic: float = 0.0) -> StandardMaterial3D:
	var key := "%s %s %s" % [color.to_html(), roughness, metallic]
	if not _cache.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = roughness
		mat.metallic = metallic
		_cache[key] = mat
	return _cache[key]


static func wood(tint: Color, width: float = 0.14, along_x: bool = true) -> ShaderMaterial:
	var key := "madera %s %s %s" % [tint.to_html(), width, along_x]
	if not _cache.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/planks.gdshader")
		mat.set_shader_parameter("tint", tint)
		mat.set_shader_parameter("width", width)
		mat.set_shader_parameter("along_x", along_x)
		_cache[key] = mat
	return _cache[key]


static func box(parent: Node3D, at: Vector3, size: Vector3, mat: Material, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _put(parent, at, mesh, mat, turn)


static func tube(parent: Node3D, at: Vector3, bottom: float, top: float, height: float, mat: Material, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = 20
	mesh.rings = 1
	return _put(parent, at, mesh, mat, turn)


static func _put(parent: Node3D, at: Vector3, mesh: Mesh, mat: Material, turn: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	node.rotation = turn
	node.visibility_range_end = 90.0
	parent.add_child(node)
	return node


## Lo que hay en el piso desde el primer día. El grupo "sin_cama" desaparece al comprar una.
static func furnish(parent: Node3D, home: Vector3) -> void:
	var room := Node3D.new()
	room.position = home
	parent.add_child(room)
	box(room, Vector3(0, 0.065, 0), Vector3(6.24, 0.012, 4.84), wood(Color(0.47, 0.31, 0.2)))
	var skirting := paint(Color(0.9, 0.87, 0.8), 0.5)
	for side: float in [-1.0, 1.0]:
		box(room, Vector3(0, 0.12, side * 2.41), Vector3(6.2, 0.12, 0.03), skirting)
	box(room, Vector3(-3.1, 0.12, 0), Vector3(0.03, 0.12, 4.8), skirting)
	# Ventana con la luz de la mañana.
	var frame := paint(Color(0.86, 0.83, 0.76), 0.45)
	var pane := StandardMaterial3D.new()
	pane.albedo_color = Color(0.75, 0.85, 0.95)
	pane.emission_enabled = true
	pane.emission = Color(0.72, 0.82, 0.95)
	pane.emission_energy_multiplier = 0.55
	pane.roughness = 0.1
	box(room, Vector3(-3.1, 1.55, 0.1), Vector3(0.03, 1.2, 1.3), pane)
	for z: float in [-0.56, 0.1, 0.76]:
		box(room, Vector3(-3.08, 1.55, z), Vector3(0.05, 1.28, 0.06), frame)
	for y: float in [0.93, 2.17]:
		box(room, Vector3(-3.07, y, 0.1), Vector3(0.08, 0.06, 1.4), frame)
	var curtain := paint(Color(0.72, 0.5, 0.36), 0.95)
	for z: float in [-0.8, 1.0]:
		for fold in 4:
			tube(room, Vector3(-3.0, 1.45, z + float(fold) * 0.06 - 0.09), 0.045, 0.035, 1.7, curtain)
	tube(room, Vector3(-3.0, 2.32, 0.1), 0.014, 0.014, 2.2, paint(Color(0.2, 0.17, 0.15), 0.4, 0.6), Vector3(PI * 0.5, 0, 0))
	# Lavabo y espejo.
	var china := paint(Color(0.93, 0.93, 0.9), 0.12)
	var chrome := paint(Color(0.8, 0.8, 0.82), 0.18, 0.95)
	tube(room, Vector3(1.55, 0.42, -2.12), 0.13, 0.09, 0.74, china)
	tube(room, Vector3(1.55, 0.84, -2.08), 0.17, 0.27, 0.16, china)
	tube(room, Vector3(1.55, 0.915, -2.08), 0.22, 0.22, 0.012, paint(Color(0.5, 0.62, 0.66), 0.08))
	tube(room, Vector3(1.55, 1.0, -2.3), 0.016, 0.016, 0.18, chrome)
	tube(room, Vector3(1.55, 1.08, -2.23), 0.013, 0.013, 0.16, chrome, Vector3(PI * 0.5, 0, 0))
	box(room, Vector3(1.55, 1.62, -2.4), Vector3(0.62, 0.8, 0.03), wood(Color(0.38, 0.24, 0.15), 0.08))
	box(room, Vector3(1.55, 1.62, -2.38), Vector3(0.54, 0.72, 0.012), paint(Color(0.78, 0.82, 0.84), 0.03, 1.0))
	box(room, Vector3(2.1, 1.25, -2.38), Vector3(0.28, 0.5, 0.05), paint(Color(0.36, 0.55, 0.53), 0.95))
	# Cocina mínima.
	box(room, Vector3(2.05, 0.46, 2.12), Vector3(1.5, 0.82, 0.56), paint(Color(0.55, 0.62, 0.56), 0.55))
	box(room, Vector3(2.05, 0.89, 2.1), Vector3(1.56, 0.05, 0.62), paint(Color(0.84, 0.8, 0.74), 0.3))
	for x: float in [1.7, 2.4]:
		box(room, Vector3(x, 0.72, 1.83), Vector3(0.18, 0.02, 0.02), chrome)
	tube(room, Vector3(2.45, 0.99, 2.1), 0.1, 0.08, 0.14, paint(Color(0.6, 0.18, 0.15), 0.3))
	tube(room, Vector3(1.6, 0.96, 2.05), 0.04, 0.045, 0.09, china)
	box(room, Vector3(2.05, 1.62, 2.32), Vector3(1.3, 0.035, 0.2), wood(Color(0.42, 0.27, 0.17), 0.1))
	for x: float in [1.55, 1.72, 2.2, 2.42]:
		tube(room, Vector3(x, 1.71, 2.32), 0.05, 0.045, 0.15, paint([Color(0.75, 0.55, 0.3), Color(0.5, 0.6, 0.45), Color(0.8, 0.76, 0.68), Color(0.6, 0.3, 0.22)][int(x * 10.0) % 4], 0.5))
	box(room, Vector3(-0.2, 0.08, -0.1), Vector3(2.0, 0.014, 1.3), paint(Color(0.55, 0.24, 0.2), 0.98))
	box(room, Vector3(-0.2, 0.082, -0.1), Vector3(1.75, 0.014, 1.05), paint(Color(0.74, 0.6, 0.42), 0.98))
	# Primera noche: el abrigo por manta, la mochila al lado y una caja sin abrir.
	var camp := Node3D.new()
	camp.add_to_group("sin_cama")
	room.add_child(camp)
	box(camp, Vector3(-1.75, 0.1, -1.35), Vector3(0.75, 0.06, 1.7), paint(Color(0.32, 0.36, 0.42), 0.98), Vector3(0, 0.08, 0))
	box(camp, Vector3(-1.66, 0.15, -1.0), Vector3(0.62, 0.05, 0.9), paint(Color(0.36, 0.25, 0.18), 0.98), Vector3(0, -0.15, 0.02))
	var bag := paint(Color(0.24, 0.34, 0.27), 0.9)
	box(camp, Vector3(-2.6, 0.31, -1.0), Vector3(0.34, 0.46, 0.24), bag, Vector3(-0.12, 0.5, 0))
	box(camp, Vector3(-2.52, 0.24, -0.87), Vector3(0.24, 0.2, 0.1), bag, Vector3(-0.12, 0.5, 0))
	box(camp, Vector3(-2.5, 0.27, 1.75), Vector3(0.6, 0.4, 0.45), paint(Color(0.66, 0.5, 0.33), 0.9), Vector3(0, 0.25, 0))


## Forma de cada mueble que se compra. El origen es el centro de su caja.
static func piece(body: Node3D, item: String, size: Vector3) -> void:
	var floor_y := -size.y * 0.5 + 0.06
	var dark := wood(Color(0.4, 0.25, 0.15), 0.1)
	match item:
		"cama":
			box(body, Vector3(0, floor_y + 0.2, 0), Vector3(size.x, 0.12, size.z), dark)
			box(body, Vector3(0, floor_y + 0.36, 0), Vector3(size.x - 0.06, 0.2, size.z - 0.08), paint(Color(0.92, 0.9, 0.85), 0.95))
			box(body, Vector3(0, floor_y + 0.45, 0.3), Vector3(size.x + 0.04, 0.08, size.z * 0.66), paint(Color(0.55, 0.22, 0.24), 0.98))
			box(body, Vector3(0, floor_y + 0.51, -size.z * 0.36), Vector3(size.x * 0.66, 0.12, 0.34), paint(Color(0.96, 0.95, 0.92), 0.95))
			box(body, Vector3(0, floor_y + 0.45, -size.z * 0.5), Vector3(size.x + 0.06, 0.8, 0.06), dark)
			for x: float in [-0.45, 0.45]:
				for z: float in [-0.9, 0.9]:
					box(body, Vector3(x, floor_y + 0.07, z), Vector3(0.07, 0.14, 0.07), dark)
		"mesa":
			box(body, Vector3(0, floor_y + 0.7, 0), Vector3(size.x, 0.045, size.z), dark)
			for x: float in [-0.5, 0.5]:
				for z: float in [-0.25, 0.25]:
					box(body, Vector3(x, floor_y + 0.34, z), Vector3(0.05, 0.68, 0.05), dark)
			tube(body, Vector3(0.2, floor_y + 0.76, 0), 0.09, 0.12, 0.07, paint(Color(0.86, 0.84, 0.8), 0.3))
			box(body, Vector3(-0.15, floor_y + 0.42, -0.62), Vector3(0.4, 0.04, 0.38), dark)
			box(body, Vector3(-0.15, floor_y + 0.68, -0.8), Vector3(0.4, 0.5, 0.03), dark)
			for x: float in [-0.32, 0.02]:
				for z: float in [-0.78, -0.46]:
					box(body, Vector3(x, floor_y + 0.2, z), Vector3(0.035, 0.42, 0.035), dark)
		"lampara":
			var brass := paint(Color(0.72, 0.56, 0.3), 0.3, 0.9)
			tube(body, Vector3(0, floor_y + 0.02, 0), 0.15, 0.13, 0.03, brass)
			tube(body, Vector3(0, floor_y + 0.65, 0), 0.012, 0.012, 1.3, brass)
			var shade := StandardMaterial3D.new()
			shade.albedo_color = Color(0.95, 0.85, 0.66)
			shade.emission_enabled = true
			shade.emission = Color(1.0, 0.76, 0.42)
			shade.emission_energy_multiplier = 1.4
			tube(body, Vector3(0, floor_y + 1.36, 0), 0.2, 0.13, 0.26, shade)
			var light := OmniLight3D.new()
			light.position = Vector3(0, floor_y + 1.4, 0)
			light.light_color = Color(1.0, 0.78, 0.5)
			light.light_energy = 0.9
			light.omni_range = 4.0
			body.add_child(light)


## Puesto con mostrador, toldo y género. Mira hacia la calle.
static func stall(parent: Node3D, at: Vector3, kind: String, color: Color) -> void:
	var stand := Node3D.new()
	stand.position = at
	parent.add_child(stand)
	var front := wood(color.lightened(0.12), 0.12, false)
	box(stand, Vector3(0, 0.44, 0), Vector3(2.2, 0.84, 0.62), front)
	box(stand, Vector3(0, 0.89, 0), Vector3(2.36, 0.06, 0.76), paint(Color(0.86, 0.84, 0.8), 0.18))
	box(stand, Vector3(0, 0.08, 0), Vector3(2.24, 0.12, 0.66), paint(Color(0.16, 0.13, 0.11), 0.6))
	var iron := paint(Color(0.13, 0.15, 0.15), 0.45, 0.7)
	for x: float in [-1.2, 1.2]:
		tube(stand, Vector3(x, 1.2, 0.36), 0.025, 0.025, 2.4, iron)
		tube(stand, Vector3(x, 1.32, -0.42), 0.025, 0.025, 2.64, iron)
	var cloth := ShaderMaterial.new()
	cloth.shader = preload("res://shaders/stripes.gdshader")
	cloth.set_shader_parameter("color_a", color.lightened(0.1))
	box(stand, Vector3(0, 2.52, 0), Vector3(2.7, 0.03, 1.36), cloth, Vector3(0.24, 0, 0))
	box(stand, Vector3(0, 2.26, 0.66), Vector3(2.7, 0.2, 0.02), cloth)
	match kind:
		"bar":
			var tones := [Color(0.2, 0.36, 0.2), Color(0.5, 0.26, 0.1), Color(0.75, 0.66, 0.4), Color(0.3, 0.12, 0.12)]
			for i in 7:
				var x := -0.95 + float(i) * 0.12
				tube(stand, Vector3(x, 1.02, -0.18), 0.034, 0.032, 0.2, paint(tones[i % 4], 0.12))
				tube(stand, Vector3(x, 1.17, -0.18), 0.014, 0.012, 0.1, paint(tones[i % 4], 0.12))
			box(stand, Vector3(0.72, 1.08, -0.08), Vector3(0.52, 0.34, 0.36), paint(Color(0.72, 0.72, 0.74), 0.2, 0.9))
			for i in 3:
				tube(stand, Vector3(0.05 + float(i) * 0.14, 0.95, 0.12), 0.035, 0.045, 0.06, paint(Color(0.95, 0.94, 0.9), 0.15))
			for x: float in [-0.75, 0.0, 0.75]:
				tube(stand, Vector3(x, 0.72, -0.85), 0.17, 0.17, 0.06, paint(Color(0.5, 0.2, 0.16), 0.6))
				tube(stand, Vector3(x, 0.36, -0.85), 0.02, 0.02, 0.7, iron)
				tube(stand, Vector3(x, 0.04, -0.85), 0.17, 0.15, 0.03, iron)
		"churros":
			var dough := paint(Color(0.8, 0.5, 0.2), 0.75)
			box(stand, Vector3(-0.65, 1.06, -0.05), Vector3(0.75, 0.3, 0.5), paint(Color(0.75, 0.76, 0.78), 0.2, 0.9))
			tube(stand, Vector3(-0.65, 1.22, -0.05), 0.24, 0.24, 0.03, paint(Color(0.45, 0.28, 0.08), 0.1))
			for i in 9:
				box(stand, Vector3(0.05 + float(i % 3) * 0.09, 0.95 + float(i / 3) * 0.04, 0.02 * float(i % 2)), Vector3(0.035, 0.035, 0.3), dough, Vector3(0, float(i * 5 % 7) * 0.12 - 0.35, 0))
			for i in 4:
				var cup := Vector3(0.55 + float(i % 2) * 0.18, 0.96, -0.12 + float(i / 2) * 0.2)
				tube(stand, cup, 0.05, 0.06, 0.09, paint(Color(0.95, 0.94, 0.9), 0.15))
				tube(stand, cup + Vector3.UP * 0.041, 0.05, 0.05, 0.012, paint(Color(0.16, 0.07, 0.03), 0.2))
		"te":
			var silver := paint(Color(0.82, 0.82, 0.84), 0.16, 1.0)
			tube(stand, Vector3(-0.35, 0.94, -0.02), 0.34, 0.36, 0.03, silver)
			tube(stand, Vector3(-0.45, 1.06, -0.05), 0.1, 0.07, 0.2, silver)
			tube(stand, Vector3(-0.45, 1.21, -0.05), 0.07, 0.01, 0.12, silver)
			box(stand, Vector3(-0.3, 1.1, -0.05), Vector3(0.16, 0.025, 0.025), silver, Vector3(0, 0, 0.7))
			for i in 6:
				var glass := Vector3(-0.24 + float(i % 3) * 0.12, 0.99, 0.08 + float(i / 3) * 0.1)
				tube(stand, glass, 0.026, 0.034, 0.09, paint(Color(0.55, 0.42, 0.1), 0.05))
				tube(stand, glass + Vector3.UP * 0.05, 0.03, 0.03, 0.012, paint(Color(0.2, 0.45, 0.15), 0.8))
			for i in 14:
				tube(stand, Vector3(0.5 + float(i % 5) * 0.09, 1.02 + float(i % 3) * 0.03, -0.12 + float(i / 5) * 0.12), 0.05, 0.02, 0.2, paint(Color(0.16, 0.42, 0.14), 0.9), Vector3(0.2, 0, 0.15))
		"archivo":
			for i in 9:
				var height := 0.05 + float(i * 7 % 4) * 0.012
				box(stand, Vector3(-0.8 + float(i / 3) * 0.42, 0.95 + float(i % 3) * 0.07, -0.04), Vector3(0.3, height, 0.38), paint([Color(0.72, 0.6, 0.4), Color(0.55, 0.42, 0.3), Color(0.42, 0.5, 0.46)][i % 3], 0.95), Vector3(0, float(i % 5) * 0.09 - 0.18, 0))
			box(stand, Vector3(0.75, 1.02, 0.05), Vector3(0.22, 0.2, 0.16), paint(Color(0.2, 0.3, 0.26), 0.5))
			for i in 2:
				box(stand, Vector3(-1.5, 0.2 + float(i) * 0.36, -0.1), Vector3(0.5, 0.34, 0.4), paint(Color(0.64, 0.5, 0.34), 0.95), Vector3(0, 0.12 * float(i), 0))
		_:
			tube(stand, Vector3(-0.8, 1.02, 0), 0.1, 0.06, 0.2, paint(Color(0.28, 0.42, 0.5), 0.25))
			tube(stand, Vector3(-0.8, 1.22, 0), 0.16, 0.09, 0.18, paint(Color(0.94, 0.86, 0.68), 0.9))
			box(stand, Vector3(-0.15, 1.0, 0), Vector3(0.5, 0.16, 0.36), paint(Color(0.55, 0.22, 0.24), 0.98))
			box(stand, Vector3(-0.15, 1.13, 0), Vector3(0.46, 0.1, 0.34), paint(Color(0.85, 0.8, 0.7), 0.98))
			box(stand, Vector3(0.65, 1.1, 0), Vector3(0.4, 0.36, 0.05), wood(Color(0.4, 0.25, 0.15), 0.06))


## Boca del subterráneo: marquesina abierta en vez de un bloque macizo.
static func mouth(parent: Node3D, at: Vector3) -> void:
	var stand := Node3D.new()
	stand.position = at
	parent.add_child(stand)
	var stone := paint(Color(0.66, 0.62, 0.55), 0.85)
	var green := paint(Color(0.1, 0.25, 0.24), 0.4, 0.6)
	for x: float in [-1.55, 1.55]:
		box(stand, Vector3(x, 0.5, -0.4), Vector3(0.26, 1.0, 3.4), stone)
		box(stand, Vector3(x, 1.04, -0.4), Vector3(0.34, 0.08, 3.5), paint(Color(0.78, 0.74, 0.66), 0.6))
		for z: float in [-1.9, 1.1]:
			tube(stand, Vector3(x, 1.85, z), 0.05, 0.05, 1.7, green)
	box(stand, Vector3(0, 2.76, -0.4), Vector3(3.7, 0.12, 3.8), green)
	box(stand, Vector3(0, 2.56, 1.42), Vector3(3.3, 0.34, 0.06), paint(Color(0.78, 0.5, 0.18), 0.5))
	box(stand, Vector3(0, 0.03, -0.4), Vector3(2.8, 0.05, 3.2), paint(Color(0.05, 0.05, 0.05), 0.95))
