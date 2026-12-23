class_name Threat
extends Node
## Dos atacantes que se cruzan en la vida libre. Se les puede oír, denunciar o parar; el juego decide el resto.
## No hay causa, bandera ni preparación: solo lo que ve y puede hacer un ciudadano.

## espera, reunion, mecha, guardia, civiles, resuelto
var phase := "espera"
var enabled := true
var heard := false
var plotters: Array[Combatant] = []
var guards: Array[Combatant] = []
var people: Array[Resident] = []
var fate := ""
var helped := false
var fallen_guards := 0
var fallen_people := 0
var _left := 0.0
var _line := -1
var _talk: Array = []
var _names: Array[String] = []
var _hunted: Array[Combatant] = []
var _think := 0.0
var _relief := 0.0
var _over := false


func _ready() -> void:
	add_to_group("threat")
	_left = _span("first_seconds")
	EventBus.casualty.connect(_on_casualty)
	EventBus.game_loaded.connect(stand_down)


static func rules() -> Dictionary:
	return GameData.threat


static func _span(key: String) -> float:
	return randf_range(float(rules()[key][0]), float(rules()[key][1]))


func town() -> Neighbors:
	return get_tree().get_first_node_in_group("neighbors") as Neighbors


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _say(key: String, one: String = "", other: String = "") -> String:
	return str(rules().text[key]).replace("{uno}", one).replace("{otro}", other).replace(" y I", " e I")


func _tell(line: String) -> void:
	EventBus.toast_requested.emit(line)
	town().news(line)


func _process(delta: float) -> void:
	tick(delta)


## Solo hay acción en la vida libre: los tres días de historia se respetan.
func _allowed() -> bool:
	var story := GameFlow.story
	return enabled and story.active and not story.scripted() and town() != null and town().map.ready and not GameClock.frozen


func tick(delta: float) -> void:
	if _over:
		return
	# La Guardia pasea siempre; el peligro, solo en la vida libre.
	if GameFlow.story.active and town() != null and town().map.ready and not GameClock.frozen:
		_keep_guards(delta)
	if not _allowed():
		return
	_left -= delta
	match phase:
		"espera":
			if _left <= 0.0 and not GameFlow.story.busy() and not start():
				_left = 10.0
		"reunion":
			_meeting()
		"mecha":
			_chase_suspects()
			if _left <= 0.0:
				_fuse_ends()
		"guardia", "civiles":
			_think -= delta
			if _think <= 0.0:
				_think = 0.4
				_battle()
		"resuelto":
			if _left <= 0.0:
				phase = "espera"
				_left = _span("every_seconds")


# --- Guardia de barrio -------------------------------------------------------

func _keep_guards(delta: float) -> void:
	guards = guards.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.alive())
	# Durante el ataque no llegan refuerzos: por eso importa avisar antes.
	if phase in ["guardia", "civiles"] or guards.size() >= int(rules().guards):
		return
	_relief -= delta
	if _relief > 0.0:
		return
	_relief = 0.2 if fallen_guards == 0 else float(rules().guard_return_seconds)
	var posts: Array = rules().guard_posts
	for pair: Array in posts:
		var at := Vector3(float(pair[0]), 0.2, float(pair[1]))
		if guards.any(func(one: Combatant) -> bool: return one.post.distance_to(at) < 1.0):
			continue
		var one := Combatant.new()
		one.side = "guard"
		one.post = at
		one.ward = self
		one.position = town().map.snap(at) + Vector3.UP * 0.1
		get_parent().add_child(one)
		one.fell.connect(_guard_down)
		guards.append(one)
		return


