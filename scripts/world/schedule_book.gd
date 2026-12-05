class_name ScheduleBook
extends RefCounted
## Resuelve franjas horarias, también las que cruzan la medianoche.

static func activity_at(slots: Array, hour: float) -> String:
	var h := fposmod(hour, 24.0)
	for slot in slots:
		if typeof(slot) != TYPE_DICTIONARY:
			continue
		var start := float(slot.get("from", 0))
		var finish := float(slot.get("to", 0))
		var activity := str(slot.get("activity", "wander"))
		if start <= finish:
			if h >= start and h < finish:
				return activity
		else:
			if h >= start or h < finish:
				return activity
	return "wander"
