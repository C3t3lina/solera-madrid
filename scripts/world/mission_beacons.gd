extends Node3D

var _markers: Array = []

func _process(_delta: float) -> void:
	var points := MissionManager.active_marker_positions()
	while _markers.size() < points.size():
		var mesh := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.35
		cyl.bottom_radius = 0.35
		cyl.height = 14.0
		mesh.mesh = cyl
		var lib := MaterialLibrary.new()
		lib.setup()
		mesh.material_override = lib.marker
		add_child(mesh)
		_markers.append(mesh)
	for i in _markers.size():
		var node: MeshInstance3D = _markers[i]
		node.visible = i < points.size()
		if node.visible:
			var point: Vector3 = points[i]
			node.position = Vector3(point.x, 7.0, point.z)
