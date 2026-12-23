extends SceneTree
## Test case ba người con trai. Chạy: godot --headless --path . --script tests/test_heir_case.gd

var _fails := 0


func _init() -> void:
	# Chọn đúng: con thật đến, có lời khai.
	var s := CaseProgress.new()
	check(not s.reply_heir("B"), "chưa ghép manh mối thì chưa có thư")
	s.add_clue("clue_cigar_butt")
	check(not s.draft_petition("witness_brother", "clue_cigar_butt"), "con trai phải là người đầu tiên")
	s.add_deduction("link_stranger_in_house")
	check(s.has_heir_mail(), "ghép được thì thư đến")
	check(not s.can_summon_heir(), "chưa trả lời thư thì chưa triệu tập")
	check(not s.reply_heir("D") and s.reply_heir(" a "), "chỉ nhận A/B/C")
	check(not s.reply_heir("B"), "không trả lời lại")
	check(not s.draft_heir("Sai Tên"), "sai tên")
	check(s.draft_heir("trần văn khải"), "đúng tên")
	finish(s, "heir_real")
	check(s.is_present("heir_real") and not s.can_resend_heir(), "con thật có mặt")
	check(s.ask("heir_real", "q0") != "" and s.testimonies.size() == 1, "con thật khai")

	# Hội thoại nối tiếp -> đối chất tàn thuốc -> ghi tên hãng -> em trai.
	check(s.ask("heir_real", "q_brand") == "", "chưa hỏi các câu trước")
	for q in ["q_death", "q_uncle", "q_why", "q_talk"]:
		check(s.ask("heir_real", q) != "", q)
	check(s.draft_by_brand("MalPo") and s.petitions["witness_brother"]["basis"] == "brand_wrong", "thiếu điều kiện")
	s.ask("heir_real", "q_brand")
	check(s.present("heir_real", "clue_cigar_butt") == "new", "đối chất tàn thuốc")
	check(s.draft_by_brand("Abcde") and s.petitions["witness_brother"]["basis"] == "brand_wrong", "sai hãng")
	check(s.draft_by_brand(" malpo "), "đúng hãng")
	finish(s, "witness_brother")
	check(s.is_present("witness_brother"), "em trai có mặt")

	# Chọn sai: con giả đến, gửi lại thì lộ đồng phạm.
	s = CaseProgress.new()
	s.add_deduction("link_stranger_in_house")
	s.reply_heir("B")
	s.draft_heir("Trần Văn Khải")
	finish(s, "heir_fake")
	s.ask("heir_fake", "q0")
	check(s.testimonies.is_empty(), "con giả không khai")
	check(not s.resend_heir("B") and s.resend_heir("C"), "chỉ gửi lại cho người còn lại")
	finish(s, "heir_real")
	check(s.is_present("heir_real") and not s.is_present("heir_fake"), "đổi người ở văn phòng")
	check(s.heir.get("escaped", false), "cờ cho màn 2")

	check(s.cycle_mark("khai|w1") == "x" and s.cycle_mark("khai|w1") == "v", "đánh ✗ rồi ✓")
	check(s.cycle_role("khai") == "suspect", "tự phân loại")
	var loaded := CaseProgress.new()
	loaded.load_save(JSON.parse_string(JSON.stringify(s.to_save())))
	check(loaded.heir.get("escaped", false) and loaded.is_present("heir_real"), "lưu/tải")
	check(loaded.mark_of("khai|w1") == "v" and loaded.role_of("khai") == "suspect", "lưu sổ tay")
	print("FAILED: %d" % _fails if _fails > 0 else "OK")
	quit(1 if _fails > 0 else 0)


func finish(s: CaseProgress, id: String) -> void:
	check(s.send_petition(id), "gửi đơn " + id)
	s.tick(60.0)
	check(s.petition_status(id) == "approved", "được duyệt " + id)
	s.read_reply(id)


func check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: ", what)
