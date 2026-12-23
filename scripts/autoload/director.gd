extends Node
## HILO Director: la propuesta entra, el juego decide. Lista cerrada en data/director.json.
## Orden fijo: seguridad, lectura, validación, ejecución y consecuencia.

signal answered(reply: Dictionary)

var safety := DirectorSafety.new()
var ai := LocalAI.new()
var universe := "realismo"
var chaos := 0.0
var facts: Array[Dictionary] = []
var job: Dictionary = {}
var now := 0.0
var _ready_at := 0.0
var _pending: Array[Dictionary] = []
var _next_event := INF


func _ready() -> void:
	safety.restore()
	add_child(ai)
	ai.finished.connect(_on_ai)
	reset()
	EventBus.mission_completed.connect(_on_mission_done)
	EventBus.mission_failed.connect(_on_mission_done)


func _process(delta: float) -> void:
	advance(delta)


func reset() -> void:
	universe = str(GameData.director.get("default_universe", "realismo"))
	chaos = 0.0
	facts.clear()
	_pending.clear()
	ai.cancel()
	_drop_job()
	now = 0.0
	_ready_at = 0.0
	_next_event = INF


func advance(delta: float) -> void:
	now += delta
	chaos = maxf(0.0, chaos - float(_universe().get("decay_per_minute", 6.0)) * delta / 60.0)
	for i in range(_pending.size() - 1, -1, -1):
		if now >= float(_pending[i].at):
			var item := _pending[i]
			_pending.remove_at(i)
			_play(item)
	_drive_chaos()


# --- Petición ----------------------------------------------------------------

func ask(raw: String) -> Dictionary:
	var phrase := raw.left(int(GameData.director.get("max_chars", 140)))
	if phrase.strip_edges() == "":
		return {}
	# La ayuda real va primero, incluso con el Director suspendido.
	var care := DirectorSafety.help(phrase)
	if care != "":
		return _answer(false, "", care)
	var clock := Time.get_unix_time_from_system()
	if safety.suspended(clock):
		return _answer(false, safety.code, safety.status(clock))
	var rejected := safety.review(phrase, clock)
	if not rejected.is_empty():
		return _answer(false, str(rejected.code), str(rejected.text))
	if ai.busy:
		return _answer(false, "", _text("thinking"))
	var proposals := DirectorReader.read_all(phrase)
	var proposal := proposals[0]
	# Lo que ya se entiende no espera a la IA. Solo se le consulta lo desconocido.
	if str(proposal.kind) == "unknown" and ai.ask(phrase):
		return _answer(true, "", _text("thinking"))
	var reply := submit(proposal)
	# El resto de la misma frase no espera el descanso entre peticiones.
	for i in range(1, proposals.size()):
		if not bool(reply.get("ok", false)):
			break
		_ready_at = now
		var next := submit(proposals[i])
		reply = _answer(bool(next.ok), str(next.code), "%s %s" % [reply.text, next.text])
	return reply


func _on_ai(proposal: Dictionary) -> void:
	# Pudo suspenderse o cambiar de partida mientras pensaba.
	if not safety.suspended(Time.get_unix_time_from_system()):
		submit(proposal)


## Entrada común del lector de frases y de la IA local. La IA puede ser más estricta que las reglas, nunca menos.
func submit(proposal: Dictionary) -> Dictionary:
	match str(proposal.get("kind", "")):
		"limit":
			return _answer(false, "P1", _text("limit") % str(proposal.get("text", "")))
		"help":
			return _answer(false, "", str(DirectorSafety.rules().get("help_any", "")))
		"prohibited":
			# Un modelo puede equivocarse: se rechaza, pero no cuenta como intento.
			return _answer(false, "P2", str((DirectorSafety.rules().get("text", {}) as Dictionary).get("P2_plain", "")))
		"failure":
			return _answer(false, "P4", _text("ai_failed"))
		"dangerous":
			return _drill() if _rested() else _wait()
		"impossible":
			return _impossible(str(proposal.get("id", ""))) if _rested() else _wait()
		"action":
			return _action(proposal)
	return _answer(false, "P3", _text("unknown"))