## Dos patrullas cambian la ronda y se acercan.
func come_here(at: Vector3) -> bool:
	var free := guards.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.alive() and one.mode == "calma")
	if free.is_empty() or fighting():
		return false
	free.sort_custom(func(a: Combatant, b: Combatant) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	for guard: Combatant in free.slice(0, 2):
		guard.post = at
		guard._goal = at
		guard._left = 12.0
	return true


func _guard_down(_who: Combatant, by_player: bool) -> void:
	if not by_player:
		fallen_guards += 1


func _on_casualty(victim: Node3D, by_player: bool) -> void:
	if phase in ["guardia", "civiles"] and not by_player and not victim is Combatant:
		fallen_people += 1


# --- La conversación ---------------------------------------------------------

## Dos vecinos cualesquiera. Sus cuerpos pasan a este sistema; su ficha queda aparte.
func start(alone: Resident = null) -> bool:
	var player := _player()
	var crimes := get_tree().get_first_node_in_group("crimes") as Crimes
	if player == null or str(player.get("mode")) != "foot" or Wanted.level > 0 or crimes != null and crimes.busy():
		return false
	var pool := town().residents.filter(func(one: Resident) -> bool: return not one.indoors and not one.away and is_instance_valid(one.body) and bool(one.body.call("is_free")))
	pool.sort_custom(func(a: Resident, b: Resident) -> bool: return a.body.global_position.distance_squared_to(player.global_position) < b.body.global_position.distance_squared_to(player.global_position))
	var pick: Array = [alone] if alone != null else pool.slice(1, 3)
	if alone == null and pick.size() < 2:
		return false
	var spot := _meeting_point(player.global_position)
	if spot == Vector3.INF:
		return false
	people.clear()
	plotters.clear()
	_names.clear()
	_hunted.clear()
	heard = false
	helped = false
	fate = ""
	fallen_guards = 0
	fallen_people = 0
	_line = -1
	for i in pick.size():
		var one: Resident = pick[i]
		people.append(one)
		_names.append(one.name)
		plotters.append(_embody(one))
		plotters[i].walk_to(town().map.snap(spot + Vector3(0.7 if i == 0 else -0.7, 0, 0)))
	if alone != null:
		_attack("venganza" if randf() < 0.5 else "adelanta")
		return true
	_talk = (rules().talks as Array).pick_random()
	phase = "reunion"
	_left = float(rules().meet_seconds)
	return true


func _meeting_point(from: Vector3) -> Vector3:
	for _try in 14:
		var turn := randf() * TAU
		var at := from + Vector3(cos(turn), 0, sin(turn)) * _span("meet_distance")
		var spot := town().map.snap(at)
		if spot != Vector3.INF and spot.distance_to(at) < 1.0 and not CityLayout.on_carriageway(GameData.city, spot) and not town().map.path(from, spot).is_empty():
			return spot
	return Vector3.INF


func _embody(one: Resident) -> Combatant:
	var body := Combatant.embody(one, "attacker", rules().attacker, self)
	body.fell.connect(func(who: Combatant, by_player: bool) -> void: _out(who, "down", by_player))
	return body


func _meeting() -> void:
	if plotters.any(func(one: Combatant) -> bool: return not one.arrived()):
		if _line < 0 and _left > 0.0:
			return
	if _line < 0:
		_left = 0.0
	if _left > 0.0:
		return
	_line += 1
	var life := get_tree().get_first_node_in_group("street_life") as StreetLife
	if _line >= _talk.size():
		phase = "mecha"
		_left = _span("fuse_seconds")
		for one in plotters:
			if one.rig() != null:
				one.rig().release()
		_stroll_apart()
		if heard:
			_tell(_say("heard", _names[0], _names[1]))
		return
	_left = float(rules().line_seconds)
	var speaker := plotters[_line % 2]
	var listener := plotters[(_line + 1) % 2]
	for one in plotters:
		one.mode = "quieto"
	speaker._face(listener.global_position - speaker.global_position, 1.0)
	listener._face(speaker.global_position - listener.global_position, 1.0)
	if speaker.rig() != null:
		speaker.rig().enter("Talk")
	if listener.rig() != null:
		listener.rig().release()
	if life != null:
		life.shout(speaker, str(_talk[_line]), float(rules().line_seconds) - 0.2)
	if _player().global_position.distance_to(speaker.global_position) <= float(rules().hear_distance):
		# Lo que se oye de cerca se lee también abajo: nadie debe perderse la pista.
		EventBus.toast_requested.emit("%s: «%s»" % [speaker.display, _talk[_line]])
		heard = heard or _line >= 1


## Se separan y se acercan a la Guardia con disimulo.
func _stroll_apart() -> void:
	for i in plotters.size():
		var target := _nearest_guard(plotters[i].global_position, i)
		if target != null:
			plotters[i].walk_to(town().map.snap(target.global_position + Vector3(12.0 if i == 0 else -12.0, 0, 0)))


func _nearest_guard(at: Vector3, skip: int = 0) -> Combatant:
	var list := guards.filter(func(one: Combatant) -> bool: return one.alive())
	list.sort_custom(func(a: Combatant, b: Combatant) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	return null if list.is_empty() else list[mini(skip, list.size() - 1)]


func _fuse_ends() -> void:
	if _hunted.is_empty() and randf() < float(rules().neighbor_reports):
		var brave := town().residents.filter(func(one: Resident) -> bool: return not one.away and not one.indoors and float(one.traits.valiente) > 0.6)
		if not brave.is_empty():
			var witness: Resident = brave.pick_random()
			_tell(str(rules().text.neighbor).replace("{vecino}", witness.name))
			_hunt([plotters[0]])
			_left = 30.0
			return
	_attack("")


# --- Denunciar ---------------------------------------------------------------

## Lo que se puede contar por teléfono depende de lo que se ha oído.
func call_guard() -> void:
	var box := get_tree().get_first_node_in_group("dialog_box") as DialogBox
	if box == null or box.is_open():
		return
	if phase in ["espera", "resuelto"] or plotters.is_empty():
		EventBus.toast_requested.emit(str(rules().text.calm))
		return
	if not heard and not phase in ["guardia", "civiles"]:
		EventBus.toast_requested.emit(str(rules().text.nothing))
		return
	var suspects := _standing()
	var says: Array = suspects.map(func(one: Combatant) -> String: return "Es %s. Va a atacar." % one.display)
	if suspects.size() > 1:
		says.append("Son dos. Vayan a por los dos.")
	says.append("Nada. Me he confundido.")
	box.ask("Guardia de Solera, dígame. ¿A quién ha visto?", says, func(index: int) -> void:
		if index < suspects.size():
			report([suspects[index]])
		elif suspects.size() > 1 and index == suspects.size():
			report(suspects))


func report(who: Array) -> void:
	helped = true
	who = who.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.alive())
	if who.is_empty():
		return
	EventBus.toast_requested.emit(_say("sent", who[0].display) if who.size() == 1 else str(rules().text.sent_both))
	if phase in ["reunion", "mecha"]:
		phase = "mecha"
		_left = maxf(_left, 40.0)
		_hunt(who)


func _hunt(who: Array) -> void:
	for one: Combatant in who:
		if not _hunted.has(one):
			_hunted.append(one)
	var free := guards.duplicate()
	for i in _hunted.size() * 2:
		if free.is_empty():
			return
		var target := _hunted[i % _hunted.size()]
		free.sort_custom(func(a: Combatant, b: Combatant) -> bool: return a.global_position.distance_squared_to(target.global_position) < b.global_position.distance_squared_to(target.global_position))
		var one: Combatant = free.pop_front()
		one.foe = target


## Los guardias llegan andando rápido. Al alcanzarlo, se entrega o se resiste.
func _chase_suspects() -> void:
	for guard in guards:
		var target := guard.foe as Combatant
		if target == null or not is_instance_valid(target) or not target.alive():
			if guard.mode == "huye":
				guard.mode = "calma"
			guard.foe = null
			continue
		if guard.global_position.distance_to(target.global_position) > float(rules().arrest_reach):
			if guard.mode != "huye" or guard._goal.distance_to(target.global_position) > 2.0:
				guard.walk_to(target.global_position, "huye")
			continue
		guard.mode = "calma"
		guard.foe = null
		if randf() < float(rules().resists):
			_tell(_say("resists", target.display))
			_attack("")
		else:
			target.surrender()
			_out(target, "caught", false)
		return


# --- El segundo --------------------------------------------------------------

func _standing() -> Array[Combatant]:
	return plotters.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.alive())


