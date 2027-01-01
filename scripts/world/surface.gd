class_name Surface
extends RefCounted
## Materiales con desgaste (shaders/surface.gdshader) y azulejo (shaders/zellige.gdshader).

## Foto, repeticiones por metro, relieve, peso de la foto, tono, chorretones, pie, desconchón, canto, veta, lo de debajo.
const KINDS := {
	"cal": ["stucco", 0.5, 0.9, 0.7, 0.34, 0.5, 0.6, 0.2, 0.75, 0.0, Color(0.56, 0.48, 0.39)],
	"yeso": ["stucco", 0.5, 0.6, 0.5, 0.2, 0.22, 0.35, 0.05, 0.5, 0.0, Color(0.6, 0.53, 0.44)],
	"sillar": ["stone", 0.45, 1.3, 1.0, 0.24, 0.5, 0.4, 0.06, 0.7, 0.0, Color(0.5, 0.45, 0.38)],
	"revoco": ["stucco", 0.5, 1.0, 0.9, 0.28, 0.5, 0.5, 0.12, 0.7, 0.0, Color(0.55, 0.47, 0.38)],
	"ladrillo": ["brick", 0.55, 1.5, 1.0, 0.24, 0.45, 0.4, 0.05, 0.6, 0.0, Color(0.45, 0.36, 0.29)],
	"tapial": ["stucco", 0.35, 1.6, 1.0, 0.4, 0.55, 0.5, 0.36, 0.9, 0.0, Color(0.55, 0.36, 0.25)],
	"piedra": ["stone", 0.6, 1.3, 0.9, 0.25, 0.35, 0.3, 0.1, 0.7, 0.0, Color(0.5, 0.47, 0.42)],
	"suelo": ["sidewalk", 0.55, 1.0, 0.8, 0.3, 0.0, 0.0, 0.14, 0.8, 0.0, Color(0.42, 0.4, 0.36)],
	"madera": ["bark", 1.3, 0.55, 0.55, 0.22, 0.25, 0.35, 0.06, 0.6, 1.0, Color(0.46, 0.35, 0.24)],
	"puerta": ["bark", 1.5, 0.5, 0.4, 0.2, 0.3, 0.5, 0.3, 0.9, 1.0, Color(0.38, 0.27, 0.17)],
	"metal": ["metal", 1.6, 0.6, 0.45, 0.2, 0.2, 0.0, 0.16, 0.8, 0.0, Color(0.34, 0.2, 0.12)],
	"barro": ["stucco", 1.1, 0.7, 0.55, 0.3, 0.3, 0.5, 0.1, 0.8, 0.0, Color(0.74, 0.66, 0.56)],
	"tela": ["stucco", 3.5, 0.4, 0.3, 0.16, 0.0, 0.0, 0.0, 0.0, 0.0, Color.WHITE],
}

static var _cache: Dictionary = {}


static func make(kind: String, tint: Color, rough: float = 0.9, metal: float = 0.0) -> ShaderMaterial:
	var key := "%s %s %s %s" % [kind, tint.to_html(), rough, metal]
	if _cache.has(key):
		return _cache[key]
	var spec: Array = KINDS[kind]
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/surface.gdshader")
	var folder := "res://assets/textures/%s/" % spec[0]
	mat.set_shader_parameter("grain_color", load(folder + "color.jpg"))
	mat.set_shader_parameter("grain_normal", load(folder + "normal.jpg"))
	mat.set_shader_parameter("grain_rough", load(folder + "roughness.jpg"))
	mat.set_shader_parameter("noise", load("res://assets/textures/sky/ruido.png"))
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("rough", rough)
	mat.set_shader_parameter("metal", metal)
	var names := ["scale", "relief", "photo", "mottle", "streaks", "splash", "peel", "edge_wear", "fibre", "under"]
	for i in names.size():
		mat.set_shader_parameter(names[i], spec[i + 1])
	_cache[key] = mat
	return mat


## Tres tonos: fondo, corona de la estrella y centro. `rough` bajo es esmalte; alto, barro cocido.
static func tiles(tones: Array, scale: float = 1.1, rough: float = 0.16, woven: bool = false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/zellige.gdshader")
	mat.set_shader_parameter("noise", load("res://assets/textures/sky/ruido.png"))
	for i in 3:
		mat.set_shader_parameter(["tone_a", "tone_b", "tone_c"][i], tones[i])
	mat.set_shader_parameter("scale", scale)
	mat.set_shader_parameter("rough", rough)
	mat.set_shader_parameter("woven", 1.0 if woven else 0.0)
	return mat


## El equivalente desgastado de Mason.skin: misma foto y mismo tinte, que multiplica al color medio de la foto.
static func skin(kind: String, base: StandardMaterial3D, tint: Color, scale: float) -> ShaderMaterial:
	var mean := _mean(base.albedo_texture)
	var factor := tint.srgb_to_linear()
	var tone := Color(minf(mean.r * factor.r, 0.88), minf(mean.g * factor.g, 0.88), minf(mean.b * factor.b, 0.88)).linear_to_srgb()
	var key := "%s %s %s" % [kind, tone.to_html(), scale]
	if not _cache.has(key):
		var mat := make(kind, tone).duplicate() as ShaderMaterial
		mat.set_shader_parameter("scale", scale)
		_cache[key] = mat
	return _cache[key]


static func _mean(texture: Texture2D) -> Color:
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.resize(32, 32, Image.INTERPOLATE_TRILINEAR)
	var sum := Color(0, 0, 0)
	for x in 32:
		for y in 32:
			sum += image.get_pixel(x, y).srgb_to_linear()
	return sum / 1024.0
