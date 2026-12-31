class_name MaterialLibrary
extends RefCounted
## Materiales PBR compartidos. Si falta una textura CC0, queda un color de reserva.

static var _made := {}  ## Texturas ya preparadas.

var asphalt: ShaderMaterial
var brick: StandardMaterial3D
var stucco: StandardMaterial3D
var stone: StandardMaterial3D
var sidewalk: ShaderMaterial
var kerb: ShaderMaterial
var plaza: ShaderMaterial
var grass: StandardMaterial3D
var lawn: ShaderMaterial
var field: ShaderMaterial
var tuft: ShaderMaterial
var tuft_dry: ShaderMaterial
var bark: StandardMaterial3D
var metal: StandardMaterial3D
var iron: StandardMaterial3D
var painted: StandardMaterial3D
var dirt: StandardMaterial3D
var glass: StandardMaterial3D
var leaf: StandardMaterial3D
var lamp: StandardMaterial3D
var marker: StandardMaterial3D
var lane: StandardMaterial3D
var water: StandardMaterial3D

func setup() -> void:
	asphalt = _ground("res://assets/textures/asphalt", Color(0.22, 0.22, 0.23))
	brick = _pbr("res://assets/textures/brick", Color(0.72, 0.4, 0.3), 0.86)
	stucco = _pbr("res://assets/textures/stucco", Color(0.83, 0.68, 0.48), 0.9)
	stone = _pbr("res://assets/textures/stone", Color(0.62, 0.6, 0.56), 0.9)
	sidewalk = paving(Color.WHITE)
	kerb = _ground("", Color.WHITE)
	kerb.set_shader_parameter("skin", _tex("res://assets/textures/pavement/kerb.jpg"))
	kerb.set_shader_parameter("repeat", 1.0)
	kerb.set_shader_parameter("polish", 0.82)
	kerb.set_shader_parameter("puddles", 0.0)
	plaza = _ground("res://assets/textures/plaza", Color(0.53, 0.49, 0.43))
	plaza.set_shader_parameter("puddles", 0.8)
	grass = _pbr("res://assets/textures/grass", Color(0.28, 0.42, 0.22), 0.95)
	lawn = _turf(0.12)
	field = _turf(0.72)
	tuft = _tuft(Color(0.2, 0.3, 0.1), Color(0.42, 0.56, 0.22))
	tuft_dry = _tuft(Color(0.36, 0.33, 0.18), Color(0.72, 0.64, 0.38))
	bark = _pbr("res://assets/textures/bark", Color(0.35, 0.24, 0.16), 0.9)
	metal = _pbr("res://assets/textures/metal", Color(0.55, 0.56, 0.58), 0.35)
	metal.metallic = 0.9
	iron = metal.duplicate() as StandardMaterial3D
	iron.albedo_color = Color(0.18, 0.17, 0.16)
	iron.metallic = 0.82
	iron.roughness = 0.48
	painted = _pbr("res://assets/textures/painted", Color(0.9, 0.84, 0.74), 0.78)
	glass = _glass()
	leaf = _flat(Color(0.18, 0.38, 0.16), 0.82)
	# Las copas se deshacen cuando la cámara se les pega: antes tapaban toda la pantalla.
	leaf.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	leaf.distance_fade_min_distance = 2.5
	leaf.distance_fade_max_distance = 6.0
	lamp = _flat(Color(1.0, 0.86, 0.62), 0.4)
	lamp.emission_enabled = true
	lamp.emission = VisualStyle.color("lamp")
	lamp.emission_energy_multiplier = 3.2
	marker = _flat(Color(0.12, 0.75, 0.72, 0.45), 0.2)
	marker.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	marker.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lane = _flat(Color(0.92, 0.92, 0.88), 0.55)
	water = _flat(Color(0.25, 0.48, 0.55, 0.72), 0.06)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.metallic = 0.15
	water.clearcoat_enabled = true
	water.clearcoat = 0.8
	dirt = _flat(Color(0.07, 0.06, 0.05, 0.55), 0.95)
	dirt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dirt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func car_paint(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.78
	mat.roughness = 0.22
	mat.clearcoat_enabled = true
	mat.clearcoat = 1.0
	mat.clearcoat_roughness = 0.1
	mat.rim_enabled = true
	mat.rim = 0.18
	mat.rim_tint = 0.4
	var rough := _tex("res://assets/textures/painted/roughness.jpg")
	if rough != null:
		mat.roughness_texture = rough
		mat.roughness = 0.55
	return mat


## Hierba del suelo: 0 recién regada, 1 seca del todo.
func _turf(thirst: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/turf.gdshader")
	mat.set_shader_parameter("blades", _tex("res://assets/textures/turf/color.jpg"))
	mat.set_shader_parameter("relief", _tex("res://assets/textures/turf/normal.jpg"))
	mat.set_shader_parameter("stains", _tex("res://assets/textures/pavement/orm.jpg"))
	mat.set_shader_parameter("dry", Color(0.86, 0.76, 0.5))
	mat.set_shader_parameter("thirst", thirst)
	return mat


func _tuft(low: Color, high: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/tuft.gdshader")
	mat.set_shader_parameter("root_tone", low)
	mat.set_shader_parameter("tip_tone", high)
	return mat


## Suelo que se moja con la lluvia. Sin textura queda el color de reserva.
func _ground(folder: String, fallback: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ground.gdshader")
	var skin := _tex("%s/color.jpg" % folder)
	mat.set_shader_parameter("skin", skin)
	mat.set_shader_parameter("tint", fallback if skin == null and folder != "" else Color.WHITE)
	mat.set_shader_parameter("relief", _tex("%s/normal.jpg" % folder))
	mat.set_shader_parameter("rough", _tex("%s/roughness.jpg" % folder))
	return mat


## Losas de acera, con el tono que se pida.
static func paving(color: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pavement.gdshader")
	mat.set_shader_parameter("slabs", _tex("res://assets/textures/pavement/color.jpg"))
	mat.set_shader_parameter("relief", _tex("res://assets/textures/pavement/normal.jpg"))
	mat.set_shader_parameter("orm", _tex("res://assets/textures/pavement/orm.jpg"))
	mat.set_shader_parameter("tint", color)
	return mat


func tint(base: StandardMaterial3D, color: Color) -> StandardMaterial3D:
	var mat := base.duplicate() as StandardMaterial3D
	mat.albedo_color = color
	return mat


func _pbr(folder: String, tint: Color, roughness_value: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = roughness_value
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_scale = Vector3(2.4, 2.4, 2.4)
	mat.uv1_triplanar = false
	var color := _tex("%s/color.jpg" % folder)
	if color != null:
		mat.albedo_texture = color
		mat.albedo_color = Color.WHITE
	var normal := _tex("%s/normal.jpg" % folder)
	if normal != null:
		mat.normal_enabled = true
		mat.normal_texture = normal
		mat.normal_scale = 1.05
	var rough := _tex("%s/roughness.jpg" % folder)
	if rough != null:
		mat.roughness_texture = rough
		mat.roughness = 1.0
	return mat


func _glass() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.58, 0.72, 0.78, 0.34)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.05
	mat.metallic = 0.04
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _flat(color: Color, roughness_value: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness_value
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


## Con mipmaps siempre: sin ellos el suelo lejano se ve como grano de arena.
static func _tex(path: String) -> Texture2D:
	if _made.has(path):
		return _made[path]
	if not ResourceLoader.exists(path):
		return null
	var found := load(path) as Texture2D
	if found != null and DisplayServer.get_name() != "headless":
		var image := found.get_image()
		if image != null and not image.has_mipmaps() and not image.is_compressed():
			image.generate_mipmaps(path.ends_with("normal.jpg"))
			found = ImageTexture.create_from_image(image)
	_made[path] = found
	return found