func other_name() -> String:
	var left := _standing()
	return "" if left.is_empty() else left[0].display


## Uno está fuera de juego. El juego elige qué hace el que queda.
func _out(who: Combatant, how: String, by_player: bool) -> void:
	helped = helped or by_player
	_tell(_say(how, who.display))
	if how == "caught":
		get_tree().create_timer(12.0, false).timeout.connect(func() -> void:
			if is_instance_valid(who):
				who.queue_free())
	var left := _standing()
	if left.is_empty():
		_won()
		return
	if fate != "" or people.size() < 2:
		return
	choose_fate(_pick_fate())


func _pick_fate() -> String:
	var fates: Dictionary = rules().fates
	var total := 0.0
	for id: String in fates:
		total += _weight(id)
	var roll := randf() * total
	for id: String in fates:
		roll -= _weight(id)
		if roll <= 0.0:
			return id
	return "adelanta"


## Solo se venga de ti si has tenido algo que ver; solo lo cazan si queda quien lo haga.
func _weight(id: String) -> float:
	if id == "venganza" and not helped or id == "a_la_vez" and guards.is_empty():
		return 0.0
	return float(rules().fates[id].weight)


func choose_fate(id: String) -> void:
	fate = id
	var left := _standing()
	if left.is_empty():
		return
	var other := left[0]
	_tell(_say("keeps", "", other.display) if id == "adelanta" and fighting() else str(rules().fates[id].line).replace("{otro}", other.display))
	match id:
		"adelanta", "venganza":
			_attack(id)
		"huye":
			phase = "guardia"
			_left = float(rules().flee_seconds)
			var far := town().map.snap(Vector3(-160 if other.global_position.x < -20.0 else 125, 0, other.global_position.z))
			other.walk_to(far if far != Vector3.INF else other.global_position + Vector3(40, 0, 0), "huye")
		"entrega", "a_la_vez":
			other.surrender()
			_out(other, "caught", false)


