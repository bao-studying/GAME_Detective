class_name AccusationScreen
extends ModalPanel
## Màn buộc tội: chọn một nghi phạm, chọn 2 đến 3 chứng cứ, nộp. Luật chấm nằm ở CaseProgress.accuse.

signal concluded(case_id: String, verdict: String)

var _state: CaseProgress
var _case_id := ""
var _suspect := ""
var _evidence: Array[String] = []
var _submit: Button


func open(state: CaseProgress, case_id: String) -> void:
	_state = state
	_case_id = case_id
	_suspect = ""
	_evidence.clear()
	_build_form()
	visible = true


func _build_form() -> void:
	_clear()
	var acc: Dictionary = DeductionDatabase.get_case(_case_id).get("accusation", {})
	_text(str(acc.get("question", "")), 28, C_STAMP)
	var group := ButtonGroup.new()
	for s in acc.get("suspects", []):
		var id := str(s.get("id", ""))
		var b := _button(str(s.get("name", id)), _on_suspect.bind(id))
		b.toggle_mode = true
		b.button_group = group
	_text("Chọn %d đến %d chứng cứ:" % [CaseProgress.MIN_EVIDENCE, CaseProgress.MAX_EVIDENCE], 20, C_STAMP)
	for clue_id in _state.found_clues:
		var b := _button(str(CaseProgress.clue_item(clue_id)["name"]), func() -> void: pass)
		b.toggle_mode = true
		b.toggled.connect(_on_evidence.bind(clue_id, b))
	_submit = _button("Nộp lời buộc tội", _on_submit)
	_button("Quay lại", close)
	_update_submit()


func _on_suspect(id: String) -> void:
	_suspect = id
	_update_submit()


func _on_evidence(on: bool, clue_id: String, button: Button) -> void:
	if on and _evidence.size() >= CaseProgress.MAX_EVIDENCE:
		button.set_pressed_no_signal(false)
		return
	if on:
		_evidence.append(clue_id)
	else:
		_evidence.erase(clue_id)
	_update_submit()


func _update_submit() -> void:
	_submit.disabled = _suspect.is_empty() or _evidence.size() < CaseProgress.MIN_EVIDENCE


func _on_submit() -> void:
	var verdict := _state.accuse(_case_id, _suspect, _evidence)
	if verdict.is_empty():
		return
	concluded.emit(_case_id, verdict)
	_show_ending.call_deferred(verdict)


func _show_ending(verdict: String) -> void:
	_clear()
	var endings: Dictionary = DeductionDatabase.get_case(_case_id).get("accusation", {}).get("endings", {})
	_text("KẾT THÚC VỤ ÁN", 30, C_STAMP)
	_text(str(endings.get(verdict, "")), 24)
	_button("Đóng", close)
