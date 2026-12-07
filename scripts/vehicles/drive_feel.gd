class_name DriveFeel
extends RefCounted
## Volante, derrape y cámara. Números puros, sin físicas.

static func steer_radians(input: float, kmh: float, handbrake: bool, max_steer: float) -> float:
	var speed_scale := clampf(1.0 - kmh / 160.0, 0.34, 1.0)
	var slide := 1.38 if handbrake else 1.0
	return clampf(input, -1.0, 1.0) * max_steer * speed_scale * slide


static func brake_lights(brake_input: float, handbrake: bool) -> bool:
	return handbrake or brake_input > 0.12


static func camera_pull(base: float, kmh: float) -> float:
	return base + clampf(kmh / 104.0, 0.0, 1.0) * 3.4


static func rear_slip(handbrake: bool, grip: float) -> float:
	return grip * 0.32 if handbrake else grip
