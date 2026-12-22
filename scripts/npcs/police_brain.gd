class_name PoliceBrain
extends RefCounted

func decide(ctx: Dictionary) -> Dictionary:
	var mode := "approach"
	var shoot := false
	var arrest := false
	var wanted := int(ctx.get("wanted", 0))
	var distance := float(ctx.get("distance", 999.0))
	var sees := bool(ctx.get("sees", false))
	var in_vehicle := bool(ctx.get("player_in_vehicle", false))
	var player_speed := float(ctx.get("player_speed", 0.0))
	var shoot_min := int(ctx.get("shoot_min_level", 3))
	var shoot_range := float(ctx.get("shoot_range", 26.0))
	var arrest_range := float(ctx.get("arrest_range", 1.8))
	var arrest_speed := float(ctx.get("arrest_speed", 2.0))
	var lethal := bool(ctx.get("lethal", false))
	if not sees:
		mode = "search"
	elif lethal and distance <= shoot_range:
		# Con orden letal no hay detención posible.
		mode = "combat"
		shoot = true
	elif wanted >= shoot_min and distance <= shoot_range:
		mode = "combat"
		shoot = true
	elif (not lethal) and (not in_vehicle) and distance <= arrest_range and player_speed <= arrest_speed:
		mode = "arrest"
		arrest = true
	return {"mode": mode, "shoot": shoot, "arrest": arrest}


func pursuit_point(player_pos: Vector3, last_seen: Vector3, sees: bool) -> Vector3:
	if sees:
		return player_pos
	return last_seen
