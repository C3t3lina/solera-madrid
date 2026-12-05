extends Node
## Reloj de juego. En esta versión la hora está fija para la luz; los horarios NPC ya la consultan.

var hour: float = 16.5
var frozen: bool = true
var minutes_per_real_second: float = 0.0

func _process(delta: float) -> void:
	if frozen:
		return
	hour = fposmod(hour + (delta * minutes_per_real_second) / 60.0, 24.0)


func set_hour(value: float) -> void:
	hour = fposmod(value, 24.0)


func activity(schedule_id: String) -> String:
	return ScheduleBook.activity_at(GameData.schedule(schedule_id), hour)


func clock_text() -> String:
	var h := int(hour) % 24
	var m := int((hour - float(h)) * 60.0)
	return "%02d:%02d" % [h, m]
