class_name SwingDoor
extends Node3D
## Cửa gỗ hai cánh đẩy ra vào, tường chạy dọc trục X (cửa mở theo hướng ±Z). Gắn bản lề ở hai mép lối đi.
## Nhân vật đến gần thì cánh bật mở về phía trước mặt người đi (bị "đẩy"), đi xa thì khép lại.
## Không có va chạm nên không kẹt người. Đặt node ở tâm lối đi, trên mép tường.

@export var half_gap := 1.5
@export var door_height := 1.6
@export var open_angle := deg_to_rad(85.0)
@export var speed := 7.0
@export var wood_color := Color(0.45, 0.27, 0.14)
## Khoảng cách theo Z (hai phía) và X (dọc lối đi) mà cửa bắt đầu mở.
@export var trigger_depth := 1.8
@export var trigger_margin := 0.8

var _leaves: Array[Node3D] = []
var _amount := 0.0      # độ mở hiện tại (0..1)
var _dir := 1.0         # +1: người ở phía +Z (đẩy cánh về -Z); -1: ngược lại
var _player: Node3D


func _ready() -> void:
	var leaf_len := half_gap - 0.05
	for side in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(side * half_gap, 0, 0)
		add_child(hinge)
		var cx: float = -side * leaf_len / 2.0   # cánh trải về phía giữa lối đi
		_add_box(hinge, Vector3(cx, door_height / 2.0, 0), Vector3(leaf_len, door_height, 0.1), wood_color)
		_add_box(hinge, Vector3(cx, door_height / 2.0, 0.06), Vector3(leaf_len - 0.25, door_height - 0.3, 0.03), wood_color.lightened(0.12))
		_add_box(hinge, Vector3(cx, door_height / 2.0, 0.06), Vector3(0.05, door_height - 0.6, 0.035), wood_color.darkened(0.25))
		for z in [0.12, -0.12]:
			var knob := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 0.05
			s.height = 0.1
			s.radial_segments = 8
			s.rings = 4
			knob.mesh = s
			knob.position = Vector3(-side * (leaf_len - 0.18), 0.85, z)
			knob.material_override = _mat(Color(1.0, 0.8, 0.28))
			hinge.add_child(knob)
		_leaves.append(hinge)


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	var target := 0.0
	if _player != null:
		var rel := _player.global_position - global_position
		if absf(rel.x) < half_gap + trigger_margin and absf(rel.z) < trigger_depth:
			target = 1.0
			_dir = 1.0 if rel.z > 0.0 else -1.0
	_amount = lerpf(_amount, target, clampf(delta * speed, 0.0, 1.0))
	# Cánh -X trải về +X: xoay +θ hất về -Z. Cánh +X trải về -X: xoay -θ hất về -Z.
	var a := open_angle * _amount * _dir
	_leaves[0].rotation.y = a
	_leaves[1].rotation.y = -a


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = _mat(color)
	parent.add_child(mi)


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m
