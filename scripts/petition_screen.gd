class_name PetitionScreen
extends ModalPanel
## Ngăn kéo bàn làm việc: viết đơn triệu tập theo ba bước (loại giấy tờ → người → căn cứ).
## Viết xong phải mang ra máy tính (Mail công an) để gửi.

## Có đơn mới (main lưu game).
signal changed
## Chọn lấy sổ tay trong ngăn kéo.
signal notebook_requested
## Mở bảng loại trừ trong sổ tay.
signal grid_requested

var _state: CaseProgress


func open(state: CaseProgress) -> void:
	_state = state
	_step_type()
	visible = true


func _step_type() -> void:
	_clear()
	_text("NGĂN KÉO BÀN", 28, C_STAMP)
	_text("Lấy gì?")
	_button("Sổ tay", _step_notebook)
	_button("Đơn đề nghị triệu tập", _step_person)
	_button("Đóng ngăn kéo", close)


func _step_notebook() -> void:
	_clear()
	_text("SỔ TAY", 28, C_STAMP)
	_button("Trang manh mối", notebook_requested.emit)
	_button("Bảng loại trừ và phân loại", grid_requested.emit)
	_button("Quay lại", _step_type)


func _step_person() -> void:
	_clear()
	_text("ĐƠN ĐỀ NGHỊ TRIỆU TẬP", 28, C_STAMP)
	_text("Đề nghị triệu tập ai?")
	if not _state.others_unlocked():
		_text("Chưa thể triệu tập người khác khi chưa làm việc với người con trai.", 19)
	for w in InterrogationDatabase.all_witnesses() if _state.others_unlocked() else []:
		var id := str(w.get("id", ""))
		if str(w.get("case", "")) in _state.solved_cases or w.get("hidden", false):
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
	if _state.can_summon_by_brand():
		_button("Triệu tập theo hãng thuốc nghi ngờ", _step_brand)
	if _state.can_summon_heir():
		_button("Triệu tập con trai nạn nhân (ghi tên)", _step_heir)
	if _state.can_resend_heir():
		_button("Gửi lại: triệu tập người còn lại", _step_resend)
	_button("Quay lại", _step_type)


func _step_heir(note := "") -> void:
	_clear()
	_text("Ghi tên người con trai", 28, C_STAMP)
	if not note.is_empty():
		_text(note, 19, C_STAMP)
	var field := LineEdit.new()
	field.name = "HeirName"
	field.placeholder_text = "Họ và tên đầy đủ (xem trong thư công an)"
	field.custom_minimum_size = Vector2(0, 56)
	field.text_submitted.connect(_write_heir)
	body.add_child(field)
	_button("Ký đơn", func() -> void: _write_heir(field.text))
	_button("Quay lại", _step_person)


func _write_heir(typed: String) -> void:
	if not _state.draft_heir(typed):
		_step_heir.call_deferred("Tên chưa đúng. Kiểm tra lại thư công an.")
		return
	_done.call_deferred()


func _step_brand() -> void:
	_clear()
	_text("ĐƠN ĐỀ NGHỊ TRIỆU TẬP", 28, C_STAMP)
	var hint := HBoxContainer.new()
	body.add_child(hint)
	var icon := BulbIcon.new()
	icon.custom_minimum_size = Vector2(48, 48)
	hint.add_child(icon)
	var label := Label.new()
	label.text = "Gợi ý: Chỉ cần viết tên hãng bạn nghi ngờ (5 chữ cái)."
	label.add_theme_color_override("font_color", C_STAMP)
	hint.add_child(label)
	var field := LineEdit.new()
	field.name = "Brand"
	field.max_length = 5
	field.custom_minimum_size = Vector2(0, 56)
	field.text_submitted.connect(_write_brand)
	body.add_child(field)
	_button("Ký đơn", func() -> void: _write_brand(field.text))
	_button("Quay lại", _step_person)


func _write_brand(typed: String) -> void:
	if _state.draft_by_brand(typed):
		_done.call_deferred()


func _step_resend() -> void:
	_clear()
	_text("Triệu tập người còn lại", 28, C_STAMP)
	for letter in ["A", "B", "C"]:
		if letter != _state.heir.get("pick"):
			_button("Người %s" % letter, _write_resend.bind(letter))
	_button("Quay lại", _step_person)


func _write_resend(letter: String) -> void:
	if _state.resend_heir(letter):
		_done.call_deferred()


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
	_done()


func _done() -> void:
	changed.emit()
	_clear()
	_text("ĐÃ VIẾT ĐƠN", 28, C_STAMP)
	_text("Mở máy tính, vào Mail công an để gửi.")
	_button("Viết đơn khác", _step_person)
	_button("Đóng ngăn kéo", close)
