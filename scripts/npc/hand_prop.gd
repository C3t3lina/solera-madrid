class_name HandProp
extends BoneAttachment3D
## Móvil o vaso en la mano derecha. Se coloca midiendo la propia mano, así vale para cualquier esqueleto.

const PHONE := Vector3(0.071, 0.148, 0.009)

static var _meshes: Dictionary = {}


## Cuelga el objeto de la mano tal y como está ahora: hay que llamarla con la pose ya puesta.
static func give(body: NpcRealistic, kind: String) -> HandProp:
	var bones := body.skeleton()
	var map := BoneMaps.detect(bones)
	var extras := BoneMaps.extras(map, bones)
	var hand := bones.find_bone(str(map.get("hand_r", "")))
	var head := bones.find_bone(str(map.get("Head", "")))
	var thumb := bones.find_bone(str(extras.get("thumb_03_r", "")))
	var middle := bones.find_bone(str(extras.get("middle_02_r", "")))
	if hand < 0 or head < 0 or thumb < 0 or middle < 0:
		return null
	var out := HandProp.new()
	out.name = "HandProp"
	bones.add_child(out)
	out.bone_name = bones.get_bone_name(hand)
	# Medidas en metros dentro del cuerpo, sin el giro ni el sitio que ocupe en la calle.
	var to_body := body.global_transform.affine_inverse() * bones.global_transform
	var at := func(bone: int) -> Vector3: return to_body * bones.get_bone_global_pose(bone).origin
	var wrist: Vector3 = at.call(hand)
	var grip: Vector3 = (at.call(thumb) + at.call(middle)) * 0.5
	var place := Transform3D(Basis.IDENTITY, grip)
	if kind == "phone":
		# La pantalla mira a la cara y el largo sigue a la mano.
		var screen: Vector3 = ((at.call(head) as Vector3) + Vector3.UP * 0.08 - grip).normalized()
		var long := (grip - wrist).normalized()
		long = (long - screen * long.dot(screen)).normalized()
		place = Transform3D(Basis(long.cross(screen), long, screen), grip + screen * 0.004 + long * 0.02)
	else:
		place.origin += Vector3.UP * 0.012
	var item := MeshInstance3D.new()
	item.mesh = _mesh(kind)
	item.visibility_range_end = 25.0
	out.add_child(item)
	item.transform = (to_body * bones.get_bone_global_pose(hand)).affine_inverse() * place
	return out


static func _mesh(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var mesh := ArrayMesh.new()
	if kind == "phone":
		var case := BoxMesh.new()
		case.size = PHONE
		_add(mesh, case, Transform3D.IDENTITY, Color(0.03, 0.03, 0.035), 0.25, 0.0)
		var glass := QuadMesh.new()
		glass.size = Vector2(PHONE.x - 0.006, PHONE.y - 0.008)
		_add(mesh, glass, Transform3D(Basis.IDENTITY, Vector3(0, 0, PHONE.z * 0.5 + 0.0004)), Color(0.55, 0.68, 0.85), 0.08, 0.7)
	else:
		var cup := CylinderMesh.new()
		cup.top_radius = 0.04
		cup.bottom_radius = 0.029
		cup.height = 0.105
		cup.radial_segments = 20
		cup.rings = 1
		_add(mesh, cup, Transform3D.IDENTITY, Color(0.86, 0.83, 0.77), 0.8, 0.0)
		var sleeve := CylinderMesh.new()
		sleeve.top_radius = 0.0388
		sleeve.bottom_radius = 0.0338
		sleeve.height = 0.045
		sleeve.radial_segments = 20
		sleeve.rings = 1
		_add(mesh, sleeve, Transform3D(Basis.IDENTITY, Vector3.ZERO), Color(0.36, 0.22, 0.13), 0.95, 0.0)
		var lid := CylinderMesh.new()
		lid.top_radius = 0.037
		lid.bottom_radius = 0.0425
		lid.height = 0.012
		lid.radial_segments = 20
		lid.rings = 1
		_add(mesh, lid, Transform3D(Basis.IDENTITY, Vector3(0, 0.056, 0)), Color(0.07, 0.065, 0.06), 0.45, 0.0)
	_meshes[kind] = mesh
	return mesh


static func _add(mesh: ArrayMesh, part: PrimitiveMesh, at: Transform3D, color: Color, rough: float, glow: float) -> void:
	var tool := SurfaceTool.new()
	tool.append_from(part, 0, at)
	var look := StandardMaterial3D.new()
	look.albedo_color = color
	look.roughness = rough
	if glow > 0.0:
		look.emission_enabled = true
		look.emission = color
		look.emission_energy_multiplier = glow
	tool.set_material(look)
	tool.commit(mesh)
