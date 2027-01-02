class_name Neighbors
extends Node
## El barrio decide solo. Cada vecino puntúa lo que puede hacer ahora y elige lo que más le tira.
## Nadie le da órdenes: el jugador y HILO solo cambian lo que ve, lo que sabe y lo que siente.

signal happened(line: String)
## Para medir: de qué se ha hablado.
signal talked(subject: String)
## Lo mismo que el diario, pero con las personas: para quien lleva la cuenta de quién con quién.
signal told(kind: String, one: Resident, other: Resident, third: Resident)
## Un vecino deja su cuerpo (muere, se lo llevan) y otro lo ocupa.
signal leaving(one: Resident)
signal moved_in(one: Resident)
## Quién te ha visto hacer algo, y a quién se lo hiciste.
signal witnessed(deed: String, who: Array, victim: Resident)

const FOLLOW := ["buscar", "disculparse", "mediar", "saludar", "pedir", "perseguir"]

var residents: Array[Resident] = []
var map := WalkMap.new()
var feed: Array[String] = []
## Algo que mirar: {at, kind, left, body}. Caídos, rarezas de HILO, coches robados.
var events: Array[Dictionary] = []
## Recados que te han confiado: a quién -> de parte de quién.
var messages: Dictionary = {}
## Cuántas veces se ha dejado un plan a medias, para ajustar el barrio.
var given_up: Dictionary = {}
## Riña a golpes en marcha: {a, b, left, beat}
var brawl: Dictionary = {}
var party_left := 0.0
var _party_day := 0
var _pulse := 12.0
var _last_pulse := ""
var _murmur := 5.0
var _queue := 0
var _wait := 0.0
var _now := 0.0
var _greet_after := 25.0
var _by_body: Dictionary = {}
var _pending: Dictionary = {}


func _ready() -> void:
	add_to_group("neighbors")
	EventBus.casualty.connect(_on_casualty)
	EventBus.crime_committed.connect(_on_crime)
	EventBus.gunshot.connect(func(at: Vector3) -> void:
		var player := _player()
		var threat := get_tree().get_first_node_in_group("threat") as Threat
		# Solo cuenta si disparas tú, y no si es para defenderte.
		if player != null and player.global_position.distance_to(at) < 1.0 and (threat == null or not threat.excuses()):
			witness("disparo", at))
	Director.answered.connect(_on_director)


static func rules() -> Dictionary:
	return GameData.neighbors


## Da identidad a quienes ya están en la calle. El orden es fijo, así cada partida guardada encuentra a los suyos.
func settle(people: Array) -> void:
	var names: Dictionary = GameData.residents
	var used := {"woman": 0, "man": 0}
	var rng := RandomNumberGenerator.new()
	rng.seed = int(GameData.city.get("seed", 1)) + 77
	var homes: Array = rules().places.casa
	var jobs: Array = rules().places.trabajar
	for i in people.size():
		var body: Node3D = people[i]
		var one := Resident.new()
		one.id = "v%d" % i
		one.body = body
		var rig := body.call("rig") as NpcRealistic
		one.woman = rig != null and rig.woman
		var key := "woman" if one.woman else "man"
		var pool: Array = names.get(key, ["Alguien"])
		if body.has_meta("persona"):
			one.name = str(body.get_meta("persona").name)
		else:
			one.name = str(pool[int(used[key]) % pool.size()])
			used[key] += 1
		one.home = _nearest(homes, body.global_position, i)
		one.job = _nearest(jobs, body.global_position, i)
		one.shift = (rules().shifts as Array)[i % (rules().shifts as Array).size()]
		for title: String in ["sociable", "curioso", "generoso", "valiente"]:
			one.traits[title] = rng.randf_range(0.15, 1.0)
		one.traits.nocturno = 1.0 if i % 5 == 4 else 0.0
		one.needs = {"hambre": rng.randf_range(10, 70), "sueno": rng.randf_range(5, 30), "compania": rng.randf_range(10, 75)}
		one.mood = rng.randf_range(45, 75)
		one.opinion = float(rules().opinion.start) + rng.randf_range(-8.0, 9.0)
		if body.has_meta("persona"):
			_become(one, body.get_meta("persona"))
		residents.append(one)
		_by_body[body.get_instance_id()] = one
		body.set_meta("resident", one.id)
	for one in residents:
		for _n in 3:
			var other := residents[rng.randi() % residents.size()]
			if other != one:
				var value := rng.randf_range(20, 85)
				one.bonds[other.id] = value
				other.bonds[one.id] = clampf(value + rng.randf_range(-12, 12), 0, 100)
	_import(_pending)


## Lo que trae de su casa quien tiene historia propia.
func _become(one: Resident, persona: Dictionary) -> void:
	one.trade = str(persona.trade)
	one.about = str(persona.about)
	one.hello = str(persona.get("hello", ""))
	one.shift = persona.get("shift", [0, 0])
	for title: String in persona.get("traits", {}):
		one.traits[title] = float(persona.traits[title])


## El sitio más cercano, repartiendo a los que viven juntos entre los tres primeros.
func _nearest(list: Array, at: Vector3, offset: int) -> Vector3:
	var spots := list.map(func(pair: Array) -> Vector3: return Vector3(float(pair[0]), 0.1, float(pair[1])))
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(at) < b.distance_squared_to(at))
	return spots[offset % mini(3, spots.size())]


func society() -> Society:
	return get_tree().get_first_node_in_group("society") as Society if is_inside_tree() else null


func of(body: Node) -> Resident:
	return _by_body.get(body.get_instance_id()) as Resident if body != null else null


func by_id(id: String) -> Resident:
	for one in residents:
		if one.id == id:
			return one
	return null


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if residents.is_empty() or not map.ready:
		return
	_now += delta
	_greet_after -= delta
	var minutes := 0.0 if GameClock.frozen else delta * GameClock.minutes_per_real_second
	for i in range(events.size() - 1, -1, -1):
		events[i].left -= delta
		if float(events[i].left) <= 0.0:
			events.remove_at(i)
	for one in residents:
		if one.away:
			continue
		_live(one, minutes)
		_carry_on(one, delta)
	_run_brawl(delta)
	_run_pulse(delta)
	_run_murmurs(delta)
	# De uno en uno: con veinte vecinos, cada cual se lo piensa cada segundo y pico.
	_wait -= delta
	if _wait <= 0.0:
		_wait = float(rules().think_seconds) / residents.size()
		_queue = (_queue + 1) % residents.size()
		_think(residents[_queue])


func _live(one: Resident, minutes: float) -> void:
	var pace: Dictionary = rules().needs_per_minute
	var asleep: bool = one.indoors and str(one.plan.get("act", "")) == "casa"
	one.needs.hambre = clampf(one.needs.hambre + minutes * float(pace.hambre) * (0.3 if one.indoors else 1.0), 0.0, 100.0)
	one.needs.sueno = clampf(one.needs.sueno + minutes * (-0.45 if asleep else float(pace.sueno)), 0.0, 100.0)
	one.needs.compania = clampf(one.needs.compania + minutes * float(pace.compania) * (0.0 if one.indoors else 0.4 + float(one.traits.sociable)), 0.0, 100.0)
	var goal := 70.0 - maxf(0.0, one.needs.hambre - 60.0) - maxf(0.0, one.needs.compania - 65.0) - (16.0 if one.rival() != "" else 0.0)
	one.mood = move_toward(one.mood, clampf(goal, 5.0, 90.0), minutes * 0.35)


