class_name CaseProgress
extends RefCounted
## Toàn bộ tiến trình vụ án ở một chỗ: vật chứng, túi, suy luận, cờ "đã đến", ngày, giấy triệu tập,
## lời khai và kết quả buộc tội. Máy tính, bảng chứng cứ, hỏi cung và màn buộc tội cùng đọc từ đây.
## Không đụng tới giao diện và file: main.gd lo lưu (to_save) và tải (load_save).

const MIN_EVIDENCE := 2
const MAX_EVIDENCE := 3

var found_clues: Array[String] = []
var bag := Inventory.new()
## Thẻ đang ghim trên bảng: id -> [x, y] (tỉ lệ 0..1 trong vùng ghim). Thứ tự khoá = thứ tự chồng thẻ.
## Vật chứng đã ghim không còn nằm trong túi.
var pins: Dictionary = {}
## Vật đối chiếu đã xem (đồ trong nhà), không chiếm chỗ trong túi.
var found_refs: Array[String] = []
var deductions: Array[String] = []
var solved_cases: Array[String] = []
var visited_cases: Array[String] = []
var testimonies: Array[String] = []
## Id nhân chứng -> ngày người đó có mặt ở văn phòng.
var summons: Dictionary = {}
## Nhân chứng đã đóng lại (bị đưa sai vật) đến hết ngày.
var closed_witnesses: Array[String] = []
## Id vụ án -> "full" | "partial" | "wrong".
var verdicts: Dictionary = {}
var day := 1


static func clue_item(id: String) -> Dictionary:
	var clue := ClueDatabase.get_clue(id)
	return {"id": id, "name": str(clue.get("name", id)), "kind": "clue", "desc": str(clue.get("description", "")), "no": int(clue.get("no", 0))}


## Thu thập vật chứng: ghi vào sổ và cho vào túi. False nếu đã có hoặc túi đầy.
func add_clue(id: String) -> bool:
	if id in found_clues or bag.is_full():
		return false
	found_clues.append(id)
	bag.add(clue_item(id))
	return true


func add_reference(id: String) -> bool:
	if id in found_refs:
		return false
	found_refs.append(id)
	return true


# --- Ghim thẻ lên bảng ----------------------------------------------------------------------

## Vật chứng phải đang trong túi (ghim thì trả chỗ); vật đối chiếu phải đã xem xét.
func pin(id: String, pos: Vector2) -> bool:
	if pins.has(id):
		return false
	if id.begins_with("ref_"):
		if id not in found_refs:
			return false
	else:
		if not bag.has_item(id):
			return false
		bag.remove(id)
	move_pin(id, pos)
	return true


func move_pin(id: String, pos: Vector2) -> void:
	pins.erase(id)   # đưa lên trên cùng
	pins[id] = [clampf(pos.x, 0.0, 1.0), clampf(pos.y, 0.0, 1.0)]


func pin_pos(id: String) -> Vector2:
	var p: Array = pins.get(id, [0.0, 0.0])
	return Vector2(float(p[0]), float(p[1]))


## Gỡ thẻ: vật chứng quay về túi. False nếu không có ghim hoặc túi đầy.
func unpin(id: String) -> bool:
	if not pins.has(id):
		return false
	if not id.begins_with("ref_"):
		if bag.is_full():
			return false
		bag.add(clue_item(id))
	pins.erase(id)
	return true


## File lưu từ bản bảng cố định: tự ghim các thẻ đã nối để chỉ đỏ không biến mất.
func _pin_linked_cards() -> void:
	for case_id in CaseDatabase.all_cases().map(func(c: Dictionary) -> String: return str(c.get("id", ""))):
		var board := DeductionDatabase.get_case(case_id)
		var layout: Dictionary = board.get("layout", {})
		for link in board.get("links", []):
			if str(link.get("id", "")) not in deductions:
				continue
			for id in [str(link.get("a", "")), str(link.get("b", ""))]:
				var n: Array = layout.get(id, [0.5, 0.5])
				if pins.has(id) or not has_card(id):
					continue
				bag.remove(id)
				move_pin(id, Vector2((float(n[0]) - 0.11) / 0.78, (float(n[1]) - 0.035) / 0.735))


## Thẻ trên bảng đã mở chưa (vật chứng hoặc vật đối chiếu).
func has_card(id: String) -> bool:
	return id in found_clues or id in found_refs


func add_deduction(id: String) -> bool:
	if id in deductions:
		return false
	deductions.append(id)
	return true


func visit(case_id: String) -> void:
	if case_id not in visited_cases:
		visited_cases.append(case_id)


func has_visited(case_id: String) -> bool:
	return case_id in visited_cases


func filled_fields(case_id: String) -> Dictionary:
	return CaseDatabase.filled_fields(case_id, deductions)


func ready_to_conclude(case_id: String) -> bool:
	return CaseDatabase.ready_to_conclude(case_id, deductions)


# --- Giấy triệu tập và ngày ---------------------------------------------------------------

## Gửi giấy cho mọi nhân chứng đã đủ điều kiện mà chưa gửi. Trả về id những người vừa được triệu tập.
func issue_summons() -> Array[String]:
	var out: Array[String] = []
	for w in InterrogationDatabase.all_witnesses():
		var id := str(w.get("id", ""))
		if summons.has(id) or str(w.get("case", "")) in solved_cases:
			continue
		for link_id in w.get("summon_on", []):
			if str(link_id) in deductions:
				summons[id] = day + 1
				out.append(id)
				break
	return out


