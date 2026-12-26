class_name ConclusionScreen
extends ModalPanel
## Màn đối chiếu: hiện ghi chú của hai thẻ, người chơi tự quyết "Liên quan" hay "Không liên quan".
## Màn này không biết cặp nào đúng; BoardScreen chấm câu trả lời.

signal answered(first_id: String, second_id: String, related: bool)

var _first_id := ""
var _second_id := ""


func open(first_id: String, second_id: String) -> void:
	_first_id = first_id
	_second_id = second_id
	_clear()
	_text("ĐỐI CHIẾU", 28, C_STAMP)
	for id in [first_id, second_id]:
		var card := CaseProgress.card_info(id)
		_text(str(card.get("header", "")), 16, C_STAMP)
		var note := str(card.get("description", ""))
		_text(str(card.get("name", "?")) if note.is_empty() else "%s: %s" % [card.get("name", "?"), note], 19)
	_text("Hai ghi chú này có liên quan đến nhau không?", 24)
	_button("Liên quan", _choose.bind(true))
	_button("Không liên quan", _choose.bind(false))
	visible = true


func _choose(related: bool) -> void:
	close(false)
	answered.emit(_first_id, _second_id, related)
