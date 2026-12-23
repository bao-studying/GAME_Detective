class_name InterrogationScreen
extends ModalPanel
## Hỏi cung một nhân chứng: chọn câu hỏi, hoặc xuất trình một vật chứng đang có trong túi.
## Luật nằm ở CaseProgress; màn này chỉ hiển thị.

## Lời khai hoặc trạng thái nhân chứng thay đổi (main lưu game và xét giấy triệu tập).
signal changed

var _state: CaseProgress
var _witness: Dictionary = {}
var _reply := ""


func open(state: CaseProgress, witness_id: String) -> void:
	_state = state
	_witness = InterrogationDatabase.get_witness(witness_id)
	_reply = str(_witness.get("greeting", ""))
	if _state.receive_papers(witness_id):
		_reply += "\n\n(Người này trình giấy tờ. Thẻ hồ sơ đã vào khay của bảng chứng cứ.)"
		changed.emit()
	_rebuild()
	visible = true


func _rebuild() -> void:
	_clear()
	var id := str(_witness.get("id", ""))
	_text(str(_witness.get("name", id)), 28, C_STAMP)
	_text(_reply)
	if _state.can_talk(id):
		var chain: bool = _witness.get("chain", false)
		for q in _witness.get("questions", []):
			# Hội thoại nối tiếp: chỉ hiện câu đã mở và chưa hỏi.
			if chain and (not _state.is_question_open(id, q) or _state.has_asked(id, str(q.get("id", "")))):
				continue
			_button(str(q.get("text", "")), _on_ask.bind(str(q.get("id", ""))))
		_text("Xuất trình vật trong túi:", 20, C_STAMP)
		var clue_ids := _state.bag.clue_ids()
		if clue_ids.is_empty():
			_text("Trong túi không có vật chứng nào.", 18)
		for clue_id in clue_ids:
			var b := _button("Xuất trình: %s" % CaseProgress.clue_item(str(clue_id))["name"], _on_present.bind(str(clue_id)))
			if _state.is_refused(id, str(clue_id)):
				b.disabled = true
				b.text += "  (họ không chịu nói)"
	_button("Kết thúc hỏi cung", close)


func _on_ask(question_id: String) -> void:
	_reply = _state.ask(str(_witness.get("id", "")), question_id)
	if _witness.get("chain", false):
		for q in _witness.get("questions", []):
			if str(q.get("id", "")) == question_id:
				_reply = "Thanh tra: %s\n\nCon trai: %s" % [q.get("text", ""), _reply]
	changed.emit()
	_rebuild.call_deferred()


func _on_present(clue_id: String) -> void:
	var result := _state.present(str(_witness.get("id", "")), clue_id)
	if result == "rejected":
		_reply = str(_witness.get("refuse_text", ""))
	else:
		for p in _witness.get("presents", []):
			if str(p.get("clue", "")) == clue_id:
				_reply = str(p.get("reply", ""))
	changed.emit()
	_rebuild.call_deferred()
