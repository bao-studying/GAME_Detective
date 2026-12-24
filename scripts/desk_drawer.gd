class_name DeskDrawer
extends Node3D
## Ngăn kéo trên cùng của bàn làm việc: hộp gỗ trượt ra được, bên trong có sổ tay, đơn và đồ lặt vặt.
## Gốc đặt ở mặt trước ngăn kéo khi đóng; kéo ra theo +Z.

const WIDTH := 0.56
const DEPTH := 0.46
const SLIDE := 0.45
## Chỗ nằm của các món nhặt được (so với gốc ngăn kéo).
const SLOTS := {"tool_notebook": Vector3(-0.155, -0.022, -0.23), "tool_petition": Vector3(0.155, -0.022, -0.23)}

var _tray: Node3D
var _items: Dictionary = {}


func _ready() -> void:
	add_to_group("desk_drawers")
	var wood := Color(0.62, 0.38, 0.20)
	var inner := Color(0.50, 0.30, 0.15)
	# Hốc tối phía sau, lộ ra khi ngăn kéo trượt đi.
	DeskItemMesh._box(self, Vector3(0, 0, -0.012), Vector3(WIDTH - 0.02, 0.17, 0.004), Color(0.08, 0.05, 0.03))
	_tray = Node3D.new()
	add_child(_tray)
	DeskItemMesh._box(_tray, Vector3(0, 0, 0), Vector3(WIDTH, 0.19, 0.022), wood)
	DeskItemMesh._box(_tray, Vector3(0, 0, 0.024), Vector3(0.16, 0.028, 0.028), DeskItemMesh.BRASS)
	DeskItemMesh._box(_tray, Vector3(0, -0.036, -DEPTH / 2.0), Vector3(WIDTH - 0.04, 0.014, DEPTH), inner)
	for side in [-1.0, 1.0]:
		DeskItemMesh._box(_tray, Vector3(side * (WIDTH / 2.0 - 0.018), -0.015, -DEPTH / 2.0), Vector3(0.018, 0.12, DEPTH), wood.darkened(0.15))
	DeskItemMesh._box(_tray, Vector3(0, -0.015, -DEPTH), Vector3(WIDTH - 0.02, 0.12, 0.018), wood.darkened(0.2))
	for deco in [["magnifier", Vector3(0.005, -0.028, -0.19), 35.0], ["pen", Vector3(-0.015, -0.028, -0.36), 70.0], ["key", Vector3(0.02, -0.028, -0.29), -40.0]]:
		_place(deco[0], deco[1], deco[2])
	for id in SLOTS:
		_items[id] = _place(id, SLOTS[id], 6.0 if id == "tool_notebook" else -8.0)


func _place(id: String, pos: Vector3, yaw_deg: float) -> Node3D:
	var node := Node3D.new()
	node.position = pos
	node.rotation_degrees.y = yaw_deg
	_tray.add_child(node)
	DeskItemMesh.build(node, id)
	return node


## Chỉ hiện những món còn nằm trong ngăn kéo.
func set_contents(ids: Array) -> void:
	for id in _items:
		(_items[id] as Node3D).visible = id in ids


## Món đang được chọn nhấc lên một chút.
func highlight(selected: String) -> void:
	for id in _items:
		(_items[id] as Node3D).position.y = SLOTS[id].y + (0.03 if id == selected else 0.0)


## 0 = đóng, 1 = mở hết.
func set_open(t: float) -> void:
	_tray.position.z = SLIDE * t


func item_position(id: String) -> Vector3:
	return (_items[id] as Node3D).global_position


## Chỗ tay nắm lúc này (để đặt bàn tay kéo).
func handle_position() -> Vector3:
	return _tray.to_global(Vector3(-0.07, 0.0, 0.04))
