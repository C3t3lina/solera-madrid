class_name CasualtyLedger
extends RefCounted
## Cuenta víctimas "de golpe" y "seguidas" y dice qué respuesta toca. No conoce la escena.

var times: Array[float] = []
var streak := 0


func register(now: float, rules: Dictionary) -> void:
	expire(now, rules)
	times.append(now)
	streak += 1


## Una pausa larga sin víctimas corta la racha.
func expire(now: float, rules: Dictionary) -> void:
	if not times.is_empty() and now - times[-1] > float(rules.get("streak_reset_seconds", 180.0)):
		clear()
	var window := float(rules.get("burst_window_seconds", 45.0))
	while not times.is_empty() and now - times[0] > window and times.size() > 1:
		times.remove_at(0)


func burst(now: float, rules: Dictionary) -> int:
	var window := float(rules.get("burst_window_seconds", 45.0))
	return times.filter(func(at: float) -> bool: return now - at <= window).size()


func clear() -> void:
	times.clear()
	streak = 0


## Índice del escalón más alto que se cumple por una vía o por la otra.
func tier(now: float, rules: Dictionary) -> int:
	return tier_for(burst(now, rules), streak, rules)


static func tier_for(burst_count: int, streak_count: int, rules: Dictionary) -> int:
	var best := 0
	var tiers: Array = rules.get("tiers", [])
	for i in tiers.size():
		if burst_count >= int(tiers[i].get("min_burst", 0)) or streak_count >= int(tiers[i].get("min_streak", 0)):
			best = i
	return best
