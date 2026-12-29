class_name CaseProgress
extends RefCounted
## Toàn bộ tiến trình vụ án ở một chỗ: ghi chú vật chứng trong sổ, túi công cụ, suy luận, cờ "đã đến", ngày, giấy triệu tập,
## lời khai và kết quả buộc tội. Máy tính, bảng liên kết, hỏi cung và màn buộc tội cùng đọc từ đây.
## Không đụng tới giao diện và file: main.gd lo lưu (to_save) và tải (load_save).

const MIN_EVIDENCE := 2
const MAX_EVIDENCE := 3
## Công an phản hồi đơn sau từng này giây (ngẫu nhiên mỗi lần gửi).
const REPLY_MIN := 5.0
const REPLY_MAX := 8.0
## Thẻ ảnh nạn nhân: VICTIM_PREFIX + id vụ án.
const VICTIM_PREFIX := "who_victim_"

var found_clues: Array[String] = []
var bag := Inventory.new()
## Thẻ đang ghim trên bảng: id -> [x, y] (tỉ lệ 0..1 trong vùng ghim). Thứ tự khoá = thứ tự chồng thẻ.
var pins: Dictionary = {}
## Vật đối chiếu đã xem (đồ trong nhà), không chiếm chỗ trong túi.
var found_refs: Array[String] = []
var deductions: Array[String] = []
var solved_cases: Array[String] = []
var visited_cases: Array[String] = []
var testimonies: Array[String] = []
## Người đã được triệu tập: mỗi người một mảnh ghi chú "who_<id>", nối được với vật chứng.
var profiles: Array[String] = []
## Trang truyện đã xem (id nhân vật).
var stories_seen: Array[String] = []
## Thư triệu tập đã gửi: id người (hoặc unknown_<n>) -> {name, text, status: waiting|approved|rejected, reason, left, read}.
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
## Góc nhìn bảng liên kết đã để lại: id vụ án -> [mức phóng, x, y] (điểm mặt bảng giữa khung nhìn).
var board_views: Dictionary = {}


static func clue_name(id: String) -> String:
	return str(ClueDatabase.get_clue(id).get("name", id))


## Phát hiện vật chứng: chỉ ghi vào sổ tay, không mang hiện vật theo. False nếu đã ghi rồi.
func add_clue(id: String) -> bool:
	if id in found_clues:
		return false
	found_clues.append(id)
	return true


func add_reference(id: String) -> bool:
	if id in found_refs:
		return false
	found_refs.append(id)
	return true


# --- Ghim thẻ lên bảng ----------------------------------------------------------------------

## Dán ghi chú (hoặc thẻ đã xem, lời khai, hồ sơ) lên bảng.
func pin(id: String, pos: Vector2) -> bool:
	if pins.has(id) or not has_card(id):
		return false
	move_pin(id, pos)
	return true


func move_pin(id: String, pos: Vector2) -> void:
	pins.erase(id)   # đưa lên trên cùng
	pins[id] = [clampf(pos.x, -20.0, 20.0), clampf(pos.y, -20.0, 20.0)]   # bảng nới rộng mọi phía, chỉ chặn số vô lý


func pin_pos(id: String) -> Vector2:
	var p: Array = pins.get(id, [0.0, 0.0])
	return Vector2(float(p[0]), float(p[1]))


## Gỡ thẻ: quay về khay. False nếu chưa ghim.
func unpin(id: String) -> bool:
	return pins.erase(id)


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
				move_pin(id, Vector2((float(n[0]) - 0.11) / 0.78, (float(n[1]) - 0.035) / 0.735))


## Thẻ trên bảng đã mở chưa (vật chứng, vật đối chiếu, lời khai, hồ sơ).
func has_card(id: String) -> bool:
	if id.begins_with(VICTIM_PREFIX):
		return not victim_info(id.trim_prefix(VICTIM_PREFIX)).is_empty()   # hồ sơ nhận vụ đã có nạn nhân
	if id.begins_with("who_"):
		return id.trim_prefix("who_") in profiles
	return id in found_clues or id in found_refs or id in testimonies