# --- Elegir ------------------------------------------------------------------

## Puntuación de cada cosa que podría hacer ahora. Se ve en el panel y se prueba sin escena.
func options(one: Resident) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var acts: Dictionary = rules().acts
	var hour := GameClock.hour
	var night := hour >= 22.0 or hour < 7.0
	var me := one.body.global_position
	var add := func(act: String, score: float, at: Vector3, other: String = "", extra: Dictionary = {}) -> void:
		if score <= 0.0 or at == Vector3.INF or _now < float(one.waits.get(act, 0.0)):
			return
		# Lo lejano da pereza.
		var tired := clampf((me.distance_to(at) - 20.0) * 0.12, 0.0, 26.0)
		var item := {"act": act, "score": score + float(acts[act].base) - tired, "at": at, "with": other}
		item.merge(extra)
		out.append(item)
	add.call("pasear", 4.0 + float(one.traits.curioso) * 8.0, _stroll(one))
	add.call("comer", (one.needs.hambre - 38.0) * 1.5, _place("comer", me))
	if hour >= float(one.shift[0]) and hour < float(one.shift[1]):
		add.call("trabajar", 74.0, one.job)
	var sleepy: float = (one.needs.sueno - 78.0) * 2.0
	if night and float(one.traits.nocturno) < 0.5:
		sleepy = maxf(0.0, sleepy) + 62.0
	add.call("casa", sleepy, one.home)
	add.call("fuente", (70.0 - one.mood) * 0.35, _place("fuente", me))
	if hour >= 9.0 and hour < 21.5:
		var sight := _sight(me)
		add.call("visitar", float(one.traits.curioso) * 22.0, sight.get("at", Vector3.INF), "", {"mira": sight.get("mira", Vector3.INF)})
	if hour >= 17.0 and hour < 23.0:
		add.call("musica", 18.0 + one.mood * 0.14, _place("musica", me))
	if party_left > 0.0:
		add.call("fiesta", 40.0 + float(one.traits.sociable) * 45.0, _place("fiesta", me))
	_people_options(one, add)
	for event in events:
		var gap := me.distance_to(event.at)
		if str(event.kind) == "caido" and gap < 45.0 and is_instance_valid(event.get("body")):
			add.call("ayudar", (float(one.traits.generoso) + float(one.traits.valiente)) * 75.0 - gap, event.at)
		elif gap < 70.0:
			add.call("curiosear", float(one.traits.curioso) * 82.0 - gap * 0.4, event.at)
	for node in get_tree().get_nodes_in_group("animal"):
		var animal := node as Animal
		if animal.can_pet() and me.distance_to(animal.global_position) < 11.0:
			add.call("animal", 16.0 + float(one.traits.generoso) * 24.0, animal.global_position, "", {"animal": animal})
			break
	_player_options(one, add)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.score) > float(b.score))
	return out


func _people_options(one: Resident, add: Callable) -> void:
	var foe := by_id(one.rival())
	if foe != null and _around(foe):
		add.call("disculparse", (float(one.traits.generoso) - 0.35) * 95.0, foe.body.global_position, foe.id)
	var friend: Resident = null
	var pull := 0.0
	for id: String in one.bonds:
		var other := by_id(id)
		if other == null or not _around(other) or one.bond(id) < 40.0:
			continue
		var wish := one.bond(id) - one.body.global_position.distance_to(other.body.global_position) * 0.5
		if wish > pull:
			pull = wish
			friend = other
	if friend != null:
		add.call("buscar", (one.needs.compania - 45.0) * 1.1 + pull * 0.2, friend.body.global_position, friend.id)


func _player_options(one: Resident, add: Callable) -> void:
	var player := _player()
	if player == null or str(player.get("mode")) != "foot" or GameFlow.story.busy() or Wanted.level > 0 or GameClock.frozen:
		return
	var gap := one.body.global_position.distance_to(player.global_position)
	if gap > 30.0:
		return
	if one.opinion < float(rules().opinion.report) and gap < 16.0 and one.knows.any(func(memory: Dictionary) -> bool: return memory.propio and str(memory.hecho) in ["agresion", "robo", "muerte", "mentira"]):
		add.call("denunciarte", 90.0, one.body.global_position)
	# Los saludos se reparten; una denuncia no espera turno.
	if _greet_after > 0.0:
		return
	var foe := one.rival()
	if foe != "" and one.opinion >= 45.0 and not messages.has(foe) and float(one.traits.generoso) < 0.6:
		add.call("pedir", 78.0 - gap, player.global_position)
	if one.opinion >= float(rules().opinion.friend):
		add.call("saludar", 34.0 + (one.opinion - 50.0) + one.needs.compania * 0.2 - gap, player.global_position)


## Disponible para que otro se le acerque.
func _around(one: Resident) -> bool:
	return not one.indoors and not one.away and is_instance_valid(one.body) and bool(one.body.call("is_free")) and not str(one.plan.get("act", "")) in ["trabajar", "ayudar", "casa"]


## Un sitio cualquiera para pasear. La mitad de las veces tira hacia donde hay ambiente: donde estás tú.
func _stroll(one: Resident) -> Vector3:
	var player := _player()
	if player != null and randf() < 0.65 and one.opinion >= float(rules().opinion.avoid):
		var gap := one.body.global_position.distance_to(player.global_position)
		if gap > 16.0 and gap < 175.0:
			var turn := randf() * TAU
			var near := map.snap(player.global_position + Vector3(cos(turn), 0, sin(turn)) * randf_range(6.0, 18.0))
			if near != Vector3.INF and not in_flat(near) and not CityLayout.on_carriageway(GameData.city, near):
				return near
	var route: PackedVector3Array = (one.body.get("brain") as PedestrianBrain).route
	if route.size() < 2:
		return Vector3.INF
	var i := randi() % route.size()
	var at := route[i].lerp(route[(i + 1) % route.size()], randf())
	var away := at - one.body.global_position
	return at if away.length() < 45.0 else one.body.global_position + away.normalized() * 45.0


## Alguien a quien se le puede cambiar el rato: pasea o no tiene plan.
func idle(body: Node) -> bool:
	var one := of(body)
	if one == null:
		return true
	var settled := str(one.plan.get("stage", "")) == "estar"
	return _around(one) and (str(one.plan.get("act", "pasear")) in ["pasear", "fuente"] or settled and str(one.plan.act) in ["comer", "musica"])


func _place(kind: String, near: Vector3) -> Vector3:
	var best := Vector3.INF
	for pair: Array in rules().places[kind]:
		var at := Vector3(float(pair[0]), 0.1, float(pair[1]))
		var taken := residents.any(func(one: Resident) -> bool: return one.plan.has("at") and (one.plan.at as Vector3).distance_to(at) < 0.5)
		if not taken and (best == Vector3.INF or at.distance_squared_to(near) < best.distance_squared_to(near)):
			best = at
	return best


