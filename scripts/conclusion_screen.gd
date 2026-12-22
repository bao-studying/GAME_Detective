class_name ConclusionScreen
extends ModalPanel
## Bước "Chọn câu kết luận" sau khi đối chiếu đúng cặp: 3–4 lựa chọn, xáo thứ tự mỗi lần mở.
## Chọn đúng: phát answered để ghi bảng. Chọn sai: nêu chi tiết chưa khớp, không ghi, phải đối chiếu lại.

signal answered(link: Dictionary)

var _link: Dictionary = {}


func open(link: Dictionary, first: Dictionary, second: Dictionary) -> void:
	_link = link
	_clear()
	_text("ĐỐI CHIẾU", 28, C_STAMP)
	for card in [first, second]:
		_text("%s: %s" % [card.get("name", "?"), card.get("description", "")], 19)
	_text(str(link.get("question", "")), 24)
	var options: Array = (link.get("options", []) as Array).duplicate()
	options.shuffle()
	for o in options:
		_button(str(o.get("text", "")), _choose.bind(o))
	_button("Chưa chắc, để sau", close.bind(false))
	visible = true


func _choose(option: Dictionary) -> void:
	if option.get("correct", false):
		close(false)
		answered.emit(_link)
		return
	_clear()
	_text("CHƯA KHỚP", 28, C_STAMP)
	_text(str(option.get("text", "")), 20)
	_text(str(option.get("reject", "")), 24)
	_text("Chưa ghi gì lên bảng. Hãy đối chiếu lại.", 19)
	_button("Quay lại bảng", close.bind(false))
