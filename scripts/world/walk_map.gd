class_name WalkMap
extends RefCounted
## Por dónde se puede andar. Mide la ciudad ya construida metro a metro y busca caminos que rodean lo que estorba.
## Cruzar la calzada cuesta más que ir por la acera; el paso de cebra, no.

const STEP := 1.0
const PER_FRAME := 2600

var grid := AStarGrid2D.new()
var ready := false
var _origin := Vector2(-215, -112)
var _size := Vector2i(417, 424)


func build(world: Node3D) -> void:
	grid.region = Rect2i(Vector2i.ZERO, _size)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var space := world.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var body := BoxShape3D.new()
	body.size = Vector3(1.02, 0.9, 1.02)
	query.shape = body
	query.collision_mask = Layers.WORLD
	var parked: Array[Vector2] = []
	for node in world.get_tree().get_nodes_in_group("vehicle"):
		if str(node.get("role")) in ["parked", "mission"]:
			parked.append(Vector2((node as Node3D).global_position.x, (node as Node3D).global_position.z))
	var count := 0
	for x in _size.x:
		for z in _size.y:
			var cell := Vector2i(x, z)
			var at := to_world(cell)
			query.transform.origin = at + Vector3.UP * 0.75
			var shut := not space.intersect_shape(query, 1).is_empty()
			for car in parked:
				shut = shut or absf(car.x - at.x) < 2.8 and absf(car.y - at.z) < 1.4
			if shut:
				grid.set_point_solid(cell)
			elif absf(at.x + 30.0) > 2.6 and CityLayout.on_carriageway(GameData.city, at):
				grid.set_point_weight_scale(cell, 5.0)
			count += 1
			if count % PER_FRAME == 0:
				await world.get_tree().physics_frame
				if not is_instance_valid(world) or not world.is_inside_tree():
					return
				space = world.get_world_3d().direct_space_state
	ready = true


func to_cell(at: Vector3) -> Vector2i:
	return Vector2i(((Vector2(at.x, at.z) - _origin) / STEP).round()).clamp(Vector2i.ZERO, _size - Vector2i.ONE)


func to_world(cell: Vector2i) -> Vector3:
	return Vector3(_origin.x + cell.x * STEP, 0.1, _origin.y + cell.y * STEP)


## La casilla libre más cercana.
func snap(at: Vector3) -> Vector3:
	var cell := to_cell(at)
	if not grid.is_point_solid(cell):
		return Vector3(at.x, 0.1, at.z)
	for ring in range(1, 9):
		for dx in range(-ring, ring + 1):
			for dz in range(-ring, ring + 1):
				var next := cell + Vector2i(dx, dz)
				if maxi(absi(dx), absi(dz)) == ring and grid.is_in_boundsv(next) and not grid.is_point_solid(next):
					return to_world(next)
	return Vector3.INF


## Camino hasta allí, ya sin las esquinas que sobran. Vacío si no se puede llegar.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var start := snap(from)
	var end := snap(to)
	if not ready or start == Vector3.INF or end == Vector3.INF:
		return out
	var cells := grid.get_id_path(to_cell(start), to_cell(end))
	if cells.is_empty():
		return out
	var last := 0
	for i in range(2, cells.size()):
		if not _straight(cells[last], cells[i]):
			last = i - 1
			out.append(to_world(cells[last]))
	out.append(end)
	return out


## Línea libre y toda del mismo terreno: así no recorta por la calzada.
func _straight(a: Vector2i, b: Vector2i) -> bool:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
	if steps > 24:
		return false
	var kind := grid.get_point_weight_scale(a)
	for i in range(1, steps + 1):
		var cell := Vector2i((Vector2(a) + Vector2(b - a) * float(i) / float(steps)).round())
		if grid.is_point_solid(cell) or not is_equal_approx(grid.get_point_weight_scale(cell), kind):
			return false
	return true
