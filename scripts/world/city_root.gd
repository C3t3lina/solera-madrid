extends Node3D

const CAR_SCENE := preload("res://scenes/vehicles/car.tscn")
const PED_SCENE := preload("res://scenes/npcs/pedestrian.tscn")
const POLITICIAN_SCENE := preload("res://scenes/npcs/politician.tscn")
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")

func _ready() -> void:
	add_to_group("city")
	_environment()
	CityBuilder.new().build(self)
	var graph := RoadGraph.new()
	graph.build_from_city(GameData.city)
	set_meta("road_graph", graph)
	_population()
	_player()
	_flat()
	preload("res://scripts/transit/transit_builder.gd").new().build(self)
	var director := preload("res://scripts/npcs/police_director.gd").new()
	director.name = "PoliceDirector"
	add_child(director)
	var beacons := preload("res://scripts/world/mission_beacons.gd").new()
	beacons.name = "MissionBeacons"
	add_child(beacons)
	var cycle := preload("res://scripts/world/day_night.gd").new()
	cycle.name = "DayNight"
	add_child(cycle)
	GraphicsSettings.apply_current()
	cycle._apply(GameClock.hour)
	if not Engine.has_meta("solera_capture"):
		EventBus.toast_requested.emit(GameData.t("hint_controls"))
	if Sound.city_stream():
		var bed := Sound.make_loop(Sound.city_stream(), self, -16.0)
		if bed:
			bed.max_distance = 400.0
			bed.unit_size = 40.0
	set_meta("solera_ready", true)


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.04
	env.tonemap_agx_white = 16.29
	env.ssao_enabled = true
	env.ssao_radius = 1.25
	env.ssao_intensity = 1.5
	env.ssr_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.15
	env.glow_hdr_threshold = 0.95
	env.volumetric_fog_enabled = false
	env.volumetric_fog_density = 0.005
	env.volumetric_fog_albedo = Color(0.78, 0.72, 0.64)
	env.volumetric_fog_length = 96.0
	env.volumetric_fog_ambient_inject = 0.4
	env.adjustment_enabled = false
	var sky := Sky.new()
	var procedural := ProceduralSkyMaterial.new()
	procedural.sky_top_color = Color(0.18, 0.42, 0.78)
	procedural.sky_horizon_color = Color(0.72, 0.8, 0.88)
	procedural.sky_curve = 0.12
	procedural.ground_bottom_color = Color(0.22, 0.18, 0.14)
	procedural.ground_horizon_color = Color(0.55, 0.45, 0.34)
	procedural.sun_angle_max = 28.0
	procedural.sun_curve = 0.12
	sky.sky_material = procedural
	env.set_meta("procedural_sky", procedural)
	env.sky = sky
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = env
	world.add_to_group("world_environment")
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-46, -38, 0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	sun.directional_shadow_blend_splits = true
	sun.add_to_group("sun")
	add_child(sun)
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.65, 0.74, 0.95)
	moon.light_energy = 0.0
	moon.shadow_enabled = false
	moon.add_to_group("moon")
	add_child(moon)
	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.light_color = Color(0.72, 0.8, 0.92)
	fill.light_energy = 1.25
	fill.shadow_enabled = false
	fill.light_specular = 0.15
	fill.rotation = Vector3(-0.62, 1.2, 0.0)
	fill.add_to_group("fill")
	add_child(fill)


func _population() -> void:
	var colors := [
		Color(0.55, 0.18, 0.14),
		Color(0.16, 0.22, 0.32),
		Color(0.75, 0.7, 0.62),
		Color(0.12, 0.12, 0.13),
		Color(0.35, 0.28, 0.18),
	]
	var mission_pos := CityLayout.marker_position(GameData.city, "mission_car")
	var mission := CAR_SCENE.instantiate() as SoleraCar
	mission.model_id = "oficial_regional"
	mission.role = "mission"
	mission.paint = Color(0.08, 0.08, 0.09)
	mission.position = mission_pos + Vector3(0, 0.55, 0)
	mission.rotation.y = CityLayout.marker_yaw(GameData.city, "mission_car")
	add_child(mission)
	var index := 0
	var x := -110.0
	while x < 95.0:
		for side in [10.6, -10.6]:
			var pos := Vector3(x, 0.55, side)
			if pos.distance_to(mission_pos) < 8.0:
				continue
			var car := CAR_SCENE.instantiate() as SoleraCar
			car.model_id = "berlina"
			car.role = "parked"
			car.paint = colors[index % colors.size()]
			car.position = pos
			car.rotation.y = -PI * 0.5 if side > 0.0 else PI * 0.5
			add_child(car)
			index += 1
		x += 28.0
	for loop in CityLayout.loops(GameData.city):
		var points: PackedVector3Array = loop.points
		for n in 2:
			var car := CAR_SCENE.instantiate() as SoleraCar
			car.model_id = "berlina"
			car.role = "traffic"
			car.paint = colors[(index + n) % colors.size()]
			var start := (n * maxi(1, points.size() / 2)) % points.size()
			car.position = points[start] + Vector3(0, 0.35, 0)
			add_child(car)
			car.activate_ai(points, start)
	var palettes: Array = GameData.crowd.get("palettes", [])
	var ped_i := 0
	for route in GameData.city.get("ped_routes", []):
		var pts := PackedVector3Array()
		for pair in route.get("points", []):
			pts.append(Vector3(float(pair[0]), 0.1, float(pair[1])))
		for n in 2:
			var ped := PED_SCENE.instantiate()
			ped.schedule_id = str(route.get("schedule", "peaton_centro"))
			if not palettes.is_empty():
				ped.palette = palettes[ped_i % palettes.size()]
			var at := pts[mini(n, pts.size() - 1)]
			ped.position = at + Vector3(float(n) * 6.0, 0.1, 0)
			add_child(ped)
			ped.set_route(pts)
			ped_i += 1
	for marker in GameData.city.get("markers", []):
		if not marker.has("character_id"):
			continue
		var politician := POLITICIAN_SCENE.instantiate()
		politician.character_id = str(marker.get("character_id", ""))
		var pos: Array = marker.get("position", [0, 0, 0])
		politician.position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
		add_child(politician)


func _process(_delta: float) -> void:
	for node in get_tree().get_nodes_in_group("enseres"):
		node.visible = Needs.owned.has(str(node.get_meta("item", "")))


func _flat() -> void:
	var home := CityLayout.marker_position(GameData.city, "piso")
	if home == Vector3.ZERO:
		return
	_piece(home + Vector3(-1.1, 0.0, 0.2), "cama", Vector3(1.7, 0.42, 0.9), Color(0.45, 0.28, 0.22))
	_piece(home + Vector3(1.0, 0.0, -0.5), "mesa", Vector3(0.85, 0.62, 0.55), Color(0.42, 0.3, 0.18))
	_piece(home + Vector3(0.15, 0.0, 1.15), "lampara", Vector3(0.12, 1.35, 0.12), Color(0.75, 0.68, 0.4))


func _piece(at: Vector3, item: String, size: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = at + Vector3(0, size.y * 0.5, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.7
	mesh.material_override = mat
	mesh.visible = false
	mesh.set_meta("item", item)
	mesh.add_to_group("enseres")
	add_child(mesh)


func _player() -> void:
	var player := PLAYER_SCENE.instantiate()
	var spawn := CityLayout.marker_position(GameData.city, "spawn")
	player.position = spawn + Vector3(0, 0.2, 0)
	player.yaw = PI
	add_child(player)
