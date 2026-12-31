class_name TreeKit
extends RefCounted
## Árboles con ramas y hojas de verdad. Cada especie tiene varias formas, con una versión de cerca y otra de lejos.
## Los modelos salen de tools/trees/make_trees.mjs (EZ-Tree, MIT).

const DIR := "res://assets/models/trees/"
const SPECIES := {
	"platano": {"shapes": 3, "leaves": "oak", "tint": Color(1.1, 1.12, 0.86), "bark": Color(1.0, 0.97, 0.86), "trunk": 0.2},
	"olivo": {"shapes": 2, "leaves": "ash", "tint": Color(1.2, 1.16, 1.06), "bark": Color(0.6, 0.56, 0.5), "trunk": 0.22},
	"encina": {"shapes": 2, "leaves": "oak", "tint": Color(0.7, 0.8, 0.62), "bark": Color(0.5, 0.45, 0.4), "trunk": 0.3},
}
## Hasta dónde se ve la versión detallada y hasta dónde el árbol.
const NEAR := 34.0
const FAR := 210.0

var _meshes: Dictionary = {}
var _leaves: Dictionary = {}
var _bark: Dictionary = {}
var _base: StandardMaterial3D


func _init(bark: StandardMaterial3D) -> void:
	_base = bark


static func ready() -> bool:
	return ResourceLoader.exists(DIR + "platano_1_n.glb")


## Planta un árbol. turn elige forma, giro y tamaño: el mismo número da siempre el mismo árbol.
func plant(parent: Node3D, species: String, at: Vector3, turn: int, grow: float = 1.0) -> Node3D:
	var info: Dictionary = SPECIES[species]
	var rng := RandomNumberGenerator.new()
	rng.seed = turn * 7919 + 13
	var shape := rng.randi_range(1, int(info.shapes))
	var root := Node3D.new()
	root.add_to_group("tree")
	root.position = at
	root.rotation.y = rng.randf() * TAU
	root.scale = Vector3.ONE * grow * rng.randf_range(0.88, 1.12)
	var near := NEAR * (0.5 if OS.has_feature("mobile") else 1.0)
	for far: bool in [false, true]:
		var node := MeshInstance3D.new()
		node.mesh = _mesh(species, shape, far)
		if far:
			node.visibility_range_begin = near
			node.visibility_range_end = FAR
		else:
			node.visibility_range_end = near
		node.visibility_range_begin_margin = 1.0
		node.visibility_range_end_margin = 1.0
		root.add_child(node)
	root.add_child(_trunk(float(info.trunk)))
	parent.add_child(root)
	return root


## Solo lo nota quien juega: ni los vecinos se atascan ni la cámara salta.
func _trunk(radius: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.TRUNK
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = radius
	tube.height = 2.4
	shape.shape = tube
	shape.position.y = 1.2
	body.add_child(shape)
	return body


func _mesh(species: String, shape: int, far: bool) -> Mesh:
	var key := "%s_%d_%s" % [species, shape, "f" if far else "n"]
	if _meshes.has(key):
		return _meshes[key]
	var scene := (load(DIR + key + ".glb") as PackedScene).instantiate()
	var found: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0] if not scene is MeshInstance3D else scene
	var mesh := found.mesh.duplicate() as ArrayMesh
	mesh.surface_set_material(0, _bark_of(species))
	mesh.surface_set_material(1, _leaf_of(species))
	scene.free()
	_meshes[key] = mesh
	return mesh


func _bark_of(species: String) -> Material:
	if not _bark.has(species):
		var mat := _base.duplicate() as StandardMaterial3D
		mat.albedo_color = SPECIES[species].bark
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3.ONE * 0.9
		# Pegado a la cámara, el tronco también se deshace.
		mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		mat.distance_fade_min_distance = 1.4
		mat.distance_fade_max_distance = 3.2
		_bark[species] = mat
	return _bark[species]


## Hojas de una especie, para quien quiera hacer otra planta con ellas.
func leaves_of(species: String) -> Material:
	return _leaf_of(species)


func _leaf_of(species: String) -> Material:
	if not _leaves.has(species):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/leaf.gdshader")
		mat.set_shader_parameter("leaves", load("res://assets/textures/leaves/%s.png" % SPECIES[species].leaves))
		mat.set_shader_parameter("tint", SPECIES[species].tint)
		_leaves[species] = mat
	return _leaves[species]
