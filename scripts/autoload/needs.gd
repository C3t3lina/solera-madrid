extends Node
## Hambre y energía del protagonista. Bajan con el reloj de juego.

var hunger := 78.0
var energy := 82.0
var down := false
var down_until := 0.0
var now := 0.0
var hunger_per_minute := 0.55
var energy_per_minute := 0.38
var meal_cost := 15

func _ready() -> void:
	reset()


func reset() -> void:
	hunger = 78.0
	energy = 82.0
	down = false
	down_until = 0.0
	now = 0.0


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
	if hunger <= 0.0 or energy <= 0.0:
		faint(6.0)


func note_run(delta: float) -> void:
	if down:
		return
	energy = maxf(0.0, energy - delta * 1.4)
	if energy <= 0.0:
		faint(6.0)


func move_factor() -> float:
	if down:
		return 0.0
	if hunger < 28.0 or energy < 28.0:
		return 0.58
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


func eat() -> bool:
	if Economy.balance < meal_cost:
		return false
	Economy.debit(meal_cost, "comida")
	hunger = minf(100.0, hunger + 46.0)
	if down:
		wake()
	return true


func sleep() -> void:
	energy = minf(100.0, energy + 55.0)
	hunger = maxf(0.0, hunger - 6.0)
	if down:
		wake()


func hud_text() -> String:
	return "Hambre %d   Energía %d" % [int(hunger), int(energy)]
