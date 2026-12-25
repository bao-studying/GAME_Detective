class_name MailScreen
extends ModalPanel
## Hộp mail công an trên máy tính: tự viết thư triệu tập (tên người, vật chứng), xem Chờ duyệt / Đã duyệt / Từ chối.

## Gửi thư hoặc đọc phản hồi (main lưu game và cập nhật người ở văn phòng).
signal changed

var _state: CaseProgress
var _notice := ""
## Đang viết dở (giữ lại khi mail vẽ lại).
var _person := ""
var _evidence := ""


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
	_compose()
	_heir_mail()
	for id in _state.petitions:
		var p: Dictionary = _state.petitions[id]
		if p.has("brand") and p["status"] == "approved":
			_text(str(InterrogationDatabase.get_witness(str(id)).get("police_note", "")), 19, C_STAMP)
		var about := "" if str(p.get("text", "")).is_empty() else "  ·  vật chứng: %s" % p["text"]
		_text("Thư triệu tập: %s%s" % [p.get("name", id), about], 20)
		if id == "heir_fake" and p["status"] == "approved":
			_text(str(HeirData.get_data().get("wrong_note", "")), 18, C_STAMP)
		if id == "heir_real" and p["read"] and _state.heir.get("escaped", false):
			_text(str(HeirData.get_data().get("twist", "")), 19, C_STAMP)
		match str(p["status"]):
			"waiting":
				_text("Trạng thái: Chờ duyệt", 19)
			"approved", "rejected":
				var label := "Đã duyệt" if p["status"] == "approved" else "Từ chối"
				if p["read"]:
					var why := "" if str(p["reason"]).is_empty() else "  ·  %s" % p["reason"]
					_text("Trạng thái: %s%s" % [label, why], 19)
				else:
					_button("Phản hồi mới: %s  ·  Xem" % label, _read.bind(str(id)))
	_button("Đóng mail", close)


## Ô viết thư triệu tập: luôn mở, viết gì cũng gửi được.
func _compose() -> void:
	_text("VIẾT THƯ TRIỆU TẬP", 22, C_STAMP)
	var person := _field("PersonName", "Tên người cần triệu tập", _person)
	person.text_changed.connect(func(t: String) -> void: _person = t)
	var evidence := _field("Evidence", "Vật chứng, lý do...", _evidence)
	evidence.text_changed.connect(func(t: String) -> void: _evidence = t)
	person.text_submitted.connect(func(_t: String) -> void: _send())
	evidence.text_submitted.connect(func(_t: String) -> void: _send())
	_button("Gửi cho công an", _send)


func _field(node_name: String, hint: String, value: String) -> LineEdit:
	var field := LineEdit.new()
	field.name = node_name
	field.placeholder_text = hint
	field.text = value
	field.max_length = 80
	field.custom_minimum_size = Vector2(0, 56)
	body.add_child(field)
	return field


## Thư công an về ba người xưng là con trai: ảnh gia đình, ba ảnh, ô trả lời một chữ.
func _heir_mail() -> void:
	if not _state.has_heir_mail():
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


func _send() -> void:
	var problem := _state.send_mail(_person, _evidence)
	if problem.is_empty():
		_person = ""
		_evidence = ""
		_notice = "Đã gửi. Công an sẽ phản hồi trong thời gian sớm nhất, hãy thường xuyên kiểm tra mail."
		changed.emit()
	else:
		_notice = problem
	refresh.call_deferred()


func _read(witness_id: String) -> void:
	var who := str(_state.petitions[witness_id].get("name", witness_id))
	if _state.read_reply(witness_id):
		_notice = "Thư được duyệt. Sang ngày %d: %s đã có mặt ở văn phòng." % [_state.day, who]
	else:
		_notice = "Công an từ chối: %s" % _state.petitions[witness_id]["reason"]
	changed.emit()
	refresh.call_deferred()
