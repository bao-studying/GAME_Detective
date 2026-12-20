class_name LightSwitch
extends Area3D
## Công tắc đèn gắn tường: chạm (mobile) hoặc click (PC) khi nhân vật đứng đủ gần để bật/tắt đèn của một phòng.
## Không thuộc nhóm "interactable" nên không đi qua luồng khám xét/manh mối của main.gd.
## HouseDecor nghe tín hiệu `toggled` để đổi đèn của phòng tương ứng.

signal toggled(room: StringName, is_on: bool)

@export var room: StringName = &"living"
@export var reach: float = 3.2
@export var is_on := true

var _rocker: Node3D
var _dot_mat: StandardMaterial3D


func _ready() -> void:
	input_ray_pickable = true
	add_to_group("usable")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 1.0, 0.6)
	shape.shape = box
	add_child(shape)

	var plate_mat := _mat(Color(0.88, 0.84, 0.74))
	_add_box(Vector3(0.34, 0.5, 0.05), Vector3.ZERO, plate_mat)
	_rocker = Node3D.new()
	add_child(_rocker)
	_add_box(Vector3(0.16, 0.26, 0.06), Vector3(0, 0, 0.03), _mat(Color(0.55, 0.40, 0.25)), _rocker)
	_dot_mat = _mat(Color(1.0, 0.7, 0.2))
	_dot_mat.emission_enabled = true
	_dot_mat.emission = Color(1.0, 0.7, 0.2)
	var dot := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.035
	s.height = 0.07
	s.radial_segments = 8
	s.rings = 4
	dot.mesh = s
	dot.position = Vector3(0, 0.19, 0.035)
	dot.material_override = _dot_mat
	add_child(dot)
	_apply_visual()


func _input_event(_camera: Camera3D, event: InputEvent, _pos: Vector3, _normal: Vector3, _idx: int) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var offset := player.global_position - global_position
	offset.y = 0.0
	if offset.length() > reach:
		return
	is_on = not is_on
	_apply_visual()
	toggled.emit(room, is_on)


## Giao diện chung cho nhóm "usable" (phím D).
func can_use(player: Node3D) -> bool:
	var offset := player.global_position - global_position
	offset.y = 0.0
	return offset.length() <= reach


func prompt() -> String:
	return "Tắt đèn" if is_on else "Bật đèn"


func use() -> void:
	is_on = not is_on
	_apply_visual()
	toggled.emit(room, is_on)


func _apply_visual() -> void:
	_rocker.rotation.x = deg_to_rad(18.0) if is_on else deg_to_rad(-18.0)
	_dot_mat.emission_energy_multiplier = 1.6 if is_on else 0.0
	_dot_mat.albedo_color = Color(1.0, 0.7, 0.2) if is_on else Color(0.25, 0.2, 0.15)


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


func _add_box(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = null) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat
	(parent if parent != null else self).add_child(mi)
