extends SceneTree

func _init() -> void:
	for m in ClassDB.class_get_method_list("Skeleton3D", true):
		var n := str(m.get("name", ""))
		if "global" in n or "force" in n or "pose" in n or "rest" in n:
			print(n)
	quit()