## Ba loại mảnh giấy trên bảng: "person" (ảnh nhân vật), "evidence" (vật chứng), "lead" (manh mối).
static func card_kind(id: String) -> String:
	if id.begins_with("who_"):
		return "person"
	if id.begins_with("ref_") or id.begins_with("testimony_"):
		return "lead"
	return "evidence"


## Thông tin nạn nhân trong hồ sơ vụ án (rỗng nếu vụ không có).
static func victim_info(case_id: String) -> Dictionary:
	for c in CaseDatabase.all_cases():
		if str(c.get("id", "")) == case_id:
			var file: Dictionary = c.get("file", {})
			return {} if str(file.get("victim", "")).is_empty() else file
	return {}


## Ảnh chân dung của thẻ nhân vật; "" nếu chưa có ảnh.
func card_photo(id: String) -> String:
	if id.begins_with(VICTIM_PREFIX):
		return str(victim_info(id.trim_prefix(VICTIM_PREFIX)).get("victim_photo", ""))
	var who := id.trim_prefix("who_")
	var data := HeirData.get_data()
	var photos: Dictionary = data.get("photos", {})
	if who == "heir_real":
		return str(photos.get(data.get("answer", ""), ""))
	if who == "heir_fake":
		return str(photos.get(heir.get("pick", ""), ""))
	return str(InterrogationDatabase.get_witness(who).get("photo", ""))


## Nội dung một thẻ trên bảng: name, area, description, header (ghi rõ loại).
static func card_info(id: String) -> Dictionary:
	if id.begins_with(VICTIM_PREFIX):
		var file := victim_info(id.trim_prefix(VICTIM_PREFIX))
		return {"header": "NHÂN VẬT · NẠN NHÂN", "name": file.get("victim", id), "area": "Nạn nhân", "description": ""}
	if id.begins_with("who_"):
		var w := InterrogationDatabase.get_witness(id.trim_prefix("who_"))
		var tag := "NGHI PHẠM" if _is_suspect(str(w.get("case", "")), str(w.get("name", ""))) else "LIÊN QUAN"
		return {"header": "NHÂN VẬT · " + tag, "name": w.get("name", id), "area": w.get("role", ""), "description": w.get("profile", "")}
	if id.begins_with("testimony_"):
		for w in InterrogationDatabase.all_witnesses():
			var cards: Dictionary = w.get("testimonies", {})
			if cards.has(id):
				return {"header": "MANH MỐI · LỜI KHAI", "name": w.get("name", "?"), "area": "", "description": cards[id]}
	var clue := ClueDatabase.get_clue(id).duplicate()
	clue["header"] = "MANH MỐI · ĐỐI CHIẾU" if id.begins_with("ref_") else "VẬT CHỨNG"
	return clue


static func _is_suspect(case_id: String, person: String) -> bool:
	var accusation: Dictionary = DeductionDatabase.get_case(case_id).get("accusation", {})
	return (accusation.get("suspects", []) as Array).any(func(s: Dictionary) -> bool: return str(s.get("name", "")) == person)


# --- Ghi chú: sổ tay và bảng liên kết cùng đọc một danh sách --------------------------------

## Mọi thẻ có thể có của một vụ, đúng thứ tự dùng chung: vật chứng theo số, đồ đối chiếu, rồi hồ sơ và lời khai.
static func case_card_ids(case_id: String) -> Array[String]:
	var clues: Array = []
	var refs: Array[String] = []
	for id in DeductionDatabase.get_case(case_id).get("layout", {}):
		if str(id).begins_with("ref_"):
			refs.append(str(id))
		else:
			clues.append(str(id))
	clues.sort_custom(func(a: String, b: String) -> bool:
		return int(ClueDatabase.get_clue(a).get("no", 0)) < int(ClueDatabase.get_clue(b).get("no", 0)))
	var out: Array[String] = []
	out.assign(clues)
	out.append_array(refs)
	if not victim_info(case_id).is_empty():
		out.append(VICTIM_PREFIX + case_id)
	for w in InterrogationDatabase.all_witnesses():
		if str(w.get("case", "")) != case_id:
			continue
		out.append("who_%s" % w.get("id", ""))
		for t in w.get("testimonies", {}):
			out.append(str(t))
	return out


