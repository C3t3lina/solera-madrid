class_name Souk
extends Node3D
## El zoco y el riad. Se regatea hablando: cada vendedor tiene su aguante y un precio del que no baja.
## Lo comprado aparece en el piso.

const PATH := "res://data/souk.json"

static var _data: Dictionary = {}

var owned: Array = []
var closed: Dictionary = {} ## Puesto -> día en que se cansó de ti.
var tea_day := -1
var _beats: Array = []


static func rules() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


func _ready() -> void:
	name = "Souk"
	add_to_group("souk")
	for stall: Dictionary in rules().stalls:
		var seller := Humanoid.build({"model": stall.model}, 1.72)
		# Detrás del mostrador, mirando al cliente.
		seller.position = Vector3(stall.at[0], 0.05, stall.at[1]) + Vector3(-0.75 * stall.face, 0, 0)
		seller.rotation.y = PI * 0.5 * stall.face
		seller.set_meta("stall", stall.id)
		add_child(seller)
	_furnish(CityLayout.marker_position(GameData.city, "piso"))


# --- Regateo, sin escena ---------------------------------------------------------------------

## Estado de una negociación. El suelo cambia un poco cada día.
static func deal(stall: Dictionary, day: int) -> Dictionary:
	var ask := int(stall.ask)
	var mood := fposmod(sin(day * 7.13 + ask) * 9173.3, 1.0) * 0.12
	return {"ask": ask, "price": ask, "floor": roundi(ask * (float(stall.floor) + mood)), "patience": int(stall.patience), "calls": bool(stall.calls), "last": 0, "called": false}


## Lo que ofreces: primero la mitad, después a medio camino entre tu última oferta y su precio.
static func next_offer(state: Dictionary) -> int:
	if int(state.last) == 0:
		return maxi(1, roundi(int(state.ask) * 0.45))
	return mini(int(state.price) - 1, ceili((int(state.last) + int(state.price)) * 0.5))


## Devuelve "acepta", "contra" o "harto".
static func offer(state: Dictionary, amount: int) -> String:
	state.last = amount
	if amount >= int(state.floor):
		state.price = amount
		return "acepta"
	state.patience = int(state.patience) - 1
	if int(state.patience) < 0:
		return "harto"
	state.price = maxi(ceili(int(state.floor) * 1.06), roundi(int(state.price) - (int(state.price) - amount) * 0.4))
	return "contra"


## Irse también es negociar: "llama" con mejor precio una sola vez, o "adios".
static func leave(state: Dictionary) -> String:
	if not bool(state.calls) or bool(state.called) or int(state.last) == 0:
		return "adios"
	state.called = true
	state.price = mini(int(state.price), ceili(int(state.floor) * 1.04))
	return "llama"


# --- En el puesto ----------------------------------------------------------------------------

func stall_near(at: Vector3) -> Dictionary:
	for stall: Dictionary in rules().stalls:
		var front := Vector3(float(stall.at[0]) + 1.9 * float(stall.face), at.y, float(stall.at[1]))
		if absf(at.y) < 1.5 and at.distance_to(front) < float(rules().reach):
			return stall
	return {}


func at_riad(at: Vector3) -> bool:
	var spot := CityLayout.marker_position(GameData.city, "riad")
	return spot != Vector3.ZERO and at.y < 2.0 and at.distance_to(spot) < 3.2


func hint(at: Vector3) -> String:
	if at_riad(at):
		return "E  Sentarse con Khadija"
	var stall := stall_near(at)
	return "" if stall.is_empty() else "E  %s" % stall.item


func use(at: Vector3) -> bool:
	if at_riad(at):
		_receive()
		return true
	var stall := stall_near(at)
	if stall.is_empty():
		return false
	if owned.has(stall.id):
		_toast(_line("have", {}, stall))
	elif int(closed.get(stall.id, -1)) == GameFlow.story.day:
		_toast(_line("closed", {}, stall))
	else:
		_haggle(stall)
	return true


