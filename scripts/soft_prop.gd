class_name SoftProp
extends Node3D
## Hình dáng đồ vật/công cụ, dựng bằng mesh gốc Godot, cùng phong cách nhẵn mịn,
## không viền và cùng bảng màu rực với DetectiveModel (không dùng asset ngoài nên không dính giấy phép).
## Đặt làm node con "Visual" của vật tương tác; gốc toạ độ nằm ở mặt đất, mặt trước nhìn về +Z.
## Đổi `look` để chọn hình dáng. Thêm đồ mới: thêm một giá trị vào enum Look,
## một hàm _build_xxx và một dòng trong _ready.
## Tủ (CABINET) tự mở cửa khi nhân vật khám xét (nghe tín hiệu `interacted` của node cha).

enum Look { FLASHLIGHT, CRATE, CABINET, FOOTPRINT, NONE }

const DOOR_OPEN_ANGLE := deg_to_rad(105.0)
const DOOR_OPEN_TIME := 0.55

@export var look: Look = Look.CRATE

@export_group("Màu sắc")
@export var wood_color := Color(0.78, 0.50, 0.25)
@export var wood_dark_color := Color(0.52, 0.31, 0.15)
@export var cabinet_color := Color(0.30, 0.62, 0.62)
@export var cabinet_dark_color := Color(0.20, 0.45, 0.46)
@export var inside_color := Color(0.13, 0.17, 0.2)
@export var brass_color := Color(1.0, 0.80, 0.28)
@export var accent_color := Color(1.0, 0.65, 0.16)
@export var steel_color := Color(0.36, 0.40, 0.48)
@export var trace_color := Color(0.85, 0.25, 0.25)
@export var glow_color := Color(1.0, 0.92, 0.55)

var _material_cache: Dictionary = {}
var _mesh_cache: Dictionary = {}
var _glow_mat: StandardMaterial3D
var _time := 0.0
var _doors: Array[Node3D] = []
var _door_targets: Array[Vector3] = []
var _opened := false


func _ready() -> void:
	if look == Look.NONE:
		# Manh mối chỉ là biển số hiện trường: bỏ hình hộp/tủ và khối chắn đường.
		var solid := get_parent().get_node_or_null("Solid")
		if solid != null:
			solid.queue_free()
		set_process(false)
		return
	match look:
		Look.FLASHLIGHT:
			_build_flashlight()
		Look.CRATE:
			_build_crate()
		Look.CABINET:
			_build_cabinet()
		Look.FOOTPRINT:
			_build_footprint()
	set_process(_glow_mat != null)


## Viền sáng của đèn pin đập nhẹ để dễ thấy món đồ nhỏ nằm dưới sàn.
func _process(delta: float) -> void:
	_time += delta
	_glow_mat.albedo_color.a = 0.30 + 0.18 * sin(_time * 3.0)


## Mở cánh tủ / nắp hộp (có hoạt hoạ). Gọi nhiều lần cũng chỉ mở một lần.
func open_doors() -> void:
	if _opened:
		return
	_opened = true
	for i in _doors.size():
		var tw := create_tween()
		tw.tween_property(_doors[i], "rotation", _door_targets[i], DOOR_OPEN_TIME) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Các đồ vật ----------------------------------------------------------------

func _build_flashlight() -> void:
	# Đèn pin nhỏ nằm ngang trên sàn, xoay lệch một chút cho tự nhiên; có lớp viền sáng.
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = Color(glow_color, 0.4)
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	_glow_mat.no_depth_test = false

	var root := Node3D.new()
	root.name = "Item"
	root.position = Vector3(0, 0.045, 0)
	root.rotation.y = deg_to_rad(28.0)
	add_child(root)
	# Cùng mẫu đèn pin vàng (FlashlightMesh) nằm ngang trên sàn, đầu đèn quay về +X; viền sáng đập nhẹ quanh thân.
	root.position = Vector3(0, 0.066, 0)
	var torch := FlashlightMesh.build(root, false)
	torch.rotation = Vector3(0, 0, PI / 2.0)
	var halo := MeshInstance3D.new()
	halo.mesh = _capsule(0.07, 0.40, 10)
	halo.position = Vector3(-0.02, 0, 0)
	halo.rotation = Vector3(0, 0, PI / 2.0)
	halo.set_surface_override_material(0, _glow_mat)
	root.add_child(halo)


func _build_crate() -> void:
	var s := 0.9
	add_child(BlobShadow.make(Vector2(s + 0.1, s + 0.1)))
	var body_h := s - 0.08
	_add(self, _box(Vector3(s, body_h, s)), wood_color, Vector3(0, body_h / 2.0, 0))
	# Lòng hộp tối lộ ra khi mở nắp (nằm sát dưới nắp nên khi đóng không thấy).
	_add(self, _box(Vector3(s - 0.14, 0.01, s - 0.14)), inside_color, Vector3(0, body_h + 0.005, 0))
	for x in [-1, 1]:
		for z in [-1, 1]:
			_add(self, _box(Vector3(0.1, body_h, 0.1)), wood_dark_color,
					Vector3(x * s / 2.0, body_h / 2.0, z * s / 2.0))
	for y in [0.25, 0.55]:
		_add(self, _box(Vector3(s, 0.1, 0.03)), wood_dark_color, Vector3(0, y, s / 2.0 + 0.01))
		_add(self, _box(Vector3(0.03, 0.1, s)), wood_dark_color, Vector3(s / 2.0 + 0.01, y, 0))
	# Nắp gắn bản lề ở mép sau (z âm), bật lên khi khám xét.
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0, body_h + 0.04, -(s + 0.08) / 2.0)
	add_child(lid)
	_add(lid, _box(Vector3(s + 0.08, 0.08, s + 0.08)), wood_dark_color, Vector3(0, 0, (s + 0.08) / 2.0))
	_add(lid, _blob(0.05), brass_color, Vector3(0, -0.04, s + 0.08), Vector3.ZERO)
	_doors.append(lid)
	_door_targets.append(Vector3(-deg_to_rad(80.0), 0.0, 0.0))
	var item := get_parent() as Interactable
	if item != null:
		item.interacted.connect(_on_parent_interacted)


