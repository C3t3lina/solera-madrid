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
	var moon := get_tree().get_first_node_in_group("moon") as DirectionalLight3D
	var night := DayCycle.night_amount(hour)
	if moon:
		moon.rotation = DayCycle.sun_rotation(hour + 12.0)
		moon.light_energy = night * 0.16
	var env_node := get_tree().get_first_node_in_group("world_environment") as WorldEnvironment
	if env_node and env_node.environment:
		var env := env_node.environment
		env.background_energy_multiplier = lerpf(1.15, 0.05, night)
		env.ambient_light_energy = lerpf(1.05, 0.12, night)
		_tint_sky(env, hour, night)
		if env.volumetric_fog_enabled:
			var base := float(env.get_meta("fog_density_base", env.volumetric_fog_density))
			env.volumetric_fog_density = base * lerpf(0.45, 1.6, night)
	var bulb := get_tree().get_first_node_in_group("lamp_bulb") as MeshInstance3D
	if bulb and bulb.material_override is StandardMaterial3D:
		(bulb.material_override as StandardMaterial3D).emission_energy_multiplier = lerpf(0.02, 3.4, night)
	for node in get_tree().get_nodes_in_group("night_light"):
		if node is Light3D:
			var base_energy := float(node.get_meta("night_energy", 1.2))
			node.light_energy = base_energy * night
			node.visible = night > 0.04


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
	var night_top := Color(0.01, 0.015, 0.04)
	var day_horizon := Color(0.7, 0.8, 0.9)
	var dusk_horizon := Color(0.95, 0.42, 0.16)
	var night_horizon := Color(0.04, 0.045, 0.07)
	var top := day_top.lerp(dusk_top, low).lerp(night_top, night)
	var horizon := day_horizon.lerp(dusk_horizon, low).lerp(night_horizon, night)
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_horizon_color = horizon.lerp(Color(0.12, 0.1, 0.08), 0.45)
