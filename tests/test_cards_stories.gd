extends SceneTree
## godot --headless --path . --script tests/test_cards_stories.gd

var fails := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		fails += 1
		printerr("FAIL: ", label)


func _initialize() -> void:
	var p := CaseProgress.new()
	var w := "witness_brother"
	var t := "testimony_brother_q0"

	# Việc 4: thẻ hồ sơ chỉ có khi người đó đến trình giấy tờ.
	check(not p.receive_papers(w), "chưa đến thì không có thẻ")
	p.summons[w] = 1
	check(p.receive_papers(w), "đến thì nhận thẻ")
	check(not p.receive_papers(w), "không nhận hai lần")
	check(p.has_card("who_" + w), "có thẻ hồ sơ")
	check(p.pin("who_" + w, Vector2.ZERO), "ghim thẻ hồ sơ")
	check(p.unpin("who_" + w) and p.bag.count() == 0, "gỡ thẻ hồ sơ không vào túi")

	# Việc 6: thẻ lời khai ghim được và đối chiếu với vật chứng.
	check(not p.pin(t, Vector2.ZERO), "chưa có lời khai thì không ghim được")
	p.ask(w, "q0")
	p.add_clue("clue_cigar_butt")
	check(p.pin(t, Vector2.ZERO), "ghim lời khai")
	check(p.pin("clue_cigar_butt", Vector2.ONE), "ghim vật chứng")
	var found := false
	for link in DeductionDatabase.get_case("case_demo_house").get("links", []):
		if link.get("a") == t and link.get("b") == "clue_cigar_butt":
			found = link.get("options", []).filter(func(o: Dictionary) -> bool: return o.get("correct", false)).size() == 1
	check(found, "có cặp mâu thuẫn với đúng một đáp án")
	check(str(CaseProgress.card_info(t).get("description", "")) != "", "thẻ lời khai có nội dung")
	check(str(CaseProgress.card_info("who_" + w).get("name", "")) != "", "thẻ hồ sơ có tên")

	# Việc 7: cảnh mở đầu chỉ mở khi đến hiện trường, không mở khi nhặt đồ.
	var q := CaseProgress.new()
	q.add_clue("clue_cigar_butt")
	check(q.unseen_stories().is_empty(), "nhặt đồ không mở truyện")
	q.visit("case_demo_house")
	check(Array(q.unseen_stories()) == ["intro_case_demo_house"], "đến hiện trường thì có cảnh mở đầu")
	q.see_story("intro_case_demo_house")
	q.visit("case_demo_house")
	check(q.unseen_stories().is_empty() and q.unlocked_stories().size() == 1, "chỉ hiện một lần, vẫn xem lại được")

	# Lưu và tải.
	p.see_story("intro_case_demo_house")
	var r := CaseProgress.new()
	r.load_save(JSON.parse_string(JSON.stringify(p.to_save())))
	check(r.profiles == p.profiles and r.pins.has(t) and r.stories_seen == p.stories_seen, "lưu/tải giữ thẻ và trang")

	# Giấy triệu tập vẫn chạy như cũ.
	var s := CaseProgress.new()
	s.summons["heir_real"] = 1   # con trai phải được triệu tập trước
	s.add_clue("clue_cigar_butt")
	check(s.draft_petition(w, "clue_cigar_butt") and s.send_petition(w), "gửi đơn")
	s.tick(10.0)
	check(s.read_reply(w) and s.is_present(w), "duyệt thì sang ngày và có mặt")

	print("OK" if fails == 0 else "%d lỗi" % fails)
	quit(1 if fails else 0)
