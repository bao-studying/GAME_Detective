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
	if _state.petitions.is_empty():
		_text("Chưa có đơn nào. Viết đơn ở ngăn kéo bàn làm việc.")
	for id in _state.petitions:
		var p: Dictionary = _state.petitions[id]
		var who := str(InterrogationDatabase.get_witness(str(id)).get("name", id))
		var basis := str(ClueDatabase.get_clue(str(p["basis"])).get("name", p["basis"]))
		_text("Đơn triệu tập: %s  ·  căn cứ: %s" % [who, basis], 20)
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