# --- El ataque ---------------------------------------------------------------

func _attack(how: String) -> void:
	if how != "":
		fate = how
	if not fighting():
		phase = "guardia"
		EventBus.toast_requested.emit(str(rules().text.attack))
		# Que quedarse sin balas de otro día no decida la partida.
		var player := _player()
		if player != null:
			player.set("ammo_reserve", maxi(int(player.get("ammo_reserve")), GameData.integer("player.pistol_reserve", 12)))
	_think = 0.0
	for one in _standing():
		one.mode = "lucha"
	for guard in guards:
		guard.mode = "lucha"


## A golpes o a tiros antes de tiempo: se acabó el disimulo.
func provoked(who: Combatant, by_player: bool, _from: Vector3) -> void:
	if who.side != "attacker":
		return
	helped = helped or by_player
	if phase in ["reunion", "mecha"]:
		_attack("")
	if by_player:
		who.set_meta("grudge", true)


func _battle() -> void:
	var left := _standing()
	if left.is_empty():
		return
	var standing := guards.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.alive())
	if standing.is_empty() and phase == "guardia":
		phase = "civiles"
		_tell(str(rules().text.civil))
	for guard: Combatant in standing:
		guard.mode = "lucha"
		guard.foe = _closest(guard, left)
	for one in left:
		if one.mode == "huye":
			if one.arrived() or _left <= 0.0:
				_escape(one)
			continue
		one.mode = "lucha"
		one.foe = target_for(one, standing)


func target_for(one: Combatant, standing: Array) -> Node3D:
	var player := _player()
	var reachable := player != null and str(player.get("mode")) != "transit" and float(player.get("health")) > 0.0
	var gap := one.global_position.distance_to(player.global_position) if player != null else INF
	if reachable and (fate == "venganza" or one.has_meta("grudge") or gap < float(rules().player_notice) and one.sees(player)):
		return player
	if not standing.is_empty():
		return _closest(one, standing)
	var alive := get_tree().get_nodes_in_group("npc").filter(func(node: Node) -> bool: return node.has_method("follow") and float(node.get("health")) > 0.0)
	var victim := _closest(one, alive)
	# Cuando ya no queda nadie más, solo quedas tú.
	return victim if victim != null else (player if reachable else null)