## Un monumento cercano que nadie tape: desde dónde verlo y hacia dónde mirar.
func _sight(near: Vector3) -> Dictionary:
	var close: Array[Dictionary] = []
	for spot: Array in rules().places.visitar:
		var at := Vector3(float(spot[0]), 0.1, float(spot[1]))
		if at.distance_to(near) < 70.0 and not residents.any(func(one: Resident) -> bool: return one.plan.has("at") and (one.plan.at as Vector3).distance_to(at) < 0.5):
			close.append({"at": at, "mira": Vector3(float(spot[2]), 0.1, float(spot[3]))})
	return {} if close.is_empty() else close.pick_random()


func _think(one: Resident) -> void:
	if one.indoors or one.away or not is_instance_valid(one.body):
		return
	var errand := str(one.body.get("errand"))
	if errand in ["chat", "taxi"] or not bool(one.body.call("is_free")):
		return
	var list := options(one)
	if list.is_empty():
		return
	var pick := list[0]
	if not one.plan.is_empty():
		# Solo cambia de idea si lo nuevo le tira bastante más.
		if str(pick.act) == str(one.plan.act) or float(pick.score) < float(one.plan.score) + 22.0:
			return
	elif list.size() > 1 and randf() < 0.22 and float(list[1].score) > 12.0:
		pick = list[1]
	begin(one, pick)


func begin(one: Resident, pick: Dictionary) -> bool:
	var act := str(pick.act)
	one.plan = pick.duplicate()
	one.plan.stage = "ir"
	one.plan.left = float(rules().acts[act].seconds)
	one.plan.age = 0.0
	one.plan.moved = 0.0
	one.plan.last = one.body.global_position
	if act in ["saludar", "pedir"]:
		_greet_after = 60.0
	return _go(one, pick.at)


func _go(one: Resident, at: Vector3) -> bool:
	var way := map.path(one.body.global_position, at)
	if way.is_empty():
		_drop(one, 60.0)
		return false
	one.plan.at = at
	one.body.call("follow", way, 5.3 if str(one.plan.act) == "perseguir" else 2.7 if bool(one.plan.get("hurry", false)) or str(one.plan.act) in ["ayudar", "curiosear", "mediar"] else 1.35)
	return true


func _drop(one: Resident, rest: float = 25.0) -> void:
	if str(one.plan.get("stage", "")) == "ir":
		given_up[str(one.plan.act)] = int(given_up.get(str(one.plan.act), 0)) + 1
	if not one.plan.is_empty():
		one.waits[str(one.plan.act)] = _now + (4.0 if str(one.plan.act) == "pasear" else rest)
	one.plan = {}
	if is_instance_valid(one.body) and str(one.body.get("errand")) == "plan":
		one.body.call("disengage")


# --- Hacer -------------------------------------------------------------------

func _carry_on(one: Resident, delta: float) -> void:
	# Si algo distrae a quien has llamado, retoma el camino en cuanto puede.
	if _now < one.called_until and str(one.plan.get("act", "")) != "saludar" and is_instance_valid(one.body) and not one.indoors and not one.away and bool(one.body.call("is_free")) and _player() != null and not _come_to(one, _player()):
		one.called_until = 0.0
	if one.plan.is_empty() or not is_instance_valid(one.body):
		return
	var act := str(one.plan.act)
	one.plan.age += delta
	if one.indoors:
		one.plan.left -= delta
		if _time_to_leave(one, act):
			if act == "comer":
				_finish(one, act)
			_come_out(one)
		return
	var errand := str(one.body.get("errand"))
	if errand == "chat":
		return
	if errand != "plan":
		# Un susto, un golpe o un taxi le han cambiado los planes.
		one.plan = {}
		return
	if str(one.plan.stage) == "ir":
		_walk(one, act, delta)
		return
	one.plan.left -= delta
	if str(one.plan.stage) == "espera" and _player() != null and _player().global_position.distance_to(one.body.global_position) < 3.0:
		one.plan.left = float(rules().acts[act].seconds)
		_reach(one, act, _player())
		return
	if act == "contigo" and _player() != null and _player().global_position.distance_to(one.body.global_position) < 5.0:
		_treat(one)
		return
	elif act == "animal" and is_instance_valid(one.plan.get("animal")) and (one.plan.animal as Animal).state != Animal.State.PET and (one.plan.animal as Animal).can_pet():
		(one.plan.animal as Animal).pet(one.body)
	if float(one.plan.left) <= 0.0:
		_finish(one, act)


func _walk(one: Resident, act: String, delta: float) -> void:
	var me := one.body.global_position
	one.plan.moved += delta
	if float(one.plan.moved) > 5.0:
		if me.distance_to(one.plan.last) < 0.8:
			# A quien has llamado tú no se rinde: si no puede pasar, espera en la puerta.
			if bool(one.plan.get("hurry", false)) and _wait_at_door(one):
				return
			_drop(one, 30.0)
			return
		one.plan.last = me
		one.plan.moved = 0.0
	if bool(one.plan.get("porch", false)) and _player() != null and me.distance_to(_player().global_position) > 2.4:
		if bool(one.body.call("at_spot")):
			one.plan.stage = "espera"
			one.plan.left = float(rules().door_wait)
			one.called_until = 0.0
			one.body.call("engage", "plan", me, CityLayout.marker_position(GameData.city, "piso"))
		return
	if act in FOLLOW:
		var target := _target(one)
		if target == null or float(one.plan.age) > 110.0:
			_drop(one, 40.0)
			return
		if bool(one.plan.get("hurry", false)) and target == _player() and in_flat(target.global_position) and (Needs.flat_locked or _door_blocked(one)) and not in_flat(me) and me.distance_to(target.global_position) < 9.0 and _wait_at_door(one):
			return
		# Dentro del piso entra del todo, para no quedarse tapando la puerta.
		if me.distance_to(target.global_position) < (1.5 if bool(one.plan.get("hurry", false)) and in_flat(target.global_position) else 2.2):
			_reach(one, act, target)
			return
		if target.global_position.distance_to(one.plan.at) > 3.0:
			_go(one, target.global_position)
		return
	if bool(one.body.call("at_spot")):
		_settle_in(one, act)


func _target(one: Resident) -> Node3D:
	if str(one.plan.act) == "perseguir":
		var crimes := get_tree().get_first_node_in_group("crimes") as Crimes
		return crimes.job.body if crimes != null and not crimes.job.is_empty() and is_instance_valid(crimes.job.body) else null
	if str(one.plan.act) in ["saludar", "pedir"]:
		var player := _player()
		return player if player != null and str(player.get("mode")) == "foot" else null
	var other := by_id(str(one.plan.get("with", "")))
	if other == null or other.indoors or not is_instance_valid(other.body) or bool(other.body.get("riding")):
		return null
	return other.body


