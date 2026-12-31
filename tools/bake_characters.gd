extends SceneTree
## Hornea las animaciones de cada persona del reparto para que el juego arranque sin esperas.
## Uso, tras cambiar clips o añadir modelos: godot --headless --path . -s res://tools/bake_characters.gd

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var data: Node = root.get_node("GameData")
	var baker: GDScript = load("res://scripts/npc/animation_baker.gd")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/models/characters/baked"))
	for entry: Dictionary in data.character_models.models:
		var model := (load(str(entry.path)) as PackedScene).instantiate()
		var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var library: AnimationLibrary = baker.library_for(skeleton, str(entry.id), true)
		library.set_meta("recipe", baker.recipe())
		var error := ResourceSaver.save(library, baker.baked_path(str(entry.id)), ResourceSaver.FLAG_COMPRESS)
		print("HORNEADO %s %s" % [entry.id, error_string(error)])
		model.free()
	quit()
