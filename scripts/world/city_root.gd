extends Node3D

const CAR_SCENE := preload("res://scenes/vehicles/car.tscn")
const MOTO_SCENE := preload("res://scenes/vehicles/moto.tscn")
const PED_SCENE := preload("res://scenes/npcs/pedestrian.tscn")
const POLITICIAN_SCENE := preload("res://scenes/npcs/politician.tscn")
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")

var builder: CityBuilder

func _ready() -> void:
	add_to_group("city")
	_environment()
	builder = CityBuilder.new()
	builder.build(self)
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
	var response := preload("res://scripts/world/response_director.gd").new()
	response.name = "ResponseDirector"
	add_child(response)
	var life := StreetLife.new()
	life.name = "StreetLife"
	add_child(life)
	var town := Neighbors.new()
	town.name = "Neighbors"
	add_child(town)
	town.settle(get_tree().get_nodes_in_group("npc").filter(func(node: Node) -> bool: return node.has_method("follow")))
	add_child(NeighborsPanel.new())
	add_child(KeyHints.new())
	add_child(Smoothness.new())
	var threat := Threat.new()
	threat.name = "Threat"
	add_child(threat)
	var crimes := Crimes.new()
	crimes.name = "Crimes"
	add_child(crimes)
	var society := Society.new()
	society.name = "Society"
	add_child(society)
	society.settle(town)
	add_child(SocietyPanel.new())
	var duty := Duty.new()
	duty.name = "Duty"
	add_child(duty)
	var heist := Heist.new()
	heist.name = "Heist"
	add_child(heist)
	var crowd := CrowdLodManager.new()
	crowd.name = "CrowdLodManager"
	add_child(crowd)
	_animals()
	var events := preload("res://scripts/director/world_events.gd").new()
	events.name = "WorldEvents"
	add_child(events)
	var director_panel := preload("res://scripts/ui/director_panel.gd").new()
	director_panel.name = "DirectorPanel"
	add_child(director_panel)
	add_child(DialogBox.new())
	var beacons := preload("res://scripts/world/mission_beacons.gd").new()
	beacons.name = "MissionBeacons"
	add_child(beacons)
	var lights := preload("res://scripts/world/signal_clock.gd").new()
	lights.name = "SignalClock"
	add_child(lights)
	var ambience := preload("res://scripts/world/ambience.gd").new()
	ambience.name = "Ambience"
	add_child(ambience)
	var cycle := preload("res://scripts/world/day_night.gd").new()
	cycle.name = "DayNight"
	add_child(cycle)
	var post := preload("res://scripts/world/post_process.gd").new()
	post.name = "PostProcess"
	add_child(post)
	GraphicsSettings.apply_current()
	cycle._apply(GameClock.hour)
	if not Engine.has_meta("solera_capture"):
		EventBus.toast_requested.emit(GameData.t("hint_controls"))
		if DisplayServer.get_name() != "headless":
			add_child(TitleScreen.new())
	if Sound.city_stream() and not Sound.music.has_music():
		var bed := Sound.make_loop(Sound.city_stream(), self, -16.0)
		if bed:
			bed.max_distance = 400.0
			bed.unit_size = 40.0
	set_meta("solera_ready", true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_inside_tree():
		town.map.build(self)


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.04
	env.tonemap_agx_white = 16.29
	# Mobile no tiene SSAO ni SSR: encenderlos aquí solo daría avisos.
	var desktop := RenderingServer.get_current_rendering_method() == "forward_plus"
	env.ssao_enabled = desktop
	env.ssao_radius = 1.25
	env.ssao_intensity = 1.5
	env.ssr_enabled = desktop
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.15
	env.glow_hdr_threshold = VisualStyle.num("light.glow_threshold", 1.1)
	env.volumetric_fog_enabled = false
	env.volumetric_fog_density = 0.005
	env.volumetric_fog_albedo = Color(0.78, 0.72, 0.64)
	env.volumetric_fog_length = 96.0
	env.volumetric_fog_ambient_inject = 0.4
	env.adjustment_enabled = false
	var sky := Sky.new()
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	var heaven := ShaderMaterial.new()
	heaven.shader = load("res://shaders/sky.gdshader")
	heaven.set_shader_parameter("noise", load("res://assets/textures/sky/ruido.png"))
	sky.sky_material = heaven
	env.set_meta("heaven", heaven)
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


## Solo salen las especies que tienen modelo y licencia.
func _animals() -> void:
	for group: Dictionary in GameData.animals.get("spawn", []):
		var species := str(group.get("species", ""))
		if not Animal.can_spawn(species):
			continue
		var at: Array = group.get("at", [0, 0])
		var spread := float(group.get("spread", 3.0))
		for _i in int(group.get("count", 1)):
			var animal := Animal.new()
			animal.species = species
			animal.position = Vector3(float(at[0]) + randf_range(-spread, spread), 0.3, float(at[1]) + randf_range(-spread, spread))
			animal.rotation.y = randf() * TAU
			add_child(animal)


func _population() -> void:
	var colors := VehicleModel.paints()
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
	# Coches de visita junto a los monumentos: [x, z, grados, modelo, color].
	for spot: Array in GameData.city.get("parked", []):
		var car := CAR_SCENE.instantiate() as SoleraCar
		car.model_id = str(spot[3])
		car.role = "parked"
		car.paint = Color(str(spot[4]))
		car.position = Vector3(float(spot[0]), 0.55, float(spot[1]))
		car.rotation.y = deg_to_rad(float(spot[2]))
		add_child(car)
	index = 0
	for spot: Array in GameData.city.get("motos", []):
		var moto := MOTO_SCENE.instantiate() as SoleraMoto
		moto.role = "parked"
		moto.paint = colors[index % colors.size()]
		moto.position = Vector3(float(spot[0]), 0.6, float(spot[1]))
		moto.rotation.y = deg_to_rad(float(spot[2]))
		add_child(moto)
		index += 1
	for loop in CityLayout.loops(GameData.city):
		var points: PackedVector3Array = loop.points
		var count := int(GameData.dig(GameData.street_life, "traffic.cars_per_loop"))
		for n in count:
			# Repartidos por el recorrido y ya mirando hacia donde van.
			var place := CityLayout.along_loop(points, (float(n) + 0.35) / float(count))
			var car := CAR_SCENE.instantiate() as SoleraCar
			car.model_id = "berlina"
			car.role = "traffic"
			car.paint = colors[(index + n) % colors.size()]
			car.position = place.at + Vector3(0, 0.35, 0)
			car.rotation.y = atan2(-place.heading.x, -place.heading.z)
			add_child(car)
			car.activate_ai(points, int(place.next))
			car.pilot.offset = 0.0
		index += count
		for n in int(GameData.dig(GameData.street_life, "traffic.motos_per_loop")):
			# En los huecos que dejan los coches.
			var place := CityLayout.along_loop(points, (float(n) + 0.85) / float(count))
			var moto := MOTO_SCENE.instantiate() as SoleraMoto
			moto.role = "traffic"
			moto.paint = colors[(index + n) % colors.size()]
			moto.position = place.at + Vector3(0, 0.35, 0)
			moto.rotation.y = atan2(-place.heading.x, -place.heading.z)
			add_child(moto)
			moto.activate_ai(points, int(place.next))
			moto.pilot.offset = 0.0
			moto.seat_someone(index + n)
	var palettes: Array = GameData.crowd.get("palettes", [])
	var ped_i := 0
	for route in GameData.city.get("ped_routes", []):
		var pts := PackedVector3Array()
		for pair in route.get("points", []):
			pts.append(Vector3(float(pair[0]), 0.1, float(pair[1])))
		var back := pts.duplicate()
		back.reverse()
		for n in int(GameData.dig(GameData.street_life, "pedestrians_per_route")):
			# La mitad recorre la calle en sentido contrario: así se cruzan y se paran a hablar.
			var way := pts if n < 2 else back
			var ped := PED_SCENE.instantiate()
			ped.schedule_id = str(route.get("schedule", "peaton_centro"))
			if not palettes.is_empty():
				ped.palette = palettes[ped_i % palettes.size()]
			var at := way[n % 2]
			if n >= 2:
				at = way[0].lerp(way[1], 0.35 + 0.2 * float(n - 2))
			ped.position = at + Vector3(float(n) * 6.0 if n < 2 else 0.0, 0.1, 0)
			add_child(ped)
			ped.set_route(way)
			if n >= 2:
				ped.brain.index = 1
			var home := pts[0] + Vector3(float(n) * 1.4, 0, 1.2)
			var work := pts[pts.size() - 1] + Vector3(float(n) * 1.4, 0, -1.2)
			var eat := CityLayout.marker_position(GameData.city, "bar") + Vector3(float(ped_i) * 0.7, 0, 1.4)
			ped.set_places(home, work, eat)
			ped_i += 1
	_newcomers()
	for marker in GameData.city.get("markers", []):
		if not marker.has("character_id"):
			continue
		var politician := POLITICIAN_SCENE.instantiate()
		politician.character_id = str(marker.get("character_id", ""))
		var pos: Array = marker.get("position", [0, 0, 0])
		politician.position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
		add_child(politician)


## Vecinos con cara, oficio y paseo propios. Van detrás de los demás: el orden da la identidad al guardar.
func _newcomers() -> void:
	for person: Dictionary in GameData.neighbors.get("newcomers", []):
		var way := PackedVector3Array()
		for pair: Array in person.walk:
			way.append(Vector3(float(pair[0]), 0.1, float(pair[1])))
		var ped := PED_SCENE.instantiate()
		# En el móvil se reparten los cuerpos de siempre: no caben doce modelos más.
		if not OS.has_feature("mobile"):
			ped.palette = {"model": str(person.model)}
			ped.set_meta("persona", person)
		ped.position = way[0].lerp(way[1], float(person.get("start", 0.3))) + Vector3.UP * 0.1
		add_child(ped)
		ped.set_route(way)
		ped.brain.index = 1
		ped.set_places(way[0], way[way.size() - 1], CityLayout.marker_position(GameData.city, "bar"))


func _process(_delta: float) -> void:
	for node in get_tree().get_nodes_in_group("enseres"):
		node.visible = Needs.owned.has(str(node.get_meta("item", "")))
	for node in get_tree().get_nodes_in_group("sin_cama"):
		node.visible = not Needs.owned.has("cama")
	var shut := Needs.flat_locked
	for node in get_tree().get_nodes_in_group("piso_puerta"):
		node.visible = shut
		if node is CollisionObject3D:
			(node as CollisionObject3D).collision_layer = Layers.WORLD if shut else 0


func _flat() -> void:
	var home := CityLayout.marker_position(GameData.city, "piso")
	if home == Vector3.ZERO:
		return
	_room(home)
	_piece(home + Vector3(-1.6, 0.0, -1.15), "cama", Vector3(1.15, 0.42, 2.05), Color(0.55, 0.22, 0.24))
	_piece(home + Vector3(0.35, 0.0, 1.15), "mesa", Vector3(1.15, 0.72, 0.62), Color(0.42, 0.3, 0.18))
	_piece(home + Vector3(-1.7, 0.0, 1.05), "lampara", Vector3(0.14, 1.45, 0.14), Color(0.82, 0.7, 0.38))
	_use(home + Vector3(1.55, 0.0, -1.45), "aseo", Vector3(0.55, 0.72, 0.42), Color(0.72, 0.74, 0.7))
	_stall(CityLayout.marker_position(GameData.city, "turno"), "Archivo", "archivo", Color(0.16, 0.34, 0.3))
	_stall(CityLayout.marker_position(GameData.city, "bar"), "Bar", "bar", Color(0.55, 0.18, 0.16))
	_stall(CityLayout.marker_position(GameData.city, "churros"), "Churrería", "churros", Color(0.72, 0.16, 0.14))
	_stall(CityLayout.marker_position(GameData.city, "te"), "Té con hierbabuena", "te", Color(0.1, 0.42, 0.34))
	_stall(CityLayout.marker_position(GameData.city, "enseres"), "Enseres", "enseres", Color(0.62, 0.44, 0.16))
	add_child(Souk.new())


func _room(home: Vector3) -> void:
	var plaster := Color(0.74, 0.66, 0.54)
	var stone := Color(0.55, 0.5, 0.44)
	builder.kit.cottage(self, home, Vector3(6.6, 2.8, 5.2))
	HomeKit.furnish(self, home)
	_solid_box(home + Vector3(0, 0.03, 0), Vector3(6.3, 0.06, 4.9), stone, false)
	_solid_box(home + Vector3(0, 2.72, 0), Vector3(6.5, 0.14, 5.1), plaster, true)
	_solid_box(home + Vector3(-3.2, 1.35, 0), Vector3(0.16, 2.7, 5.1), plaster, true)
	_solid_box(home + Vector3(0, 1.35, 2.5), Vector3(6.5, 2.7, 0.16), plaster, true)
	_solid_box(home + Vector3(0, 1.35, -2.5), Vector3(6.5, 2.7, 0.16), plaster, true)
	_solid_box(home + Vector3(3.2, 1.35, -1.7), Vector3(0.16, 2.7, 1.55), plaster, true)
	_solid_box(home + Vector3(3.2, 1.35, 1.7), Vector3(0.16, 2.7, 1.55), plaster, true)
	_solid_box(home + Vector3(3.2, 2.45, 0), Vector3(0.16, 0.5, 1.5), plaster, true)
	var door := _solid_box(home + Vector3(3.22, 1.1, 0), Vector3(0.1, 2.15, 1.35), Color(0.32, 0.2, 0.12), true)
	door.visible = false
	door.collision_layer = 0
	door.add_to_group("piso_puerta")
	door.set_meta("accion", "puerta")
	door.add_to_group("piso_uso")
	var lamp := OmniLight3D.new()
	lamp.position = home + Vector3(0, 2.35, 0)
	lamp.light_color = Color(1.0, 0.82, 0.58)
	lamp.light_energy = 0.85
	lamp.omni_range = 8.0
	add_child(lamp)
	var sign := Label3D.new()
	sign.text = "El piso"
	sign.font_size = 42
	sign.pixel_size = 0.012
	sign.position = home + Vector3(3.5, 2.9, 0)
	sign.visibility_range_begin = 5.0
	sign.visibility_range_end = 70.0
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = Color(0.96, 0.9, 0.74)
	add_child(sign)


func _stall(at: Vector3, title: String, kind: String, color: Color) -> void:
	if at == Vector3.ZERO:
		return
	_solid_box(at + Vector3(0, 0.45, 0), Vector3(2.2, 0.9, 0.62), color, true).get_child(1).queue_free()
	HomeKit.stall(self, at, kind, color)
	var sign := Label3D.new()
	sign.text = title
	sign.font_size = 48
	sign.pixel_size = 0.012
	sign.position = at + Vector3(0, 3.0, 0)
	sign.visibility_range_begin = 4.0
	sign.visibility_range_end = 70.0
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = Color(0.97, 0.92, 0.78)
	add_child(sign)


func _solid_box(at: Vector3, size: Vector3, color: Color, collide: bool) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.collision_layer = Layers.WORLD if collide else 0
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = size
	shape.shape = solid
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.78
	mesh.material_override = mat
	body.add_child(mesh)
	add_child(body)
	return body


func _piece(at: Vector3, item: String, size: Vector3, color: Color) -> void:
	var body := _solid_box(at + Vector3(0, size.y * 0.5, 0), size, color, false)
	body.visible = false
	body.get_child(1).queue_free()
	HomeKit.piece(body, item, size)
	body.set_meta("item", item)
	body.set_meta("accion", item)
	body.add_to_group("enseres")
	body.add_to_group("piso_uso")


func _use(at: Vector3, action: String, size: Vector3, color: Color) -> void:
	var body := _solid_box(at + Vector3(0, size.y * 0.5, 0), size, color, false)
	body.get_child(1).queue_free()
	body.set_meta("accion", action)
	body.add_to_group("piso_uso")


func _player() -> void:
	var player := PLAYER_SCENE.instantiate()
	var spawn := CityLayout.marker_position(GameData.city, "spawn")
	player.position = spawn + Vector3(0, 0.2, 0)
	player.yaw = PI
	add_child(player)
