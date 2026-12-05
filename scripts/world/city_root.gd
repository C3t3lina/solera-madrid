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
	var director := preload("res://scripts/npcs/police_director.gd").new()
	director.name = "PoliceDirector"
	add_child(director)
	var beacons := preload("res://scripts/world/mission_beacons.gd").new()
	beacons.name = "MissionBeacons"
	add_child(beacons)
	GraphicsSettings.apply_current()
	EventBus.toast_requested.emit(GameData.t("intro"))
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
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.6
	env.ssr_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.05
	env.volumetric_fog_enabled = false
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_albedo = Color(0.72, 0.66, 0.58)
	env.volumetric_fog_length = 80.0
	env.adjustment_enabled = false
	var sky := Sky.new()
	var hdri_path := "res://assets/hdri/kloofendal_48d_partly_cloudy_puresky_2k.hdr"
	if ResourceLoader.exists(hdri_path):
		var panorama := PanoramaSkyMaterial.new()
		panorama.panorama = load(hdri_path)
		sky.sky_material = panorama
	else:
		var physical := PhysicalSkyMaterial.new()
		physical.rayleigh_coefficient = 1.6
		physical.mie_coefficient = 0.008
		physical.ground_horizon_color = Color(0.55, 0.45, 0.34)
		sky.sky_material = physical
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


func _player() -> void:
	var player := PLAYER_SCENE.instantiate()
	var spawn := CityLayout.marker_position(GameData.city, "spawn")
	player.position = spawn + Vector3(0, 0.2, 0)
	player.yaw = PI
	add_child(player)
