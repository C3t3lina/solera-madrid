extends RefCounted
## Chubascos, suelo mojado, agarre, techo y rótulos encendidos.


func run(tree: SceneTree) -> Array:
	var out: Array = []
	_cycle(out)
	_grip(tree, out)
	await _city(tree, out)
	Weather.clear()
	return out


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("clima_" + name, ok, detail))


func _cycle(out: Array) -> void:
	Weather.clear()
	_check(out, "empieza_despejado", Weather.rain == 0.0 and Weather.wet == 0.0)
	Weather.tick(60.0, 0.0)
	_check(out, "no_llueve_nada_mas_empezar", Weather.rain == 0.0)
	Weather.start_shower()
	for _i in 60:
		Weather.tick(1.0, 0.0)
	_check(out, "el_chubasco_moja", Weather.rain >= 0.35 and Weather.wet == 1.0, "%s %s" % [Weather.rain, Weather.wet])
	Weather.clear_up()
	for _i in 15:
		Weather.tick(1.0, 0.0)
	_check(out, "escampa_y_sigue_mojado", Weather.rain == 0.0 and Weather.wet > 0.7, str(Weather.wet))
	for _i in 95:
		Weather.tick(1.0, 0.0)
	_check(out, "se_seca", Weather.wet == 0.0, str(Weather.wet))
	Weather.tick(1.0, 1.0)
	_check(out, "la_tormenta_pedida_tambien_moja", Weather.rain == 1.0 and Weather.wet > 0.0)
	# Un día entero de juego: llueve en algún momento, pero no todo el rato.
	Weather.clear()
	var frozen: bool = GameClock.frozen
	GameClock.frozen = false
	var rainy := 0
	for _i in 2880:
		Weather.tick(1.0, 0.0)
		rainy += int(Weather.rain > 0.02)
	GameClock.frozen = frozen
	_check(out, "dos_dias_con_lluvia_y_con_sol", rainy > 60 and rainy < 1600, str(rainy))


func _grip(tree: SceneTree, out: Array) -> void:
	var car := (load("res://scenes/vehicles/car.tscn") as PackedScene).instantiate() as SoleraCar
	tree.root.add_child(car)
	var wheels := car.find_children("*", "VehicleWheel3D", true, false)
	Weather.force(0.0)
	car._set_grip(false)
	var dry: float = wheels[0].wheel_friction_slip
	Weather.force(1.0)
	car._set_grip(false)
	_check(out, "mojado_agarra_menos", wheels.all(func(wheel: VehicleWheel3D) -> bool: return is_equal_approx(wheel.wheel_friction_slip, dry * GameData.num("vehicle.wet_grip"))))
	car._set_grip(true)
	var loose := wheels.filter(func(wheel: VehicleWheel3D) -> bool: return wheel.wheel_friction_slip < dry * 0.5)
	_check(out, "freno_de_mano_solo_atras", loose.size() == 2 and loose.all(func(wheel: Node) -> bool: return wheel.is_in_group("rear_wheel")), str(loose.size()))
	car.free()


func _city(tree: SceneTree, out: Array) -> void:
	Weather.clear()
	Hilo.reset()
	Engine.set_meta("solera_capture", true)
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	for _i in 3:
		await tree.physics_frame
	var cycle := city.get_node("DayNight")
	var lamps := tree.get_nodes_in_group("neon_light")
	_check(out, "hay_rotulos", lamps.size() > 10, str(lamps.size()))
	cycle._apply(12.0)
	_check(out, "rotulos_apagados_de_dia", not lamps[0].visible)
	cycle._apply(23.0)
	_check(out, "rotulos_encendidos_de_noche", lamps[0].visible and lamps[0].light_energy > 1.0)
	Hilo.blackout_until = Hilo.now + 5.0
	cycle._apply(23.0)
	_check(out, "el_apagon_los_apaga", not lamps[0].visible)
	Hilo.reset()
	var events := tree.get_first_node_in_group("world_events")
	Weather.force(0.6)
	events._weather(0.01)
	_check(out, "el_chubasco_se_ve", events._rain.emitting and events.rain_left == 0.0)
	var view := Camera3D.new()
	city.add_child(view)
	view.global_position = CityLayout.marker_position(GameData.city, "piso") + Vector3.UP * 1.5
	events._look_up = 0.0
	events._check_roof(view, 0.1)
	var inside: bool = events._covered
	view.global_position = Vector3(-60, 2, 2)
	events._look_up = 0.0
	events._check_roof(view, 0.1)
	_check(out, "bajo_techo_no_llueve", inside and not events._covered)
	Weather.force(1.0)
	events.run("sol", {})
	Weather._held = false
	for _i in 15:
		Weather.tick(1.0, 0.0)
	_check(out, "pedir_sol_escampa", Weather.rain == 0.0)
	city.queue_free()
	await tree.process_frame
	Engine.remove_meta("solera_capture")
