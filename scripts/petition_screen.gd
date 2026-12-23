class_name PetitionScreen
extends ModalPanel
## Ngăn kéo bàn làm việc: viết đơn triệu tập theo ba bước (loại giấy tờ → người → căn cứ).
## Viết xong phải mang ra máy tính (Mail công an) để gửi.

## Có đơn mới (main lưu game).
signal changed

var _state: CaseProgress


func open(state: CaseProgress) -> void:
	_state = state
	_step_type()
	visible = true


func _step_type() -> void:
	_clear()
	_text("NGĂN KÉO BÀN", 28, C_STAMP)
	_text("Chọn loại giấy tờ.")
	_button("Đơn đề nghị triệu tập", _step_person)
	_button("Đóng ngăn kéo", close)


func _step_person() -> void:
	_clear()
	_text("ĐƠN ĐỀ NGHỊ TRIỆU TẬP", 28, C_STAMP)
	_text("Đề nghị triệu tập ai?")
	for w in InterrogationDatabase.all_witnesses():
		var id := str(w.get("id", ""))
		if str(w.get("case", "")) in _state.solved_cases:
			continue
		var status := _state.petition_status(id)
		var note := ""
		match status:
			"draft": note = "  (đơn chưa gửi, viết lại được)"
			"waiting": note = "  (đang chờ duyệt)"
			"approved": note = "  (đã được duyệt)"
			"rejected": note = "  (đã bị từ chối, viết lại được)"
		var b := _button(str(w.get("name", id)) + note, _step_basis.bind(id))
		b.disabled = status == "waiting" or status == "approved"
	_button("Quay lại", _step_type)


func _step_basis(witness_id: String) -> void:
	_clear()
	_text("Căn cứ triệu tập", 28, C_STAMP)
	_text("Chọn chứng cứ liên quan đến: %s" % InterrogationDatabase.get_witness(witness_id).get("name", witness_id))
	if _state.found_clues.is_empty():
		_text("Chưa có chứng cứ nào để làm căn cứ.", 19)
	for clue_id in _state.found_clues:
		_button(str(ClueDatabase.get_clue(clue_id).get("name", clue_id)), _write.bind(witness_id, clue_id))
	_button("Quay lại", _step_person)


func _write(witness_id: String, clue_id: String) -> void:
	if not _state.draft_petition(witness_id, clue_id):
		return
	changed.emit()
	_clear()
	_text("ĐÃ VIẾT ĐƠN", 28, C_STAMP)
	_text("Mở máy tính, vào Mail công an để gửi.")
	_button("Viết đơn khác", _step_person)
	_button("Đóng ngăn kéo", close)
