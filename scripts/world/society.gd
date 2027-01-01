class_name Society
extends Node
## La sociedad de Solera por dentro: cientos de personas con familia, lazos, dinero y trabajo.
## Solo unas pocas tienen cuerpo en la calle (los vecinos de `Neighbors`); el resto vive en tablas
## y se atiende a unos pocos por fotograma. Las cifras y las frases están en data/society.json.

signal chronicled(entry: Dictionary)

const FREE := 0
const JAILED := 1
const GONE := 2
const JOBLESS := -1
const RETIRED := -2
const PAIR := 100000

var town: Neighbors
var day := 1
var count := 0
## Cuántos tienen cuerpo. El vecino del puesto i es la persona seat[i].
var bodies := 0
var first := PackedStringArray()
var woman := PackedByteArray()
var origin := PackedByteArray()
var age := PackedInt32Array()
var family := PackedInt32Array()
var elder := PackedByteArray()
var spouse := PackedInt32Array()
var dating := PackedInt32Array()
var since := PackedInt32Array()
var money := PackedFloat32Array()
var mood := PackedFloat32Array()
## Lo que piensa de ti quien no tiene cuerpo. Los vecinos usan `Resident.opinion`.
var regard := PackedFloat32Array()
var generous := PackedFloat32Array()
var work := PackedInt32Array()
var status := PackedByteArray()
var until := PackedInt32Array()
var seat := PackedInt32Array()
var slot := PackedInt32Array()
var families: Array[Dictionary] = []
## Cariño entre dos personas cuando al menos una no tiene cuerpo. Entre vecinos manda `Resident.bonds`.
var ties: Dictionary = {}
## Con quién tiene lazo apuntado cada cual: así no hay que recorrer todos los lazos para saber a quién conoce.
var _links: Array = []
## Lo último que ha pasado entre dos: [[día, qué], ...].
var history: Dictionary = {}
var businesses: Array[Dictionary] = []
var hall: Dictionary = {}
var debts: Array[Dictionary] = []
var chronicle: Array[Dictionary] = []
var price: Dictionary = {}
var court: Court
var events: Happenings
var rng := RandomNumberGenerator.new()
var _seen := PackedFloat32Array()
var _cursor := 0
var _minutes := 0.0
var _noticed := -100000
var _hours_today := 0
var _story_day := 0
var _line_wait := 20.0
var _pending: Dictionary = {}
var _fate: Dictionary = {}


static func rules() -> Dictionary:
	return GameData.society


func _ready() -> void:
	add_to_group("society")


# --- Nacer -------------------------------------------------------------------

## Crea la población. Los primeros son los vecinos con cuerpo; la semilla da siempre el mismo pueblo.
func settle(with_town: Neighbors, population: int = 0, seed_value: int = 0) -> void:
	town = with_town
	court = Court.new(self)
	events = Happenings.new(self)
	rng.seed = seed_value if seed_value != 0 else int(GameData.city.get("seed", 1)) + 991
	bodies = town.residents.size() if town != null else 0
	count = maxi(bodies + 4, population if population > 0 else int(rules().population))
	woman.resize(count)
	origin.resize(count)
	elder.resize(count)
	status.resize(count)
	age.resize(count)
	family.resize(count)
	spouse.resize(count)
	dating.resize(count)
	since.resize(count)
	work.resize(count)
	until.resize(count)
	slot.resize(count)
	money.resize(count)
	mood.resize(count)
	regard.resize(count)
	generous.resize(count)
	first.resize(count)
	_links.resize(count)
	for c in count:
		_links[c] = []
	seat.resize(bodies)
	_seen.resize(bodies)
	var moroccan: Array = (rules().names.woman_ma as Array) + (rules().names.man_ma as Array)
	var cash: Array = rules().economy.start_money
	for c in count:
		var one := town.residents[c] if c < bodies else null
		woman[c] = int(one.woman) if one != null else rng.randi() % 2
		spouse[c] = -1
		dating[c] = -1
		slot[c] = c if one != null else -1
		family[c] = -1
		work[c] = JOBLESS
		money[c] = rng.randf_range(float(cash[0]), float(cash[1]))
		mood[c] = rng.randf_range(45.0, 75.0)
		regard[c] = 50.0
		generous[c] = rng.randf()
		if one != null:
			seat[c] = c
			_seen[c] = one.opinion
			first[c] = one.name
			origin[c] = int(moroccan.has(one.name))
		else:
			origin[c] = int(rng.randf() < 0.12)
			first[c] = ""
	_make_families()
	_make_economy()
	if town != null:
		town.told.connect(_on_told)
		town.leaving.connect(_on_leaving)
		town.moved_in.connect(_on_moved_in)
		town.witnessed.connect(_on_witnessed)
		EventBus.crime_committed.connect(func(crime_id: String, seen: bool) -> void: court.crime(crime_id, seen))
		Economy.moved.connect(_on_player_money)
		var crimes := get_tree().get_first_node_in_group("crimes") as Crimes if is_inside_tree() else null
		if crimes != null:
			crimes.judged.connect(_on_judged)
	if not _pending.is_empty():
		_import(_pending)


