class_name DriveFeel
extends RefCounted
## Volante, derrape y cámara. Números puros, sin físicas.

static func steer_radians(input: float, kmh: float, handbrake: bool, max_steer: float) -> float:
	var speed_scale := clampf(1.0 - kmh / 160.0, 0.34, 1.0)
	var slide := 1.38 if handbrake else 1.0
	return clampf(input, -1.0, 1.0) * max_steer * speed_scale * slide


## En moto el giro lo limita lo que puedes tumbar: `hold` es la aceleración lateral que aguantan las ruedas.
static func bike_steer(input: float, speed: float, base: float, max_steer: float, hold: float) -> float:
	return clampf(input, -1.0, 1.0) * minf(max_steer, atan(base * hold / maxf(speed * speed, 1.0)))


## Cuánto se tumba la moto para compensar el giro.
static func bike_lean(speed: float, yaw_rate: float) -> float:
	return clampf(atan(speed * yaw_rate / 9.8), -0.82, 0.82)


static func brake_lights(brake_input: float, handbrake: bool) -> bool:
	return handbrake or brake_input > 0.12


static func camera_pull(base: float, kmh: float) -> float:
	return base + clampf(kmh / 104.0, 0.0, 1.0) * 3.4


static func rear_slip(handbrake: bool, grip: float) -> float:
	return grip * 0.32 if handbrake else grip