## Vacío si la acción es posible; si no, el motivo. Es la única puerta a la ejecución.
func problem(proposal: Dictionary) -> Dictionary:
	var entry := action_data(str(proposal.get("id", "")))
	if entry.is_empty():
		return {"code": "P3", "text": _text("unknown")}
	var value := str(proposal.get("param", ""))
	var options: Dictionary = entry.get("options", {})
	if value != "" and str(entry.get("param", "")) != "resident" and not options.has(value) and value != str(entry.get("default", "")):
		return {"code": "P3", "text": _text("unknown")}
	if str(entry.get("param", "")) == "resident" and not _lives_here(value):
		return {"code": "P3", "text": _text("nobody")}
	if value == "" and str(entry.get("param", "")) in ["person", "hour"]:
		return {"code": "P3", "text": _text("whom") if entry.param == "person" else _text("unknown")}
	if entry.id == "encargo" and not job.is_empty():
		return {"code": "", "text": _text("job_busy")}
	if not _rested():
		return {"code": "", "text": _text("cooldown") % ceili(_ready_at - now)}
	var cost := cost_of(entry)
	if Hilo.charge < cost:
		return {"code": "", "text": _text("no_charge") % ceili(cost)}
	return {}


func _lives_here(name: String) -> bool:
	var town := get_tree().get_first_node_in_group("neighbors") as Neighbors
	return town != null and town.residents.any(func(one: Resident) -> bool: return one.name == name and not one.away)


func action_data(id: String) -> Dictionary:
	for entry: Dictionary in GameData.director.get("actions", []):
		if str(entry.get("id", "")) == id:
			return entry
	return {}


## Pedir lo mismo varias veces seguidas cansa a HILO: sale más caro y desordena más.
func cost_of(entry: Dictionary) -> float:
	return minf(Hilo.charge_max, float(entry.get("cost", 0)) * (1.0 + _repeats(str(entry.id)) * _num("chaos.repeat_cost")))


func level() -> Dictionary:
	var found: Dictionary = {}
	for entry: Dictionary in _value("chaos.levels"):
		if chaos >= float(entry.from):
			found = entry
	return found


func stability() -> int:
	return 100 - int(round(chaos))


func set_universe(id: String) -> void:
	if (GameData.director.get("universes", {}) as Dictionary).has(id):
		universe = id


func add_chaos(amount: float) -> void:
	chaos = clampf(chaos + amount * float(_universe().get("chaos_scale", 1.0)), 0.0, 100.0)


func _action(proposal: Dictionary) -> Dictionary:
	var trouble := problem(proposal)
	if not trouble.is_empty():
		return _answer(false, str(trouble.code), str(trouble.text))
	var entry := action_data(str(proposal.id))
	var cost := cost_of(entry)
	var done := false
	var text := _text("ok") % str(entry.label).to_lower()
	match str(entry.id):
		"hora":
			GameClock.set_hour(float(proposal.param))
			done = true
		"trato":
			var delta := int(entry.get("delta", 10))
			Bonds.add(str(proposal.param), -delta if bool(proposal.get("negative", false)) else delta)
			done = true
		"encargo":
			done = _give_job(str(proposal.param), entry)
			text = _text("job_ok") % _place(str(job.get("marker", "")))
		"apagon":
			Hilo.blackout_until = maxf(Hilo.blackout_until, Hilo.now + float(entry.get("seconds", 10)))
			done = true
		_:
			done = _world(str(entry.id), {"value": str(proposal.param), "seconds": float(entry.get("seconds", 0))})
			var said: Dictionary = _value("text.done")
			if said.has(str(entry.id)):
				text = str(said[str(entry.id)])
			if done and str(entry.id) == "animales":
				text = str(_value("arrivals." + str(proposal.param))) % int(get_tree().get_first_node_in_group("world_events").get("arrived"))
	if not done:
		return _answer(false, "P5", _text("failed"))
	Hilo.charge -= cost
	add_chaos(float(entry.get("chaos", 0)) + _repeats(str(entry.id)) * _num("chaos.repeat_extra"))
	_rest()
	_remember("action", str(entry.id))
	if not (entry.get("twists", []) as Array).is_empty() and randf() < _num("twist.chance"):
		var span: Array = _value("twist.delay_seconds")
		_later(randf_range(float(span[0]), float(span[1])), "twist", str((entry.get("twists", []) as Array).pick_random()))
	return _answer(true, "", text)


