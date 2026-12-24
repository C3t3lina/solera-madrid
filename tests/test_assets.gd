extends RefCounted

const PATHS := [
	"res://assets/models/cars/sedan.glb",
	"res://assets/models/cars/police.glb",
	"res://assets/models/cars/taxi.glb",
	"res://assets/models/characters/UAL1_Standard.fbx",
	"res://assets/models/characters/outfits/men_casual.glb",
	"res://assets/models/characters/outfits/women_suit.glb",
	"res://assets/models/trees/platano_1_n.glb",
	"res://assets/models/street/traffic_light.glb",
	"res://assets/textures/stone/color.jpg",
	"res://assets/textures/stone/normal.jpg",
	"res://assets/textures/stone/roughness.jpg",
	"res://assets/audio/kenney/footstep_concrete_000.ogg",
	"res://assets/audio/kenney/engine_circular_000.ogg",
	"res://assets/audio/kenney/laser_large_000.ogg",
	"res://assets/audio/kenney/force_field_000.ogg",
	"res://assets/audio/kenney/computer_noise_000.ogg",
	"res://assets/audio/kenney/space_engine_low_000.ogg",
	"res://assets/audio/kenney/computer_noise_002.ogg",
	"res://assets/audio/kenney/confirmation_002.ogg",
	"res://assets/audio/kenney/space_engine_small_000.ogg",
	"res://assets/audio/kenney/door_open_1.ogg",
	"res://assets/audio/kenney/jingles_nes00.ogg",
]

func run(tree: SceneTree) -> Array:
	var out: Array = []
	for path in PATHS:
		var res = load(path)
		out.append(TestUtil.check("carga_" + path.get_file(), res != null, path))
	var person = load("res://assets/models/characters/UAL1_Standard.fbx").instantiate()
	tree.root.add_child(person)
	var anim := person.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var names: PackedStringArray = anim.get_animation_list() if anim else PackedStringArray()
	out.append(TestUtil.check("animaciones_andar_correr", names.has("Armature|Walk") and names.has("Armature|Jog_Fwd") and names.has("Armature|Sprint"), str(names.size())))
	out.append(TestUtil.check("malla_de_personaje", person.find_child("Mannequin", true, false) != null))
	person.free()
	var car = load("res://assets/models/cars/sedan.glb").instantiate()
	tree.root.add_child(car)
	out.append(TestUtil.check("coche_tiene_carroceria", car.find_child("body", true, false) != null))
	car.free()
	return out
