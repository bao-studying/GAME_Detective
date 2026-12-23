class_name MailScreen
extends ModalPanel
## Hộp mail công an trên máy tính: gửi đơn đã viết, xem trạng thái Chờ duyệt / Đã duyệt / Từ chối.

## Gửi đơn hoặc đọc phản hồi (main lưu game và cập nhật người ở văn phòng).
signal changed

var _state: CaseProgress
var _notice := ""


func open(state: CaseProgress) -> void:
	_state = state
	_notice = ""
	refresh()
	visible = true


func refresh() -> void:
	_clear()
	_text("MAIL CÔNG AN", 28, C_STAMP)
	if not _notice.is_empty():
		_text(_notice, 20, C_STAMP)
	_heir_mail()
	for id in _state.petitions:
		var p: Dictionary = _state.petitions[id]
		var who := str(InterrogationDatabase.get_witness(str(id)).get("name", id))
		if p.has("brand") and p["status"] == "approved":
			_text(str(InterrogationDatabase.get_witness(str(id)).get("police_note", "")), 19, C_STAMP)
		var basis := "hãng thuốc %s" % p["brand"] if p.has("brand") else "thư xác minh của công an" if p["basis"] == "heir_mail" else str(ClueDatabase.get_clue(str(p["basis"])).get("name", p["basis"]))
		_text("Đơn triệu tập: %s  ·  căn cứ: %s" % [who, basis], 20)
		if id == "heir_fake" and p["status"] == "approved":
			_text(str(HeirData.get_data().get("wrong_note", "")), 18, C_STAMP)
		if id == "heir_real" and p["read"] and _state.heir.get("escaped", false):
			_text(str(HeirData.get_data().get("twist", "")), 19, C_STAMP)
		match str(p["status"]):
			"draft":
				_button("Gửi cho công an", _send.bind(str(id)))
			"waiting":
				_text("Trạng thái: Chờ duyệt", 19)
			"approved", "rejected":
				var label := "Đã duyệt" if p["status"] == "approved" else "Từ chối"
				if p["read"]:
					_text("Trạng thái: %s" % label, 19)
				else:
					_button("Phản hồi mới: %s  ·  Xem" % label, _read.bind(str(id)))
	_button("Đóng mail", close)


## Thư công an về ba người xưng là con trai: ảnh gia đình, ba ảnh, ô trả lời một chữ.
func _heir_mail() -> void:
	if not _state.has_heir_mail():
		if _state.petitions.is_empty():
			_text("Chưa có thư nào.")
		return
	if not _state.heir.get("seen", false):
		_state.heir["seen"] = true
		changed.emit.call_deferred()
	var data := HeirData.get_data()
	_text("THƯ XÁC MINH NGƯỜI THỪA KẾ", 22, C_STAMP)
	_text(str(data.get("mail", "")), 19)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(row)
	_photo(row, str(data.get("old_photo", "")), "Ảnh 2 năm trước")
	for letter in data.get("photos", {}):
		_photo(row, str(data["photos"][letter]), "Người %s" % letter)
	if _state.heir.has("pick"):
		_text("Bạn đã trả lời: %s" % _state.heir["pick"], 20)
		if _state.can_summon_heir():
			_text("Ý TƯỞNG: %s" % data.get("idea", ""), 19, C_STAMP)
		return
	var answer := LineEdit.new()
	answer.name = "HeirReply"
	answer.placeholder_text = "Gõ A, B hoặc C rồi gửi"
	answer.max_length = 1
	answer.custom_minimum_size = Vector2(0, 56)
	answer.text_submitted.connect(_reply_heir)
	body.add_child(answer)
	_button("Gửi trả lời", func() -> void: _reply_heir(answer.text))


func _photo(row: HBoxContainer, path: String, caption: String) -> void:
	var box := VBoxContainer.new()
	row.add_child(box)
	var pic := TextureRect.new()
	pic.texture = load(path)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(190, 190)
	box.add_child(pic)
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", C_INK)
	label.add_theme_font_size_override("font_size", 18)
	box.add_child(label)


func _reply_heir(letter: String) -> void:
	if _state.reply_heir(letter):
		_notice = "Đã gửi câu trả lời cho công an."
		changed.emit()
	else:
		_notice = "Chỉ trả lời bằng một chữ A, B hoặc C."
	refresh.call_deferred()


func _send(witness_id: String) -> void:
	if _state.send_petition(witness_id):
		_notice = "Đã gửi. Công an sẽ phản hồi trong thời gian sớm nhất, hãy thường xuyên kiểm tra mail."
		changed.emit()
	refresh.call_deferred()


func _read(witness_id: String) -> void:
	var who := str(InterrogationDatabase.get_witness(witness_id).get("name", witness_id))
	if _state.read_reply(witness_id):
		_notice = "Đơn được duyệt. Sang ngày %d: %s đã có mặt ở văn phòng." % [_state.day, who]
	else:
		_notice = "Đơn bị từ chối vì thiếu căn cứ. Viết lại đơn với chứng cứ liên quan hơn."
	changed.emit()
	refresh.call_deferred()
