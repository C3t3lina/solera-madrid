class_name SkinMaterials
extends RefCounted
## Pasa las superficies de piel y ojos de un modelo al shader propio.
## Un material por original: cien peatones iguales comparten el mismo.

const SHADER := preload("res://scripts/npc/skin_realistic.gdshader")

static var _cache: Dictionary = {}


static func kind_of(material_name: String) -> String:
	var title := material_name.to_lower()
	var rules: Dictionary = AnimationBaker.config().get("skin", {})
	for word: String in rules.get("exclude", []):
		if title.contains(word):
			return ""
	for kind: String in ["eye", "skin"]:
		for word: String in rules.get(kind, []):
			if title.contains(word):
				return kind
	return ""


static func converted(base: BaseMaterial3D, auto: bool = false) -> ShaderMaterial:
	var kind := kind_of(base.resource_name)
	if auto and kind == "" and base.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		kind = "auto"
	if kind == "":
		return null
	if _cache.has(base):
		return _cache[base]
	var rules: Dictionary = AnimationBaker.config().get("skin", {})
	var out := ShaderMaterial.new()
	out.shader = SHADER
	out.set_shader_parameter("albedo_color", base.albedo_color)
	if base.albedo_texture != null:
		out.set_shader_parameter("albedo_tex", _face(base))
	if base.resource_name.ends_with("_head"):
		# En Rocketbox los dos ojos comparten un trozo fijo de la textura de la cabeza.
		out.set_shader_parameter("eye_spot", Vector3(0.2635, 0.932, 0.058))
	if base.resource_name == "m006_head":
		_curls(out)
	if base.normal_enabled and base.normal_texture != null:
		out.set_shader_parameter("normal_tex", base.normal_texture)
		# Varios modelos traen el relieve a cero por la conversión: se quedaban lisos.
		out.set_shader_parameter("normal_strength", base.normal_scale if base.normal_scale > 0.01 else 1.0)
	if base.roughness_texture != null:
		out.set_shader_parameter("roughness_tex", base.roughness_texture)
		out.set_shader_parameter("roughness", base.roughness)
		var channel := Vector4.ZERO
		if base.roughness_texture_channel < 4:
			channel[base.roughness_texture_channel] = 1.0
		else:
			channel = Vector4(0.333, 0.333, 0.333, 0.0)
		out.set_shader_parameter("roughness_channel", channel)
	else:
		out.set_shader_parameter("roughness", float(rules.get("roughness", 0.58)))
	out.set_shader_parameter("sss_strength", float(rules.get("sss_strength", 0.6)))
	out.set_shader_parameter("translucency", float(rules.get("translucency", 0.25)))
	out.set_shader_parameter("eye_mode", 1.0 if kind == "eye" else 0.0)
	out.set_shader_parameter("auto_mask", 1.0 if kind == "auto" else 0.0)
	_cache[base] = out
	return out


## La cara a doble resolución, si la hay. En el móvil se queda la normal.
static func _face(base: BaseMaterial3D) -> Texture2D:
	var path := "res://assets/models/characters/faces/%s.webp" % base.resource_name
	if not OS.has_feature("mobile") and ResourceLoader.exists(path):
		return load(path)
	return base.albedo_texture


## Pelo rizado con volumen: varias capas de rizo que crecen desde el cuero cabelludo, en vez de láminas.
static func _curls(head: ShaderMaterial) -> void:
	const LAYERS := 12
	var last: ShaderMaterial = head
	for i in LAYERS:
		var layer := ShaderMaterial.new()
		layer.shader = preload("res://scripts/npc/hair_curls.gdshader")
		layer.set_shader_parameter("albedo_tex", head.get_shader_parameter("albedo_tex"))
		layer.set_shader_parameter("height", float(i + 1) / LAYERS)
		last.next_pass = layer
		last = layer


## Mechones y pestañas: brillo alargado a lo largo del pelo y puntas que dejan pasar la luz.
static func _hair(base: BaseMaterial3D) -> ShaderMaterial:
	if not base.resource_name.contains("opacity") or base.albedo_texture == null:
		return null
	if base.resource_name == "m006_opacity":
		# Sus láminas dejaban costuras rectas: lo sustituyen las capas de rizo.
		var none := ShaderMaterial.new()
		none.shader = preload("res://scripts/npc/hidden.gdshader")
		return none
	if not _cache.has(base):
		var out := ShaderMaterial.new()
		out.shader = preload("res://scripts/npc/hair_realistic.gdshader")
		out.set_shader_parameter("albedo_tex", base.albedo_texture)
		_cache[base] = out
	return _cache[base]


## Lista de {mesh, surface, material} que el personaje enciende cerca y apaga lejos.
static func collect(model: Node, auto: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var base := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			var skin := converted(base, auto) if base != null else null
			if base != null and auto and base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				# Pelo y pestañas: recorte en vez de mezcla, mucho más barato en móvil.
				base.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				base.alpha_scissor_threshold = 0.35
				base.cull_mode = BaseMaterial3D.CULL_DISABLED
				var hair := _hair(base)
				if hair != null:
					out.append({"mesh": mesh, "surface": surface, "material": hair})
					continue
			if skin != null:
				out.append({"mesh": mesh, "surface": surface, "material": skin})
	return out
