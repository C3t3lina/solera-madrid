extends Node
## El tiempo que hace: chubascos que llegan solos y suelo que se moja y se seca despacio.
## La tormenta que pides a HILO la lleva WorldEvents; aquí se suma para mojar la calle.
## Todo se ajusta en "weather" de data/world.json.

## Lo que llueve ahora, de 0 a 1, contando la tormenta.
var rain := 0.0
## Lo mojado que está el suelo, de 0 a 1.
var wet := 0.0
var _shower := 0.0
var _goal := 0.0
var _hours_left := 0.0
var _held := false


func _ready() -> void:
	clear()


## Despejado, con tiempo por delante hasta el siguiente chubasco.
func clear() -> void:
	rain = 0.0
	wet = 0.0
	_shower = 0.0
	_held = false
	_share()
	clear_up()


## Deja de llover, pero el suelo sigue mojado un rato.
func clear_up() -> void:
	_goal = 0.0
	_hours_left = _between("dry_hours")


func start_shower() -> void:
	_goal = _between("strength")
	_hours_left = _between("rain_hours")


## Fija el tiempo sin transición. Para capturas y pruebas.
func force(amount: float) -> void:
	_held = true
	rain = amount
	wet = amount
	_shower = amount
	_share()


## Avanza el tiempo. `storm` es la fuerza de la tormenta pedida, de 0 a 1.
func tick(delta: float, storm: float) -> void:
	if _held:
		return
	if not GameClock.frozen:
		_hours_left -= delta * GameClock.minutes_per_real_second / 60.0
	if _hours_left <= 0.0:
		if _goal > 0.0:
			clear_up()
		else:
			start_shower()
	_shower = move_toward(_shower, _goal, delta / _rule("fade_seconds", 12.0))
	rain = maxf(_shower, storm)
	if rain > 0.02:
		wet = move_toward(wet, 1.0, delta * rain / _rule("soak_seconds", 18.0))
	else:
		wet = move_toward(wet, 0.0, delta / _rule("dry_seconds", 90.0))
	_share()


## Agarre de las ruedas: 1 en seco y menos con el suelo mojado.
func grip() -> float:
	return lerpf(1.0, GameData.num("vehicle.wet_grip", 0.7), wet)


## Los sombreadores del suelo leen estos dos valores.
func _share() -> void:
	RenderingServer.global_shader_parameter_set("wetness", wet)
	RenderingServer.global_shader_parameter_set("rainfall", rain)


func _rule(key: String, fallback: float) -> float:
	var value: Variant = GameData.dig(GameData.world, "weather." + key)
	return fallback if value == null else maxf(float(value), 0.01)


func _between(key: String) -> float:
	var span: Variant = GameData.dig(GameData.world, "weather." + key)
	return randf_range(float(span[0]), float(span[1])) if span is Array and span.size() == 2 else 1.0
