class_name CaseProgress
extends RefCounted
## Toàn bộ tiến trình vụ án ở một chỗ: vật chứng, túi, suy luận, cờ "đã đến", ngày, giấy triệu tập,
## lời khai và kết quả buộc tội. Máy tính, bảng chứng cứ, hỏi cung và màn buộc tội cùng đọc từ đây.
## Không đụng tới giao diện và file: main.gd lo lưu (to_save) và tải (load_save).

const MIN_EVIDENCE := 2
const MAX_EVIDENCE := 3
## Công an phản hồi đơn sau từng này giây (ngẫu nhiên mỗi lần gửi).
const REPLY_MIN := 5.0
const REPLY_MAX := 8.0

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
## Nhân chứng đã trình giấy tờ (thẻ hồ sơ "who_<id>").
var profiles: Array[String] = []
## Trang truyện đã xem (id nhân vật).
var stories_seen: Array[String] = []
## Đơn triệu tập: id người -> {basis, status: draft|waiting|approved|rejected, left: giây chờ, read}.
var petitions: Dictionary = {}
## Id nhân chứng -> ngày người đó có mặt ở văn phòng.
var summons: Dictionary = {}
## Id nhân chứng -> các vật chứng đã đưa mà họ không chịu nói (chỉ khoá đúng chủ đề đó).
var refused: Dictionary = {}
## Id vụ án -> "full" | "partial" | "wrong".
var verdicts: Dictionary = {}
var day := 1
## Case ba người con trai (xen giữa màn): {mail: bool, seen: bool, pick: "A"|"B"|"C", resent: bool, escaped: bool}.
## "escaped" để dành cho màn 2 (truy tìm hai đồng phạm).
var heir: Dictionary = {}
## Id nhân chứng -> các câu đã hỏi (để mở dần câu hỏi nối tiếp).
var asked: Dictionary = {}
## Sổ tay: "hàng|cột" -> "x" | "v".
var marks: Dictionary = {}
## Sổ tay: id người -> "suspect" | "witness" do người chơi tự phân loại.
var roles: Dictionary = {}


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
	if not is_bag_card(id):
		if not has_card(id):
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
	if is_bag_card(id):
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


## Thẻ trên bảng đã mở chưa (vật chứng, vật đối chiếu, lời khai, hồ sơ).
func has_card(id: String) -> bool:
	if id.begins_with("who_"):
		return id.trim_prefix("who_") in profiles
	return id in found_clues or id in found_refs or id in testimonies


## Chỉ vật chứng mới chiếm chỗ trong túi.
static func is_bag_card(id: String) -> bool:
	return id.begins_with("clue_")


## Nội dung một thẻ trên bảng: name, area, description, header.
static func card_info(id: String) -> Dictionary:
	if id.begins_with("who_"):
		var w := InterrogationDatabase.get_witness(id.trim_prefix("who_"))
		return {"header": "HỒ SƠ", "name": w.get("name", id), "area": w.get("role", ""), "description": w.get("profile", "")}
	if id.begins_with("testimony_"):
		for w in InterrogationDatabase.all_witnesses():
			var cards: Dictionary = w.get("testimonies", {})
			if cards.has(id):
				return {"header": "LỜI KHAI", "name": w.get("name", "?"), "area": "", "description": cards[id]}
	var clue := ClueDatabase.get_clue(id).duplicate()
	clue["header"] = "ĐỐI CHIẾU" if id.begins_with("ref_") else "VẬT CHỨNG %d" % int(clue.get("no", 0))
	return clue


## Người có mặt trình giấy tờ: nhận thẻ hồ sơ. True nếu là thẻ mới.
func receive_papers(witness_id: String) -> bool:
	if not is_present(witness_id) or witness_id in profiles or InterrogationDatabase.get_witness(witness_id).get("no_papers", false):
		return false
	profiles.append(witness_id)
	return true


# --- Trang truyện ---------------------------------------------------------------------------

## Cảnh mở đầu của vụ: mở khi thám tử đã đến hiện trường.
func unlocked_stories() -> Array[String]:
	var out: Array[String] = []
	for s in StoryDatabase.all_stories():
		if str(s.get("case", "")) in visited_cases:
			out.append(str(s.get("id", "")))
	return out


func unseen_stories() -> Array[String]:
	return unlocked_stories().filter(func(id: String) -> bool: return id not in stories_seen)


func see_story(id: String) -> void:
	if id not in stories_seen:
		stories_seen.append(id)


func add_deduction(id: String) -> bool:
	if id in deductions:
		return false
	deductions.append(id)
	check_heir_mail()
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

## Viết đơn (ở ngăn kéo bàn). Căn cứ phải là vật chứng đã tìm thấy. Đơn bị từ chối thì viết lại được.
func draft_petition(witness_id: String, clue_id: String) -> bool:
	var status := petition_status(witness_id)
	if not others_unlocked() or InterrogationDatabase.get_witness(witness_id).is_empty() or clue_id not in found_clues:
		return false
	if status == "waiting" or status == "approved":
		return false
	petitions[witness_id] = {"basis": clue_id, "status": "draft", "left": 0.0, "read": false}
	return true


