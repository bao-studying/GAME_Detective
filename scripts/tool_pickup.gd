class_name ToolPickup
extends Interactable
## Công cụ điều tra: chạm/click (đứng đủ gần) để nhặt vào túi, vật biến mất khỏi màn.

@export var tool_id: StringName = &"flashlight"


func _init() -> void:
	kind = Kind.TOOL
