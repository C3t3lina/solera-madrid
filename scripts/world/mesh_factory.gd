class_name MeshFactory
extends RefCounted

static func box(size: Vector3, tile_m: float = 2.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := size.x
	var y := size.y
	var z := size.z
	var hx := x * 0.5
	var hz := z * 0.5
	# La tapa mira hacia arriba con el orden original. Las paredes necesitan el orden inverso.
	_face(st, Vector3(-hx, y, hz), Vector3(hx, y, hz), Vector3(hx, y, -hz), Vector3(-hx, y, -hz), x / tile_m, z / tile_m)
	_wall(st, Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, y, -hz), Vector3(-hx, y, -hz), x / tile_m, y / tile_m)
	_wall(st, Vector3(hx, 0, hz), Vector3(-hx, 0, hz), Vector3(-hx, y, hz), Vector3(hx, y, hz), x / tile_m, y / tile_m)
	_wall(st, Vector3(-hx, 0, hz), Vector3(-hx, 0, -hz), Vector3(-hx, y, -hz), Vector3(-hx, y, hz), z / tile_m, y / tile_m)
	_wall(st, Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(hx, y, hz), Vector3(hx, y, -hz), z / tile_m, y / tile_m)
	_face(st, Vector3(-hx, 0, hz), Vector3(hx, 0, hz), Vector3(hx, 0, -hz), Vector3(-hx, 0, -hz), x / tile_m, z / tile_m)
	st.generate_normals()
	return st.commit()


static func quad(width: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var hh := height * 0.5
	_face(st, Vector3(-hw, -hh, 0), Vector3(hw, -hh, 0), Vector3(hw, hh, 0), Vector3(-hw, hh, 0), 1.0, 1.0)
	st.generate_normals()
	return st.commit()


static func annulus(inner_r: float, outer_r: float, segments: int = 48) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var i0 := Vector3(cos(a0) * inner_r, 0, sin(a0) * inner_r)
		var o0 := Vector3(cos(a0) * outer_r, 0, sin(a0) * outer_r)
		var i1 := Vector3(cos(a1) * inner_r, 0, sin(a1) * inner_r)
		var o1 := Vector3(cos(a1) * outer_r, 0, sin(a1) * outer_r)
		var u0 := float(i) / float(segments) * 8.0
		var u1 := float(i + 1) / float(segments) * 8.0
		st.set_uv(Vector2(u0, 0))
		st.add_vertex(i0)
		st.set_uv(Vector2(u0, 1))
		st.add_vertex(o0)
		st.set_uv(Vector2(u1, 1))
		st.add_vertex(o1)
		st.set_uv(Vector2(u0, 0))
		st.add_vertex(i0)
		st.set_uv(Vector2(u1, 1))
		st.add_vertex(o1)
		st.set_uv(Vector2(u1, 0))
		st.add_vertex(i1)
	st.generate_normals()
	return st.commit()


static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, u: float, v: float) -> void:
	st.set_uv(Vector2(0, v))
	st.add_vertex(a)
	st.set_uv(Vector2(u, v))
	st.add_vertex(b)
	st.set_uv(Vector2(u, 0))
	st.add_vertex(c)
	st.set_uv(Vector2(0, v))
	st.add_vertex(a)
	st.set_uv(Vector2(u, 0))
	st.add_vertex(c)
	st.set_uv(Vector2(0, 0))
	st.add_vertex(d)


static func _wall(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, u: float, v: float) -> void:
	st.set_uv(Vector2(0, v))
	st.add_vertex(a)
	st.set_uv(Vector2(u, 0))
	st.add_vertex(c)
	st.set_uv(Vector2(u, v))
	st.add_vertex(b)
	st.set_uv(Vector2(0, v))
	st.add_vertex(a)
	st.set_uv(Vector2(0, 0))
	st.add_vertex(d)
	st.set_uv(Vector2(u, 0))
	st.add_vertex(c)
