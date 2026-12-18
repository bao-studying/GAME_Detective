class_name DialogueTrigger
extends Interactable
## NPC: chạm/click (đứng đủ gần) sẽ mở một đoạn hội thoại Dialogic.

@export_file("*.dtl") var timeline_path: String


func _init() -> void:
	kind = Kind.NPC
