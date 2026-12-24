class_name Lawn
extends RefCounted
## Matas de hierba de los parques, repartidas por parcelas que sólo se dibujan de cerca.

const PLOT := 14.0
const SEEN := 42.0

var _mesh: ArrayMesh


## `each_m2`: matas por metro cuadrado. En el móvil se planta la mitad.
func plant(parent: Node3D, piece: Rect2, ground: float, each_m2: float, material: Material, seed: int) -> int:
	if _mesh == null:
		_mesh = _tuft()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var thick := each_m2 * (0.5 if OS.has_feature("mobile") else 1.0)
	var total := 0
	var x := piece.position.x
	while x < piece.end.x:
		var z := piece.position.y
		while z < piece.end.y:
			var plot := Rect2(x, z, PLOT, PLOT).intersection(piece)
			var count := int(plot.get_area() * thick)
			if count > 0:
				_plot(parent, plot.grow(-0.12), ground, count, material, rng)
				total += count
			z += PLOT
		x += PLOT
	return total


func _plot(parent: Node3D, plot: Rect2, ground: float, count: int, material: Material, rng: RandomNumberGenerator) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = _mesh
	multi.instance_count = count
	var middle := plot.get_center()
	for i in count:
		var at := Vector3(rng.randf_range(plot.position.x, plot.end.x) - middle.x, 0, rng.randf_range(plot.position.y, plot.end.y) - middle.y)
		var size := rng.randf_range(0.6, 1.25)
		multi.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * rng.randf_range(0.7, 1.2), size)), at))
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = material
	node.position = Vector3(middle.x, ground, middle.y)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = SEEN
	node.visibility_range_end_margin = 4.0
	node.add_to_group("lawn")
	parent.add_child(node)


## Una mata: briznas abiertas en abanico, dos triángulos y punta cada una.
func _tuft() -> ArrayMesh:
	const BLADES := 9
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in BLADES:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * (float(i) + rng.randf()) / BLADES)
		var side := out.cross(Vector3.UP) * 0.008
		var root := out * rng.randf_range(0.01, 0.09)
		var tall := rng.randf_range(0.09, 0.19)
		var bend := root + out * tall * 0.25 + Vector3.UP * tall * 0.6
		var tip := root + out * tall * rng.randf_range(0.5, 0.9) + Vector3.UP * tall
		for corner: Array in [[root - side, 0.0], [root + side, 0.0], [bend + side * 0.7, 0.6], [root - side, 0.0], [bend + side * 0.7, 0.6], [bend - side * 0.7, 0.6], [bend - side * 0.7, 0.6], [bend + side * 0.7, 0.6], [tip, 1.0]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.0, corner[1]))
			st.add_vertex(corner[0])
	return st.commit()
