class_name DeskItemMesh
extends RefCounted
## Mô hình các món giấy tờ (sổ tay, đơn triệu tập) và đồ lặt vặt trong ngăn kéo.
## Dùng chung cho đồ nằm trong ngăn kéo và đồ đã ném ra sàn. Gốc ở mặt đáy, chiều dài theo trục Z.

const LEATHER := Color(0.34, 0.19, 0.09)
const PAGE := Color(0.95, 0.91, 0.80)
const INK := Color(0.30, 0.24, 0.20)
const SEAL := Color(0.72, 0.13, 0.10)
const BRASS := Color(0.90, 0.68, 0.22)


## true nếu có mô hình riêng cho món này.
static func build(parent: Node3D, id: String) -> bool:
	match id:
		"tool_notebook":
			_box(parent, Vector3(0, 0.008, 0), Vector3(0.17, 0.016, 0.23), LEATHER.darkened(0.2))
			_box(parent, Vector3(0.006, 0.024, 0), Vector3(0.158, 0.018, 0.216), PAGE)
			_box(parent, Vector3(0, 0.041, 0), Vector3(0.17, 0.016, 0.23), LEATHER)
			_box(parent, Vector3(-0.078, 0.025, 0), Vector3(0.018, 0.05, 0.232), LEATHER.darkened(0.1))
			_box(parent, Vector3(0.048, 0.051, 0), Vector3(0.014, 0.005, 0.234), Color(0.09, 0.07, 0.06))
			_box(parent, Vector3(-0.012, 0.051, -0.05), Vector3(0.07, 0.003, 0.035), BRASS.darkened(0.25))
		"tool_petition":
			_box(parent, Vector3(0, 0.004, 0), Vector3(0.18, 0.006, 0.25), PAGE)
			_box(parent, Vector3(0, 0.008, -0.095), Vector3(0.11, 0.002, 0.014), INK)
			for i in 7:
				_box(parent, Vector3(-0.006 * (i % 3), 0.008, -0.062 + i * 0.019), Vector3(0.14 - 0.012 * (i % 3), 0.002, 0.005), INK.lightened(0.25))
			_disc(parent, Vector3(0.045, 0.009, 0.085), 0.026, 0.004, SEAL)
			_disc(parent, Vector3(0.045, 0.012, 0.085), 0.015, 0.002, SEAL.lightened(0.18))
		"magnifier":
			var ring := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.034
			torus.outer_radius = 0.047
			torus.material = _mat(BRASS, 0.7)
			ring.mesh = torus
			ring.position = Vector3(0, 0.008, -0.04)
			ring.set_meta("no_merge", true)
			parent.add_child(ring)
			var glass := _mat(Color(0.75, 0.88, 0.95, 0.4))
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_disc(parent, Vector3(0, 0.008, -0.04), 0.035, 0.004, Color.WHITE).material_override = glass
			_box(parent, Vector3(0, 0.01, 0.04), Vector3(0.022, 0.018, 0.085), LEATHER)
		"key":
			_disc(parent, Vector3(0, 0.005, -0.03), 0.018, 0.008, BRASS)
			_box(parent, Vector3(0, 0.005, 0.02), Vector3(0.008, 0.007, 0.07), BRASS)
			_box(parent, Vector3(0.01, 0.005, 0.048), Vector3(0.018, 0.007, 0.008), BRASS)
		"pen":
			_box(parent, Vector3(0, 0.008, 0), Vector3(0.015, 0.015, 0.17), Color(0.08, 0.07, 0.08))
			_box(parent, Vector3(0, 0.008, 0.092), Vector3(0.012, 0.012, 0.02), BRASS)
			_box(parent, Vector3(0, 0.017, -0.045), Vector3(0.005, 0.004, 0.06), BRASS)
		_:
			return false
	return true


static func _mat(color: Color, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = 0.55
	return m


static func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(parent, pos, mesh, color)


static func _disc(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24
	return _add(parent, pos, mesh, color)


static func _add(parent: Node3D, pos: Vector3, mesh: PrimitiveMesh, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	mi.set_meta("no_merge", true)
	parent.add_child(mi)
	return mi
