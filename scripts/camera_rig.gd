class_name CameraRig
extends Node3D
## Giá đỡ camera isometric: xoay cố định 45°, chỉ bám theo vị trí của mục tiêu.

@export var target: Node3D
@export var follow_speed: float = 8.0


func _process(delta: float) -> void:
	if target == null:
		return
	var weight := 1.0 - exp(-follow_speed * delta)
	# Bám theo vị trí đã nội suy để hình không giật khi màn hình nhanh hơn tick vật lý.
	global_position = global_position.lerp(target.get_global_transform_interpolated().origin, weight)
