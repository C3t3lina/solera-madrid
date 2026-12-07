extends Node
## Pinta el disco del semáforo según la fase global. La IA lee la misma fase.

func _process(_delta: float) -> void:
	var phase := TrafficRules.phase(float(Time.get_ticks_msec()) / 1000.0)
	for node in get_tree().get_nodes_in_group("signal"):
		var bulb := node.get_node_or_null("Bulb") as MeshInstance3D
		if bulb == null or not bulb.material_override is StandardMaterial3D:
			continue
		var go := str(node.get_meta("open", "ew")) == phase
		var color := Color(0.25, 0.9, 0.28) if go else Color(0.92, 0.14, 0.08)
		var mat := bulb.material_override as StandardMaterial3D
		mat.albedo_color = color
		mat.emission = color