func _haggle(stall: Dictionary) -> void:
	var box := _box()
	if box == null or box.is_open():
		return
	var state := deal(stall, GameFlow.story.day)
	_beats = [{"text": _fill(str(stall.hello), state, stall) + "\n" + str(stall.note), "options": _choices(state, stall)}]
	box.converse(str(stall.seller), _beats, null, _picked.bind(state, stall), Callable())


func _choices(state: Dictionary, stall: Dictionary) -> Array:
	var bid := next_offer(state)
	var out := [{"say": _line("buy", state, stall), "do": "pagar"}]
	if bid < int(state.price):
		out.append({"say": _line("offer", {"last": bid, "price": state.price}, stall), "do": "ofrecer", "bid": bid})
	out.append({"say": _line("leave", state, stall), "do": "irse"})
	return out


func _picked(option: Dictionary, state: Dictionary, stall: Dictionary) -> void:
	match str(option.do):
		"pagar":
			_sell(state, stall, "sold")
		"ofrecer":
			match offer(state, int(option.bid)):
				"acepta":
					_sell(state, stall, "accept")
				"contra":
					var lines: Array = rules().text.counter
					_beats.append({"text": _fill(str(lines[int(state.patience) % lines.size()]), state, stall), "options": _choices(state, stall)})
				"harto":
					closed[stall.id] = GameFlow.story.day
					_beats.append({"text": _line("tired", state, stall)})
		"irse":
			if leave(state) == "llama":
				_beats.append({"text": _line("call", state, stall), "options": [{"say": _line("buy", state, stall), "do": "pagar"}, {"say": _line("leave", state, stall), "do": "irse"}]})
			else:
				_beats.append({"text": _line("bye", state, stall)})


func _sell(state: Dictionary, stall: Dictionary, words: String) -> void:
	var price := int(state.price)
	if Economy.balance < price:
		_beats.append({"text": _line("short", state, stall)})
		return
	Economy.debit(price, "zoco")
	owned.append(stall.id)
	_show_owned()
	_beats.append({"text": _line(words, state, stall)})
	_toast(_line("home", state, stall))
	GameFlow.story.note("comprar")


func _line(key: String, state: Dictionary, stall: Dictionary) -> String:
	return _fill(str(rules().text[key]), state, stall)


func _fill(line: String, state: Dictionary, stall: Dictionary) -> String:
	return line.format({
		"precio": Economy.format_money(int(state.get("price", 0))),
		"oferta": Economy.format_money(int(state.get("last", 0))),
		"salida": Economy.format_money(int(stall.ask)),
		"quien": stall.seller,
		"objeto": stall.item,
	})


# --- Riad ------------------------------------------------------------------------------------

func _receive() -> void:
	var box := _box()
	if box == null or box.is_open():
		return
	var words: Dictionary = rules().riad
	var price := int(words.price)
	box.ask(str(words.ask), [words.tea, str(words.rest).format({"precio": Economy.format_money(price)}), words.no], serve)


## 0: té. 1: descansar. 2: nada.
func serve(index: int) -> void:
	var words: Dictionary = rules().riad
	if index == 0:
		if tea_day == GameFlow.story.day:
			_toast(str(words.tea_again))
			return
		tea_day = GameFlow.story.day
		Needs.hunger = minf(100.0, Needs.hunger + 18.0)
		Needs.mood = minf(100.0, Needs.mood + 14.0)
		_toast(str(words.tea_done))
	elif index == 1:
		if Economy.balance < int(words.price):
			Needs.mood = minf(100.0, Needs.mood + 6.0)
			_toast(str(words.rest_short))
			return
		Economy.debit(int(words.price), "riad")
		Needs.sleep()
		_toast(str(words.rest_done))


# --- En casa ---------------------------------------------------------------------------------

