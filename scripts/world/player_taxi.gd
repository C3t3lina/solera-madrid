class_name PlayerTaxi
extends TaxiRide
## Taxi pedido por el jugador. Viene de verdad hasta el bordillo; el trayecto se resume en un fundido.


static func story_rule(key: String) -> float:
	return float(GameData.dig(GameData.story, "taxi." + key))


## Falso si no hay calle cerca o está ocupada.
func call_from(player: Node3D) -> bool:
	var data := plan(player.global_position, GameData.city, 20.0, story_rule("reach"), true)
	if data.is_empty() or not dispatch(data):
		return false
	fare = player
	return true


func tick(delta: float) -> void:
	if not is_instance_valid(car):
		queue_free()
		return
	age += delta
	match phase:
		"call":
			if car.driver != null:
				_next("gone")
			elif _arrived(trip.here):
				car.park()
				_next("wait")
				EventBus.toast_requested.emit("Tu taxi ha llegado. Acércate y pulsa E.")
			elif age > rule("wait_seconds"):
				_drive_on()
				_next("leave")
		"wait":
			if car.driver != null:
				_next("gone")
			elif age > story_rule("wait_seconds"):
				EventBus.toast_requested.emit("El taxi se ha cansado de esperar.")
				_drive_on()
				_next("leave")
		_:
			super.tick(delta)


func can_board(player: Node3D) -> bool:
	return phase == "wait" and car.driver == null and player.global_position.distance_to(car.global_position) < 3.6


func board(player: Node3D) -> void:
	var box := get_tree().get_first_node_in_group("dialog_box") as DialogBox
	if box == null:
		return
	var places: Array = GameData.dig(GameData.story, "taxi.places")
	var price := int(story_rule("fare"))
	var says: Array = places.slice(0, 6).map(func(place: Array) -> String: return str(place[0]))
	says.append("A ningún sitio, perdone")
	age = 0.0
	box.ask("¿Adónde vamos? Son %s." % Economy.format_money(price), says, func(index: int) -> void:
		if index >= places.size():
			return
		if Economy.balance < price:
			EventBus.toast_requested.emit("No te llega para el taxi.")
			return
		Economy.debit(price, "taxi")
		Sound.play_door(car.global_position)
		box.narrate.call_deferred(["Un cuarto de hora después…"], _arrive.bind(player, str(places[index][1]))))


func _arrive(player: Node3D, marker: String) -> void:
	player.global_position = arrival(marker)
	player.set("velocity", Vector3.ZERO)
	GameClock.set_hour(GameClock.hour + story_rule("minutes") / 60.0)
	GameFlow.story.note("viaje")
	car.queue_free()
	queue_free()


## Un paso al lado del sitio: nunca encima del mostrador.
static func arrival(marker: String) -> Vector3:
	var at := CityLayout.marker_position(GameData.city, marker)
	return at + (Vector3(4.6, 0.2, 0.0) if marker == "piso" else Vector3(0.0, 0.2, 1.9))
