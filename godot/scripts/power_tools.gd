class_name PowerTools
extends RefCounted
## Builds the jackhammer, drill and boring machine out of simple shapes.
## The tool lies along Y with its working end at -Y; +Z is up and -X is right.
## Whatever turns is under a node called "Spin".

const STEEL := Color("9aa3a6")
const DARK := Color("23282a")
const YELLOW := Color("e8a81e")
const ORANGE := Color("d9591f")
const RUBBER := Color("141617")


static func build(kind: String) -> Node3D:
	var tool := Node3D.new()
	var spin := Node3D.new()
	spin.name = "Spin"
	tool.add_child(spin)
	match kind:
		"jackhammer":
			_tube(spin, 0.028, 0.034, 0.42, Vector3(0, -0.2, 0), STEEL, 0.9)
			_tube(spin, 0.034, 0.002, 0.13, Vector3(0, -0.47, 0), STEEL, 0.9)
			_tube(tool, 0.06, 0.075, 0.14, Vector3(0, 0.06, 0), DARK, 0.5)
			_tube(tool, 0.085, 0.085, 0.36, Vector3(0, 0.3, 0), YELLOW, 0.2)
			for y in [0.2, 0.28, 0.36]:
				_tube(tool, 0.092, 0.092, 0.018, Vector3(0, y, 0), DARK, 0.4)
			_box(tool, Vector3(0.05, 0.16, 0.06), Vector3(0, 0.3, 0.1), DARK)
			_grip(tool, 0.52, 0.2)
		"drill":
			_tube(spin, 0.03, 0.03, 0.5, Vector3(0, -0.2, 0), STEEL, 0.9)
			for i in 14:
				var flute := _box(spin, Vector3(0.13, 0.014, 0.05), Vector3(0, -0.4 + i * 0.034, 0), STEEL, 0.9)
				flute.rotation.y = i * 0.75
			_tube(spin, 0.075, 0.004, 0.13, Vector3(0, -0.51, 0), DARK, 0.8)
			_tube(tool, 0.075, 0.1, 0.1, Vector3(0, 0.1, 0), DARK, 0.5)
			_tube(tool, 0.12, 0.12, 0.34, Vector3(0, 0.32, 0), ORANGE, 0.2)
			_box(tool, Vector3(0.14, 0.2, 0.09), Vector3(0, 0.34, 0.13), DARK)
			for x in [-0.045, 0.0, 0.045]:
				_box(tool, Vector3(0.018, 0.16, 0.02), Vector3(x, 0.34, 0.18), STEEL, 0.8)
			_grip(tool, 0.55, 0.24)
		"borer":
			_tube(spin, 0.31, 0.31, 0.06, Vector3(0, -0.3, 0), DARK, 0.6)
			for i in 6:
				var arm := Node3D.new()
				arm.rotation.y = i * TAU / 6.0
				spin.add_child(arm)
				_box(arm, Vector3(0.27, 0.05, 0.05), Vector3(0.15, -0.345, 0), YELLOW)
				for x in [0.09, 0.17, 0.25]:
					var cutter := _tube(arm, 0.032, 0.032, 0.03, Vector3(x, -0.37, 0.02), STEEL, 0.9)
					cutter.rotation.z = PI / 2.0
			# Teeth around the rim, so you can see it turn from behind.
			for i in 12:
				var tooth := Node3D.new()
				tooth.rotation.y = i * TAU / 12.0
				spin.add_child(tooth)
				_box(tooth, Vector3(0.09, 0.09, 0.07), Vector3(0.34, -0.3, 0), STEEL if i % 2 == 0 else ORANGE, 0.6)
			_tube(spin, 0.07, 0.01, 0.1, Vector3(0, -0.39, 0), STEEL, 0.9)
			_tube(tool, 0.3, 0.3, 0.2, Vector3(0, -0.16, 0), YELLOW, 0.2)
			_tube(tool, 0.305, 0.305, 0.025, Vector3(0, -0.07, 0), DARK, 0.4)
			_tube(tool, 0.22, 0.27, 0.36, Vector3(0, 0.12, 0), DARK, 0.4)
			_box(tool, Vector3(0.16, 0.22, 0.08), Vector3(0, 0.12, 0.23), YELLOW)
			_grip(tool, 0.52, 0.26)
	return tool


## Crossbar with rubber ends, and the stem that joins it to the body.
static func _grip(tool: Node3D, y: float, half: float) -> void:
	_tube(tool, 0.03, 0.03, 0.14, Vector3(0, y - 0.02, 0), DARK, 0.5)
	var bar := _tube(tool, 0.022, 0.022, half * 2.0, Vector3(0, y + 0.04, 0), STEEL, 0.8)
	bar.rotation.z = PI / 2.0
	for side in [-1.0, 1.0]:
		var end := _tube(tool, 0.034, 0.034, half * 0.7, Vector3(side * half * 0.72, y + 0.04, 0), RUBBER, 0.0)
		end.rotation.z = PI / 2.0


static func _tube(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, color: Color, metal: float) -> MeshInstance3D:
	# "top" is towards the player (+Y).
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 28
	return _add(parent, mesh, at, color, metal)


static func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color, metal := 0.2) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(parent, mesh, at, color, metal)


static func _add(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, color: Color, metal: float) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metal * 0.6
	material.roughness = 0.75 - metal * 0.35
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	parent.add_child(node)
	return node