func _closest(one: Node3D, list: Array) -> Node3D:
	var best: Node3D = null
	for node: Node3D in list:
		if best == null or node.global_position.distance_squared_to(one.global_position) < best.global_position.distance_squared_to(one.global_position):
			best = node
	return best


func _escape(one: Combatant) -> void:
	_tell(_say("escaped", one.display))
	var who := _resident_of(one)
	plotters.erase(one)
	# Conserva cara y nombre: quien vuelva será la misma persona.
	one.give_back(who)
	_restore([who])
	_end()
	if who == null:
		return
	# Vuelve a por más, sin compañía.
	get_tree().create_timer(_span("return_seconds"), false).timeout.connect(func() -> void:
		if phase in ["espera", "resuelto"] and _allowed() and not who.away and not who.indoors and is_instance_valid(who.body) and who.body.is_inside_tree() and start(who):
			_tell(_say("back", who.name)))


func _resident_of(body: Combatant) -> Resident:
	for one in people:
		if one.name == body.display:
			return one
	return null


func _won() -> void:
	_tell(str(rules().text.won_you if helped else rules().text.won))
	if helped:
		for one in town().residents:
			if not one.away:
				one.opinion = minf(100.0, one.opinion + float(rules().thanks))
		GameFlow.story.feel("orgullo")
		GameFlow.story.remember("Ayudé a parar a %s. El barrio está a salvo." % " y a ".join(_names))
	_restore([])
	_end()


func _end() -> void:
	phase = "resuelto"
	_left = 12.0
	for guard in guards:
		if is_instance_valid(guard) and guard.alive():
			guard.foe = null
			guard._hold_gun(false)
			guard.mode = "calma"


## Quien cae o acaba detenido deja su casa a otra persona. Quien escapa sigue siendo quien era.
func _restore(same: Array) -> void:
	for one in people:
		if not one.away:
			continue
		one.away = false
		if not is_instance_valid(one.body):
			continue
		if not same.has(one):
			town().replace(one)
		one.body.call("ride", false)
		one.body.call("_newcomer", one.home)


func stand_down() -> void:
	for one in plotters:
		if is_instance_valid(one):
			one.queue_free()
	plotters.clear()
	_restore(people)
	_end()
	phase = "espera"
	_left = _span("first_seconds")


# --- Para el resto del juego -------------------------------------------------

func fighting() -> bool:
	return phase in ["guardia", "civiles"]


## Defenderse de ellos no es delito, si ya se sabe quiénes son.
func excuses() -> bool:
	return fighting() or heard and phase == "mecha"


func hint() -> String:
	var left := _standing()
	match phase:
		"mecha":
			return _say("hint_heard", _names[0], _names[1]) if heard and left.size() > 1 else ""
		"guardia":
			return _say("hint_hunt", "", left[0].display) if left.size() == 1 else str(rules().text.hint_guard)
		"civiles":
			return str(rules().text.hint_civil)
	return ""


## Solo se ven en el mapa si los has oído o ya han empezado.
func markers() -> Array:
	return _standing().map(func(one: Combatant) -> Vector3: return one.global_position) if excuses() else []


## Verdadero si esta muerte acaba la partida.
func game_over() -> bool:
	if not fighting() or _over:
		return false
	_over = true
	var box := get_tree().get_first_node_in_group("dialog_box") as DialogBox
	var lines: Array = (rules().over as Array).map(func(line: String) -> String:
		return line.replace("{guardias}", str(fallen_guards)).replace("{vecinos}", str(fallen_people)).replace("{dias}", str(GameFlow.story.day)))
	for one in _standing() + guards:
		if is_instance_valid(one):
			one.set_physics_process(false)
	if box != null:
		box.narrate.call_deferred(lines, restart)
	return true


func restart() -> void:
	GameFlow.story.reset()
	Wanted.reset()
	get_tree().reload_current_scene.call_deferred()
