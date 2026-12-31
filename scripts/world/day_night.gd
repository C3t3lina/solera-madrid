extends Node
## Mueve el sol, oscurece el cielo y enciende farolas y faros.

func _process(_delta: float) -> void:
	_apply(GameClock.hour)


func _apply(hour: float) -> void:
	var sun := get_tree().get_first_node_in_group("sun") as DirectionalLight3D
	if sun:
		sun.rotation = DayCycle.sun_rotation(hour)
		sun.light_color = DayCycle.sun_color(hour)
		sun.light_energy = DayCycle.sun_energy(hour)
		# Tras las nubes no hay disco solar que se refleje en los charcos.
		sun.light_specular = lerpf(1.0, 0.1, Weather.rain)
	var moon := get_tree().get_first_node_in_group("moon") as DirectionalLight3D
	var night := DayCycle.night_amount(hour)
	if moon:
		moon.rotation = DayCycle.sun_rotation(hour + 12.0)
		moon.light_energy = night * VisualStyle.num("light.moon", 0.22)
	var fill := get_tree().get_first_node_in_group("fill") as DirectionalLight3D
	if fill and sun:
		fill.rotation = Vector3(-0.95, sun.rotation.y + PI * 0.5, 0.0)
		var gi := false
		var env_now := get_tree().get_first_node_in_group("world_environment") as WorldEnvironment
		if env_now and env_now.environment:
			gi = env_now.environment.sdfgi_enabled
		var day_fill := VisualStyle.num("light.fill_day_gi", 0.38) if gi else VisualStyle.num("light.fill_day", 0.95)
		fill.light_energy = lerpf(day_fill, VisualStyle.num("light.fill_night", 0.08), night)
		fill.light_color = Color(0.72, 0.8, 0.92).lerp(Color(0.45, 0.52, 0.7), night)
	var env_node := get_tree().get_first_node_in_group("world_environment") as WorldEnvironment
	if env_node and env_node.environment:
		var env := env_node.environment
		env.background_energy_multiplier = lerpf(VisualStyle.num("light.sky_day", 1.25), VisualStyle.num("light.sky_night", 0.08), night)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		var gi_on := env.sdfgi_enabled
		var day_ambient := VisualStyle.num("light.ambient_day_gi", 0.46) if gi_on else VisualStyle.num("light.ambient_day", 1.05)
		env.ambient_light_energy = lerpf(day_ambient, VisualStyle.num("light.ambient_night", 0.16), night)
		env.ambient_light_sky_contribution = 0.85 if gi_on else 1.0
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		var preset_exposure := float(GraphicsSettings.current.get("exposure", 1.0))
		# Con iluminación global el suelo claro rebota mucha luz: de día se cierra un poco el diafragma.
		var glare := lerpf(0.84, 1.0, night) if gi_on else 1.0
		env.tonemap_exposure = DayCycle.exposure(hour) * preset_exposure * glare * GraphicsSettings.brightness
		var grade: Dictionary = DayCycle.grade(hour)
		env.adjustment_enabled = true
		env.adjustment_brightness = float(grade.get("brightness", 1.0))
		env.adjustment_contrast = float(grade.get("contrast", 1.0))
		env.adjustment_saturation = float(grade.get("saturation", 1.0))
		_tint_sky(env, hour, night)
		if env.volumetric_fog_enabled:
			var base := float(env.get_meta("fog_density_base", env.volumetric_fog_density))
			env.volumetric_fog_density = base * (lerpf(0.35, 1.35, night) + Weather.rain * 0.9)
			# De noche la niebla deja de ser polvo cálido y toma el azul del cielo.
			env.volumetric_fog_albedo = Color(0.74, 0.68, 0.58).lerp(_cloud_tone(0.0), Weather.rain).lerp(Color(0.5, 0.55, 0.7), night)
		_depth_fog(env, night)
	_windows_and_road(night)
	var bulb := get_tree().get_first_node_in_group("lamp_bulb") as MeshInstance3D
	if bulb and bulb.material_override is StandardMaterial3D:
		var bulb_night := night
		if _blackout():
			bulb_night = 0.0
		(bulb.material_override as StandardMaterial3D).emission_energy_multiplier = lerpf(0.0, VisualStyle.num("light.bulb_emission", 3.4), bulb_night)
	var lamps_on := night
	if _blackout():
		lamps_on = 0.0
	for node in get_tree().get_nodes_in_group("night_light"):
		if node is Light3D:
			var base_energy := float(node.get_meta("night_energy", 1.2))
			node.light_energy = base_energy * lamps_on
			node.visible = lamps_on > 0.04