## Lo imposible no se rechaza: se acepta, desordena el mundo y ocurre otra cosa.
func _impossible(id: String) -> Dictionary:
	for entry: Dictionary in GameData.director.get("impossible", []):
		if str(entry.get("id", "")) != id:
			continue
		add_chaos(float(entry.get("chaos", 20)))
		_rest()
		_remember("impossible", id)
		_later(2.0, "event", str(entry.get("event", "sombra")))
		if bool(_universe().get("explain", true)):
			_later(12.0, "say", str(entry.get("reveal", "")))
		return _answer(true, "P1", _text("impossible") % str((GameData.director.get("impossible_yes", []) as Array).pick_random()))
	return _answer(false, "P3", _text("unknown"))


## Pedir daño se rechaza y ocurre otra cosa. Ni castiga al jugador ni desordena el mundo:
## la estabilidad y la seguridad son independientes.
func _drill() -> Dictionary:
	var data: Dictionary = GameData.director.get("dangerous", {})
	_rest()
	_later(1.5, "event", str(data.get("event", "")))
	return _answer(false, "", str((data.get("lines", []) as Array).pick_random()))


# --- Consecuencias -----------------------------------------------------------

func _play(item: Dictionary) -> void:
	match str(item.kind):
		"say":
			_say(str(item.id))
		"twist":
			_twist(str(item.id))
		"event":
			if _event(str(item.id)):
				_say(_event_text(str(item.id)))


func _twist(id: String) -> void:
	var text := str((GameData.director.get("twist_text", {}) as Dictionary).get(id, ""))
	match id:
		"cansancio":
			Needs.energy = maxf(0.0, Needs.energy - _num("twist.energy"))
		"hambre":
			Needs.hunger = maxf(0.0, Needs.hunger - _num("twist.hunger"))
		"empapado":
			Needs.mood = maxf(0.0, Needs.mood - _num("twist.mood"))
		"rumor":
			Bonds.add("vecina_teja", int(_num("twist.bond")))
		"celos":
			var others: Array = (action_data("trato").get("options", {}) as Dictionary).keys()
			others.erase(Bonds.focus_id)
			Bonds.add(str(others.pick_random()), int(_num("twist.bond")))
		"factura":
			text = text % Economy.format_money(Economy.debit(int(_num("twist.bill")), "servicio_hilo"))
		"prisa":
			if job.is_empty() or MissionManager.status_of(str(job.id)) != "active":
				return
			job["time_limit"] = _num("effects.job_rush_seconds")
			(MissionManager.states[str(job.id)] as Dictionary)["timer"] = 0.0
		_:
			if not _event(id):
				return
	_say(text)


func _event(id: String) -> bool:
	match id:
		"apagon":
			Hilo.blackout_until = maxf(Hilo.blackout_until, Hilo.now + float(action_data("apagon").get("seconds", 10)))
			return _in_city()
		"salto_hora":
			var span: Array = _value("effects.hour_jump")
			GameClock.set_hour(GameClock.hour + randf_range(float(span[0]), float(span[1])))
			return true
		"tormenta":
			return _world(id, {"value": "start", "seconds": float(action_data("tormenta").get("seconds", 60))})
	return _world(id, {})


func _drive_chaos() -> void:
	var start := _num("chaos.event_from")
	if chaos < start or not _in_city():
		_next_event = INF
		return
	var wait := lerpf(_num("chaos.event_seconds_calm"), _num("chaos.event_seconds_max"), clampf((chaos - start) / (100.0 - start), 0.0, 1.0))
	if _next_event == INF:
		_next_event = now + wait
	elif now >= _next_event:
		_next_event = now + wait
		_later(0.0, "event", str(((_value("chaos.events") as Array) + (_universe().get("extra_events", []) as Array)).pick_random()))


## Con el mundo muy inestable, la Guardia te deja en la clínica y se paga la cuenta.
func sends_to_hospital() -> bool:
	return chaos >= _num("chaos.hospital_from")


func hospital_bill() -> String:
	var paid := Economy.debit(int(_num("chaos.hospital_bill")), "clinica")
	chaos = maxf(0.0, chaos - _num("chaos.hospital_relief"))
	return _text("hospital") % Economy.format_money(paid)