## Ha llegado a donde está la otra persona.
func _reach(one: Resident, act: String, target: Node3D) -> void:
	if act in ["saludar", "pedir"]:
		one.plan.stage = "estar"
		one.called_until = 0.0
		one.body.call("engage", "plan", one.body.global_position, target.global_position)
		var life := _life()
		if life != null:
			life.shout(one.body, str(rules().acts[act].say), 5.0)
		return
	if act == "perseguir":
		_drop(one, 30.0)
		(get_tree().get_first_node_in_group("crimes") as Crimes).tackled(one)
		return
	var other := by_id(str(one.plan.get("with", "")))
	if act == "mediar":
		_mediate(one, other)
		return
	if other == null or not bool(other.body.call("is_free")):
		_drop(one, 15.0)
		return
	other.plan = {}
	chat(one, other, "paces" if act == "disculparse" else "")
	one.plan = {}
	one.waits[act] = _now + 90.0


func _settle_in(one: Resident, act: String) -> void:
	one.plan.stage = "estar"
	var rig := one.body.call("rig") as NpcRealistic
	match act:
		"denunciarte":
			_report_player(one)
		"trabajar", "casa":
			one.indoors = true
			one.body.call("ride", true)
			one.body.visible = false
		"ayudar":
			one.body.set("facing", one.plan.at)
			if rig != null:
				rig.enter("Attend")
			tell("ayuda", one)
			_life().shout(one.body, str(rules().acts.ayudar.say), 6.0)
		"animal":
			if rig != null:
				rig.enter("Attend")
		"musica":
			one.body.set("facing", CityLayout.marker_position(GameData.city, "musico"))
			if residents.filter(func(other: Resident) -> bool: return str(other.plan.get("act", "")) == "musica" and str(other.plan.stage) == "estar").size() == 3:
				tell("musica", one)
		"comer", "contigo":
			if act == "comer" and _is_shop(one.plan.at):
				one.indoors = true
				one.body.call("ride", true)
				one.body.visible = false
				return
			one.body.set("facing", one.body.global_position + Vector3(0, 0, 3))
		"visitar":
			one.body.set("facing", one.plan.get("mira", Vector3.INF))
		"fuente":
			one.body.set("facing", Vector3(-30, 0, 40) if one.body.global_position.z < 100.0 else Vector3(-114, 0, 153))


## Un sitio de comer con puerta: entran, comen y salen.
func _is_shop(at: Vector3) -> bool:
	return (rules().places.comer as Array).any(func(pair: Array) -> bool: return pair.size() > 2 and Vector2(at.x - float(pair[0]), at.z - float(pair[1])).length() < 0.5)


func _finish(one: Resident, act: String) -> void:
	match act:
		"comer":
			one.needs.hambre = 6.0
			one.mood = minf(100.0, one.mood + 7.0)
		"musica", "fuente", "animal", "fiesta", "visitar":
			one.mood = minf(100.0, one.mood + 10.0)
			if act == "fiesta":
				one.needs.compania = 0.0
		"ayudar":
			one.mood = minf(100.0, one.mood + 5.0)
		"contigo":
			one.opinion = maxf(0.0, one.opinion - 10.0)
			tell("plantar", one)
	_drop(one, {"ayudar": 90.0, "curiosear": 60.0, "musica": 80.0, "fuente": 70.0, "visitar": 45.0, "animal": 90.0, "denunciarte": 240.0, "fiesta": 15.0}.get(act, 20.0))


func _time_to_leave(one: Resident, act: String) -> bool:
	var hour := GameClock.hour
	if act == "comer":
		return float(one.plan.left) <= 0.0
	if act == "trabajar":
		return hour >= float(one.shift[1]) or hour < float(one.shift[0]) - 0.1
	return one.needs.sueno < 12.0 and hour >= 7.0 and hour < 22.0


func _come_out(one: Resident) -> void:
	one.indoors = false
	one.body.call("ride", false)
	one.plan = {}
	one.waits["casa"] = _now + 60.0


# --- Entre ellos -------------------------------------------------------------

func _life() -> StreetLife:
	return get_tree().get_first_node_in_group("street_life") as StreetLife


## Conversación entre dos. El tema sale de cómo se llevan, no al azar.
func chat(a: Resident, b: Resident, subject: String = "") -> void:
	var life := _life()
	if life == null:
		return
	if subject == "":
		subject = subject_for(a, b)
	for one: Resident in [a, b]:
		# Se come hablando.
		if str(one.plan.get("act", "")) == "comer" and str(one.plan.get("stage", "")) == "estar":
			one.needs.hambre = 6.0
	life.introduce(a.body, b.body, subject, {"hecho": deed_line(a)})


func subject_for(a: Resident, b: Resident) -> String:
	var bond := minf(a.bond(b.id), b.bond(a.id))
	if bond < 25.0 or (bond < 38.0 and minf(a.mood, b.mood) < 45.0):
		return "discusion"
	var news := a.knows.filter(func(memory: Dictionary) -> bool: return not b.knows.any(func(known: Dictionary) -> bool: return known.hecho == memory.hecho))
	if not news.is_empty() and randf() < float(rules().rumor_chance):
		return "rumor"
	return "amigos" if bond > 68.0 and randf() < 0.6 else ""


func deed_line(one: Resident) -> String:
	return "" if one.knows.is_empty() else str(rules().deeds[one.knows.back().hecho].says)


## StreetLife avisa al acabar cada charla, también de las que surgen al cruzarse.
func chat_done(first: Node3D, second: Node3D, subject: String, completed: bool) -> void:
	var a := of(first)
	var b := of(second)
	if a == null or b == null or not completed:
		return
	talked.emit(subject)
	var before := minf(a.bond(b.id), b.bond(a.id))
	match subject:
		"discusion":
			_both(a, b, -14.0, -12.0)
			if minf(a.bond(b.id), b.bond(a.id)) < 14.0 and brawl.is_empty() and randf() < 0.7:
				start_brawl(a, b)
			else:
				tell("discusion", a, b)
				_call_peacemaker(a, b)
		"paces":
			a.bonds[b.id] = 58.0
			b.bonds[a.id] = 58.0
			_both(a, b, 0.0, 12.0)
			tell("paces", a, b)
		"rumor":
			_spread(a, b)
			_both(a, b, 3.0, 1.0)
		_:
			# No todos congenian: cuanto más distintos, más roce.
			var fit := affinity(a, b)
			_both(a, b, fit, clampf(fit, -2.0, 5.0))
			if before < 68.0 and minf(a.bond(b.id), b.bond(a.id)) >= 68.0:
				tell("amistad", a, b)
			if before < 92.0 and minf(a.bond(b.id), b.bond(a.id)) >= 92.0:
				tell("pareja", a, b)
	for one: Resident in [a, b]:
		one.needs.compania = maxf(0.0, one.needs.compania - 65.0)


## Lo que cambia el cariño tras una charla normal, de +9 a -13.
static func affinity(a: Resident, b: Resident) -> float:
	return 9.0 - (absf(float(a.traits.generoso) - float(b.traits.generoso)) + absf(float(a.traits.sociable) - float(b.traits.sociable))) * 13.0


