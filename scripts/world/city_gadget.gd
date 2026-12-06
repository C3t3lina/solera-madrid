extends StaticBody3D
## Nudo de la red Hilo: cruce, ojo, caja de manzana o pilón.

var kind := "cruce"
var label_text := "Nudo"
var raised := false

func _ready() -> void:
	add_to_group("hack_node")
	collision_layer = 0
	collision_mask = 0
	set_meta("kind", kind)
	set_meta("label", label_text)


func activate() -> void:
	if kind == "pilon":
		_raise()
	elif kind == "cruce":
		set_meta("conflict", true)
	elif kind == "ojo":
		set_meta("linked", true)
	elif kind == "manzana":
		set_meta("cut", true)


func _raise() -> void:
	if raised:
		return
	raised = true
	collision_layer = Layers.WORLD
	collision_mask = 0
	for child in get_children():
		if child is MeshInstance3D and str(child.name).begins_with("Post"):
			child.position.y = 0.72
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.32, 0.7, 0.32)
			shape.shape = box
			shape.position = child.position
			add_child(shape)
