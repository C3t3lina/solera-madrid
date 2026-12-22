extends CanvasLayer
## Velo de cine sobre la escena 3D y debajo del HUD. Solo lee si HILO está abierto.

const SHADER := preload("res://shaders/post_process.gdshader")

var hilo_active: float = 0.0
var _material := ShaderMaterial.new()


func _ready() -> void:
	layer = 5 # El HUD va en la capa 10: el texto no recibe grano ni aberración.
	_material.shader = SHADER
	for key: String in ["grain", "vignette", "vignette_start", "scanlines", "aberration_px"]:
		_material.set_shader_parameter(key, VisualStyle.num("post." + key))
	var veil := ColorRect.new()
	veil.name = "Velo"
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.material = _material
	add_child(veil)


func _process(delta: float) -> void:
	step(delta, Hilo.open)


## Transición suave de 0 a 1. Separada de _process para poder probarla.
func step(delta: float, open: bool) -> void:
	var seconds := maxf(VisualStyle.num("post.hilo_fade_seconds", 0.25), 0.01)
	hilo_active = move_toward(hilo_active, 1.0 if open else 0.0, delta / seconds)
	_material.set_shader_parameter("hilo_active", hilo_active)
