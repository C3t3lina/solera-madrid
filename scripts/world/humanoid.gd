class_name Humanoid
extends RefCounted
## Cuerpo proporcionado con primitivas. Sin rostros ni parecidos reales.

static func build(palette: Dictionary, height: float) -> Node3D:
	var rigged := _rigged(palette, height)
	if rigged:
		return rigged
	var root := Node3D.new()
	root.name = "Visual"
	var k := height / 1.75
	root.scale = Vector3.ONE * k
	var suit := _color(palette, "suit", _color(palette, "shirt", Color(0.3, 0.35, 0.45)))
	var shirt := _color(palette, "shirt", suit)
	var pants := _color(palette, "pants", Color(0.15, 0.16, 0.2))
	var skin := _color(palette, "skin", Color(0.8, 0.62, 0.48))
	var hair := _color(palette, "hair", Color(0.15, 0.1, 0.08))
	_pivot(root, "LeftLeg", Vector3(-0.1, 0.92, 0), _limb(Vector3(0.16, 0.92, 0.16), pants))
	_pivot(root, "RightLeg", Vector3(0.1, 0.92, 0), _limb(Vector3(0.16, 0.92, 0.16), pants))
	_box(root, Vector3(0.42, 0.22, 0.22), shirt, Vector3(0, 1.02, 0))
	_box(root, Vector3(0.46, 0.48, 0.24), suit, Vector3(0, 1.34, 0))
	_pivot(root, "LeftArm", Vector3(-0.3, 1.52, 0), _limb(Vector3(0.12, 0.62, 0.12), suit))
	_pivot(root, "RightArm", Vector3(0.3, 1.52, 0), _limb(Vector3(0.12, 0.62, 0.12), suit))
	var head := SphereMesh.new()
	head.radius = 0.13
	head.height = 0.26
	var head_node := MeshInstance3D.new()
	head_node.mesh = head
	head_node.position = Vector3(0, 1.7, 0)
	head_node.material_override = _mat(skin, 0.55)
	root.add_child(head_node)
	var hair_mesh := BoxMesh.new()
	hair_mesh.size = Vector3(0.22, 0.08, 0.2)
	var hair_node := MeshInstance3D.new()
	hair_node.mesh = hair_mesh
	hair_node.position = Vector3(0, 1.82, 0)
	hair_node.material_override = _mat(hair, 0.7)
	root.add_child(hair_node)
	return root


static func _pivot(root: Node3D, node_name: String, at: Vector3, mesh: MeshInstance3D) -> void:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = at
	root.add_child(pivot)
	pivot.add_child(mesh)


static func _limb(size: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = MeshFactory.box(size, 1.0)
	node.position = Vector3(0, -size.y, 0)
	node.material_override = _mat(color, 0.72)
	return node


static func _box(root: Node3D, size: Vector3, color: Color, center: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = MeshFactory.box(size, 1.0)
	node.position = center - Vector3(0, size.y * 0.5, 0)
	node.material_override = _mat(color, 0.68)
	root.add_child(node)


static func _mat(color: Color, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat


static func play_locomotion(visual: Node, speed: float, running: bool) -> void:
	if visual == null or not visual.has_meta("anim"):
		return
	var anim: AnimationPlayer = visual.get_meta("anim")
	var clip := "Armature|Idle"
	if running or speed > 5.2:
		clip = "Armature|Sprint"
	elif speed > 3.2:
		clip = "Armature|Jog_Fwd"
	elif speed > 0.35:
		clip = "Armature|Walk"
	if anim.current_animation == clip:
		return
	if anim.has_animation(clip):
		anim.play(clip)


static func _rigged(palette: Dictionary, height: float) -> Node3D:
	var path := "res://assets/models/characters/UAL1_Standard.fbx"
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var root := Node3D.new()
	root.name = "Visual"
	var rig := packed.instantiate()
	rig.name = "Rig"
	# El esqueleto en reposo mide cerca de 1,8 m una vez animado.
	rig.scale = Vector3.ONE * (height / 1.8)
	root.add_child(rig)
	var anim := rig.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim:
		root.set_meta("anim", anim)
		if anim.has_animation("Armature|Idle"):
			anim.play("Armature|Idle")
	return root


static func _color(palette: Dictionary, key: String, fallback: Color) -> Color:
	if not palette.has(key):
		return fallback
	return Color(str(palette[key]))
