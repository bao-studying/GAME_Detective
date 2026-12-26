class_name UsePoint
extends Area3D
## Điểm tương tác đơn giản: đứng gần (nhóm "usable") rồi bấm nút Dùng hoặc phím D.
## Phát tín hiệu `used` kèm `action` để main.gd quyết định làm gì (mở máy tính, về văn phòng...).

signal used(action: StringName)

@export var action: StringName = &""
@export var prompt_text: String = "Sử dụng"
@export var reach: float = 2.6
@export var size: Vector3 = Vector3(0.7, 0.6, 0.5)

func _ready() -> void:
	input_ray_pickable = false
	add_to_group("usable")
	add_to_group("use_points")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	add_child(shape)


func can_use(p: Node3D) -> bool:
	if p == null:
		return false
	var o := p.global_position - global_position
	o.y = 0.0
	return o.length() <= reach


func prompt() -> String:
	return prompt_text


func use() -> void:
	used.emit(action)
