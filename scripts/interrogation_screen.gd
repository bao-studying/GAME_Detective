class_name InterrogationScreen
extends CanvasLayer
## Hỏi cung dạng phụ đề: chữ chạy ngay trên cảnh, không khung, bấm để sang câu tiếp.
## Không có lựa chọn: thám tử lần lượt hỏi các câu đã mở, rồi tự đưa ra vật chứng liên quan đang có trong túi.
## Luật nằm ở CaseProgress; lời khai chỉ được ghi khi câu trả lời hiện ra.

## Lời khai hoặc trạng thái nhân chứng thay đổi (main lưu game và xét giấy triệu tập).
signal changed
signal closed

const FONT := preload("res://art/fonts/XanhMono-Regular.ttf")
const CHARS_PER_SEC := 45.0
const DETECTIVE := "Thám tử"

var _state: CaseProgress
var _witness: Dictionary = {}
## Câu chờ hiện: {who, text, then: Callable ghi tiến trình lúc câu đó hiện ra}.
var _queue: Array[Dictionary] = []
## Đã nghe hết từ lần trước thì nói lại toàn bộ.
var _replay := false
var _name: Label
var _line: Label
var _next: Label
var _typed := 0.0


func _ready() -> void:
	layer = 32
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.gui_input.connect(_on_tap)
	add_child(root)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 120
	box.offset_right = -120
	box.offset_bottom = -28
	box.alignment = BoxContainer.ALIGNMENT_END
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	_name = _label(box, 24, Color(1.0, 0.78, 0.28))
	_line = _label(box, 30, Color.WHITE)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_next = _label(box, 22, Color(1.0, 0.78, 0.28))
	_next.text = "▼"


func _label(parent: Control, size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func open(state: CaseProgress, witness_id: String) -> void:
	_state = state
	_witness = InterrogationDatabase.get_witness(witness_id)
	_queue.clear()
	_replay = not _has_new()
	_say(_who(), str(_witness.get("greeting", "")))
	if _state.receive_papers(witness_id):
		_say("", "(Người này trình giấy tờ. Thẻ hồ sơ đã vào khay của bảng chứng cứ.)")
		changed.emit()
	if _state.can_talk(witness_id):
		var id := str(_witness.get("id", ""))
		for q in _witness.get("questions", []):
			if not _replay and _state.has_asked(id, str(q.get("id", ""))):
				continue
			_say(DETECTIVE, str(q.get("text", "")))
			_say(_who(), str(q.get("answer", "")), _ask.bind(str(q.get("id", ""))))
		for p in _presentable():
			var clue_id := str(p.get("clue", ""))
			_say(DETECTIVE, "(Đưa ra: %s)" % CaseProgress.clue_item(clue_id)["name"])
			_say(_who(), str(p.get("reply", "")), _present.bind(clue_id))
	visible = true
	_advance()


func close(notify := true) -> void:
	if not visible:
		return
	visible = false
	_queue.clear()
	if notify:
		closed.emit()


func _who() -> String:
	return "Con trai" if _witness.get("chain", false) else str(_witness.get("name", ""))


## Vật trong túi mà người này có lời đáp (khi không nói lại thì bỏ vật đã khai rồi).
func _presentable() -> Array:
	return (_witness.get("presents", []) as Array).filter(func(p: Dictionary) -> bool:
		return _state.bag.has_item(str(p.get("clue", ""))) \
				and (_replay or str(p.get("testimony", "")) not in _state.testimonies))


func _has_new() -> bool:
	var id := str(_witness.get("id", ""))
	for q in _witness.get("questions", []):
		if not _state.has_asked(id, str(q.get("id", ""))):
			return true
	_replay = false
	return not _presentable().is_empty()


func _say(who: String, text: String, then := Callable()) -> void:
	_queue.append({"who": who, "text": text, "then": then})


func _ask(question_id: String) -> void:
	_state.ask(str(_witness.get("id", "")), question_id)
	changed.emit()


func _present(clue_id: String) -> void:
	_state.present(str(_witness.get("id", "")), clue_id)
	changed.emit()


func _advance() -> void:
	if _queue.is_empty():
		close()
		return
	var entry: Dictionary = _queue.pop_front()
	_name.text = str(entry["who"])
	_line.text = str(entry["text"])
	_line.visible_characters = 0
	_typed = 0.0
	_next.modulate.a = 0.0
	var then: Callable = entry["then"]
	if then.is_valid():
		then.call()


## Bấm: đang chạy chữ thì hiện hết câu, hết chữ rồi thì sang câu tiếp.
func tap() -> void:
	if _line.visible_characters >= 0:
		_finish_line()
	else:
		_advance()


func _finish_line() -> void:
	_line.visible_characters = -1
	_next.modulate.a = 1.0


func _process(delta: float) -> void:
	if not visible or _line.visible_characters < 0:
		return
	_typed += delta * CHARS_PER_SEC
	_line.visible_characters = int(_typed)
	if _line.visible_characters >= _line.text.length():
		_finish_line()


func _on_tap(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		tap()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var key := event as InputEventKey
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed("ui_accept") or (key != null and key.pressed and not key.echo and key.keycode == KEY_D):
		get_viewport().set_input_as_handled()
		tap()
