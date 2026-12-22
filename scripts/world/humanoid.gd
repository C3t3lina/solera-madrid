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


## Velocidad en m/s: el árbol mezcla reposo, paso, trote y carrera.
static func play_locomotion(visual: Node, speed: float, _running: bool) -> void:
	if visual is NpcRealistic:
		var rig := visual as NpcRealistic
		if rig.has_meta("phase"):
			# Capturas y pruebas piden un instante concreto del ciclo.
			rig.pose_at(speed, float(rig.get_meta("phase")))
			rig.remove_meta("phase")
		else:
			rig.locomote(speed)


const OUTFITS := [
	"men_casual",
	"men_casual2",
	"men_suit",
	"men_worker",
	"women_casual",
	"women_suit",
	"women_worker",
]
const BONE_MAP := {
	"pelvis": "Hips",
	"spine_01": "Abdomen",
	"spine_02": "Torso",
	"spine_03": "Chest",
	"neck_01": "Neck",
	"Head": "Head",
	"clavicle_l": "Shoulder.L",
	"upperarm_l": "UpperArm.L",
	"lowerarm_l": "LowerArm.L",
	"hand_l": "Hand.L",
	"clavicle_r": "Shoulder.R",
	"upperarm_r": "UpperArm.R",
	"lowerarm_r": "LowerArm.R",
	"hand_r": "Hand.R",
	"thigh_l": "UpperLeg.L",
	"calf_l": "LowerLeg.L",
	"foot_l": "Foot.L",
	"thigh_r": "UpperLeg.R",
	"calf_r": "LowerLeg.R",
	"foot_r": "Foot.R",
}

const BASE := preload("res://scenes/npc/npc_realistic.tscn")


## Modelo realista con licencia si la paleta lo pide y existe; si no, el cuerpo CC0.
static func _rigged(palette: Dictionary, height: float) -> Node3D:
	var entry := CharacterModels.entry_for(palette)
	if not entry.is_empty():
		var real := _assemble(str(entry.path), height, float(entry.get("height", 1.75)), str(entry.get("skin", "")) == "auto", str(entry.id))
		if real != null:
			real.woman = str(entry.get("presents", "")) == "woman"
			real.set_meta("outfit", str(entry.id))
			return real
	var file_name := str(palette.get("outfit", ""))
	if file_name == "":
		var key := str(palette.get("shirt", "")) + str(palette.get("suit", ""))
		file_name = OUTFITS[absi(key.hash()) % OUTFITS.size()]
	var body := _assemble("res://assets/models/characters/outfits/%s.glb" % file_name, height, 1.75)
	if body != null:
		body.woman = file_name.begins_with("women")
		body.set_meta("outfit", file_name)
	return body


static func _assemble(path: String, height: float, model_height: float, auto_skin: bool = false, model_id: String = "") -> NpcRealistic:
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var rig := BASE.instantiate() as NpcRealistic
	var model := packed.instantiate() as Node3D
	if not rig.mount(model, height, model_height, auto_skin, model_id):
		model.free()
		rig.free()
		return null
	return rig


static func _color(palette: Dictionary, key: String, fallback: Color) -> Color:
	if not palette.has(key):
		return fallback
	return Color(str(palette[key]))
