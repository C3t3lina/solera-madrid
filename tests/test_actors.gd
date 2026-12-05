extends RefCounted

func run(_tree: SceneTree) -> Array:
	var out: Array = []
	var brain := PedestrianBrain.new()
	var route := PackedVector3Array([Vector3(0, 0, 0), Vector3(5, 0, 0)])
	brain.set_route(route)
	var step: Dictionary = brain.update(Vector3(0, 0, 0), 0.1, "wander")
	out.append(TestUtil.check("peaton_camina", step.velocity.x > 0.0, str(step.velocity)))
	var idle: Dictionary = brain.update(Vector3(0, 0, 0), 0.1, "idle_home")
	out.append(TestUtil.check("horario_para_al_peaton", idle.velocity == Vector3.ZERO and idle.state == "idle"))
	brain.flee_from(Vector3(5, 0, 0), 3.0)
	var flee: Dictionary = brain.update(Vector3(0, 0, 0), 0.1, "wander")
	out.append(TestUtil.check("peaton_huye", flee.state == "flee" and flee.velocity.x < 0.0, str(flee.velocity)))
	var police := PoliceBrain.new()
	var combat: Dictionary = police.decide({"wanted": 3, "distance": 10, "sees": true, "player_in_vehicle": false, "player_speed": 0, "shoot_min_level": 3, "shoot_range": 26, "arrest_range": 1.8, "arrest_speed": 2.0})
	out.append(TestUtil.check("policia_dispara", bool(combat.shoot) and combat.mode == "combat"))
	var arrest: Dictionary = police.decide({"wanted": 2, "distance": 1.2, "sees": true, "player_in_vehicle": false, "player_speed": 0.4, "shoot_min_level": 3, "shoot_range": 26, "arrest_range": 1.8, "arrest_speed": 2.0})
	out.append(TestUtil.check("policia_detiene", bool(arrest.arrest)))
	var search: Dictionary = police.decide({"wanted": 4, "distance": 12, "sees": false, "player_in_vehicle": false, "player_speed": 4, "shoot_min_level": 3, "shoot_range": 26, "arrest_range": 1.8, "arrest_speed": 2.0})
	out.append(TestUtil.check("policia_busca_si_no_ve", search.mode == "search" and not bool(search.shoot)))
	var low: Dictionary = police.decide({"wanted": 2, "distance": 8, "sees": true, "player_in_vehicle": false, "player_speed": 3, "shoot_min_level": 3, "shoot_range": 26, "arrest_range": 1.8, "arrest_speed": 2.0})
	out.append(TestUtil.check("nivel_2_no_dispara_aun", not bool(low.shoot) and low.mode == "approach"))
	return out