func petition_status(witness_id: String) -> String:
	return str(petitions.get(witness_id, {}).get("status", ""))


## Gửi đơn cho công an (trên máy tính).
func send_petition(witness_id: String) -> bool:
	if petition_status(witness_id) != "draft":
		return false
	petitions[witness_id]["status"] = "waiting"
	petitions[witness_id]["left"] = randf_range(REPLY_MIN, REPLY_MAX)
	return true


## Đếm giờ chờ; trả về id những đơn vừa có phản hồi.
func tick(delta: float) -> Array[String]:
	var out: Array[String] = []
	for id in petitions:
		var p: Dictionary = petitions[id]
		if p["status"] != "waiting":
			continue
		p["left"] = float(p["left"]) - delta
		if float(p["left"]) <= 0.0:
			var need := str(InterrogationDatabase.get_witness(str(id)).get("basis", ""))
			p["status"] = "approved" if p["basis"] == need else "rejected"
			p["left"] = 0.0
			out.append(str(id))
	return out


func has_waiting() -> bool:
	return petitions.values().any(func(p: Dictionary) -> bool: return p["status"] == "waiting")


func unread_replies() -> int:
	return petitions.values().filter(func(p: Dictionary) -> bool:
		return p["status"] in ["approved", "rejected"] and not p["read"]).size()


## Xem phản hồi. Đơn được duyệt: xem lần đầu thì sang ngày hôm sau và người đó có mặt ở văn phòng.
## Trả về true nếu vừa sang ngày mới.
func read_reply(witness_id: String) -> bool:
	var status := petition_status(witness_id)
	if status not in ["approved", "rejected"] or petitions[witness_id]["read"]:
		return false
	petitions[witness_id]["read"] = true
	if status != "approved":
		return false
	day += 1
	summons[witness_id] = day
	if witness_id == "heir_real" and heir.get("resent", false):
		summons.erase("heir_fake")
		heir["escaped"] = true
	return true


func is_present(witness_id: String) -> bool:
	return summons.has(witness_id) and int(summons[witness_id]) <= day


func present_witnesses(case_id: String) -> Array[String]:
	var out: Array[String] = []
	for id in summons:
		var w := InterrogationDatabase.get_witness(str(id))
		if str(w.get("case", "")) == case_id and is_present(str(id)):
			out.append(str(id))
	return out


# --- Ba người con trai --------------------------------------------------------------------

## Thư công an đến đột ngột sau lần ghép manh mối đúng đầu tiên.
func has_heir_mail() -> bool:
	return heir.has("pick") or heir.get("mail", false)


func check_heir_mail() -> void:
	if not has_heir_mail() and not deductions.is_empty():
		heir["mail"] = true


## Người con trai là người đầu tiên bị triệu tập: chưa có ai đến thì chưa gọi được người khác.
func others_unlocked() -> bool:
	return not summons.is_empty()


## Trả lời thư công an đúng một chữ A/B/C. Chỉ trả lời được một lần.
func reply_heir(letter: String) -> bool:
	var pick := letter.strip_edges().to_upper()
	if not has_heir_mail() or heir.has("pick") or pick not in ["A", "B", "C"]:
		return false
	heir["pick"] = pick
	return true


## Đã trả lời thư và chưa ghi giấy triệu tập con trai.
func can_summon_heir() -> bool:
	return heir.has("pick") and petition_status("heir_real").is_empty() and petition_status("heir_fake").is_empty()


## Ghi đúng tên con trai thì có đơn nháp. Người đến tuỳ chữ đã trả lời công an.
func draft_heir(typed_name: String) -> bool:
	if not can_summon_heir() or typed_name.strip_edges().to_lower() != str(HeirData.get_data().get("son_name", "")).to_lower():
		return false
	_draft_heir_petition("heir_real" if heir["pick"] == HeirData.get_data().get("answer") else "heir_fake")
	return true


## Chỉ mở khi người giả đã đến (người chơi đã đọc đơn được duyệt).
func can_resend_heir() -> bool:
	return summons.has("heir_fake") and petition_status("heir_real").is_empty()


func resend_heir(letter: String) -> bool:
	if not can_resend_heir() or letter == heir.get("pick") or letter not in ["A", "B", "C"]:
		return false
	heir["resent"] = true
	_draft_heir_petition("heir_real")
	return true


func _draft_heir_petition(id: String) -> void:
	petitions[id] = {"basis": "heir_mail", "status": "draft", "left": 0.0, "read": false}


# --- Hỏi cung -----------------------------------------------------------------------------

func can_talk(witness_id: String) -> bool:
	return is_present(witness_id)