func _both(a: Resident, b: Resident, bond: float, mood: float) -> void:
	a.adjust(b.id, bond)
	b.adjust(a.id, bond)
	a.mood = clampf(a.mood + mood, 0.0, 100.0)
	b.mood = clampf(b.mood + mood, 0.0, 100.0)


## Lo que se cuenta de ti pesa menos que lo que se ve.
func _spread(a: Resident, b: Resident) -> void:
	if a.knows.is_empty():
		return
	var memory: Dictionary = a.knows.back()
	b.learn(str(memory.hecho), false)
	b.opinion = clampf(b.opinion + float(rules().deeds[memory.hecho].seen) * float(rules().rumor_share), 0.0, 100.0)
	tell("rumor", a, b)


func _call_peacemaker(a: Resident, b: Resident) -> void:
	var best: Resident = null
	for one in residents:
		if one == a or one == b or not _around(one) or float(one.traits.generoso) < 0.55 or one.body.global_position.distance_to(a.body.global_position) > 30.0:
			continue
		if best == null or float(one.traits.generoso) > float(best.traits.generoso):
			best = one
	if best != null:
		begin(best, {"act": "mediar", "score": 90.0, "at": a.body.global_position, "with": a.id, "otro": b.id})


func _mediate(one: Resident, a: Resident) -> void:
	var b := by_id(str(one.plan.get("otro", "")))
	one.plan = {}
	one.body.call("disengage")
	if a == null or b == null:
		return
	_life().shout(one.body, str((rules().talks.mediacion as Array).pick_random()[0]), 5.0)
	a.bonds[b.id] = maxf(a.bond(b.id), 42.0)
	b.bonds[a.id] = maxf(b.bond(a.id), 42.0)
	one.mood = minf(100.0, one.mood + 8.0)
	tell("mediacion", one, a, b)


## Apunta en el diario del barrio algo que ha pasado sin que nadie lo mande.
func tell(kind: String, one: Resident, other: Resident = null, third: Resident = null) -> void:
	told.emit(kind, one, other, third)
	var line := str(rules().feed[kind]).replace("{yo}", one.name)
	line = line.replace("{el}", other.name if other != null else "").replace("{otro}", third.name if third != null else "")
	line = line.replace(" y I", " e I")
	if feed.slice(maxi(0, feed.size() - 4)).any(func(old: String) -> bool: return old.ends_with(line)):
		return
	feed.append("%s  %s" % [GameClock.clock_text(), line])
	if feed.size() > 40:
		feed.pop_front()
	happened.emit(line)


# --- Lo que saben de ti ------------------------------------------------------

func witness(deed: String, at: Vector3, victim: Node = null) -> void:
	var rule: Dictionary = rules().deeds[deed]
	var saw: Array = []
	var hurt: Resident = null
	for one in residents:
		if one.indoors or not is_instance_valid(one.body):
			continue
		var is_victim := victim != null and one.body == victim
		if is_victim or one.body.global_position.distance_to(at) <= float(rule.radius):
			one.opinion = clampf(one.opinion + float(rule.victim if is_victim else rule.seen), 0.0, 100.0)
			one.learn(deed, true)
			saw.append(one)
			if is_victim:
				hurt = one
	witnessed.emit(deed, saw, hurt)


func _on_casualty(victim: Node3D, by_player: bool) -> void:
	events.append({"at": victim.global_position, "kind": "caido", "left": 40.0, "body": victim})
	if by_player:
		witness("muerte", victim.global_position, victim)
	var one := of(victim)
	if one != null:
		one.set_meta("fate", "muerte_jugador" if by_player else "muerte")
		_drop(one, 0.0)
		replace(one)


## Quien llega después es otra persona: nadie la conoce y ella no sabe nada.
func replace(one: Resident) -> void:
	leaving.emit(one)
	one.knows = []
	one.opinion = float(rules().opinion.start)
	one.bonds = {}
	one.trade = ""
	one.about = ""
	one.hello = ""
	for other in residents:
		other.bonds.erase(one.id)
	one.name = _new_name(one)
	one.remove_meta("fate")
	moved_in.emit(one)


## Apunta una noticia que viene de otro sistema.
func news(line: String) -> void:
	feed.append("%s  %s" % [GameClock.clock_text(), line])
	if feed.size() > 40:
		feed.pop_front()


func _new_name(one: Resident) -> String:
	var pool: Array = GameData.residents["woman" if one.woman else "man"]
	var free := pool.filter(func(title: String) -> bool: return not residents.any(func(other: Resident) -> bool: return other.name == title))
	if free.is_empty():
		# Con todos los nombres cogidos se repite alguno, pero nunca el de quien se acaba de ir.
		free = pool.filter(func(title: String) -> bool: return title != one.name)
	return str(free.pick_random())


func _on_crime(crime_id: String, _seen: bool) -> void:
	var player := _player()
	if player != null and crime_id.contains("theft"):
		witness("robo", player.global_position)


## HILO hace algo raro: los curiosos van a mirar.
func _on_director(reply: Dictionary) -> void:
	var player := _player()
	if bool(reply.get("ok", false)) and str(reply.get("code", "")) != "" and player != null:
		events.append({"at": player.global_position - Basis(Vector3.UP, float(player.get("yaw"))).z * 6.0, "kind": "rareza", "left": 25.0})


# --- Contigo -----------------------------------------------------------------