func _make_families() -> void:
	var book: Dictionary = rules().family
	var sizes: Array = book.sizes
	for kind in 2:
		var left: Array[int] = []
		for c in count:
			if origin[c] == kind:
				left.append(c)
		# Se barajan con la semilla: cada familia mezcla vecinos con cuerpo y gente de fuera.
		for i in range(left.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var held := left[i]
			left[i] = left[j]
			left[j] = held
		var names: Array = rules().surnames_ma if kind == 1 else rules().surnames
		var used := 0
		while not left.is_empty():
			var size := mini(int(sizes[rng.randi() % sizes.size()]), left.size())
			if left.size() - size == 1:
				size += 1
			var members: Array[int] = []
			for _n in size:
				members.append(left.pop_back())
			var home := Vector3.ZERO
			for c in members:
				if slot[c] >= 0 and home == Vector3.ZERO:
					home = town.residents[slot[c]].home
			var group := {"id": families.size(), "surname": str(names[used % names.size()]), "members": members, "home": home, "arrears": 0, "children": 0, "grudge": {}, "standing": 50.0, "told": 0, "mourning": 0, "wedding": 0}
			used += 1
			families.append(group)
			for i in size:
				var c := members[i]
				family[c] = int(group.id)
				if first[c] == "":
					first[c] = new_name(c, members)
				var old: bool = size >= 3 and i < 2
				elder[c] = int(old)
				age[c] = rng.randi_range(50, 78) if old else (rng.randi_range(18, 38) if size >= 3 else rng.randi_range(24, 70))
			if rng.randf() < float(book.married):
				_marry(members[0], members[1])
			for i in size:
				for j in range(i + 1, size):
					var span: Array = book.cold if rng.randf() < float(book.estranged) and spouse[members[i]] != members[j] else book.bond
					set_tie(members[i], members[j], rng.randf_range(float(span[0]), float(span[1])))
	for c in range(bodies, count):
		for _n in int(book.friends):
			var other := rng.randi() % count
			if other != c and family[other] != family[c] and not ties.has(_key(c, other)):
				set_tie(c, other, rng.randf_range(24.0, 82.0))


## Un nombre que no lleve ya nadie de su casa.
func new_name(c: int, kin_list: Array) -> String:
	var key := "woman" if woman[c] == 1 else "man"
	var pool: Array = rules().names[key + ("_ma" if origin[c] == 1 else "")]
	if origin[c] == 0:
		var moroccan: Array = (rules().names.woman_ma as Array) + (rules().names.man_ma as Array)
		pool = pool + (GameData.residents[key] as Array).filter(func(title: String) -> bool: return not moroccan.has(title))
	var taken := kin_list.map(func(other: int) -> String: return first[other])
	var free_names := pool.filter(func(title: String) -> bool: return not taken.has(title))
	if free_names.is_empty():
		free_names = pool
	return str(free_names[rng.randi() % free_names.size()])


func _make_economy() -> void:
	var book: Dictionary = rules().economy
	hall = {"treasury": _purse(), "tax": float(book.tax), "dole": float(book.dole), "guard": 0, "mayor": -1, "judge": -1, "platform": "", "vote_day": int(rules().election_days), "candidates": [], "lean": {}, "approval": 55.0}
	var workers: Array[int] = []
	for c in count:
		if age[c] >= int(book.retire_age):
			work[c] = RETIRED
		else:
			workers.append(c)
	for i in range(workers.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var held := workers[i]
		workers[i] = workers[j]
		workers[j] = held
	var rich: Array = book.owner_money
	var able := workers.size()
	for plan: Dictionary in rules().businesses:
		var shop := {"id": str(plan.id), "name": str(plan.name), "kind": str(plan.kind), "shop": str(plan.get("shop", "")), "owner": -1, "till": float(book.start_till), "wage": float(book.wage), "jobs": maxi(1, int(round(float(plan.share) * able))), "staff": [], "open": true, "red": 0, "strike": 0}
		var index := businesses.size()
		for _n in int(shop.jobs):
			if workers.is_empty():
				break
			var c: int = workers.pop_back()
			work[c] = index
			(shop.staff as Array).append(c)
			if int(shop.owner) < 0 and str(shop.kind) != "publico":
				shop.owner = c
				money[c] = rng.randf_range(float(rich[0]), float(rich[1]))
		businesses.append(shop)
	for kind: String in book.basics:
		price[kind] = 1.0
	hall.mayor = _esteemed([])
	hall.judge = (business("juzgado").staff as Array)[0] if not (business("juzgado").staff as Array).is_empty() else 0
	hall.severity = rng.randf_range(0.8, 1.3)
	hall.platform = "ayudas"


# --- Quién es quién ----------------------------------------------------------

func full_name(c: int) -> String:
	return "%s %s" % [first[c], surname(c)]


func surname(c: int) -> String:
	return str(families[family[c]].surname) if family[c] >= 0 else ""


func resident(c: int) -> Resident:
	return town.residents[slot[c]] if c >= 0 and slot[c] >= 0 and town != null else null


func citizen(one: Resident) -> int:
	if one == null or town == null:
		return -1
	var index := town.residents.find(one)
	return seat[index] if index >= 0 else -1


func at_large(c: int) -> bool:
	return c >= 0 and status[c] == FREE


func members(f: int) -> Array:
	return (families[f].members as Array).filter(func(c: int) -> bool: return status[c] != GONE)


## "hermana", "marido", "madre", "hijo"... de a respecto a b. Vacío si no son familia.
func kin(a: int, b: int) -> String:
	if a == b or family[a] != family[b] or family[a] < 0:
		return ""
	var she := woman[a] == 1
	if spouse[a] == b:
		return "mujer" if she else "marido"
	if elder[a] == elder[b]:
		return "hermana" if she else "hermano"
	if elder[a] == 1:
		return "madre" if she else "padre"
	return "hija" if she else "hijo"


func business(id: String) -> Dictionary:
	for shop in businesses:
		if str(shop.id) == id:
			return shop
	return {}


func mood_of(c: int) -> float:
	var one := resident(c)
	return one.mood if one != null else mood[c]


func cheer(c: int, amount: float) -> void:
	var one := resident(c)
	if one != null:
		one.mood = clampf(one.mood + amount, 0.0, 100.0)
	else:
		mood[c] = clampf(mood[c] + amount, 0.0, 100.0)


func generous_of(c: int) -> float:
	var one := resident(c)
	return float(one.traits.generoso) if one != null else generous[c]


## Lo que piensa de ti.
func regard_of(c: int) -> float:
	var one := resident(c)
	return one.opinion if one != null else regard[c]


func add_regard(c: int, amount: float) -> void:
	var one := resident(c)
	if one != null:
		one.opinion = clampf(one.opinion + amount, 0.0, 100.0)
		_seen[slot[c]] = one.opinion
	else:
		regard[c] = clampf(regard[c] + amount, 0.0, 100.0)


# --- Lazos -------------------------------------------------------------------

func _key(a: int, b: int) -> int:
	return mini(a, b) * PAIR + maxi(a, b)


func tie(a: int, b: int) -> float:
	var one := resident(a)
	var other := resident(b)
	if one != null and other != null:
		return minf(one.bond(other.id), other.bond(one.id))
	return float(ties.get(_key(a, b), 45.0))


func set_tie(a: int, b: int, value: float) -> void:
	var one := resident(a)
	var other := resident(b)
	if one != null and other != null:
		one.bonds[other.id] = clampf(value, 0.0, 100.0)
		other.bonds[one.id] = clampf(value, 0.0, 100.0)
	else:
		var key := _key(a, b)
		if not ties.has(key):
			(_links[a] as Array).append(b)
			(_links[b] as Array).append(a)
		ties[key] = clampf(value, 0.0, 100.0)


## Borra el lazo apuntado entre dos (no toca los de vecino a vecino).
func forget(a: int, b: int) -> void:
	var key := _key(a, b)
	if not ties.has(key):
		return
	ties.erase(key)
	history.erase(key)
	for pair: Array in [[a, b], [b, a]]:
		(_links[pair[0]] as Array).erase(pair[1])


func knows(a: int, b: int) -> bool:
	var one := resident(a)
	var other := resident(b)
	if one != null and other != null:
		return one.bonds.has(other.id)
	return ties.has(_key(a, b))


## Cambia el cariño entre dos y apunta por qué. Devuelve la etapa nueva si han cambiado de etapa.
func shift(a: int, b: int, amount: float, why: String = "") -> String:
	var before := stage_of(tie(a, b))
	set_tie(a, b, tie(a, b) + amount)
	if why != "":
		remember(a, b, why)
	var after := stage_of(tie(a, b))
	return after if after != before else ""


func remember(a: int, b: int, what: String) -> void:
	var key := _key(a, b)
	var list: Array = history.get(key, [])
	list.append([day, what])
	if list.size() > 5:
		list.pop_front()
	history[key] = list


func _last(a: int, b: int) -> String:
	var list: Array = history.get(_key(a, b), [])
	return "" if list.is_empty() else str(list.back()[1])


func past(a: int, b: int) -> Array:
	return history.get(_key(a, b), [])


static func stage_of(value: float) -> String:
	for step: Array in rules().stages:
		if value < float(step[0]):
			return str(step[1])
	return "confianza"


## Cómo se llevan dos, contando si son familia o pareja.
func stage(a: int, b: int) -> String:
	var base := stage_of(tie(a, b))
	if spouse[a] == b:
		return "matrimonio" if base in ["amistad", "confianza"] else "matrimonio en crisis"
	if dating[a] == b:
		return "noviazgo"
	if kin(a, b) != "":
		return "familia" if base in ["trato", "amistad", "confianza"] else "familia que no se habla"
	return base


## A quién conoce, de más a menos cariño: [[persona, cariño], ...].
func circle(c: int) -> Array:
	var out: Array = []
	var one := resident(c)
	if one != null:
		for id: String in one.bonds:
			var other := town.by_id(id)
			if other != null:
				out.append([citizen(other), one.bond(id)])
	for other: int in _links[c]:
		out.append([other, float(ties[_key(c, other)])])
	out.sort_custom(func(x: Array, y: Array) -> bool: return float(x[1]) > float(y[1]))
	return out


func _marry(a: int, b: int) -> void:
	spouse[a] = b
	spouse[b] = a
	since[a] = day
	since[b] = day
	dating[a] = -1
	dating[b] = -1


## Pasa a `b` y a quien viva con `b` a la familia de `a`. Las dos casas quedan emparentadas.
func join_families(a: int, b: int) -> void:
	var from := family[b]
	var into := family[a]
	if from == into:
		return
	(families[from].members as Array).erase(b)
	(families[into].members as Array).append(b)
	family[b] = into
	elder[b] = elder[a]
	for other: int in members(from):
		for mine: int in members(into):
			if mine != b:
				set_tie(other, mine, maxf(tie(other, mine), 55.0))
	set_grudge(from, into, 0)


func grudge(f: int, g: int) -> int:
	return int((families[f].grudge as Dictionary).get(str(g), 0))


func set_grudge(f: int, g: int, level: int) -> void:
	for pair: Array in [[f, g], [g, f]]:
		if level <= 0:
			(families[pair[0]].grudge as Dictionary).erase(str(pair[1]))
		else:
			(families[pair[0]].grudge as Dictionary)[str(pair[1])] = level


func feuds() -> Array:
	var out: Array = []
	for group in families:
		for other: String in group.grudge:
			if int(other) > int(group.id):
				out.append([int(group.id), int(other)])
	return out


# --- El paso del tiempo ------------------------------------------------------

func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if count == 0:
		return
	for _n in int(rules().per_frame):
		_cursor = (_cursor + 1) % count
		_attend(_cursor)
	if town != null and court.pending:
		court.try_open()
	_reproach(delta)
	if GameClock.frozen or not is_inside_tree():
		return
	# Dormir es una noche entera para todos.
	if _story_day != GameFlow.story.day:
		if _story_day > 0 and GameFlow.story.day > _story_day:
			sleep()
		_story_day = GameFlow.story.day
	# Se cuentan los minutos vividos, no los saltos de reloj.
	_minutes += delta * GameClock.minutes_per_real_second
	while _minutes >= 60.0:
		_minutes -= 60.0
		_hours_today += 1
		if _hours_today >= 24:
			_hours_today = 0
			new_day()
		hourly()


func sleep() -> void:
	for _n in int(rules().sleep_hours):
		hourly()
	_hours_today = 0
	new_day()


## Un vecino cada vez: lo que cambia despacio y lo que has hecho tú, que llega a su gente.
func _attend(c: int) -> void:
	if status[c] != FREE:
		return
	var one := resident(c)
	if one == null:
		return
	var change := one.opinion - _seen[slot[c]]
	_seen[slot[c]] = one.opinion
	if absf(change) >= float(rules().player.spread.min):
		spread(c, change)


## Lo que le haces a uno lo sabe su casa, lo agradecen sus amigos y lo celebran sus enemigos.
func spread(c: int, change: float) -> void:
	var book: Dictionary = rules().player.spread
	for other: int in members(family[c]):
		if other != c:
			add_regard(other, change * float(book.family) * (0.5 + tie(c, other) / 100.0))
	for pair: Array in circle(c):
		var other := int(pair[0])
		if family[other] == family[c] or status[other] != FREE:
			continue
		if float(pair[1]) >= float(book.friend_tie):
			add_regard(other, change * float(book.friend))
		elif float(pair[1]) < float(book.enemy_tie):
			add_regard(other, change * float(book.enemy))
	_standing(family[c], c)


## La fama que tienes en una casa. Si cruza un umbral, el barrio se entera.
func _standing(f: int, about: int = -1) -> void:
	var list := members(f)
	if list.is_empty():
		return
	var sum := 0.0
	for c: int in list:
		sum += regard_of(c)
	var group := families[f]
	group.standing = sum / list.size()
	var now := -1 if float(group.standing) < float(rules().player.cold) else (1 if float(group.standing) > float(rules().player.warm) else 0)
	if now != int(group.told):
		group.told = now
		if now != 0:
			note("frio" if now < 0 else "calor", {"familia": str(group.surname)}, [about] if about >= 0 else list.slice(0, 1), true)


## Quien te guarda rencor o te está agradecido te lo dice al cruzarse contigo.
func _reproach(delta: float) -> void:
	_line_wait -= delta
	if _line_wait > 0.0 or town == null or not is_inside_tree():
		return
	_line_wait = 3.0
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var life := get_tree().get_first_node_in_group("street_life") as StreetLife
	if player == null or life == null or GameFlow.story.busy():
		return
	for i in bodies:
		var one := town.residents[i]
		var group := families[family[seat[i]]]
		if int(group.told) == 0 or one.away or one.indoors or not is_instance_valid(one.body) or one.body.global_position.distance_to(player.global_position) > float(rules().player.line_reach):
			continue
		var about := _dearest(seat[i])
		var lines: Array = rules().player.cold_lines if int(group.told) < 0 else rules().player.warm_lines
		life.shout(one.body, str(lines.pick_random()).format({"el": first[about] if about >= 0 else "los míos", "familia": str(group.surname)}), 5.0)
		_line_wait = float(rules().player.line_gap)
		return


func _dearest(c: int) -> int:
	var best := -1
	for other: int in members(family[c]):
		if other != c and (best < 0 or tie(c, other) > tie(c, best)):
			best = other
	return best


## Una hora de juego: lo que pasa sin que nadie lo mande.
func hourly() -> void:
	events.hourly()


## Amanece: se cobra, se paga, se presta y se olvida un poco.
func new_day() -> void:
	day += 1
	_drift()
	_mingle()
	_economy()
	events.daily()
	for group in families:
		_standing(int(group.id))


## Adelanta el reloj de la sociedad, para el calabozo y para las pruebas.
func advance(hours: int) -> void:
	for step in hours:
		if step % 24 == 23:
			new_day()
		hourly()


## Sin verse, los lazos se enfrían; con rencor de familia, los malos no se curan solos.
func _drift() -> void:
	var book: Dictionary = rules().drift
	for key: int in ties:
		@warning_ignore("integer_division")
		var a := key / PAIR
		var b := key % PAIR
		var same := family[a] == family[b]
		var value := float(ties[key])
		var goal := float(book.family_to) if same and value > 40.0 else float(book.to)
		if not same and grudge(family[a], family[b]) > 0:
			ties[key] = maxf(0.0, value - float(book.grudge_per_day)) if value < 45.0 else value
		else:
			ties[key] = move_toward(value, goal, float(book.per_day) * (0.3 if value < 30.0 else 1.0))
	for c in range(bodies, count):
		mood[c] = move_toward(mood[c], 60.0 - (14.0 if work[c] == JOBLESS else 0.0) - (10.0 if money[c] < 0.0 else 0.0), 3.0)


## La vida de quien no tiene cuerpo: se ve con los suyos y con los del trabajo, congenia o choca.
func _mingle() -> void:
	@warning_ignore("integer_division")
	for _n in count:
		var c := rng.randi() % count
		if status[c] != FREE:
			continue
		var other := -1
		if work[c] >= 0 and rng.randf() < 0.5:
			var staff: Array = businesses[work[c]].staff
			other = int(staff[rng.randi() % staff.size()])
		else:
			var list: Array = _links[c]
			if not list.is_empty():
				other = list[rng.randi() % list.size()]
		if other < 0 or other == c or status[other] != FREE or (slot[c] >= 0 and slot[other] >= 0):
			continue
		var book: Dictionary = rules().mingle
		if not knows(c, other):
			if (_links[c] as Array).size() < int(book.max_links) and (_links[other] as Array).size() < int(book.max_links):
				set_tie(c, other, 45.0)
		elif tie(c, other) < 60.0 and rng.randf() < float(book.again if _last(c, other) == "discusion" else book.quarrel):
			# Quien ya ha reñido una vez, riñe otra con más facilidad.
			shift(c, other, -16.0, "discusion")
			events.take_sides(c, other, 5.0)
		elif _last(c, other) == "discusion":
			shift(c, other, 12.0, "paces")
			events.make_up(c, other)
		else:
			set_tie(c, other, lerpf(tie(c, other), natural(c, other), float(book.pull)) + rng.randf_range(-float(book.noise), float(book.noise)))


## Hasta dónde se llevarían dos si se vieran a menudo: cuanto más se parecen, mejor. Cada pareja tiene además su chispa.
func natural(a: int, b: int) -> float:
	var book: Dictionary = rules().mingle
	var spark := float(hash(_key(a, b)) % 100) / 100.0 * float(book.spark)
	return clampf(float(book.level) - absf(generous_of(a) - generous_of(b)) * float(book.apart) + spark + (float(book.family) if family[a] == family[b] else 0.0), 0.0, 100.0)


# --- Dinero, trabajo e instituciones -----------------------------------------

func jobless_rate() -> float:
	var idle := 0
	var able := 0
	for c in count:
		if status[c] == FREE and work[c] != RETIRED:
			able += 1
			idle += int(work[c] == JOBLESS)
	return float(idle) / maxf(1.0, float(able))


func wealth() -> float:
	var sum := 0.0
	var alive := 0
	for c in count:
		if status[c] != GONE:
			sum += money[c]
			alive += 1
	return sum / maxf(1.0, float(alive))


func living_cost() -> float:
	var basics: Dictionary = rules().economy.basics
	var sum := 0.0
	for kind: String in basics:
		sum += float(basics[kind]) * float(price[kind])
	return sum


## Lo que el Ayuntamiento considera unas arcas normales, según la gente que hay.
func _purse() -> float:
	return float(rules().economy.treasury) * count / 320.0


func _open_of(kind: String) -> Array:
	return businesses.filter(func(shop: Dictionary) -> bool: return str(shop.kind) == kind and bool(shop.open))


func _economy() -> void:
	var book: Dictionary = rules().economy
	var tax := float(hall.tax)
	var vat := float(book.vat)
	# Con las arcas en números rojos el Ayuntamiento paga menos, y se nota.
	var lean := 0.7 if float(hall.treasury) < -2.0 * _purse() else 1.0
	var basics: Dictionary = book.basics
	var open := {}
	for kind: String in basics:
		open[kind] = _open_of(kind)
	var treats: Array = (open.tienda as Array) + (open.servicio as Array) + (open.comida as Array)
	for c in count:
		if status[c] != FREE:
			continue
		# Cobrar.
		if work[c] >= 0:
			var shop := businesses[work[c]]
			var public := str(shop.kind) == "publico"
			if bool(shop.open) and int(shop.strike) != day:
				var pay := float(shop.wage) * (lean if public else 1.0)
				if public:
					hall.treasury = float(hall.treasury) - pay
				else:
					shop.till = float(shop.till) - pay
				money[c] += pay * (1.0 - tax)
				hall.treasury = float(hall.treasury) + pay * tax
		elif work[c] == RETIRED:
			money[c] += float(book.pension) * lean
			hall.treasury = float(hall.treasury) - float(book.pension) * lean
		else:
			money[c] += float(hall.dole) * lean
			hall.treasury = float(hall.treasury) - float(hall.dole) * lean
		# Pagar.
		for kind: String in basics:
			var cost := float(basics[kind]) * float(price[kind])
			money[c] -= cost
			_sale(open[kind], cost, vat)
		# Quien va sobrado gasta más: así el dinero vuelve a la calle.
		if money[c] > float(book.comfort):
			var treat := minf(float(book.spend_max), (money[c] - float(book.comfort)) * float(book.spend_share))
			money[c] -= treat
			_sale(treats, treat, vat)
		if money[c] < 0.0:
			_short(c)
		elif money[c] > float(book.comfort):
			_repay(c)
	for group in families:
		var broke := members(int(group.id)).filter(func(c: int) -> bool: return status[c] == FREE and money[c] < 0.0)
		group.arrears = int(group.arrears) + 1 if broke.size() * 2 > members(int(group.id)).size() else maxi(0, int(group.arrears) - 1)
	for index in businesses.size():
		_run_business(index)
	_run_hall()
	for kind: String in price:
		var shut := businesses.filter(func(shop: Dictionary) -> bool: return str(shop.kind) == kind and not bool(shop.open)).size()
		price[kind] = move_toward(float(price[kind]), 1.0 + (tax - float(book.tax)) * 0.8 + 0.12 * shut, 0.05)


func _sale(shops: Array, amount: float, vat: float) -> void:
	hall.treasury = float(hall.treasury) + amount * vat
	if shops.is_empty():
		return
	# Los grandes venden más: se reparte según la gente que cabe en cada uno.
	var room := 0
	for shop: Dictionary in shops:
		room += int(shop.jobs)
	var roll := rng.randi() % maxi(1, room)
	for shop: Dictionary in shops:
		roll -= int(shop.jobs)
		if roll < 0:
			shop.till = float(shop.till) + amount * (1.0 - vat)
			return


## No llega a fin de día: pide a quien más le quiere. Si nadie puede, se queda debiendo.
func _short(c: int) -> void:
	var need := -money[c] + float(rules().economy.loan_need)
	if debts.filter(func(debt: Dictionary) -> bool: return int(debt.to) == c).size() >= int(rules().economy.max_debts):
		cheer(c, -6.0)
		return
	for pair: Array in circle(c).slice(0, 6):
		var lender := int(pair[0])
		if float(pair[1]) < float(rules().economy.loan_tie) or status[lender] != FREE or money[lender] < need * 3.0:
			continue
		if debts.any(func(debt: Dictionary) -> bool: return int(debt.to) == c and int(debt.from) == lender):
			continue
		money[lender] -= need
		money[c] += need
		debts.append({"from": lender, "to": c, "amount": need, "day": day})
		remember(lender, c, "préstamo")
		if rng.randf() < 0.25:
			note("prestamo", {"yo": full_name(lender), "el": full_name(c)}, [lender, c])
		return
	cheer(c, -6.0)


func _repay(c: int) -> void:
	for i in debts.size():
		var debt := debts[i]
		if int(debt.to) != c or money[c] < float(debt.amount) * 2.0:
			continue
		money[c] -= float(debt.amount)
		money[int(debt.from)] += float(debt.amount)
		shift(c, int(debt.from), 8.0, "devuelve")
		if bool(debt.get("claimed", false)):
			note("deuda_paga", {"yo": full_name(c), "el": full_name(int(debt.from))}, [c, int(debt.from)])
		debts.remove_at(i)
		return


func _run_business(index: int) -> void:
	var shop := businesses[index]
	if str(shop.kind) == "publico":
		return
	var book: Dictionary = rules().economy
	if not bool(shop.open):
		return
	# Los gastos del negocio son el jornal de otros: talleres, obras, reparto.
	var upkeep := float(shop.wage) * (shop.staff as Array).size() * float(book.upkeep)
	shop.till = float(shop.till) - upkeep
	_sale(_open_of("servicio"), upkeep, 0.0)
	var span: Array = book.wage_range
	if float(shop.till) < 0.0:
		shop.red = int(shop.red) + 1
		shop.wage = maxf(float(span[0]), float(shop.wage) * (1.0 - float(book.wage_step)))
		if int(shop.red) >= int(book.close_after):
			close(index)
	else:
		shop.red = 0
		if float(shop.till) > float(book.reserve):
			var owner := int(shop.owner)
			var cut := (float(shop.till) - float(book.reserve)) * float(book.owner_cut)
			shop.till = float(shop.till) - cut
			if at_large(owner):
				money[owner] += cut
		if float(shop.till) > float(book.reserve) * float(book.raise_over):
			shop.wage = minf(float(span[1]), float(shop.wage) * (1.0 + float(book.wage_step) * 0.5))
		if float(shop.till) > float(book.grow_over) and (shop.staff as Array).size() >= int(shop.jobs) and events.can("amplia"):
			shop.jobs = int(shop.jobs) + 2
			events.last["amplia"] = day
			note("amplia", {"negocio": str(shop.name).capitalize()}, [int(shop.owner)])
		for _n in int(book.hire_per_day):
			if float(shop.till) > float(book.hire_over) and (shop.staff as Array).size() < int(shop.jobs):
				events.hire(index)


func close(index: int) -> void:
	var shop := businesses[index]
	shop.open = false
	var out: Array = (shop.staff as Array).duplicate()
	for c: int in out:
		work[c] = JOBLESS
		cheer(c, -12.0)
	shop.staff = []
	if str(shop.shop) != "" and is_inside_tree():
		GameFlow.career.closed[str(shop.shop)] = GameFlow.story.day + 1
	note("cierre", {"negocio": str(shop.name), "n": str(out.size())}, out.slice(0, 3), true)


func reopen(index: int, owner: int) -> void:
	var shop := businesses[index]
	var put := money[owner] * 0.6
	money[owner] -= put
	shop.open = true
	shop.owner = owner
	shop.till = put
	shop.red = 0
	shop.wage = float(rules().economy.wage)
	if work[owner] >= 0:
		(businesses[work[owner]].staff as Array).erase(owner)
	work[owner] = index
	shop.staff = [owner]
	note("apertura", {"yo": full_name(owner), "negocio": str(shop.name)}, [owner], true)


## El Ayuntamiento cuadra las cuentas como puede.
func _run_hall() -> void:
	var book: Dictionary = rules().economy
	var span: Array = book.tax_range
	if day % int(book.hall_days) != 0:
		return
	if float(hall.treasury) < 0.0 and float(hall.tax) < float(span[1]):
		hall.tax = minf(float(span[1]), float(hall.tax) + float(book.tax_step))
		hall.approval = maxf(0.0, float(hall.approval) - 6.0)
		note("sube_tax", {}, [], true)
	elif float(hall.treasury) > _purse() * 2.5 and float(hall.tax) > float(span[0]):
		hall.tax = maxf(float(span[0]), float(hall.tax) - float(book.tax_step))
		hall.approval = minf(100.0, float(hall.approval) + 5.0)
		note("baja_tax", {}, [], true)


## Quien más cariño junta entre los que tienen cuerpo. `skip` deja fuera a otros candidatos.
func _esteemed(skip: Array) -> int:
	var best := -1
	var top := -1.0
	for c in (bodies if bodies > 0 else count):
		if status[c] != FREE or skip.has(c):
			continue
		var sum := 0.0
		for pair: Array in circle(c):
			sum += maxf(0.0, float(pair[1]) - 50.0)
		sum += generous_of(c) * 20.0
		if sum > top:
			top = sum
			best = c
	return best


# --- Lo que pagas tú ---------------------------------------------------------

## Lo que te cobran a ti: el precio del día, más lo que opine de ti la casa del dueño.
func player_price(kind: String, shop_id: String = "") -> float:
	var out := float(price.get(kind, 1.0))
	var shop := business(shop_id)
	if not shop.is_empty() and int(shop.owner) >= 0:
		var told := int(families[family[int(shop.owner)]].told)
		if told != 0:
			out *= float(rules().player.surcharge) if told < 0 else float(rules().player.discount)
	if court != null and court.record >= 2:
		out *= 1.0 + float(rules().player.record_surcharge)
	return out


func _on_player_money(kind: String, amount: int, reason: String) -> void:
	if kind != "debit" or amount <= 0:
		return
	if reason in ["multa", "abogado", "detencion"]:
		hall.treasury = float(hall.treasury) + amount
		return
	var shops := _open_of("comida" if reason in ["comida", "bar", "cafe", "churros", "te", "meal"] else ("servicio" if reason == "taxi" else "tienda"))
	_sale(shops, float(amount), float(rules().economy.vat))


# --- Lo que se cuenta --------------------------------------------------------

## Apunta algo en la crónica. Con `loud`, y si toca a alguien con cuerpo, sale también en el diario del barrio.
func note(kind: String, words: Dictionary, who: Array, loud: bool = false) -> Dictionary:
	return log_line(kind, str(rules().events.text[kind]).format(words), who, loud)


func log_line(kind: String, line: String, who: Array, loud: bool = false) -> Dictionary:
	var entry := {"day": day, "hour": GameClock.hour, "kind": kind, "text": line, "who": who.duplicate()}
	chronicle.append(entry)
	if chronicle.size() > 80:
		chronicle.pop_front()
	chronicled.emit(entry)
	# Al diario del barrio solo va lo de todos y lo que toca a alguien con cuerpo. La crónica lo guarda todo.
	var near := who.any(func(c: int) -> bool: return c >= 0 and slot[c] >= 0)
	if town != null and (near or (rules().events.public as Array).has(kind)):
		town.news(line)
		var now := Time.get_ticks_msec()
		if loud and now - _noticed > int(rules().events.notice_gap) * 1000:
			_noticed = now
			town.happened.emit(line)
	return entry


## Pone a hablar en la calle a quien tenga cuerpo y esté fuera.
func voice(c: int, lines: Array, seconds: float = 5.0) -> bool:
	var one := resident(c)
	if one == null or one.away or one.indoors or not is_inside_tree() or not is_instance_valid(one.body):
		return false
	var life := get_tree().get_first_node_in_group("street_life") as StreetLife
	if life == null:
		return false
	life.shout(one.body, str(lines.pick_random()), seconds)
	return true


## Algo que ver: los curiosos se acercan.
func gather(at: Vector3, seconds: float = 40.0) -> void:
	if town != null:
		town.events.append({"at": at, "kind": "rareza", "left": seconds})


func _on_told(kind: String, a: Resident, b: Resident, _c: Resident) -> void:
	var x := citizen(a)
	var y := citizen(b)
	if x < 0 or y < 0:
		return
	remember(x, y, kind)
	match kind:
		"pelea", "discusion":
			events.take_sides(x, y, 6.0 if kind == "pelea" else 2.5)
		"paces":
			events.make_up(x, y)
		"pareja":
			if dating[x] < 0 and dating[y] < 0 and spouse[x] < 0 and spouse[y] < 0 and kin(x, y) == "":
				dating[x] = y
				dating[y] = x
				since[x] = day
				since[y] = day


func _on_witnessed(deed: String, who: Array, victim: Resident) -> void:
	court.charge(deed, who.map(func(one: Resident) -> int: return citizen(one)), citizen(victim))


# --- Irse y llegar -----------------------------------------------------------

func _on_judged(who: Resident, crime: String, innocent: bool, by_player: bool) -> void:
	var c := citizen(who)
	if c < 0:
		return
	if innocent:
		court.wronged(c)
		return
	_fate[c] = "preso"
	court.try_citizen(c, crime, by_player)


## Antes de que el vecino deje su cuerpo: se guardan sus lazos.
func _on_leaving(one: Resident) -> void:
	var c := citizen(one)
	if c < 0:
		return
	for id: String in one.bonds:
		var other := citizen(town.by_id(id))
		if other >= 0:
			_seat_tie(c, other, minf(one.bond(id), town.by_id(id).bond(one.id)))
	regard[c] = one.opinion
	mood[c] = one.mood
	if not _fate.has(c):
		_fate[c] = str(one.get_meta("fate", "muerte"))


func _seat_tie(a: int, b: int, value: float) -> void:
	var key := _key(a, b)
	if not ties.has(key):
		(_links[a] as Array).append(b)
		(_links[b] as Array).append(a)
	ties[key] = value


## El cuerpo es ya de otra persona: alguien del pueblo que tenía familia y amigos aquí.
func _on_moved_in(one: Resident) -> void:
	var index := town.residents.find(one)
	if index < 0:
		return
	var old := seat[index]
	slot[old] = -1
	var fate := str(_fate.get(old, ""))
	_fate.erase(old)
	if fate.begins_with("muerte"):
		die(old, fate == "muerte_jugador")
	var best := -1
	var top := -INF
	var taken := town.residents.map(func(other: Resident) -> String: return first[old] if other == one else other.name)
	for c in count:
		if slot[c] >= 0 or status[c] != FREE or woman[c] != int(one.woman):
			continue
		# Mejor alguien con familia en el barrio, y con un nombre que no lleve ya otro vecino.
		var score := rng.randf() * 2.0 - (100.0 if taken.has(first[c]) else 0.0)
		for other: int in members(family[c]):
			score += 3.0 if slot[other] >= 0 else 0.0
		if score > top:
			top = score
			best = c
	if best < 0:
		best = old
		status[old] = FREE
	embody(best, index)


func embody(c: int, index: int) -> void:
	var one := town.residents[index]
	seat[index] = c
	slot[c] = index
	one.name = first[c]
	one.opinion = regard[c]
	one.mood = mood[c]
	one.traits.generoso = generous[c]
	_seen[index] = one.opinion
	var host := -1
	for other: int in (_links[c] as Array).duplicate():
		if slot[other] >= 0 and other != c:
			var value := float(ties[_key(c, other)])
			var story: Array = past(c, other)
			forget(c, other)
			set_tie(c, other, value)
			if not story.is_empty():
				history[_key(c, other)] = story
			if kin(c, other) != "" and host < 0:
				host = other
	if host >= 0:
		note("llega", {"yo": full_name(c), "parentesco": kin(c, host), "el": first[host]}, [c, host], true)
	else:
		note("llega_solo", {"yo": full_name(c)}, [c], true)


## Alguien muere: su casa lo llora, hereda y, si fuiste tú, no lo olvida.
func die(c: int, by_player: bool) -> void:
	status[c] = GONE
	var f := family[c]
	var heirs := members(f)
	leave_work(c)
	for debt in debts.filter(func(item: Dictionary) -> bool: return int(item.to) == c or int(item.from) == c):
		debts.erase(debt)
	if spouse[c] >= 0:
		spouse[spouse[c]] = -1
		spouse[c] = -1
	if dating[c] >= 0:
		dating[dating[c]] = -1
		dating[c] = -1
	families[f].mourning = day + 3
	for other: int in heirs:
		cheer(other, -22.0)
		if by_player:
			add_regard(other, -40.0 * (0.5 + tie(c, other) / 200.0))
	if by_player:
		for pair: Array in circle(c):
			if float(pair[1]) >= 70.0 and family[int(pair[0])] != f:
				add_regard(int(pair[0]), -18.0)
		_standing(f, c)
	note("luto_tuyo" if by_player else "luto", {"familia": str(families[f].surname), "yo": first[c]}, heirs.slice(0, 2), true)
	events.inherit(c, heirs)


func leave_work(c: int) -> void:
	if work[c] < 0:
		return
	var shop := businesses[work[c]]
	(shop.staff as Array).erase(c)
	work[c] = JOBLESS
	if int(shop.owner) == c:
		var heir := -1
		for other: int in members(family[c]):
			if other != c and status[other] == FREE and (heir < 0 or age[other] > age[heir]):
				heir = other
		shop.owner = heir
		if heir < 0 and bool(shop.open):
			close(businesses.find(shop))


# --- Hablar contigo ----------------------------------------------------------

## La opción de charla que sale de lo que le pasa a su casa. Vacío si no hay nada que decir.
func talk_option(one: Resident) -> Dictionary:
	var c := citizen(one)
	if c < 0:
		return {}
	var book: Dictionary = rules().talk
	var group := families[family[c]]
	var lend := int(rules().player.lend)
	if (int(group.arrears) > 0 or money[c] < 0.0) and Economy.balance >= lend:
		return {"say": str(book.lend).format({"dinero": Economy.format_money(lend)}), "reply": str(book.lend_reply), "do": "prestar", "mood": 5, "feel": "orgullo", "diario": "Le eché una mano a los %s." % str(group.surname)}
	for other: String in group.grudge:
		var ok := float(group.standing) >= float(rules().player.mediate_regard) and float(families[int(other)].standing) >= float(rules().player.mediate_regard) - 8.0
		return {"say": str(book.feud).format({"otra": str(families[int(other)].surname)}), "reply": str(book.feud_yes if ok else book.feud_no), "do": "paz_familias" if ok else "", "other": int(other), "mood": 3, "feel": "ternura"}
	if not (hall.candidates as Array).is_empty():
		var pick := events.vote_of(c)
		var plan: Dictionary = rules().platforms[str((hall.plans as Array)[(hall.candidates as Array).find(pick)])] if pick >= 0 else {}
		return {"say": str(book.vote), "reply": str(book.vote_reply).format({"yo": full_name(pick), "a": str(plan.says)}) if pick >= 0 else str(book.vote_none), "do": "preguntar", "mood": 1, "feel": "calma"}
	return {"say": str(book.family), "reply": family_line(c), "do": "preguntar", "mood": 2, "feel": "ternura"}


## Lo que contesta cuando le preguntas por los suyos.
func family_line(c: int) -> String:
	var lines: Dictionary = rules().talk.lines
	var f := family[c]
	var group := families[f]
	var list := members(f).filter(func(other: int) -> bool: return other != c)
	if list.is_empty():
		return str(lines.solo)
	if int(group.mourning) >= day:
		var gone := (group.members as Array).filter(func(other: int) -> bool: return status[other] == GONE)
		return str(lines.luto).format({"yo": first[gone.back()] if not gone.is_empty() else "los nuestros"})
	for other: int in list:
		if status[other] == JAILED:
			return str(lines.preso).format({"yo": first[other]})
	if int(group.arrears) > 0:
		return str(lines.deuda)
	for other: String in group.grudge:
		return str(lines.feudo).format({"otra": str(families[int(other)].surname)})
	if int(group.wedding) >= day - 2 and int(group.wedding) > 0:
		return str(lines.boda).format({"yo": first[list[0]]})
	for other: int in list:
		if work[other] == JOBLESS and status[other] == FREE:
			return str(lines.paro).format({"yo": first[other]})
	return str(lines.bien)


func answered(one: Resident, option: Dictionary) -> void:
	var c := citizen(one)
	if c < 0:
		return
	match str(option.get("do", "")):
		"prestar":
			var lend := Economy.debit(int(rules().player.lend), "regalo")
			money[c] += float(lend) + maxf(0.0, -money[c])
			families[family[c]].arrears = 0
			add_regard(c, float(rules().player.lend_regard))
			spread(c, float(rules().player.lend_regard))
		"paz_familias":
			events.reconcile(family[c], int(option.other), -1)


## Das tu apoyo a un candidato: quien te aprecia le escucha; quien no, vota al otro.
func back(index: int) -> bool:
	var list: Array = hall.candidates
	if index < 0 or index >= list.size():
		return false
	hall.backed = int(list[index])
	return true


# --- Lo que ve el jugador ----------------------------------------------------

func summary() -> Dictionary:
	var mayor := int(hall.mayor)
	return {
		"day": day,
		"people": count - Array(status).count(GONE),
		"mayor": full_name(mayor) if mayor >= 0 else "nadie",
		"judge": full_name(int(hall.judge)),
		"tax": float(hall.tax),
		"treasury": float(hall.treasury),
		"jobless": jobless_rate(),
		"wealth": wealth(),
		"prices": float(price.comida),
		"open": businesses.filter(func(shop: Dictionary) -> bool: return bool(shop.open)).size(),
		"shops": businesses.size(),
		"vote_in": int(hall.vote_day) - day,
		"record": court.record,
		"charges": court.sheet.size(),
	}


# --- Guardar -----------------------------------------------------------------

func export_state() -> Dictionary:
	var pairs := {}
	for key: int in ties:
		pairs[str(key)] = snappedf(float(ties[key]), 0.1)
	var past_of := {}
	for key: int in history:
		past_of[str(key)] = history[key]
	var homes: Array = []
	for group in families:
		var copy := group.duplicate(true)
		copy.home = [(group.home as Vector3).x, (group.home as Vector3).z]
		homes.append(copy)
	return {
		"day": day, "first": Array(first), "woman": Array(woman), "origin": Array(origin), "age": Array(age), "family": Array(family), "elder": Array(elder),
		"spouse": Array(spouse), "dating": Array(dating), "since": Array(since), "money": Array(money), "mood": Array(mood), "regard": Array(regard),
		"generous": Array(generous), "work": Array(work), "status": Array(status), "until": Array(until), "seat": Array(seat),
		"families": homes, "ties": pairs, "history": past_of, "businesses": businesses.duplicate(true), "hall": hall.duplicate(true),
		"debts": debts.duplicate(true), "chronicle": chronicle.slice(maxi(0, chronicle.size() - 40)), "price": price.duplicate(),
		"court": court.export_state() if court != null else {}, "events": events.export_state() if events != null else {},
	}


func import_state(state: Dictionary) -> void:
	_pending = state
	if count > 0:
		_import(state)


func _import(state: Dictionary) -> void:
	_pending = {}
	if state.is_empty() or (state.get("first", []) as Array).size() != count or (state.get("seat", []) as Array).size() != bodies:
		return
	day = int(state.day)
	first = PackedStringArray(state.first)
	for title: String in ["woman", "origin", "elder", "status"]:
		set(title, PackedByteArray((state[title] as Array).map(func(value: Variant) -> int: return int(value))))
	for title: String in ["age", "family", "spouse", "dating", "since", "work", "until", "seat"]:
		set(title, PackedInt32Array((state[title] as Array).map(func(value: Variant) -> int: return int(value))))
	for title: String in ["money", "mood", "regard", "generous"]:
		set(title, PackedFloat32Array(state[title] as Array))
	slot.fill(-1)
	for i in bodies:
		slot[seat[i]] = i
		if town != null:
			_seen[i] = town.residents[i].opinion
	families.clear()
	for saved: Dictionary in state.families:
		var group := saved.duplicate(true)
		group.home = Vector3(float(saved.home[0]), 0.1, float(saved.home[1]))
		group.members = (saved.members as Array).map(func(value: Variant) -> int: return int(value))
		for title: String in ["id", "arrears", "children", "told", "mourning", "wedding"]:
			group[title] = int(group.get(title, 0))
		families.append(group)
	ties.clear()
	for c in count:
		_links[c] = []
	for key: String in state.ties:
		@warning_ignore("integer_division")
		_seat_tie(int(key) / PAIR, int(key) % PAIR, float(state.ties[key]))
	history.clear()
	for key: String in state.get("history", {}):
		history[int(key)] = state.history[key]
	businesses.clear()
	for saved: Dictionary in state.businesses:
		var shop := saved.duplicate(true)
		shop.staff = (saved.staff as Array).map(func(value: Variant) -> int: return int(value))
		for title: String in ["owner", "jobs", "red", "strike"]:
			shop[title] = int(shop[title])
		businesses.append(shop)
	hall = (state.hall as Dictionary).duplicate(true)
	for title: String in ["mayor", "judge", "vote_day", "guard", "backed"]:
		hall[title] = int(hall.get(title, -1))
	hall.candidates = (hall.get("candidates", []) as Array).map(func(value: Variant) -> int: return int(value))
	debts.assign((state.get("debts", []) as Array).duplicate(true))
	for debt in debts:
		debt.from = int(debt.from)
		debt.to = int(debt.to)
		debt.day = int(debt.day)
	chronicle.assign((state.get("chronicle", []) as Array).duplicate(true))
	price = (state.get("price", price) as Dictionary).duplicate()
	court.import_state(state.get("court", {}))
	events.import_state(state.get("events", {}))
