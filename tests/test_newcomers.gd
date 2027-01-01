extends RefCounted
## Los doce vecinos con historia propia y los coches nuevos.


func run(tree: SceneTree) -> Array:
	var out: Array = []
	Engine.set_meta("solera_capture", true)
	GameClock.frozen = true
	GameClock.set_hour(12.0)
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	var town := city.get_node("Neighbors") as Neighbors
	for _i in 200:
		await tree.physics_frame
		if town.map.ready:
			break
	var news := town.residents.filter(func(one: Resident) -> bool: return one.about != "")
	var people: Array = GameData.neighbors.newcomers
	_check(out, "estan_todos", news.size() == people.size(), str(news.size()))
	var wrong: Array = []
	var faces := {}
	for i in news.size():
		var one: Resident = news[i]
		var entry := CharacterModels.entry_for({"model": str(people[i].model)})
		faces[str(people[i].model)] = true
		if entry.is_empty() or one.name != str(people[i].name) or one.woman != (str(entry.presents) == "woman"):
			wrong.append(people[i].name)
		elif CityLayout.on_carriageway(GameData.city, one.body.global_position) or town.map.snap(one.body.global_position).distance_to(one.body.global_position) > 1.5:
			wrong.append("%s mal colocado %s" % [one.name, one.body.global_position])
	_check(out, "cada_cual_con_su_cara", wrong.is_empty() and faces.size() == people.size(), str(wrong))
	var one: Resident = news[0]
	one.opinion = 60.0
	one.bonds = {}
	one.plan = {}
	var lines: Array = (town.beats_for(one)[0].options as Array).map(func(option: Dictionary) -> String: return str(option.reply))
	_check(out, "cuenta_a_que_se_dedica", lines.has(one.about), str(lines))
	var sight := town._sight(Vector3(-185, 0, 0))
	_check(out, "va_a_ver_monumentos", not sight.is_empty() and town.begin(one, {"act": "visitar", "score": 90.0, "at": sight.at, "mira": sight.mira, "with": ""}))
	town._settle_in(one, "visitar")
	_check(out, "mira_hacia_el_monumento", one.body.get("facing") == sight.mira)
	_check(out, "lejos_no_hay_nada_que_ver", town._sight(Vector3(-30, 0, 40)).is_empty())
	var kinds := {}
	for seed in 60:
		var look := VehicleModel.spec("berlina", "traffic", seed)
		kinds[str(look.body) + str(look.get("paint", ""))] = true
	for kind: String in ["utilitario", "clasico", "cupe", "camioneta"]:
		_check(out, "coche_" + kind, kinds.has(kind) and VehicleModel.spec(kind, "parked", 3).body == kind)
	_check(out, "variedad_de_coches", kinds.size() == 11, str(kinds.keys()))
	var off: Array = []
	for loop: Dictionary in CityLayout.loops(GameData.city):
		var points: PackedVector3Array = loop.points
		for i in points.size():
			for step in 5:
				var at := points[i].lerp(points[(i + 1) % points.size()], step / 5.0)
				if not CityLayout.on_carriageway(GameData.city, at):
					off.append([loop.id, at])
	_check(out, "circuitos_por_la_calzada", off.is_empty(), str(off))
	city.queue_free()
	await tree.process_frame
	Engine.remove_meta("solera_capture")
	GameClock.frozen = false
	return out


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("nuevos_" + name, ok, detail))