func is_present(witness_id: String) -> bool:
	return summons.has(witness_id) and int(summons[witness_id]) <= day


func present_witnesses(case_id: String) -> Array[String]:
	var out: Array[String] = []
	for id in summons:
		var w := InterrogationDatabase.get_witness(str(id))
		if str(w.get("case", "")) == case_id and is_present(str(id)):
			out.append(str(id))
	return out


## Còn người đang trên đường hoặc đang đóng lại thì mới cần sang ngày.
func can_end_day() -> bool:
	for id in summons:
		if not is_present(str(id)):
			return true
	return not closed_witnesses.is_empty()


func end_day() -> void:
	day += 1
	closed_witnesses.clear()


# --- Hỏi cung -----------------------------------------------------------------------------

func can_talk(witness_id: String) -> bool:
	return is_present(witness_id) and witness_id not in closed_witnesses


## Hỏi một câu: trả về lời đáp (và ghi thẻ lời khai); "" nếu không hỏi được.
func ask(witness_id: String, question_id: String) -> String:
	if not can_talk(witness_id):
		return ""
	for q in InterrogationDatabase.get_witness(witness_id).get("questions", []):
		if str(q.get("id", "")) == question_id:
			_add_testimony(str(q.get("testimony", "")))
			return str(q.get("answer", ""))
	return ""


## Xuất trình vật chứng trong túi: "new" (lời khai mới), "known", "rejected" (đóng lại), "unavailable".
func present(witness_id: String, clue_id: String) -> String:
	if not can_talk(witness_id) or not bag.has_item(clue_id):
		return "unavailable"
	for p in InterrogationDatabase.get_witness(witness_id).get("presents", []):
		if str(p.get("clue", "")) == clue_id:
			return "new" if _add_testimony(str(p.get("testimony", ""))) else "known"
	closed_witnesses.append(witness_id)
	return "rejected"


func _add_testimony(id: String) -> bool:
	if id.is_empty() or id in testimonies:
		return false
	testimonies.append(id)
	return true


# --- Buộc tội -----------------------------------------------------------------------------

## Trả về "full" | "partial" | "wrong"; "" nếu chưa được phép buộc tội hoặc bộ chứng cứ không hợp lệ.
func accuse(case_id: String, suspect_id: String, evidence: Array) -> String:
	if case_id in solved_cases or not ready_to_conclude(case_id):
		return ""
	var acc: Dictionary = DeductionDatabase.get_case(case_id).get("accusation", {})
	var unique: Array = []
	for id in evidence:
		if id in found_clues and id not in unique:
			unique.append(id)
	if acc.is_empty() or unique.size() != evidence.size() or unique.size() < MIN_EVIDENCE or unique.size() > MAX_EVIDENCE:
		return ""
	var verdict := "wrong"
	if suspect_id == str(acc.get("culprit", "")):
		var proof: Array = acc.get("proof", [])
		var hits := 0
		for id in unique:
			if id in proof:
				hits += 1
		verdict = "full" if hits >= int(acc.get("min_proof", MIN_EVIDENCE)) else "partial"
	solved_cases.append(case_id)
	verdicts[case_id] = verdict
	return verdict


# --- Lưu / tải ----------------------------------------------------------------------------

func to_save() -> Dictionary:
	return {
		"found_clues": found_clues, "found_refs": found_refs, "pins": pins, "bag_clues": bag.clue_ids(), "deductions": deductions,
		"solved_cases": solved_cases, "visited_cases": visited_cases, "testimonies": testimonies,
		"summons": summons, "closed_witnesses": closed_witnesses, "verdicts": verdicts, "day": day,
	}


## Nạp vào đối tượng mới tạo. File lưu cũ thiếu khoá nào thì giữ giá trị mặc định.
func load_save(data: Dictionary) -> void:
	_fill(found_clues, data.get("found_clues", []))
	_fill(found_refs, data.get("found_refs", []))
	_fill(deductions, data.get("deductions", []))
	_fill(solved_cases, data.get("solved_cases", []))
	_fill(visited_cases, data.get("visited_cases", []))
	_fill(testimonies, data.get("testimonies", []))
	_fill(closed_witnesses, data.get("closed_witnesses", []))
	var saved_summons: Dictionary = data.get("summons", {})
	for id in saved_summons:
		summons[str(id)] = int(saved_summons[id])
	var saved_verdicts: Dictionary = data.get("verdicts", {})
	verdicts = saved_verdicts.duplicate()
	day = int(data.get("day", 1))
	for id in data.get("bag_clues", found_clues):
		if not bag.is_full() and str(id) in found_clues:
			bag.add(clue_item(str(id)))
	if data.has("pins"):
		var saved_pins: Dictionary = data["pins"]
		for id in saved_pins:
			if has_card(str(id)):
				move_pin(str(id), Vector2(float(saved_pins[id][0]), float(saved_pins[id][1])))
				bag.remove(str(id))
	else:
		_pin_linked_cards()


func _fill(target: Array[String], source: Array) -> void:
	for v in source:
		target.append(str(v))
