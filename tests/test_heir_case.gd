extends SceneTree
## Test case ba người con trai. Chạy: godot --headless --path . --script tests/test_heir_case.gd

var _fails := 0


func _init() -> void:
	# Chọn đúng: con thật đến, có lời khai.
	var s := CaseProgress.new()
	check(not s.reply_heir("B"), "chưa ghép manh mối thì chưa có thư")
	s.add_clue("clue_cigar_butt")
	check(s.send_mail("Trần Văn Khải", "") == "", "chưa có hồ sơ vẫn gửi được")
	s.tick(60.0)
	check(s.petition_status("unknown_0") == "rejected", "công an chưa có hồ sơ")
	s.add_deduction("link_stranger_in_house")
	check(s.has_heir_mail(), "ghép được thì thư đến")
	check(not s.can_summon_heir(), "chưa trả lời thư thì bóng đèn chưa nhắc")
	check(not s.reply_heir("D") and s.reply_heir(" a "), "chỉ nhận A/B/C")
	check(not s.reply_heir("B"), "không trả lời lại")
	check(s.send_mail("  ", "x") != "", "phải có tên")
	check(s.send_mail("tran van khai", "") == "", "gõ không dấu vẫn nhận")
	finish(s, "heir_real")
	check(s.is_present("heir_real"), "con thật có mặt")
	check(s.ask("heir_real", "q0") != "" and s.testimonies.size() == 1, "con thật khai")

	# Hội thoại nối tiếp -> đối chất tàn thuốc -> ghi tên hãng -> em trai.
	check(s.ask("heir_real", "q_brand") == "", "chưa hỏi các câu trước")
	for q in ["q_death", "q_uncle", "q_why", "q_talk"]:
		check(s.ask("heir_real", q) != "", q)
	check(s.send_mail("Em trai gia chủ", "sổ cũ") == "", "gửi được dù sai căn cứ")
	s.tick(60.0)
	check(s.petition_status("witness_brother") == "rejected", "sai căn cứ thì từ chối")
	check(s.send_mail("em trai", "thuốc MalPo") == "" and s.petitions["witness_brother"]["brand"] == "MalPo", "đúng hãng")
	check(s.send_mail("em trai", "MalPo") != "", "đang chờ thì không gửi trùng")
	finish(s, "witness_brother")
	check(s.is_present("witness_brother"), "em trai có mặt")

	# Chọn sai: con giả đến, gửi lại thì lộ đồng phạm.
	s = CaseProgress.new()
	s.add_deduction("link_stranger_in_house")
	s.reply_heir("B")
	s.send_mail("Trần Văn Khải", "")
	finish(s, "heir_fake")
	s.ask("heir_fake", "q0")
	check(s.testimonies.is_empty(), "con giả không khai")
	check(s.send_mail("Trần Văn Khải", "") == "", "viết lại để mời người còn lại")
	finish(s, "heir_real")
	check(s.is_present("heir_real") and not s.is_present("heir_fake"), "đổi người ở văn phòng")
	check(s.heir.get("escaped", false), "cờ cho màn 2")

	var free := CaseProgress.new()
	free.send_mail("Em trai gia chủ", "đầu lọc thuốc")
	finish(free, "witness_brother")
	check(free.is_present("witness_brother"), "không cần phá tới bước nào trước")
	var old := CaseProgress.new()
	old.load_save({"petitions": {"witness_brother": {"basis": "clue_cigar_butt", "status": "waiting", "left": 1.0, "read": false}}})
	old.tick(5.0)
	check(old.petition_status("witness_brother") == "approved", "bản lưu cũ")

	check(s.cycle_mark("khai|w1") == "x" and s.cycle_mark("khai|w1") == "v", "đánh ✗ rồi ✓")
	check(s.cycle_role("khai") == "suspect", "tự phân loại")
	var loaded := CaseProgress.new()
	loaded.load_save(JSON.parse_string(JSON.stringify(s.to_save())))
	check(loaded.heir.get("escaped", false) and loaded.is_present("heir_real"), "lưu/tải")
	check(loaded.mark_of("khai|w1") == "v" and loaded.role_of("khai") == "suspect", "lưu sổ tay")
	print("FAILED: %d" % _fails if _fails > 0 else "OK")
	quit(1 if _fails > 0 else 0)


func finish(s: CaseProgress, id: String) -> void:
	check(s.petition_status(id) == "waiting", "đang chờ " + id)
	s.tick(60.0)
	check(s.petition_status(id) == "approved", "được duyệt " + id)
	s.read_reply(id)


func check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: ", what)
