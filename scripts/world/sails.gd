class_name Sails
extends Node3D
## Aspas de molino: giran despacio y más deprisa con la lluvia, que trae viento.

var _speed := 0.0


func _process(delta: float) -> void:
	_speed = lerpf(_speed, 0.42 + Weather.rain * 0.9, delta * 0.5)
	rotate_object_local(Vector3.BACK, _speed * delta)