## Conversación a partir de lo que de verdad le pasa. Tú sugieres; decide él o ella.
func beats_for(one: Resident) -> Array:
	var act := str(one.plan.get("act", "pasear"))
	var other := by_id(str(one.plan.get("with", "")))
	var opening := str(rules().acts[act].say).replace("{el}", other.name if other != null else "alguien")
	if one.opinion < float(rules().opinion.avoid):
		return [{"text": str(rules().answers.recelo).replace("{hecho}", deed_line(one)) if not one.knows.is_empty() else "Mira, prefiero que me dejes en paz.", "options": [
			{"say": "Lo siento. De verdad.", "reply": "Ya veremos. Con el tiempo.", "do": "perdon", "mood": -2, "feel": "culpa"},
			{"say": "Como quieras.", "reply": "Eso. Como quiera.", "mood": -3, "feel": "pena"}]}]
	if act == "saludar":
		opening = (rules().greetings as Array).pick_random()
		if one.opinion >= float(rules().opinion.gift) and one.gift_day != GameFlow.story.day:
			one.gift_day = GameFlow.story.day
			opening = (rules().gifts as Array).pick_random()
			Needs.hunger = minf(100.0, Needs.hunger + 25.0)
	elif one.hello != "" and act in ["pasear", "visitar", "fuente"]:
		opening = one.hello
	var list: Array = []
	var foe := by_id(one.rival())
	if act == "pedir" and foe != null:
		opening = "He discutido con %s y no me atrevo a dar el paso. ¿Le dices de mi parte que lo siento?" % foe.name
		list.append({"say": "Claro. Se lo digo yo.", "reply": "Gracias. Me quitas un peso de encima.", "do": "mensaje", "who": foe.id, "mood": 4, "feel": "ternura"})
	if messages.has(one.id):
		var sender := by_id(str(messages[one.id]))
		if sender != null:
			list.append({"say": "%s me ha pedido que te diga que lo siente." % sender.name, "reply": "¿Eso ha dicho? ... Dile que venga. No, voy yo.", "do": "entregar", "mood": 8, "feel": "orgullo", "diario": "Ayudé a %s y a %s a hacer las paces." % [sender.name, one.name]})
	list.append({"say": "¿Cómo estás?", "reply": str(rules().answers[one.state()]).replace("{el}", foe.name if foe != null else "alguien").replace("{hecho}", deed_line(one)), "do": "preguntar", "mood": 3, "feel": "calma"})
	list.append({"say": "¿Tomamos algo en el bar?", "reply": "¡Venga! Te espero allí." if accepts(one) else "Hoy no puedo, de verdad. Otro día.", "do": "quedar" if accepts(one) else "", "mood": 3, "feel": "ilusion"})
	if foe != null and list.size() < 4:
		list.append({"say": "¿Por qué no hablas con %s?" % foe.name, "reply": "Tienes razón. Voy ahora, antes de que se me pase." if one.opinion >= 48.0 else "No te metas en eso, anda.", "do": "animar" if one.opinion >= 48.0 else "", "who": foe.id, "mood": 2, "feel": "ternura"})
	var extra := society().talk_option(one) if society() != null else {}
	# Lo que corre prisa en su casa (una deuda, una riña) va antes que la charla de siempre.
	var urgent := not extra.is_empty() and str(extra.get("do", "")) in ["prestar", "paz_familias"]
	if urgent and list.size() < 4:
		list.append(extra)
	elif list.size() < 4 and one.about != "":
		list.append({"say": "¿A qué te dedicas?", "reply": one.about, "do": "preguntar", "mood": 3, "feel": "ternura"})
	elif list.size() < 4 and _place("musica", one.body.global_position) != Vector3.INF:
		list.append({"say": "Hay música junto a la fuente. Pásate.", "reply": "Pues mira, sí. Me hace falta." if one.opinion >= 45.0 else "Ya veré.", "do": "musica" if one.opinion >= 45.0 else "", "mood": 2, "feel": "alegria"})
	if not extra.is_empty() and not urgent and list.size() < 4:
		list.append(extra)
	return [{"text": opening, "options": list}]


func accepts(one: Resident) -> bool:
	var busy := str(one.plan.get("act", "")) in ["trabajar", "ayudar", "mediar", "casa"]
	return not busy and one.opinion + one.needs.compania * 0.3 >= 58.0


func answered(one: Resident, option: Dictionary) -> void:
	one.needs.compania = maxf(0.0, one.needs.compania - 25.0)
	match str(option.get("do", "")):
		"preguntar":
			one.opinion = minf(100.0, one.opinion + 6.0)
			one.mood = minf(100.0, one.mood + 4.0)
		"perdon":
			one.opinion = minf(100.0, one.opinion + 9.0)
		"mensaje":
			messages[str(option.who)] = one.id
			one.opinion = minf(100.0, one.opinion + 8.0)
		"entregar":
			var sender := by_id(str(messages.get(one.id, "")))
			messages.erase(one.id)
			one.learn("mensaje", true)
			one.opinion = minf(100.0, one.opinion + 10.0)
			if sender != null:
				sender.opinion = minf(100.0, sender.opinion + 16.0)
				one.bonds[sender.id] = 40.0
				one.set_meta("next", {"act": "disculparse", "score": 95.0, "at": sender.body.global_position, "with": sender.id})
		"quedar":
			one.opinion = minf(100.0, one.opinion + 3.0)
			one.set_meta("next", {"act": "contigo", "score": 95.0, "at": _place("comer", CityLayout.marker_position(GameData.city, "bar")), "with": ""})
		"animar":
			var foe := by_id(str(option.who))
			if foe != null:
				one.set_meta("next", {"act": "disculparse", "score": 95.0, "at": foe.body.global_position, "with": foe.id})
		"prestar", "paz_familias":
			society().answered(one, option)
		"musica":
			one.set_meta("next", {"act": "musica", "score": 80.0, "at": _place("musica", one.body.global_position), "with": ""})


## Se acaba la conversación y hace lo que haya decidido.
func talk_over(one: Resident) -> void:
	one.plan = {}
	if one.has_meta("next"):
		var next: Dictionary = one.get_meta("next")
		one.remove_meta("next")
		if (next.at as Vector3) != Vector3.INF and not one.indoors:
			begin(one, next)


func _treat(one: Resident) -> void:
	one.opinion = minf(100.0, one.opinion + 16.0)
	one.needs.hambre = 6.0
	one.mood = minf(100.0, one.mood + 14.0)
	Needs.hunger = minf(100.0, Needs.hunger + 20.0)
	Needs.mood = minf(100.0, Needs.mood + 10.0)
	GameFlow.story.feel("alegria")
	GameFlow.story.remember("Tomé algo en el bar con %s." % one.name)
	_life().shout(one.body, "¡Has venido! Siéntate, que invito yo.", 6.0)
	tell("quedada", one)
	_drop(one, 60.0)


## "Marta busca a Julián porque echa de menos hablar."
func describe(one: Resident) -> String:
	if is_instance_valid(one.body) and str(one.body.get("errand")) == "perdido":
		return "se ha perdido"
	if one.away:
		return one.cover if one.cover != "" else "nadie sabe por dónde anda"
	if one.plan.is_empty():
		return "se lo está pensando"
	var act := str(one.plan.act)
	if one.indoors:
		return {"trabajar": "está trabajando", "comer": "está comiendo"}.get(act, "está en casa")
	var other := by_id(str(one.plan.get("with", "")))
	return str(rules().acts[act].doing).replace("{el}", other.name if other != null else "alguien")


func reason(one: Resident) -> String:
	return "" if one.plan.is_empty() or one.indoors else str(rules().acts[str(one.plan.act)].why)


func export_state() -> Dictionary:
	var out := {"people": {}, "messages": messages.duplicate(), "feed": feed.duplicate()}
	for one in residents:
		var state := one.export_state()
		state.name = one.name
		out.people[one.id] = state
	return out


func import_state(state: Dictionary) -> void:
	_pending = state
	if not residents.is_empty():
		_import(state)


func _import(state: Dictionary) -> void:
	if state.is_empty():
		return
	for id: String in state.get("people", {}):
		var one := by_id(id)
		if one != null:
			one.import_state(state.people[id])
			one.name = str(state.people[id].get("name", one.name))
	messages = (state.get("messages", {}) as Dictionary).duplicate()
	feed.assign(state.get("feed", []))
	_pending = {}


# --- Que siempre pase algo ---------------------------------------------------

