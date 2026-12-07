class_name DayCycle
extends RefCounted
## Matemáticas del sol. Hora 6 y 18 en el horizonte, mediodía arriba, medianoche abajo.

static func elevation(hour: float) -> float:
	var h := fposmod(hour, 24.0)
	return sin((h - 6.0) / 12.0 * PI)


static func night_amount(hour: float) -> float:
	return clampf((0.16 - elevation(hour)) / 0.30, 0.0, 1.0)


static func sun_rotation(hour: float) -> Vector3:
	var elev := asin(clampf(elevation(hour), -1.0, 1.0))
	var azimuth := fposmod(hour, 24.0) / 24.0 * TAU
	# No llega a 90°: así las fachadas reciben sol y no solo la cubierta.
	return Vector3(-elev * 0.72, azimuth, 0.0)


static func sun_color(hour: float) -> Color:
	var e := elevation(hour)
	var low := clampf(1.0 - absf(e) * 1.4, 0.0, 1.0)
	var noon := Color(1.0, 0.96, 0.9)
	var golden := Color(1.0, 0.62, 0.32)
	var night := Color(0.55, 0.65, 0.85)
	if e <= 0.0:
		return night
	return noon.lerp(golden, low * 0.85)


static func sun_energy(hour: float) -> float:
	return maxf(elevation(hour), 0.0) * 2.05


static func window_emission(hour: float, lit: bool) -> float:
	if not lit:
		return 0.0
	return night_amount(hour) * 1.85


static func exposure(hour: float) -> float:
	var night := night_amount(hour)
	var elev := elevation(hour)
	var dusk := clampf(1.0 - absf(elev) * 1.5, 0.0, 1.0) * (1.0 - night)
	return lerpf(1.1, 0.64, night) + dusk * 0.08


static func grade(hour: float) -> Dictionary:
	var night := night_amount(hour)
	var elev := elevation(hour)
	var dusk := clampf(1.0 - absf(elev) * 1.4, 0.0, 1.0) * (1.0 - night)
	var saturation := lerpf(1.05, 1.22, dusk) * lerpf(1.0, 0.7, night)
	return {
		"brightness": lerpf(1.1, 0.78, night),
		"contrast": lerpf(1.06, 0.95, night),
		"saturation": saturation,
	}
