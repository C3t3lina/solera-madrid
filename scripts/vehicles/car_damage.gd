class_name CarDamage
extends RefCounted
## Golpes que se ven: abolladuras donde pega, faros rotos y humo. La chapa la hunde vehicle.gdshader.

const MAX_DENTS := 6

var dents := PackedVector4Array() ## xyz en ejes del coche y hondura en metros.
var pushes := PackedVector3Array() ## Hacia dónde se hunde cada una.
var _oldest := 0
var _smoke: CPUParticles3D


func _init() -> void:
	dents.resize(MAX_DENTS)
	pushes.resize(MAX_DENTS)


## `at` en ejes del coche, `force` en m/s perdidos de golpe. `size`: media anchura y media longitud.
func hit(at: Vector3, force: float, size: Vector2, skin: ShaderMaterial) -> void:
	var deep := clampf((force - 1.0) * 0.045, 0.05, 0.34)
	var push := Vector3(0, 0, -signf(at.z)) if absf(at.z) / size.y > absf(at.x) / size.x else Vector3(-signf(at.x), 0, 0)
	var slot := -1
	for i in MAX_DENTS:
		if dents[i].w > 0.0 and Vector3(dents[i].x, dents[i].y, dents[i].z).distance_to(at) < 0.55 and pushes[i] == push:
			slot = i
	if slot >= 0:
		# Otra vez en el mismo sitio: se hunde más.
		dents[slot].w = minf(0.42, dents[slot].w + deep * 0.5)
	else:
		slot = _oldest
		_oldest = (_oldest + 1) % MAX_DENTS
		dents[slot] = Vector4(at.x, clampf(at.y, 0.4, 0.95), at.z, deep)
		pushes[slot] = push
	if skin != null:
		for mat: ShaderMaterial in [skin, skin.get_meta("dark", null)]:
			if mat != null:
				mat.set_shader_parameter("dents", dents)
				mat.set_shader_parameter("pushes", pushes)


func worst() -> float:
	var deepest := 0.0
	for dent in dents:
		deepest = maxf(deepest, dent.w)
	return deepest


## Humo del capó: gris claro con el motor tocado y negro cuando ya no da más. `health` de 0 a 1.
func smoke(owner: Node3D, health: float, nose: Vector3) -> void:
	if health > 0.45:
		return
	if _smoke == null:
		_smoke = _column()
		_smoke.position = nose
		owner.add_child(_smoke)
	var dark := smoothstep(0.35, 0.05, health)
	_smoke.color = Color(0.62, 0.62, 0.62, 0.32).lerp(Color(0.05, 0.05, 0.05, 0.7), dark)


static func _column() -> CPUParticles3D:
	var column := CPUParticles3D.new()
	column.amount = 26
	column.lifetime = 2.2
	column.local_coords = false
	column.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	column.emission_box_extents = Vector3(0.45, 0.05, 0.2)
	column.direction = Vector3.UP
	column.spread = 14.0
	column.gravity = Vector3(0.25, 0.9, 0.1)
	column.initial_velocity_min = 0.7
	column.initial_velocity_max = 1.5
	column.angle_max = 360.0
	column.scale_amount_min = 0.7
	column.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.max_value = 3.0
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 2.6))
	column.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.15, Color.WHITE)
	column.color_ramp = fade
	var puff := QuadMesh.new()
	puff.size = Vector2(0.55, 0.55)
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.98, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = soft
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.roughness = 1.0
	puff.material = mat
	column.mesh = puff
	return column
