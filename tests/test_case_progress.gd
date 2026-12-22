extends SceneTree
## Test logic tiến trình vụ án (dùng dữ liệu thật trong data/). Chạy:
##   godot --headless --path . --import
##   godot --headless --path . --script tests/test_case_progress.gd

const CASE := "case_demo_house"
const WITNESS := "witness_test_a"

var _fails := 0


func _init() -> void:
	test_every_clue_is_at_the_crime_scene()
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
	for id in ["link_stranger_in_house", "link_took_the_witness", "link_call_from_harbour"]:
		p.add_deduction(id)
	return p


func test_every_clue_is_at_the_crime_scene() -> void:
	var areas: Array = CaseDatabase.all_cases()[0]["areas"]
	for id in DeductionDatabase.get_case(CASE)["layout"]:
		check(str(ClueDatabase.get_clue(id).get("area", "")) in areas, "%s phải nằm ở hiện trường" % id)


func test_conclude_needs_main_fields() -> void:
	var p := CaseProgress.new()
	p.add_deduction("link_stranger_in_house")
	check(p.filled_fields(CASE).has("who"), "ô Ai được điền")
	check(not p.ready_to_conclude(CASE), "thiếu Vì sao, Bằng cách nào thì chưa kết luận")
	p.add_deduction("link_took_the_witness")
	check(p.ready_to_conclude(CASE), "đủ ô chính thì kết luận được")


func test_summons_arrive_next_day() -> void:
	var p := CaseProgress.new()
	check(p.issue_summons().is_empty(), "chưa suy luận thì chưa triệu tập")
	p.add_deduction("link_call_from_harbour")
	check(p.issue_summons() == [WITNESS], "suy luận đúng gửi giấy triệu tập")
	check(p.issue_summons().is_empty(), "không gửi hai lần")
	check(p.present_witnesses(CASE).is_empty(), "hôm nay chưa đến")
	check(p.can_end_day(), "có giấy đang chờ thì được kết thúc ngày")
	p.end_day()
	check(p.present_witnesses(CASE) == [WITNESS], "hôm sau có mặt")
	check(not p.can_end_day(), "không còn gì phải chờ")


func test_present_right_and_wrong_item() -> void:
	var p := _ready_case()
	p.issue_summons()
	check(p.present(WITNESS, "clue_office_drawer") == "unavailable", "chưa đến thì không hỏi được")
	p.end_day()
	p.bag.remove("clue_office_drawer")
	check(p.present(WITNESS, "clue_office_drawer") == "unavailable", "không có trong túi thì không xuất trình được")
	p.bag.add(CaseProgress.clue_item("clue_office_drawer"))
	check(p.present(WITNESS, "clue_office_drawer") == "new", "đưa đúng thì có lời khai mới")
	check(p.present(WITNESS, "clue_office_drawer") == "known", "đưa lại không thêm trùng")
	check(p.present(WITNESS, "clue_office_safe") == "rejected", "đưa sai thì đóng lại")
	check(p.ask(WITNESS, "q_where") == "", "đã đóng thì không hỏi tiếp được")
	p.end_day()
	check(p.ask(WITNESS, "q_where") != "", "hôm sau hỏi lại được")


func test_accusation_verdicts() -> void:
	var good := ["clue_office_phone", "clue_office_drawer"]
	var bad := ["clue_office_safe", "clue_cigar_butt"]
	check(CaseProgress.new().accuse(CASE, "suspect_harbour", good) == "", "chưa đủ hồ sơ thì không buộc tội được")
	var p := _ready_case()
	check(p.accuse(CASE, "suspect_harbour", ["clue_office_phone"]) == "", "cần ít nhất 2 chứng cứ")
	check(p.accuse(CASE, "suspect_harbour", ["clue_office_phone", "clue_office_phone"]) == "", "không tính trùng")
	check(p.accuse(CASE, "suspect_harbour", good) == "full", "đúng người, đủ chứng cứ")
	check(CASE in p.solved_cases, "buộc tội xong thì qua màn")
	check(p.accuse(CASE, "suspect_harbour", good) == "", "không buộc tội lần hai")
	check(_ready_case().accuse(CASE, "suspect_harbour", bad) == "partial", "đúng người, thiếu chứng cứ")
	check(_ready_case().accuse(CASE, "suspect_thief", good) == "wrong", "sai người")


func test_save_round_trip_and_old_save() -> void:
	var p := _ready_case()
	p.visit(CASE)
	p.issue_summons()
	p.end_day()
	p.ask(WITNESS, "q_where")
	p.bag.remove("clue_cigar_butt")
	# Đi qua JSON như file lưu thật (số thành float).
	var data: Dictionary = JSON.parse_string(JSON.stringify(p.to_save()))
	var q := CaseProgress.new()
	q.load_save(data)
	check(q.day == 2 and q.has_visited(CASE), "giữ ngày và cờ đã đến")
	check(q.present_witnesses(CASE) == [WITNESS], "giữ giấy triệu tập")
	check(q.testimonies == p.testimonies, "giữ lời khai")
	check(q.found_clues == p.found_clues and q.bag.clue_ids() == p.bag.clue_ids(), "giữ vật chứng và túi")
	var old := CaseProgress.new()
	old.load_save({"found_clues": ["clue_cigar_butt"], "deductions": [], "solved_cases": []})
	check(old.day == 1 and old.bag.has_item("clue_cigar_butt"), "file lưu cũ vẫn đọc được")