func _build_cabinet() -> void:
	var w := 0.9
	var d := 0.7
	var h := 1.5
	add_child(BlobShadow.make(Vector2(w + 0.1, d + 0.1)))
	_add(self, _box(Vector3(w, h, d)), cabinet_color, Vector3(0, h / 2.0, 0))
	_add(self, _box(Vector3(w + 0.1, 0.07, d + 0.1)), wood_dark_color, Vector3(0, h + 0.035, 0))
	_add(self, _box(Vector3(w - 0.08, 0.1, d - 0.08)), cabinet_dark_color, Vector3(0, 0.05, 0))
	# Khoang bên trong lộ ra khi mở cửa: nền tối và hai kệ.
	var front := d / 2.0
	_add(self, _box(Vector3(w - 0.12, h - 0.3, 0.01)), inside_color, Vector3(0, h / 2.0 + 0.05, front + 0.005))
	for y in [0.55, 0.95, 1.3]:
		_add(self, _box(Vector3(w - 0.12, 0.04, 0.05)), wood_color, Vector3(0, y, front + 0.025))
	# Hai cánh cửa gắn bản lề ở mép ngoài: xoay quanh trục Y.
	for sgn in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.name = "DoorL" if sgn < 0.0 else "DoorR"
		hinge.position = Vector3(sgn * w / 2.0, h / 2.0 + 0.05, front + 0.05)
		add_child(hinge)
		var pw := w / 2.0 - 0.02
		_add(hinge, _box(Vector3(pw, h - 0.3, 0.04)), cabinet_dark_color, Vector3(-sgn * pw / 2.0, 0, 0))
		_add(hinge, _box(Vector3(pw - 0.12, h - 0.42, 0.03)), cabinet_color, Vector3(-sgn * pw / 2.0, 0, 0.025))
		_add(hinge, _blob(0.04), brass_color, Vector3(-sgn * (pw - 0.08), 0, 0.07))
		_doors.append(hinge)
		# Cánh trái (sgn = -1) xoay về -Y, cánh phải về +Y để cả hai mở ra phía +Z.
		_door_targets.append(Vector3(0.0, sgn * DOOR_OPEN_ANGLE, 0.0))
	var item := get_parent() as Interactable
	if item != null:
		item.interacted.connect(_on_parent_interacted)


func _on_parent_interacted(_item: Interactable) -> void:
	open_doors()


func _build_footprint() -> void:
	# Hai dấu giày: đế bầu + gót tròn, phát sáng nhẹ đỏ.
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var root := Node3D.new()
		root.position = Vector3(side * 0.22, 0.02, side * 0.18)
		root.rotation.y = deg_to_rad(-12.0 * side)
		add_child(root)
		_add_glowing(root, _blob(0.5), trace_color, Vector3(0, 0, -0.12), Vector3(0.2, 0.025, 0.3))
		_add_glowing(root, _blob(0.5), trace_color, Vector3(0, 0, 0.14), Vector3(0.16, 0.025, 0.16))


# --- Hàm hỗ trợ dựng mesh ----------------------------------------------------

## Thêm một khối; `glow_scale` > 1 thì thêm lớp vỏ phóng to phía sau tạo viền sáng.
func _add(parent: Node3D, mesh: Mesh, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO,
		scl := Vector3.ONE, glow_scale := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.set_surface_override_material(0, _material_for(color, 0.0))
	parent.add_child(mi)
	if glow_scale > 0.0 and _glow_mat != null:
		var g := MeshInstance3D.new()
		g.mesh = mesh
		g.scale = Vector3.ONE * glow_scale
		g.set_surface_override_material(0, _glow_mat)
		mi.add_child(g)
	return mi


func _add_glowing(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3, scl: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scl
	mi.set_surface_override_material(0, _material_for(color, 0.8))
	parent.add_child(mi)


func _material_for(color: Color, emission: float) -> StandardMaterial3D:
	var key := "%s|%s" % [color.to_html(true), emission]
	if _material_cache.has(key):
		return _material_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission
	_material_cache[key] = mat
	return mat


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


## Khối cầu nhẵn (dùng với scale để thành elip).
func _blob(radius: float) -> Mesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 12
	m.rings = 6
	return m


func _capsule(radius: float, height: float, segments: int) -> Mesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = maxi(segments, 10)
	m.rings = 4
	return m


func _cylinder(top: float, bottom: float, height: float, segments: int) -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = maxi(segments, 10)
	m.rings = 1
	return m