## Lo que has traído del zoco, colocado en el piso.
func _furnish(home: Vector3) -> void:
	if home == Vector3.ZERO:
		return
	var clay := HomeKit.paint(Color(0.72, 0.3, 0.14), 0.2)
	var gold := HomeKit.paint(Color(0.82, 0.6, 0.24), 0.3, 0.85)
	var rug := _prop("alfombra", home + Vector3(-0.2, 0.094, -0.1))
	HomeKit.box(rug, Vector3.ZERO, Vector3(2.3, 0.016, 1.55), HomeKit.paint(Color(0.9, 0.86, 0.76), 1.0))
	for i in 5:
		HomeKit.box(rug, Vector3(-0.8 + i * 0.4, 0.009, 0), Vector3(0.26, 0.008, 0.26), HomeKit.paint(Color(0.14, 0.12, 0.12) if i % 2 == 0 else Color(0.62, 0.16, 0.12), 1.0), Vector3(0, PI * 0.25, 0))
	for z: float in [-0.62, 0.62]:
		HomeKit.box(rug, Vector3(0, 0.009, z), Vector3(2.2, 0.008, 0.07), HomeKit.paint(Color(0.14, 0.12, 0.12), 1.0))
	var pot := _prop("tajin", home + Vector3(1.95, 0.95, 2.1))
	HomeKit.tube(pot, Vector3.ZERO, 0.13, 0.17, 0.07, clay)
	HomeKit.tube(pot, Vector3(0, 0.13, 0), 0.15, 0.03, 0.2, clay)
	HomeKit.tube(pot, Vector3(0, 0.25, 0), 0.035, 0.035, 0.05, clay)
	var jars := _prop("especias", home + Vector3(1.88, 1.7, 2.32))
	for i in 3:
		var tone: Color = [Color(0.85, 0.5, 0.06), Color(0.65, 0.12, 0.05), Color(0.46, 0.28, 0.1)][i]
		HomeKit.tube(jars, Vector3(i * 0.1 - 0.05, 0, 0), 0.036, 0.036, 0.1, HomeKit.paint(tone, 0.25))
		HomeKit.tube(jars, Vector3(i * 0.1 - 0.05, 0.06, 0), 0.038, 0.038, 0.02, gold)
	var shoes := _prop("babuchas", home + Vector3(-0.72, 0.1, -0.7))
	for x: float in [-0.07, 0.07]:
		HomeKit.box(shoes, Vector3(x, 0, 0), Vector3(0.1, 0.05, 0.27), HomeKit.paint(Color(0.86, 0.66, 0.1), 0.6), Vector3(0, x * 2.0, 0))
	var lantern := _prop("farol", home + Vector3(1.3, 2.05, -0.7))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.7, 0.35)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.55, 0.2)
	glow.emission_energy_multiplier = 1.8
	HomeKit.tube(lantern, Vector3(0, 0.38, 0), 0.008, 0.008, 0.5, gold)
	HomeKit.tube(lantern, Vector3(0, 0.16, 0), 0.11, 0.02, 0.12, gold)
	HomeKit.tube(lantern, Vector3.ZERO, 0.09, 0.09, 0.2, glow)
	for i in 8:
		HomeKit.box(lantern, Vector3(cos(i * TAU / 8.0) * 0.1, 0, sin(i * TAU / 8.0) * 0.1), Vector3(0.018, 0.22, 0.018), gold)
	HomeKit.tube(lantern, Vector3(0, -0.12, 0), 0.03, 0.11, 0.05, gold)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.68, 0.36)
	light.light_energy = 0.7
	light.omni_range = 4.0
	lantern.add_child(light)
	_show_owned()


func _prop(id: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	node.set_meta("recuerdo", id)
	node.add_to_group("recuerdo")
	add_child(node)
	return node


func _show_owned() -> void:
	for node in get_children():
		if node.has_meta("recuerdo"):
			(node as Node3D).visible = owned.has(node.get_meta("recuerdo"))


func _toast(line: String) -> void:
	EventBus.toast_requested.emit(line)


func _box() -> DialogBox:
	return get_tree().get_first_node_in_group("dialog_box") as DialogBox


func export_state() -> Dictionary:
	return {"owned": owned.duplicate(), "closed": closed.duplicate(), "tea_day": tea_day}


func import_state(state: Dictionary) -> void:
	owned = (state.get("owned", []) as Array).duplicate()
	closed = (state.get("closed", {}) as Dictionary).duplicate()
	tea_day = int(state.get("tea_day", -1))
	_show_owned()
