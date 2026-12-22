class_name VisualStyle
extends RefCounted
## Acceso a data/visual_style.json: paleta, luz, posprocesado y cajas de interfaz.
## Solo presentación. Las reglas del juego siguen en difficulty.json.

static var _mono: SystemFont


static func num(path: String, fallback: float = 0.0) -> float:
	var value: Variant = GameData.dig(GameData.visual, path)
	return fallback if value == null else float(value)


static func text(path: String, fallback: String = "") -> String:
	var value: Variant = GameData.dig(GameData.visual, path)
	return fallback if value == null else str(value)


static func color(key: String, alpha: float = 1.0) -> Color:
	var base := Color.from_string(text("palette." + key), Color.WHITE)
	base.a = alpha
	return base


## Letra monoespaciada del sistema: Menlo en macOS e iOS, equivalentes en el resto.
static func mono() -> Font:
	if _mono == null:
		_mono = SystemFont.new()
		_mono.font_names = PackedStringArray(["Menlo", "SF Mono", "Droid Sans Mono", "Consolas", "DejaVu Sans Mono", "monospace"])
	return _mono


## Panel translúcido con borde de 1 px. corner_detail = 1 convierte el radio en chaflán.
static func panel(border: Color, chamfer: int = 8, alpha: float = -1.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color("panel", num("hud.panel_alpha", 0.72) if alpha < 0.0 else alpha)
	box.border_color = border
	box.set_border_width_all(1)
	box.corner_radius_top_left = chamfer
	box.corner_radius_bottom_right = chamfer
	box.corner_detail = 1
	return box


## Barra compacta: fondo oscuro y relleno plano, sin márgenes que la engorden.
static func bar(fill: Color) -> ProgressBar:
	var node := ProgressBar.new()
	node.show_percentage = false
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := StyleBoxFlat.new()
	back.bg_color = color("panel", 0.8)
	var front := StyleBoxFlat.new()
	front.bg_color = fill
	node.add_theme_stylebox_override("background", back)
	node.add_theme_stylebox_override("fill", front)
	return node


static func style_label(label: Label, size: int, tint: Color) -> void:
	label.add_theme_font_override("font", mono())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_outline_color", color("panel", 0.85))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
