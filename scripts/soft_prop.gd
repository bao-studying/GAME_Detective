class_name SoftProp
extends Node3D
## Hình dáng đồ vật/công cụ, dựng bằng mesh gốc Godot, cùng phong cách mềm có viền tối
## và cùng bảng màu với DetectiveModel (không dùng asset ngoài nên không dính giấy phép).
## Đặt làm node con "Visual" của vật tương tác; gốc toạ độ nằm ở mặt đất, mặt trước nhìn về +Z.
## Đổi `look` để chọn hình dáng. Thêm đồ mới: thêm một giá trị vào enum Look,
## một hàm _build_xxx và một dòng trong _ready.

enum Look { FLASHLIGHT, CRATE, CABINET, FOOTPRINT }

@export var look: Look = Look.CRATE

@export_group("Màu sắc")
@export var wood_color := Color(0.62, 0.43, 0.24)
@export var wood_dark_color := Color(0.42, 0.27, 0.15)
@export var cabinet_color := Color(0.46, 0.58, 0.55)
@export var cabinet_dark_color := Color(0.33, 0.43, 0.41)
@export var brass_color := Color(0.82, 0.62, 0.22)
@export var accent_color := Color(0.95, 0.72, 0.29)
@export var steel_color := Color(0.30, 0.32, 0.34)
@export var trace_color := Color(0.85, 0.25, 0.25)
@export var outline_color := Color(0.17, 0.12, 0.09)

@export_group("Nét viền")
@export var outline_width := 0.011

var _outline_mat: StandardMaterial3D
var _material_cache: Dictionary = {}
var _hover: Node3D
var _time := 0.0


func _ready() -> void:
	_outline_mat = StandardMaterial3D.new()
	_outline_mat.albedo_color = outline_color
	_outline_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_outline_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	_outline_mat.grow = true
	_outline_mat.grow_amount = outline_width
	match look:
		Look.FLASHLIGHT:
			_build_flashlight()
		Look.CRATE:
			_build_crate()
		Look.CABINET:
			_build_cabinet()
		Look.FOOTPRINT:
			_build_footprint()
	set_process(_hover != null)


## Đèn pin lơ lửng xoay nhẹ để người chơi biết là nhặt được.
func _process(delta: float) -> void:
	_time += delta
	_hover.position.y = 0.6 + sin(_time * 2.4) * 0.07
	_hover.rotation.y = _time * 1.2


# --- Các đồ vật ----------------------------------------------------------------

func _build_flashlight() -> void:
	# Vòng sáng dưới đất báo hiệu "nhặt được".
	_add(self, _torus(0.42, 0.46), brass_color, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3.ONE, false, 0.3)

	_hover = Node3D.new()
	_hover.name = "Hover"
	_hover.scale = Vector3.ONE * 1.8
	add_child(_hover)
	# Đèn nằm ngang, đầu đèn hướng +X (xoay quanh Y nên luôn thấy được hình dáng).
	var flat := Vector3(0, 0, PI / 2.0)
	_add(_hover, _capsule(0.055, 0.34), accent_color, Vector3.ZERO, flat)
	_add(_hover, _torus(0.052, 0.068), steel_color, Vector3(-0.07, 0, 0), Vector3(0, 0, PI / 2.0))
	_add(_hover, _torus(0.052, 0.068), steel_color, Vector3(0.0, 0, 0), Vector3(0, 0, PI / 2.0))
	_add(_hover, _cylinder(0.105, 0.065, 0.12), steel_color, Vector3(0.22, 0, 0), flat)
	var lens := _add(_hover, _sphere(0.09), Color(1.0, 0.95, 0.7), Vector3(0.285, 0, 0),
			Vector3.ZERO, Vector3(0.25, 1.0, 1.0), false, 1.2)
	lens.name = "Lens"
	_add(_hover, _sphere(0.022), steel_color, Vector3(-0.02, 0.07, 0.0))


