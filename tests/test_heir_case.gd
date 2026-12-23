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
	check(not s.reply_heir("D") and s.reply_heir(" b "), "chỉ nhận A/B/C")
	check(not s.reply_heir("A"), "không trả lời lại")
	check(not s.draft_heir("Sai Tên"), "sai tên")
	check(s.draft_heir("trần minh khang"), "đúng tên")
	finish(s, "heir_real")
	check(s.is_present("heir_real") and not s.can_resend_heir(), "con thật có mặt")
	check(s.ask("heir_real", "q0") != "" and s.testimonies.size() == 1, "con thật khai")

	# Chọn sai: con giả đến, gửi lại thì lộ đồng phạm.
	s = CaseProgress.new()
	s.add_deduction("link_stranger_in_house")
	s.reply_heir("A")
	s.draft_heir("Trần Minh Khang")
	finish(s, "heir_fake")
	s.ask("heir_fake", "q0")
	check(s.testimonies.is_empty(), "con giả không khai")
	check(not s.resend_heir("A") and s.resend_heir("C"), "chỉ gửi lại cho người còn lại")
	finish(s, "heir_real")
	check(s.is_present("heir_real") and not s.is_present("heir_fake"), "đổi người ở văn phòng")
	check(s.heir.get("escaped", false), "cờ cho màn 2")

	var loaded := CaseProgress.new()
	loaded.load_save(JSON.parse_string(JSON.stringify(s.to_save())))
	check(loaded.heir.get("escaped", false) and loaded.is_present("heir_real"), "lưu/tải")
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
