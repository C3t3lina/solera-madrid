class_name NeonKit
extends RefCounted
## Rótulos luminosos de las tiendas: marco de tubo, banderola vertical, cruz de farmacia y su luz.
## Un material por color para toda la ciudad. DayNight los enciende y apaga con light().

const TUBE := 0.045

static var _glow: Dictionary = {}  ## Color en texto -> material.
static var _level := -1.0


static func material(color: String) -> StandardMaterial3D:
	if not _glow.has(color):
		var tint := Color.from_string(color, Color.WHITE)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint.darkened(0.35)
		mat.roughness = 0.3
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = 0.0
		_glow[color] = mat
	return _glow[color]


## Las letras del rótulo cambian de color al encenderse.
static func tint(label: Label3D, color: Color) -> void:
	label.set_meta("day", label.modulate)
	label.set_meta("night", color.lightened(0.7))
	label.add_to_group("neon_text")


## Tubo alrededor del rótulo.
static func frame(pose: Transform3D, size: Vector2, color: String) -> Node3D:
	return _part(pose, _outline(size), material(color), 90.0)


static func lamp(at: Vector3, color: Color) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.omni_range = 8.5
	light.light_energy = 0.0
	light.visible = false
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 55.0
	light.distance_fade_length = 20.0
	light.add_to_group("neon_light")
	return light


## Banderola de canto, legible desde los dos sentidos de la calle.
static func blade(pose: Transform3D, word: String, color: String, iron: Material) -> Node3D:
	var letters := word.substr(0, 14)
	var step := minf(0.34, 2.9 / maxf(letters.length(), 1.0))
	var tall := step * letters.length() + 0.24
	var root := Node3D.new()
	root.transform = pose
	root.set_meta("banderola", true)
	root.add_child(_part(Transform3D.IDENTITY, [[Vector3(0, tall * 0.5, 0), Vector3(0.12, tall, 0.5)], [Vector3(0, 0.3, -0.65), Vector3(0.05, 0.05, 0.86)], [Vector3(0, tall - 0.3, -0.65), Vector3(0.05, 0.05, 0.86)]], iron, 110.0))
	for way: float in [-1.0, 1.0]:
		var turn := Transform3D(Basis(Vector3.UP, way * PI * 0.5), Vector3(way * 0.075, tall * 0.5, 0))
		root.add_child(_part(turn, _outline(Vector2(0.5, tall)), material(color), 110.0))
		var label := Label3D.new()
		label.text = "\n".join(letters.split(""))
		label.font_size = 64
		label.outline_size = 0
		label.line_spacing = -26.0
		label.pixel_size = step / 64.0
		label.modulate = Color(0.9, 0.87, 0.8)
		label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
		label.double_sided = false
		label.visibility_range_end = 80.0
		label.transform = turn
		tint(label, Color.from_string(color, Color.WHITE))
		root.add_child(label)
	return root


## Cruz verde: así se reconoce una farmacia en cualquier calle española.
static func cross(pose: Transform3D, color: String, iron: Material) -> Node3D:
	var root := Node3D.new()
	root.transform = pose
	root.set_meta("banderola", true)
	root.add_child(_part(Transform3D.IDENTITY, [[Vector3(0, 0.55, 0), Vector3(0.1, 1.1, 0.36)], [Vector3(0, 0.55, 0), Vector3(0.1, 0.36, 1.1)], [Vector3(0, 0.55, -0.75), Vector3(0.05, 0.05, 0.6)]], iron, 120.0))
	var tubes: Array = []
	for way: float in [-1.0, 1.0]:
		for wide: float in [1.0, 0.55]:
			tubes.append([Vector3(way * 0.06, 0.55, 0), Vector3(0.03, wide, 0.09 * wide)])
			tubes.append([Vector3(way * 0.06, 0.55, 0), Vector3(0.03, 0.09 * wide, wide)])
	root.add_child(_part(Transform3D.IDENTITY, tubes, material(color), 120.0))
	return root


## De 0 apagado a 1 de noche. Solo trabaja cuando el nivel cambia de verdad.
static func light(tree: SceneTree, level: float) -> void:
	for mat: StandardMaterial3D in _glow.values():
		mat.emission_energy_multiplier = VisualStyle.num("light.neon", 3.4) * level
	level = snappedf(level, 0.05)
	# Las etiquetas rehacen su malla al cambiar de color: nada de hacerlo en cada fotograma.
	var signs := tree.get_nodes_in_group("neon_text")
	if is_equal_approx(level, _level) and (signs.is_empty() or signs[0].has_meta("lit")):
		return
	_level = level
	for sign: Label3D in signs:
		sign.set_meta("lit", true)
		sign.modulate = (sign.get_meta("day") as Color).lerp(sign.get_meta("night"), level)
	for lamp_node: OmniLight3D in tree.get_nodes_in_group("neon_light"):
		lamp_node.light_energy = VisualStyle.num("light.neon_lamp", 2.6) * level
		lamp_node.visible = level > 0.04


static func _outline(size: Vector2) -> Array:
	var x := size.x * 0.5
	var y := size.y * 0.5
	return [
		[Vector3(0, y, 0), Vector3(size.x + TUBE, TUBE, TUBE)], [Vector3(0, -y, 0), Vector3(size.x + TUBE, TUBE, TUBE)],
		[Vector3(x, 0, 0), Vector3(TUBE, size.y, TUBE)], [Vector3(-x, 0, 0), Vector3(TUBE, size.y, TUBE)],
	]


## Varias cajas en una sola malla: [centro, tamaño].
static func _part(pose: Transform3D, boxes: Array, mat: Material, reach: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for item: Array in boxes:
		var box := BoxMesh.new()
		box.size = item[1]
		st.append_from(box, 0, Transform3D(Basis.IDENTITY, item[0]))
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = mat
	node.transform = pose
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = reach
	return node
