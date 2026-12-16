class_name Interactable
extends Area3D
## Vật có thể khám xét: chạm (mobile) hoặc click (PC) vào vật khi nhân vật đứng đủ gần.

signal interacted(clue_id: StringName)
signal too_far(clue_id: StringName)

@export var clue_id: StringName = &"clue_test"
@export var display_name: String = "Vật chứng thử nghiệm"
## Khoảng cách tối đa (mét, trên mặt phẳng ngang) từ nhân vật tới vật.
@export var reach: float = 3.0


func _input_event(_camera: Camera3D, event: InputEvent, _event_position: Vector3, _normal: Vector3, _shape_idx: int) -> void:
	# Trên mobile, chạm được Godot chuyển thành sự kiện chuột nên chỉ cần xử lý chuột.
	if not (event is InputEventMouseButton):
		return
	var mouse_event := event as InputEventMouseButton
	if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return

	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var offset := player.global_position - global_position
	offset.y = 0.0
	if offset.length() > reach:
		too_far.emit(clue_id)
		return
	interacted.emit(clue_id)
