extends SceneTree
## Test đối chiếu trên bảng chứng cứ. Chạy: godot --headless --path . --script tests/test_board_link.gd

const A := "clue_cigar_butt"
const B := "ref_cigarettes"
const WRONG := "ref_coats"
const LINK := "link_stranger_in_house"

var _fails := 0


func _initialize() -> void:
	var state := CaseProgress.new()
	state.add_clue(A)
	state.add_reference(B)
	state.add_reference(WRONG)
	var board := BoardScreen.new()
	root.add_child(board)
	await process_frame
	board.deduction_confirmed.connect(func(id: String) -> void: state.add_deduction(id))
	board.open(state)
	for id in [A, B, WRONG]:
		board._pin(id)
	await process_frame

	# Cặp sai cũng mở màn đối chiếu, chỉ có hai lựa chọn.
	board._try_link(A, WRONG)
	check(board._conclusion.visible, "cặp sai vẫn mở màn đối chiếu")
	var labels := _buttons(board._conclusion)
	check(labels == ["Liên quan", "Không liên quan"], "chỉ có hai nút: %s" % str(labels))
	board._conclusion._choose(true)
	check(state.deductions.is_empty(), "liên quan sai cặp thì không có suy luận")

	board._try_link(A, WRONG)
	check(board._conclusion.visible, "được thử lại")
	board._conclusion._choose(false)

	board._try_link(A, B)
	board._conclusion._choose(false)
	check(state.deductions.is_empty(), "không liên quan thì không ghi")

	board._try_link(B, A)   # kéo ngược chiều vẫn đúng
	board._conclusion._choose(true)
	check(Array(state.deductions) == [LINK], "liên quan đúng cặp thì ghi suy luận")

	board._try_link(A, B)
	check(not board._conclusion.visible, "đã đối chiếu xong thì không mở lại")

	# Nhiều thẻ thì thẻ nhỏ lại, gỡ bớt thì to ra.
	check(board._zoom_for(3) < 1.0 and board._zoom_for(20) < board._zoom_for(10), "thẻ nhỏ dần khi ghim nhiều")
	check(is_equal_approx(board._cards.scale.x, board._zoom_for(3)), "lớp thẻ đã thu nhỏ")

	# Kéo thả thật trên thẻ đã thu nhỏ: kéo từ ghim đỏ sang thẻ kia mở màn đối chiếu.
	board._press_at(board._pin_pos(A))
	check(board._drag_from == A, "bấm trúng ghim đỏ")
	board._drag_to(board._pin_pos(WRONG) + Vector2(0, 30))
	board._release_at(board._pin_pos(WRONG) + Vector2(0, 30))
	check(board._conclusion.visible, "thả lên thẻ kia thì mở đối chiếu")

	print("OK" if _fails == 0 else "%d lỗi" % _fails)
	quit(1 if _fails else 0)


func _buttons(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is Button and not c.is_queued_for_deletion():
			out.append(c.text)
		out.append_array(_buttons(c))
	return out


func check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: ", what)