## Niebla de profundidad barata para los perfiles sin niebla volumétrica (Bajo, Medio y móvil).
func _depth_fog(env: Environment, night: float) -> void:
	env.fog_enabled = not env.volumetric_fog_enabled
	if not env.fog_enabled:
		return
	env.fog_density = lerpf(VisualStyle.num("light.fog_depth_day"), VisualStyle.num("light.fog_depth_night"), night) + VisualStyle.num("light.fog_rain", 0.004) * Weather.rain
	env.fog_light_color = Color(0.74, 0.7, 0.62).lerp(_cloud_tone(0.0), Weather.rain).lerp(VisualStyle.color("night").lightened(0.08), night)
	env.fog_light_energy = 1.0
	env.fog_sky_affect = 0.35 * Weather.rain * (1.0 - night)


func _tint_sky(env: Environment, hour: float, night: float) -> void:
	var sky_mat := env.get_meta("procedural_sky", null) as ProceduralSkyMaterial
	if sky_mat == null:
		return
	var low := 0.0
	var elev := DayCycle.elevation(hour)
	if elev > 0.0:
		low = clampf(1.0 - elev * 1.6, 0.0, 1.0)
	var day_top := Color(0.16, 0.4, 0.78)
	var dusk_top := Color(0.18, 0.16, 0.38)
	var night_top := VisualStyle.color("night")
	var day_horizon := Color(0.7, 0.8, 0.9)
	var dusk_horizon := Color(0.95, 0.42, 0.16)
	var night_horizon := VisualStyle.color("night").lightened(0.05)
	var top := day_top.lerp(dusk_top, low).lerp(night_top, night)
	var horizon := day_horizon.lerp(dusk_horizon, low).lerp(night_horizon, night)
	# Con lluvia, el cielo se cierra: gris y casi igual de arriba abajo.
	var cloud := Weather.rain * 0.85
	var grey := _cloud_tone(night)
	top = top.lerp(grey, cloud)
	horizon = horizon.lerp(grey.lightened(0.08 * (1.0 - night)), cloud)
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_horizon_color = horizon.lerp(Color(0.12, 0.1, 0.08), 0.45)


## Gris de nubes: plomizo de día y con un poco de farola de noche.
func _cloud_tone(night: float) -> Color:
	return Color(0.55, 0.57, 0.6).lerp(Color(0.045, 0.045, 0.062), night)


func _windows_and_road(night: float) -> void:
	var glow := night
	if _blackout():
		glow = 0.0
	var bank := get_tree().get_first_node_in_group("light_bank")
	if bank == null:
		return
	var glass := bank.get_meta("glass", null) as ShaderMaterial
	if glass != null:
		glass.set_shader_parameter("night", glow)
	var asphalt = bank.get_meta("asphalt", null)
	if asphalt is ShaderMaterial:
		(asphalt as ShaderMaterial).set_shader_parameter("polish", lerpf(1.0, 0.5, night))
	# Los rótulos también se encienden cuando la lluvia oscurece la tarde.
	NeonKit.light(get_tree(), 0.0 if _blackout() else maxf(night, Weather.rain * 0.7))


func _blackout() -> bool:
	if not has_node("/root/Hilo"):
		return false
	return bool(Hilo.blackout_active())