func _build_crate() -> void:
	var s := 0.9
	_add(self, _box(Vector3(s, s - 0.08, s)), wood_color, Vector3(0, (s - 0.08) / 2.0, 0))
	_add(self, _box(Vector3(s + 0.08, 0.08, s + 0.08)), wood_dark_color, Vector3(0, s - 0.04, 0))
	# Bốn trụ góc.
	for x in [-1, 1]:
		for z in [-1, 1]:
			_add(self, _box(Vector3(0.1, s - 0.08, 0.1)), wood_dark_color,
					Vector3(x * s / 2.0, (s - 0.08) / 2.0, z * s / 2.0))
	# Hai thanh ngang trên mặt trước (+Z) và mặt phải (+X).
	for y in [0.25, 0.55]:
		_add(self, _box(Vector3(s, 0.1, 0.03)), wood_dark_color, Vector3(0, y, s / 2.0 + 0.01))
		_add(self, _box(Vector3(0.03, 0.1, s)), wood_dark_color, Vector3(s / 2.0 + 0.01, y, 0))
	# Khoá đồng.
	_add(self, _sphere(0.045), brass_color, Vector3(0, 0.55, s / 2.0 + 0.04))


func _build_cabinet() -> void:
	var w := 0.9
	var d := 0.7
	var h := 1.5
	_add(self, _box(Vector3(w, h, d)), cabinet_color, Vector3(0, h / 2.0, 0))
	_add(self, _box(Vector3(w + 0.1, 0.07, d + 0.1)), wood_dark_color, Vector3(0, h + 0.035, 0))
	_add(self, _box(Vector3(w - 0.08, 0.1, d - 0.08)), cabinet_dark_color, Vector3(0, 0.05, 0))
	# Hai cánh cửa: khung nổi trên mặt trước (+Z).
	for x in [-1, 1]:
		_add(self, _box(Vector3(w / 2.0 - 0.1, h - 0.4, 0.03)), cabinet_dark_color,
				Vector3(x * w / 4.0, h / 2.0 + 0.05, d / 2.0 + 0.012))
		_add(self, _box(Vector3(w / 2.0 - 0.2, h - 0.5, 0.03)), cabinet_color,
				Vector3(x * w / 4.0, h / 2.0 + 0.05, d / 2.0 + 0.03), Vector3.ZERO, Vector3.ONE, false)
		_add(self, _sphere(0.04), brass_color, Vector3(x * 0.06, h / 2.0 + 0.05, d / 2.0 + 0.07))


func _build_footprint() -> void:
	# Hai dấu giày: đế bầu + gót tròn, phát sáng nhẹ đỏ. Không viền để trông như vệt in trên sàn.
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var root := Node3D.new()
		root.position = Vector3(side * 0.22, 0.02, side * 0.18)
		root.rotation.y = deg_to_rad(-12.0 * side)
		add_child(root)
		_add(root, _sphere(0.5), trace_color, Vector3(0, 0, -0.12), Vector3.ZERO, Vector3(0.2, 0.025, 0.3), false, 0.8)
		_add(root, _sphere(0.5), trace_color, Vector3(0, 0, 0.14), Vector3.ZERO, Vector3(0.16, 0.025, 0.16), false, 0.8)


# --- Hàm hỗ trợ dựng mesh ----------------------------------------------------

func _add(parent: Node3D, mesh: Mesh, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO,
		scl := Vector3.ONE, outline := true, emission := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.set_surface_override_material(0, _material_for(color, outline and outline_width > 0.0, emission))
	parent.add_child(mi)
	return mi


func _material_for(color: Color, outline: bool, emission: float) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [color.to_html(true), outline, emission]
	if _material_cache.has(key):
		return _material_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission
	if outline:
		mat.next_pass = _outline_mat
	_material_cache[key] = mat
	return mat


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _sphere(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 20
	m.rings = 10
	return m


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = 16
	m.rings = 6
	return m


func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = 20
	return m


func _torus(inner_radius: float, outer_radius: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner_radius
	m.outer_radius = outer_radius
	m.rings = 28
	m.ring_segments = 10
	return m