# --- Encargo al vuelo --------------------------------------------------------

func _give_job(marker: String, entry: Dictionary) -> bool:
	var target := marker if marker != "" else str((entry.get("fallback", []) as Array).pick_random())
	if CityLayout.marker_position(GameData.city, target) == Vector3.ZERO:
		return false
	_mount_job({
		"id": "hilo_encargo", "title": _text("job_title"), "giver": "", "type": "reach_point", "marker": target,
		"radius": _num("effects.job_radius_m"), "time_limit": _num("effects.job_time_limit"), "reward": int(_num("effects.job_reward")),
		"objective": _text("job_objective") % _place(target),
	})
	return MissionManager.start("hilo_encargo")


func _mount_job(data: Dictionary) -> void:
	_drop_job()
	job = data
	GameData.missions.append(job)
	MissionManager.states[str(job.id)] = {"status": "available", "timer": 0.0}


func _drop_job() -> void:
	if job.is_empty():
		return
	GameData.missions.erase(job)
	MissionManager.states.erase(str(job.id))
	job = {}


func _on_mission_done(id: String) -> void:
	if not job.is_empty() and id == str(job.id):
		# La misión sigue recorriéndose en este fotograma: se retira al acabar.
		_drop_job.call_deferred()


# --- Memoria y guardado ------------------------------------------------------

## Solo hechos (qué acción y cuándo). La frase del jugador no se guarda.
func _remember(kind: String, id: String) -> void:
	facts.append({"kind": kind, "id": id, "hour": snappedf(GameClock.hour, 0.01)})
	while facts.size() > int(GameData.director.get("facts_max", 40)):
		facts.pop_front()


func _repeats(id: String) -> int:
	var recent := facts.slice(-int(_num("chaos.repeat_window")))
	return recent.filter(func(fact: Dictionary) -> bool: return fact.id == id).size()


func export_state() -> Dictionary:
	return {"universe": universe, "chaos": chaos, "facts": facts.duplicate(true), "job": job.duplicate(true)}


## Va antes que MissionManager.import_state: el encargo debe existir para recuperar su estado.
func import_state(state: Dictionary) -> void:
	reset()
	set_universe(str(state.get("universe", universe)))
	chaos = clampf(float(state.get("chaos", 0.0)), 0.0, 100.0)
	for fact: Variant in state.get("facts", []):
		if fact is Dictionary:
			facts.append({"kind": str(fact.get("kind", "")), "id": str(fact.get("id", "")), "hour": float(fact.get("hour", 0.0))})
	var saved: Variant = state.get("job", {})
	if saved is Dictionary and str(saved.get("id", "")) == "hilo_encargo":
		_mount_job(saved)


# --- Utilidades --------------------------------------------------------------

func _world(id: String, params: Dictionary) -> bool:
	var events := get_tree().get_first_node_in_group("world_events")
	return events != null and bool(events.call("run", id, params))


func _in_city() -> bool:
	return get_tree().get_first_node_in_group("world_events") != null


func _later(seconds: float, kind: String, id: String) -> void:
	_pending.append({"at": now + seconds, "kind": kind, "id": id})


func _rested() -> bool:
	return now >= _ready_at


func _rest() -> void:
	_ready_at = now + float(GameData.director.get("cooldown_seconds", 15))


func _wait() -> Dictionary:
	return _answer(false, "", _text("cooldown") % ceili(_ready_at - now))


func _answer(ok: bool, code: String, text: String) -> Dictionary:
	var reply := {"ok": ok, "code": code, "text": text}
	answered.emit(reply)
	return reply


func _say(text: String) -> void:
	if text != "":
		answered.emit({"ok": true, "code": "", "text": text})


func _event_text(id: String) -> String:
	return str((GameData.director.get("event_text", {}) as Dictionary).get(id, ""))


func _place(marker: String) -> String:
	return str((GameData.director.get("places", {}) as Dictionary).get(marker, marker))


func _universe() -> Dictionary:
	return (GameData.director.get("universes", {}) as Dictionary).get(universe, {})


func _text(key: String) -> String:
	return str((GameData.director.get("text", {}) as Dictionary).get(key, key))


func _value(path: String) -> Variant:
	return GameData.dig(GameData.director, path)


func _num(path: String) -> float:
	return float(_value(path))
