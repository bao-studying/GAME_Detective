class_name Interactable
extends Area3D
## Vật có thể khám xét: đứng đủ gần rồi bấm nút trong cụm điều khiển (hoặc phím F / D).
## Không nhận chạm / click trực tiếp vào vật.

## Loại tương tác: vật (khám xét lấy manh mối), NPC (hội thoại), công cụ (nhặt vào túi).
enum Kind { OBJECT, NPC, TOOL }

signal interacted(item: Interactable)

@export var kind: Kind = Kind.OBJECT

@export var clue_id: StringName = &"clue_test"
@export var display_name: String = "Vật chứng thử nghiệm"
## Khoảng cách tối đa (mét, trên mặt phẳng ngang) từ nhân vật tới vật.
@export var reach: float = 3.0


func _init() -> void:
	input_ray_pickable = false