## Dos que ya no se aguantan llegan a las manos. Dura poco, nadie muere y se les puede separar.
func start_brawl(a: Resident, b: Resident) -> bool:
	if not brawl.is_empty() or not _around(a) or not _around(b):
		return false
	a.plan = {}
	b.plan = {}
	var axis := b.body.global_position - a.body.global_position
	axis.y = 0.0
	axis = axis.normalized() if axis.length() > 0.1 else Vector3.RIGHT
	var middle := (a.body.global_position + b.body.global_position) * 0.5
	if CityLayout.on_carriageway(GameData.city, middle):
		var kerb := CityLayout.beside_road(GameData.city, middle, 1.8)
		middle = kerb.at
		axis = kerb.along
	a.body.call("engage", "pelea", middle - axis * 0.5, middle + axis)
	b.body.call("engage", "pelea", middle + axis * 0.5, middle - axis)
	brawl = {"a": a, "b": b, "left": 13.0, "beat": 1.0}
	tell("pelea", a, b)
	events.append({"at": middle, "kind": "pelea", "left": 14.0})
	_life().shout(a.body, str((rules().quarrel_blows as Array).pick_random()), 4.0)
	return true


func _run_brawl(delta: float) -> void:
	if brawl.is_empty():
		return
	var a: Resident = brawl.a
	var b: Resident = brawl.b
	var broken := [a, b].any(func(one: Resident) -> bool: return not is_instance_valid(one.body) or str(one.body.get("errand")) != "pelea")
	brawl.left -= delta
	brawl.beat -= delta
	if broken or float(brawl.left) <= 0.0:
		_end_brawl()
		var third := a if randf() < 0.5 else b
		if is_instance_valid(third.body) and not broken:
			(third.body.get("brain") as PedestrianBrain).flee_from((b if third == a else a).body.global_position, 4.0)
		_call_peacemaker(a, b)
		return
	if float(brawl.beat) <= 0.0:
		brawl.beat = randf_range(0.7, 1.3)
		var pair := [a, b]
		pair.shuffle()
		ArmAim.jab(pair[0].body.call("rig"))
		Sound.play_punch(pair[1].body.global_position)
		var hit := pair[1].body.call("rig") as NpcRealistic
		if hit != null:
			hit.play_once("Hit", 0.4)


func _end_brawl() -> void:
	for one: Resident in [brawl.a, brawl.b]:
		if is_instance_valid(one.body) and str(one.body.get("errand")) == "pelea":
			one.body.call("disengage")
	brawl = {}


func can_separate(player: Node3D) -> bool:
	return not brawl.is_empty() and is_instance_valid(brawl.a.body) and (brawl.a.body as Node3D).global_position.distance_to(player.global_position) < 3.2


func separate() -> void:
	var a: Resident = brawl.a
	var b: Resident = brawl.b
	_end_brawl()
	a.bonds[b.id] = 40.0
	b.bonds[a.id] = 40.0
	for one: Resident in [a, b]:
		one.opinion = minf(100.0, one.opinion + 12.0)
	tell("separar", a, b)
	GameFlow.story.feel("orgullo")
	GameFlow.story.remember("Separé a %s y a %s cuando se pegaban." % [a.name, b.name])


func start_party(host: Resident) -> void:
	party_left = float(rules().party.seconds)
	_party_day = GameFlow.story.day
	host.waits.erase("fiesta")
	tell("fiesta", host)
	_life().shout(host.body, str(rules().acts.fiesta.say), 6.0)


## Quien te vio hacer algo grave llama a la Guardia en cuanto te tiene cerca.
func _report_player(one: Resident) -> void:
	_life().shout(one.body, str(rules().acts.denunciarte.say), 6.0)
	tell("denuncia", one)
	Wanted.set_level(maxi(Wanted.level, 2))


func _near(radius: float) -> Array:
	var player := _player()
	return residents.filter(func(one: Resident) -> bool: return _around(one) and one.body.global_position.distance_to(player.global_position) < radius)


## Verdadero si ya hay algo que mirar cerca.
func lively() -> bool:
	var crimes := get_tree().get_first_node_in_group("crimes") as Crimes
	var threat := get_tree().get_first_node_in_group("threat") as Threat
	return not brawl.is_empty() or party_left > 0.0 or crimes != null and crimes.busy() or threat != null and not threat.phase in ["espera", "resuelto"]


## Si lleva un rato sin pasar nada a tu alrededor, a alguien de cerca se le ocurre algo.
func _run_pulse(delta: float) -> void:
	party_left = maxf(0.0, party_left - delta)
	_pulse -= delta
	if _pulse > 0.0 or GameClock.frozen or not GameFlow.story.active or GameFlow.story.busy():
		return
	_pulse = randf_range(float(rules().pulse_seconds[0]), float(rules().pulse_seconds[1]))
	if not lively() and pulse() == "":
		_pulse = 4.0


## Devuelve qué ha empezado, o vacío si no había con quién.
func pulse() -> String:
	var player := _player()
	if player == null or str(player.get("mode")) != "foot":
		return ""
	var close := _near(float(rules().pulse_radius))
	if close.is_empty():
		return ""
	close.shuffle()
	var ideas := ["riña", "amigos", "saludo", "robo", "fiesta", "animal"]
	ideas.erase(_last_pulse)
	ideas.shuffle()
	for idea: String in ideas:
		if _try_idea(idea, close, player):
			_last_pulse = idea
			return idea
	return ""


func _try_idea(idea: String, close: Array, player: Node3D) -> bool:
	match idea:
		"riña", "amigos":
			var best: Array = []
			for i in close.size():
				for j in range(i + 1, close.size()):
					var a: Resident = close[i]
					var b: Resident = close[j]
					if a.body.global_position.distance_to(b.body.global_position) > 20.0:
						continue
					var bond := minf(a.bond(b.id), b.bond(a.id))
					if best.is_empty() or (bond < float(best[2]) if idea == "riña" else bond > float(best[2])):
						best = [a, b, bond]
			if best.is_empty():
				return false
			if idea == "riña":
				if float(best[2]) > 48.0:
					return false
				if float(best[2]) < 20.0:
					return start_brawl(best[0], best[1])
				chat(best[0], best[1], "discusion")
			else:
				chat(best[0], best[1])
			return true
		"saludo":
			for one: Resident in close:
				if one.opinion >= 45.0:
					_greet_after = 0.0
					one.waits.erase("saludar")
					return begin(one, {"act": "pedir" if one.rival() != "" and not messages.has(one.rival()) else "saludar", "score": 70.0, "at": player.global_position, "with": ""})
			return false
		"robo":
			var crimes := get_tree().get_first_node_in_group("crimes") as Crimes
			return crimes != null and crimes.enabled and crimes._quiet() and not crimes.busy() and crimes._settled and crimes.start_theft()
		"fiesta":
			var hours: Array = rules().party.hours
			if _party_day == GameFlow.story.day or GameClock.hour < float(hours[0]) or GameClock.hour > float(hours[1]):
				return false
			start_party(close[0])
			return true
		"animal":
			for one: Resident in close:
				for node in get_tree().get_nodes_in_group("animal"):
					var animal := node as Animal
					if animal.can_pet() and animal.global_position.distance_to(one.body.global_position) < 24.0:
						return begin(one, {"act": "animal", "score": 60.0, "at": animal.global_position, "with": "", "animal": animal})
	return false