## Hỏi một câu: trả về lời đáp (và ghi thẻ lời khai); "" nếu không hỏi được.
func ask(witness_id: String, question_id: String) -> String:
	if not can_talk(witness_id):
		return ""
	for q in InterrogationDatabase.get_witness(witness_id).get("questions", []):
		if str(q.get("id", "")) == question_id:
			if not is_question_open(witness_id, q):
				return ""
			if not has_asked(witness_id, question_id):
				asked[witness_id] = (asked.get(witness_id, []) as Array) + [question_id]
			_add_testimony(str(q.get("testimony", "")))
			return str(q.get("answer", ""))
	return ""


func has_asked(witness_id: String, question_id: String) -> bool:
	return question_id in (asked.get(witness_id, []) as Array)


func is_question_open(witness_id: String, question: Dictionary) -> bool:
	var after := str(question.get("after", ""))
	return after.is_empty() or has_asked(witness_id, after)


# --- Sổ tay ---------------------------------------------------------------------------------

func mark_of(key: String) -> String:
	return str(marks.get(key, ""))


func cycle_mark(key: String) -> String:
	return _cycle(marks, key, ["", "x", "v"])


func role_of(id: String) -> String:
	return str(roles.get(id, ""))


func cycle_role(id: String) -> String:
	return _cycle(roles, id, ["", "suspect", "witness"])


func _cycle(store: Dictionary, key: String, values: Array) -> String:
	var next: String = values[(values.find(str(store.get(key, ""))) + 1) % values.size()]
	if next.is_empty():
		store.erase(key)
	else:
		store[key] = next
	return next


# --- Triệu tập bằng tên hãng thuốc (em trai gia chủ) ----------------------------------------

func can_summon_by_brand() -> bool:
	return others_unlocked() and petition_status("witness_brother") not in ["waiting", "approved"]


## Đơn luôn viết được khi đã ghi gì đó; công an chỉ duyệt nếu đúng hãng, đã nghe con trai
## nhắc tên hãng và đã đối chất tàn thuốc.
func draft_by_brand(typed: String) -> bool:
	var brand := typed.strip_edges()
	if brand.is_empty() or not can_summon_by_brand():
		return false
	var w := InterrogationDatabase.get_witness("witness_brother")
	var valid: bool = brand.to_lower() == str(w.get("brand", "")).to_lower() \
			and has_asked("heir_real", "q_brand") and "testimony_heir_butt" in testimonies
	petitions["witness_brother"] = {"basis": str(w.get("basis", "")) if valid else "brand_wrong",
			"brand": brand, "status": "draft", "left": 0.0, "read": false}
	return true


## Xuất trình vật chứng trong túi: "new" (lời khai mới), "known", "rejected" (khoá chủ đề đó), "unavailable".
func present(witness_id: String, clue_id: String) -> String:
	if not can_talk(witness_id) or not bag.has_item(clue_id) or is_refused(witness_id, clue_id):
		return "unavailable"
	for p in InterrogationDatabase.get_witness(witness_id).get("presents", []):
		if str(p.get("clue", "")) == clue_id:
			return "new" if _add_testimony(str(p.get("testimony", ""))) else "known"
	var list: Array = refused.get(witness_id, [])
	list.append(clue_id)
	refused[witness_id] = list
	return "rejected"


func is_refused(witness_id: String, clue_id: String) -> bool:
	return clue_id in (refused.get(witness_id, []) as Array)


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
		"profiles": profiles, "stories_seen": stories_seen,
		"summons": summons, "petitions": petitions, "refused": refused, "verdicts": verdicts, "day": day, "heir": heir, "asked": asked, "marks": marks, "roles": roles,
	}


## Nạp vào đối tượng mới tạo. File lưu cũ thiếu khoá nào thì giữ giá trị mặc định.
func load_save(data: Dictionary) -> void:
	_fill(found_clues, data.get("found_clues", []))
	_fill(found_refs, data.get("found_refs", []))
	_fill(deductions, data.get("deductions", []))
	_fill(solved_cases, data.get("solved_cases", []))
	_fill(visited_cases, data.get("visited_cases", []))
	_fill(testimonies, data.get("testimonies", []))
	_fill(profiles, data.get("profiles", []))
	_fill(stories_seen, data.get("stories_seen", []))
	petitions = (data.get("petitions", {}) as Dictionary).duplicate(true)
	refused = (data.get("refused", {}) as Dictionary).duplicate(true)
	var saved_summons: Dictionary = data.get("summons", {})
	for id in saved_summons:
		summons[str(id)] = int(saved_summons[id])
	var saved_verdicts: Dictionary = data.get("verdicts", {})
	verdicts = saved_verdicts.duplicate()
	day = int(data.get("day", 1))
	heir = (data.get("heir", {}) as Dictionary).duplicate(true)
	asked = (data.get("asked", {}) as Dictionary).duplicate(true)
	marks = (data.get("marks", {}) as Dictionary).duplicate()
	roles = (data.get("roles", {}) as Dictionary).duplicate()
	check_heir_mail()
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
