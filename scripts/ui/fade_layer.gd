class_name FadeLayer
extends CanvasLayer
## Fundido a negro reutilizable. Tapa también el HUD y no bloquea los clics.

var _veil := ColorRect.new()


func _init() -> void:
	layer = 30
	_veil.color = Color(0, 0, 0, 0)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)


func darkness() -> float:
	return _veil.color.a


## Añade el fundido a un Tween que ya lleva la escena.
func queue(tween: Tween, to: float, seconds: float) -> void:
	tween.tween_property(_veil, "color:a", to, seconds).set_trans(Tween.TRANS_SINE)


func clear() -> void:
	_veil.color.a = 0.0
