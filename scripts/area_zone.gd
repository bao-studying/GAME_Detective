class_name AreaZone
extends Node3D
## Một khu vực nhỏ trong khu liền mạch: hình chữ nhật trên mặt phẳng ngang, tâm là vị trí của node.
## Chỉ dùng để biết nhân vật đang ở đâu (hiện tên, sau này lưu "đổi địa điểm"), không chặn đường.

@export var display_name: String = ""
@export var size: Vector2 = Vector2(12, 18)


func contains(point: Vector3) -> bool:
	return absf(point.x - global_position.x) <= size.x * 0.5 and absf(point.z - global_position.z) <= size.y * 0.5