## La gente piensa en voz alta cuando pasas cerca: así se nota qué lleva cada cual en la cabeza.
func _run_murmurs(delta: float) -> void:
	_murmur -= delta
	if _murmur > 0.0 or GameFlow.story.busy():
		return
	_murmur = randf_range(float(rules().murmur_seconds[0]), float(rules().murmur_seconds[1]))
	var close := _near(15.0)
	if close.is_empty() or _life() == null:
		return
	var one: Resident = close.pick_random()
	_life().shout(one.body, murmur(one), 3.6)


func murmur(one: Resident) -> String:
	var lines: Dictionary = rules().murmurs
	var act := str(one.plan.get("act", ""))
	var pool: Array = lines[act] if lines.has(act) and randf() < 0.6 else lines[one.state()]
	var other := by_id(str(one.plan.get("with", "")))
	return str(pool.pick_random()).replace("{el}", other.name if other != null else "esa gente")


## Lo que pide HILO a la gente. Es un empujón: después cada cual sigue a lo suyo.
func asked(what: String, name: String = "") -> bool:
	var player := _player()
	if player == null or not map.ready:
		return false
	if what == "vecino":
		return _call_resident(name, player)
	# Quien esté en casa o trabajando también se asoma.
	var close := _outside(player, 90.0)
	match what:
		"fiesta":
			if close.is_empty():
				return false
			start_party(close[0])
			for one: Resident in close.slice(0, int(rules().party.guests)):
				one.waits.erase("fiesta")
				var spot := _place("fiesta", one.body.global_position)
				if spot != Vector3.INF:
					begin(one, {"act": "fiesta", "score": 95.0, "at": spot, "with": ""})
			return true
		"gente":
			var came := 0
			for one: Resident in close.slice(0, 9):
				var turn := randf() * TAU
				var spot := map.snap(player.global_position + Vector3(cos(turn), 0, sin(turn)) * randf_range(4.0, 10.0))
				if spot != Vector3.INF and begin(one, {"act": "pasear", "score": 80.0, "at": spot, "with": ""}):
					came += 1
			return came > 0
		"rina", "pareja":
			if close.size() < 2:
				return false
			var a: Resident = close[0]
			var b: Resident = close[1]
			_bring(a, player, 22.0, 14.0, 0.0)
			b.body.global_position = a.body.global_position + Vector3(1.6, 0, 0)
			_pin(a, 30.0)
			if what == "rina":
				a.bonds[b.id] = 6.0
				b.bonds[a.id] = 6.0
				return start_brawl(a, b)
			a.bonds[b.id] = 96.0
			b.bonds[a.id] = 96.0
			tell("pareja", a, b)
			chat(a, b, "amigos")
			return true
		"sorpresa":
			return pulse() != ""
	return false


func _outside(player: Node3D, radius: float) -> Array:
	for one in residents:
		if one.indoors and not one.away and one.body.global_position.distance_to(player.global_position) < radius:
			_come_out(one)
			one.needs.sueno = minf(one.needs.sueno, 50.0)
	var close := _near(radius)
	close.sort_custom(func(a: Resident, b: Resident) -> bool: return a.body.global_position.distance_squared_to(player.global_position) < b.body.global_position.distance_squared_to(player.global_position))
	return close


func _call_resident(name: String, player: Node3D) -> bool:
	for one in residents:
		if one.name != name or one.away:
			continue
		if one.indoors:
			_come_out(one)
		if not _around(one):
			one.plan = {}
			if not bool(one.body.call("is_free")):
				return false
		one.opinion = maxf(one.opinion, 45.0)
		# Aparece a tu espalda si está lejos, y viene a paso ligero.
		_bring(one, player, 30.0, 16.0, PI)
		_pin(one, 60.0)
		one.called_until = _now + 60.0
		return _come_to(one, player)
	return false


## Viene por su cuenta a contarte algo. Falso si ahora no puede.
func come_and_tell(one: Resident) -> bool:
	var player := _player()
	if player == null or one.away or not bool(one.body.call("is_free")):
		return false
	_bring(one, player, 45.0, 24.0, 0.0)
	_pin(one, 40.0)
	one.called_until = _now + 40.0
	return _come_to(one, player)


func _come_to(one: Resident, player: Node3D) -> bool:
	return begin(one, {"act": "saludar", "score": 130.0, "at": player.global_position, "with": "", "hurry": true})


## Acerca a alguien que está a más de `far` metros. `turn` es la dirección respecto a donde miras: 0 delante, PI detrás.
func _bring(one: Resident, player: Node3D, far: float, gap: float, turn: float) -> void:
	if one.body.global_position.distance_to(player.global_position) <= far:
		return
	for extra: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, PI]:
		var way := Vector3.FORWARD.rotated(Vector3.UP, float(player.get("yaw")) + turn + extra)
		var spot := map.snap(player.global_position + way * gap)
		if spot != Vector3.INF and not map.path(spot, player.global_position).is_empty():
			one.body.global_position = spot
			return


func _pin(one: Resident, seconds: float) -> void:
	var events_node := get_tree().get_first_node_in_group("world_events")
	if events_node != null:
		events_node.call("pin", one.body, seconds)


# --- Visitas al piso ---------------------------------------------------------

func in_flat(at: Vector3) -> bool:
	var home := CityLayout.marker_position(GameData.city, "piso")
	return home != Vector3.ZERO and absf(at.x - home.x) < 3.2 and absf(at.z - home.z) < 2.5


## Hay otra persona ocupando el hueco de la puerta.
func _door_blocked(one: Resident) -> bool:
	var door := CityLayout.marker_position(GameData.city, "piso") + Vector3(3.2, 0, 0)
	return residents.any(func(other: Resident) -> bool: return other != one and not other.indoors and is_instance_valid(other.body) and str(other.plan.get("stage", "")) != "ir" and other.body.global_position.distance_to(door) < 1.3)


## No puede pasar: se queda a un lado de la entrada y te avisa.
func _wait_at_door(one: Resident) -> bool:
	var player := _player()
	if player == null or bool(one.plan.get("porch", false)) or not in_flat(player.global_position):
		return false
	var home := CityLayout.marker_position(GameData.city, "piso")
	var side := 1.6 if one.body.global_position.z > home.z else -1.6
	var spot := map.snap(home + Vector3(5.0, 0, side))
	one.plan.porch = true
	if spot == Vector3.INF or map.path(one.body.global_position, spot).is_empty():
		return false
	_go(one, spot)
	EventBus.toast_requested.emit(str(rules().door_line) % one.name)
	return true


## Hay un vecino parado delante del jugador para hablar con él.
func waiting_for(player: Node3D) -> bool:
	return residents.any(func(one: Resident) -> bool: return str(one.plan.get("act", "")) in ["saludar", "pedir"] and str(one.plan.get("stage", "")) == "estar" and is_instance_valid(one.body) and one.body.global_position.distance_to(player.global_position) < 2.6)
