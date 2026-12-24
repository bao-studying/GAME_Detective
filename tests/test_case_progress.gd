extends SceneTree
## Test logic tiến trình vụ án (dùng dữ liệu thật trong data/). Chạy:
##   godot --headless --path . --import
##   godot --headless --path . --script tests/test_case_progress.gd

const CASE := "case_demo_house"
const WITNESS := "witness_barman"

var _fails := 0


func _init() -> void:
	test_every_clue_is_at_the_crime_scene()
	test_clues_are_notes_not_items()
	test_notebook_matches_board()
	test_conclude_needs_main_fields()
	test_summons_arrive_next_day()
	test_present_right_and_wrong_item()
	test_accusation_verdicts()
	test_save_round_trip_and_old_save()
	print("FAILED: %d" % _fails if _fails > 0 else "OK")
	quit(1 if _fails > 0 else 0)


func check(cond: bool, what: String) -> void:
	if not cond:
		_fails += 1
		printerr("FAIL: " + what)


func _ready_case() -> CaseProgress:
	var p := CaseProgress.new()
	for id in ["clue_cigar_butt", "clue_torn_cloth", "clue_office_safe", "clue_office_folder", "clue_office_phone", "clue_office_drawer"]:
		p.add_clue(id)
	for id in ["link_stranger_in_house", "link_took_the_witness", "link_call_from_harbour", "link_safe_opened"]:
		p.add_deduction(id)
	return p


func test_every_clue_is_at_the_crime_scene() -> void:
	var areas: Array = CaseDatabase.all_cases()[0]["areas"]
	for id in DeductionDatabase.get_case(CASE)["layout"]:
		check(str(ClueDatabase.get_clue(id).get("area", "")) in areas, "%s phải nằm ở hiện trường" % id)


func test_clues_are_notes_not_items() -> void:
	var p := CaseProgress.new()
	var ids: Array = DeductionDatabase.get_case(CASE)["layout"].keys().filter(func(id: String) -> bool: return id.begins_with("clue_"))
	for id in ids:
		check(p.add_clue(id), "ghi được " + id)
	check(p.bag.count() == 0, "vật chứng không vào túi")
	check(p.pin(ids[0], Vector2(0.5, 0.5)), "dán ghi chú lên bảng")
	check(p.unpin(ids[0]) and p.pin(ids[0], Vector2.ZERO), "gỡ rồi dán lại được")
	check(not p.pin("clue_chua_ghi", Vector2.ZERO), "chưa ghi thì không dán được")


func test_notebook_matches_board() -> void:
	var p := _ready_case()
	p.add_reference("ref_coats")
	_summon(p)
	p.receive_papers(WITNESS)
	p.ask(WITNESS, "q0")
	var notes := p.note_ids(CASE)
	for id in ["clue_cigar_butt", "ref_coats", "who_" + WITNESS]:
		check(id in notes, "sổ phải có " + id)
	for id in p.testimonies:
		check(id in notes, "sổ phải có lời khai " + id)
	for id in notes:
		check(p.pin(id, Vector2.ZERO), "ghi chú trong sổ phải dán được: " + id)
	for id in CaseProgress.case_card_ids(CASE):
		check(id in notes or not p.pin(id, Vector2.ZERO), "không có trong sổ thì không dán được: " + id)


func test_conclude_needs_main_fields() -> void:
	var p := CaseProgress.new()
	p.add_deduction("link_stranger_in_house")
	check(p.filled_fields(CASE).has("who"), "ô Ai được điền")
	check(not p.ready_to_conclude(CASE), "thiếu Vì sao, Bằng cách nào thì chưa kết luận")
	p.add_deduction("link_took_the_witness")
	p.add_deduction("link_safe_opened")
	check(p.ready_to_conclude(CASE), "đủ ô chính thì kết luận được")


func _summon(p: CaseProgress) -> void:
	p.summons["heir_real"] = 1   # con trai phải được triệu tập trước
	p.draft_petition(WITNESS, "clue_office_drawer")
	p.send_petition(WITNESS)
	p.tick(60.0)
	p.read_reply(WITNESS)


func test_summons_arrive_next_day() -> void:
	var p := _ready_case()
	_summon(p)
	check(p.day == 2 and p.is_present(WITNESS), "đơn được duyệt thì hôm sau có mặt")


func test_present_right_and_wrong_item() -> void:
	var p := _ready_case()
	check(p.present(WITNESS, "clue_office_drawer") == "unavailable", "chưa đến thì không hỏi được")
	_summon(p)
	p.found_clues.erase("clue_office_drawer")
	check(p.present(WITNESS, "clue_office_drawer") == "unavailable", "chưa ghi vào sổ thì không đọc ra được")
	p.add_clue("clue_office_drawer")
	check(p.present(WITNESS, "clue_office_drawer") == "new", "đưa đúng thì có lời khai mới")
	check(p.present(WITNESS, "clue_office_drawer") == "known", "đưa lại không thêm trùng")
	check(p.present(WITNESS, "clue_office_safe") == "rejected", "đưa sai thì khoá chủ đề đó")
	check(p.present(WITNESS, "clue_office_safe") == "unavailable", "chủ đề đã khoá")
	check(p.ask(WITNESS, "q0") != "", "vẫn hỏi chuyện khác được")


func test_accusation_verdicts() -> void:
	var good := ["clue_office_phone", "clue_office_drawer"]
	var bad := ["clue_office_safe", "clue_cigar_butt"]
	check(CaseProgress.new().accuse(CASE, "suspect_barman", good) == "", "chưa đủ hồ sơ thì không buộc tội được")
	var p := _ready_case()
	check(p.accuse(CASE, "suspect_barman", ["clue_office_phone"]) == "", "cần ít nhất 2 chứng cứ")
	check(p.accuse(CASE, "suspect_barman", ["clue_office_phone", "clue_office_phone"]) == "", "không tính trùng")
	check(p.accuse(CASE, "suspect_barman", good) == "full", "đúng người, đủ chứng cứ")
	check(CASE in p.solved_cases, "buộc tội xong thì qua màn")
	check(p.accuse(CASE, "suspect_barman", good) == "", "không buộc tội lần hai")
	check(_ready_case().accuse(CASE, "suspect_barman", bad) == "partial", "đúng người, thiếu chứng cứ")
	check(_ready_case().accuse(CASE, "suspect_brother", good) == "wrong", "sai người")


func test_save_round_trip_and_old_save() -> void:
	var p := _ready_case()
	p.visit(CASE)
	_summon(p)
	p.ask(WITNESS, "q0")
	p.pin("clue_cigar_butt", Vector2(0.2, 0.3))
	# Đi qua JSON như file lưu thật (số thành float).
	var data: Dictionary = JSON.parse_string(JSON.stringify(p.to_save()))
	var q := CaseProgress.new()
	q.load_save(data)
	check(q.day == 2 and q.has_visited(CASE), "giữ ngày và cờ đã đến")
	check(WITNESS in q.present_witnesses(CASE), "giữ giấy triệu tập")
	check(q.testimonies == p.testimonies, "giữ lời khai")
	check(q.found_clues == p.found_clues and q.pins.has("clue_cigar_butt"), "giữ ghi chú và thẻ trên bảng")
	var old := CaseProgress.new()
	old.load_save({"found_clues": ["clue_cigar_butt"], "deductions": [], "solved_cases": []})
	check(old.day == 1 and "clue_cigar_butt" in old.found_clues and old.bag.count() == 0, "file lưu cũ vẫn đọc được")