## Ghi chú đang có trong sổ (đúng những thẻ dán được lên bảng).
func note_ids(case_id: String) -> Array[String]:
	return case_card_ids(case_id).filter(has_card)


## Tên gọi của một thẻ, giống nhau ở sổ tay và khay bảng.
static func card_label(id: String) -> String:
	var info := card_info(id)
	if id.begins_with("testimony_"):
		return "Manh mối: %s…" % str(info.get("description", "")).left(28)
	var kinds := {"person": "Nhân vật", "evidence": "Vật chứng", "lead": "Manh mối"}
	return "%s: %s" % [kinds[card_kind(id)], info.get("name", id)]


## Người có mặt trình giấy tờ: nhận thẻ hồ sơ. True nếu là thẻ mới.
func receive_papers(witness_id: String) -> bool:
	if not is_present(witness_id) or witness_id in profiles:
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

func petition_status(witness_id: String) -> String:
	return str(petitions.get(witness_id, {}).get("status", ""))


## Gửi thư triệu tập: chỉ cần họ tên (vật chứng đính kèm là tuỳ ý), công an trả lời sau vài giây.
## Trả về "" nếu đã gửi, ngược lại là lý do chưa gửi.
func send_mail(person: String, attach: Array = []) -> String:
	var who := " ".join(person.strip_edges().split(" ", false))
	if who.is_empty():
		return "Hãy viết họ tên người cần triệu tập."
	var found := _judge(who)
	var id := str(found.get("id", "unknown_%d" % petitions.size()))
	if petition_status(id) == "waiting":
		return "Đã có thư về người này đang chờ công an trả lời."
	if petition_status(id) == "approved":
		return "Người này đã được duyệt triệu tập rồi."
	petitions.erase(id)   # thư viết lại nằm cuối cuộc trò chuyện
	# Vật chứng đính kèm chỉ để trình bày trong thư, công an vẫn xét theo họ tên.
	petitions[id] = {"name": who, "status": "waiting", "reason": str(found.get("reason", "")),
			"left": randf_range(REPLY_MIN, REPLY_MAX), "read": false,
			"attach": attach.filter(func(c: Variant) -> bool: return str(c) in found_clues)}
	return ""


## Công an tìm người theo đúng họ tên: {id?, reason ("" là duyệt)}.
func _judge(who: String) -> Dictionary:
	if _plain(who) == _plain(str(HeirData.get_data().get("son_name", ""))):
		return _judge_heir()
	for w in InterrogationDatabase.all_witnesses():
		if not w.get("hidden", false) and _plain(str(w.get("name", ""))) == _plain(who):
			return {"id": str(w.get("id", "")), "reason": ""}
	return {"reason": "Không xác định được người nào theo họ tên này."}


## Người con trai: ai đến tuỳ chữ đã trả lời thư xác minh; viết lại sau khi người giả đến thì người thật đến.
func _judge_heir() -> Dictionary:
	if not has_heir_mail():
		return {"reason": "Chúng tôi chưa có hồ sơ về người này."}
	if not heir.has("pick"):
		return {"reason": "Có ba người cùng xưng tên này. Hãy trả lời thư xác minh trước."}
	if summons.has("heir_fake"):
		heir["resent"] = true
		return {"id": "heir_real", "reason": ""}
	return {"id": "heir_real" if heir["pick"] == HeirData.get_data().get("answer") else "heir_fake", "reason": ""}


## Bỏ hoa thường, dấu tiếng Việt và khoảng trắng thừa để gõ không dấu vẫn nhận.
static func _plain(text: String) -> String:
	var out := " ".join(text.to_lower().split(" ", false))
	const MARKS := {"a": "àáạảãâầấậẩẫăằắặẳẵ", "e": "èéẹẻẽêềếệểễ", "i": "ìíịỉĩ", "o": "òóọỏõôồốộổỗơờớợởỡ",
			"u": "ùúụủũưừứựửữ", "y": "ỳýỵỷỹ", "d": "đ"}
	for base in MARKS:
		for c in MARKS[base]:
			out = out.replace(c, base)
	return out


