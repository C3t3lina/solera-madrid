class_name Heist
extends Node
## Golpes de noche: forzar un comercio, salir con la caja y lo que eso le hace al barrio al día siguiente.

## Puerta que se está forzando: {shop, left}
var work: Dictionary = {}


func _ready() -> void:
	add_to_group("heist")


static func rules() -> Dictionary:
	return GameData.roles.heist


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


static func shop(id: String) -> Dictionary:
	for item: Dictionary in rules().shops:
		if str(item.id) == id:
			return item
	return {}


static func door(id: String) -> Vector3:
	return CityLayout.marker_position(GameData.city, id)


static func night() -> bool:
	return GameClock.hour >= float(rules().hours[0]) or GameClock.hour < float(rules().hours[1])


## Comercio que se puede forzar desde aquí, o vacío.
func target() -> Dictionary:
	var career := GameFlow.career
	var player := _player()
	if career.role != "caco" or player == null or not night() or str(player.get("mode")) != "foot":
		return {}
	for item: Dictionary in rules().shops:
		if int(career.robbed.get(item.id, 0)) != GameFlow.story.day and closed(str(item.id)) == false and door(str(item.id)).distance_to(player.global_position) < float(rules().reach):
			return item
	return {}


func hint() -> String:
	if not work.is_empty():
		return "Forzando la cerradura %s… %d" % [str(work.shop.of), ceili(float(work.left))]
	var item := target()
	return "" if item.is_empty() else "E  Forzar la cerradura %s" % str(item.of)


func force() -> bool:
	if not work.is_empty():
		return true
	var item := target()
	if item.is_empty():
		return false
	work = {"shop": item, "left": float(rules().seconds)}
	EventBus.toast_requested.emit(str(rules().text.start))
	Sound.play_door(_player().global_position)
	return true


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	_prices()
	if work.is_empty():
		return
	var player := _player()
	if player == null or door(str(work.shop.id)).distance_to(player.global_position) > float(rules().reach) + 0.6:
		work = {}
		EventBus.toast_requested.emit(str(rules().text.left))
		return
	for node in get_tree().get_nodes_in_group("combatant"):
		var guard := node as Combatant
		if guard != null and guard.side == "guard" and guard.alive() and guard.global_position.distance_to(player.global_position) < float(rules().guard_sees) and guard.sees(player):
			work = {}
			_alarm(str(rules().text.seen))
			return
	work.left -= delta
	if float(work.left) <= 0.0:
		_inside()


## roll fija la suerte de la alarma en las pruebas.
func _inside(roll: float = -1.0) -> void:
	var item: Dictionary = work.shop
	work = {}
	var career := GameFlow.career
	career.robbed[item.id] = GameFlow.story.day
	career.place = str(item.id)
	career.open(GameData.roles.special.caja)
	var risk := maxf(0.08, float(rules().alarm) - career.rank_index() * float(rules().alarm_per_rank))
	var who := _witness()
	if who != null and (roll if roll >= 0.0 else randf()) < float(rules().witness_calls):
		who.opinion = maxf(0.0, who.opinion - 25.0)
		who.learn("hurto", true)
		_alarm(str(rules().text.witness).replace("{uno}", who.name))
	elif (roll if roll >= 0.0 else randf()) < risk:
		_alarm(str(rules().text.alarm))


## El vecino más cercano que te está viendo hacerlo.
func _witness() -> Resident:
	var town := get_tree().get_first_node_in_group("neighbors") as Neighbors
	var best: Resident = null
	var reach := float(rules().witness_reach)
	for one in town.residents:
		if one.indoors or one.away or not is_instance_valid(one.body):
			continue
		var gap := one.body.global_position.distance_to(_player().global_position)
		if gap < reach:
			best = one
			reach = gap
	return best


func _alarm(line: String) -> void:
	EventBus.toast_requested.emit(line)
	Sound.play_roar(_player().global_position, 2.6)
	Wanted.set_level(maxi(Wanted.level, int(rules().wanted)))
	var threat := get_tree().get_first_node_in_group("threat") as Threat
	if threat != null:
		threat.come_here(_player().global_position)


# --- Lo que le queda al barrio -----------------------------------------------

static func closed(id: String) -> bool:
	return int(GameFlow.career.closed.get(id, 0)) >= GameFlow.story.day


static func dear() -> bool:
	return int(GameFlow.career.dear.get("bar", 0)) >= GameFlow.story.day


## Verdadero si ese comercio no atiende hoy. Lo dice al llamar a la puerta.
static func turns_away(id: String) -> bool:
	if not closed(id):
		return false
	EventBus.toast_requested.emit(str(rules().text.closed).replace("{tienda}", str(shop(id).name)))
	return true


func _prices() -> void:
	var cost := int(rules().meal_dear) if dear() else int(rules().meal)
	var society := get_tree().get_first_node_in_group("society") as Society
	if society != null and society.count > 0:
		cost = maxi(1, int(round(cost * society.player_price("comida", "bar"))))
	if Needs.meal_cost != cost:
		Needs.meal_cost = cost
