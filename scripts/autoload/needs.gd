extends Node
## Hambre y energía del protagonista. Bajan con el reloj de juego.

var hunger := 78.0
var energy := 82.0
var hygiene := 70.0
var mood := 74.0
var down := false
var down_until := 0.0
var now := 0.0
var last_hour := -1.0
## Un día entero cansa y da hambre, pero deja jugar: hay que comer un par de veces.
var hunger_per_minute := 0.12
var energy_per_minute := 0.08
var hygiene_per_minute := 0.05
var meal_cost := 15
var rent := 25
var owned: Array = []
var shift_until := 0.0
var arrears := 0
var flat_locked := false

func _ready() -> void:
	reset()


func reset() -> void:
	hunger = 78.0
	energy = 82.0
	hygiene = 70.0
	mood = 74.0
	down = false
	down_until = 0.0
	now = 0.0
	last_hour = -1.0
	owned = []
	shift_until = 0.0
	arrears = 0
	flat_locked = false


func _process(delta: float) -> void:
	if GameClock.frozen:
		return
	var minutes := delta * GameClock.minutes_per_real_second
	apply_minutes(minutes)
	now += delta
	if down and now >= down_until:
		wake()


func apply_minutes(minutes: float) -> void:
	if minutes <= 0.0 or down:
		return
	hunger = maxf(0.0, hunger - minutes * hunger_per_minute)
	energy = maxf(0.0, energy - minutes * energy_per_minute)
	hygiene = maxf(0.0, hygiene - minutes * hygiene_per_minute)
	if hunger < 30.0 or hygiene < 25.0:
		mood = maxf(0.0, mood - minutes * 0.4)
	else:
		mood = minf(100.0, mood + minutes * 0.15)
	_rent_if_new_day()
	if hunger <= 0.0 or energy <= 0.0:
		faint(6.0)


func can_use_flat() -> bool:
	return not flat_locked


func charge_rent() -> void:
	if Economy.balance >= rent:
		Economy.debit(rent, "canon")
	else:
		arrears += rent
		mood = maxf(0.0, mood - 8.0)
	flat_locked = arrears > 0


func pay_arrears() -> bool:
	if arrears <= 0:
		flat_locked = false
		return true
	if Economy.balance < arrears:
		return false
	Economy.debit(arrears, "canon")
	arrears = 0
	flat_locked = false
	mood = minf(100.0, mood + 5.0)
	return true


func note_run(delta: float) -> void:
	if down:
		return
	energy = maxf(0.0, energy - delta * 0.25)
	if energy <= 0.0:
		faint(6.0)


func move_factor() -> float:
	if down:
		return 0.0
	if hunger < 28.0 or energy < 28.0 or hygiene < 22.0 or mood < 22.0:
		return 0.85
	return 1.0


func is_down() -> bool:
	return down


func faint(seconds: float) -> void:
	if down:
		return
	down = true
	down_until = now + seconds
	hunger = 0.0 if hunger < 1.0 else hunger
	energy = 0.0 if energy < 1.0 else energy


func wake() -> void:
	down = false
	hunger = maxf(hunger, 22.0)
	energy = maxf(energy, 22.0)
	mood = maxf(mood, 30.0)


func eat() -> bool:
	if Economy.balance < meal_cost:
		return false
	Economy.debit(meal_cost, "comida")
	hunger = minf(100.0, hunger + 46.0)
	mood = minf(100.0, mood + 8.0)
	if down:
		wake()
	return true


func sleep() -> void:
	energy = minf(100.0, energy + 55.0)
	hygiene = minf(100.0, hygiene + 28.0)
	hunger = maxf(0.0, hunger - 6.0)
	mood = minf(100.0, mood + 6.0)
	if down:
		wake()


func sleep_floor() -> void:
	energy = minf(100.0, energy + 24.0)
	hunger = maxf(0.0, hunger - 4.0)
	mood = minf(100.0, mood + 2.0)
	if down:
		wake()


func wash() -> bool:
	if not can_use_flat():
		return false
	hygiene = minf(100.0, hygiene + 42.0)
	mood = minf(100.0, mood + 3.0)
	return true


func home_meal() -> bool:
	if not can_use_flat() or not owned.has("mesa"):
		return false
	var cost := 8
	if Economy.balance < cost:
		return false
	Economy.debit(cost, "mesa")
	hunger = minf(100.0, hunger + 28.0)
	mood = minf(100.0, mood + 5.0)
	if down:
		wake()
	return true


func use_lamp() -> bool:
	if not can_use_flat() or not owned.has("lampara"):
		return false
	mood = minf(100.0, mood + 12.0)
	return true


func work_shift() -> bool:
	if now < shift_until or energy < 8.0:
		return false
	shift_until = now + 8.0
	energy = maxf(0.0, energy - 12.0)
	hunger = maxf(0.0, hunger - 4.0)
	Economy.credit(40, "turno")
	mood = minf(100.0, mood + 4.0)
	return true


func work_favor(witnessed: bool) -> bool:
	if now < shift_until:
		return false
	shift_until = now + 12.0
	energy = maxf(0.0, energy - 18.0)
	mood = maxf(0.0, mood - 6.0)
	Economy.credit(90, "favor")
	if witnessed:
		Wanted.commit_crime("favor", true)
	return true


func buy_next() -> String:
	var catalog := ["cama", "mesa", "lampara"]
	for item in catalog:
		if owned.has(item):
			continue
		var price := 30 if item == "lampara" else 50
		if Economy.balance < price:
			return ""
		Economy.debit(price, item)
		owned.append(item)
		mood = minf(100.0, mood + 6.0)
		return item
	return ""


func _rent_if_new_day() -> void:
	var hour := GameClock.hour
	if last_hour < 0.0:
		last_hour = hour
		return
	if hour + 0.2 < last_hour:
		charge_rent()
	last_hour = hour


func export_state() -> Dictionary:
	return {
		"hunger": hunger,
		"energy": energy,
		"hygiene": hygiene,
		"mood": mood,
		"owned": owned.duplicate(),
		"arrears": arrears,
		"flat_locked": flat_locked,
	}


func import_state(state: Dictionary) -> void:
	hunger = clampf(float(state.get("hunger", hunger)), 0.0, 100.0)
	energy = clampf(float(state.get("energy", energy)), 0.0, 100.0)
	hygiene = clampf(float(state.get("hygiene", hygiene)), 0.0, 100.0)
	mood = clampf(float(state.get("mood", mood)), 0.0, 100.0)
	owned = state.get("owned", []).duplicate()
	arrears = maxi(0, int(state.get("arrears", 0)))
	flat_locked = bool(state.get("flat_locked", arrears > 0))


func hud_text() -> String:
	var line := "Hambre %d  Energía %d  Aseo %d  Ánimo %d" % [int(hunger), int(energy), int(hygiene), int(mood)]
	if flat_locked:
		line += "  · Canon %d" % arrears
	return line