## Đếm giờ chờ; trả về id những đơn vừa có phản hồi.
func tick(delta: float) -> Array[String]:
	var out: Array[String] = []
	for id in petitions:
		var p: Dictionary = petitions[id]
		if p["status"] != "waiting":
			continue
		p["left"] = float(p["left"]) - delta
		if float(p["left"]) <= 0.0:
			p["status"] = "approved" if str(p.get("reason", "")).is_empty() else "rejected"
			p["left"] = 0.0
			out.append(str(id))
	return out


func has_waiting() -> bool:
	return petitions.values().any(func(p: Dictionary) -> bool: return p["status"] == "waiting")


func unread_replies() -> int:
	return petitions.values().filter(func(p: Dictionary) -> bool:
		return p["status"] in ["approved", "rejected"] and not p["read"]).size()


## Có thư công an tự gửi tới mà chưa xem (phản hồi đơn, hoặc thư xác minh).
func has_new_mail() -> bool:
	return unread_replies() > 0 or (has_heir_mail() and not heir.get("seen", false))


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
		profiles.erase("heir_fake")
		pins.erase("who_heir_fake")
	receive_papers(witness_id)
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


## Trả lời thư công an đúng một chữ A/B/C. Chỉ trả lời được một lần.
func reply_heir(letter: String) -> bool:
	var pick := letter.strip_edges().to_upper()
	if not has_heir_mail() or heir.has("pick") or pick not in ["A", "B", "C"]:
		return false
	heir["pick"] = pick
	return true


## Đã trả lời thư mà chưa gửi thư triệu tập con trai (để bóng đèn nhắc).
func can_summon_heir() -> bool:
	return heir.has("pick") and petition_status("heir_real").is_empty() and petition_status("heir_fake").is_empty()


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


## Đọc ghi chú vật chứng cho người đang hỏi: "new" (lời khai mới), "known", "rejected" (khoá chủ đề đó), "unavailable".
func present(witness_id: String, clue_id: String) -> String:
	if not can_talk(witness_id) or clue_id not in found_clues or is_refused(witness_id, clue_id):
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
		"found_clues": found_clues, "found_refs": found_refs, "pins": pins, "deductions": deductions,
		"solved_cases": solved_cases, "visited_cases": visited_cases, "testimonies": testimonies,
		"profiles": profiles, "stories_seen": stories_seen,
		"summons": summons, "petitions": petitions, "refused": refused, "verdicts": verdicts, "day": day, "heir": heir, "asked": asked, "marks": marks, "roles": roles,
		"board_views": board_views,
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
	_upgrade_petitions()
	# Bản lưu cũ: người đã đến mà chưa có mảnh ghi chú thì bổ sung.
	for id in summons:
		receive_papers(str(id))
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
	board_views = (data.get("board_views", {}) as Dictionary).duplicate(true)
	check_heir_mail()
	if data.has("pins"):
		var saved_pins: Dictionary = data["pins"]
		for id in saved_pins:
			if has_card(str(id)):
				move_pin(str(id), Vector2(float(saved_pins[id][0]), float(saved_pins[id][1])))
	else:
		_pin_linked_cards()


func _fill(target: Array[String], source: Array) -> void:
	for v in source:
		target.append(str(v))


## Bản lưu cũ: đơn nháp chưa gửi thì bỏ (viết lại trong mail), đơn đang chờ được xét theo căn cứ đã chọn.
func _upgrade_petitions() -> void:
	for id in petitions.keys():
		var p: Dictionary = petitions[id]
		if p.has("reason"):
			continue
		if p["status"] == "draft":
			petitions.erase(id)
			continue
		var w := InterrogationDatabase.get_witness(str(id))
		var fine: bool = str(p.get("basis", "")) in [str(w.get("basis", "")), "heir_mail"]
		p["name"] = str(w.get("name", id))
		p["reason"] = "" if fine else "Vật chứng nêu trong thư chưa đủ làm căn cứ."
