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
	await process_frame   # đợi bảng dàn xong mới biết chỗ trống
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

	# Thu phóng và kéo mặt bảng.
	var mid: Vector2 = board._catcher.position + board._catcher.size / 2.0
	var zoom: float = board._zoom
	board.zoom_at(mid, 1.2)
	check(board._zoom > zoom, "phóng to")
	board.zoom_at(mid, 0.001)
	check(is_equal_approx(board._zoom, board._min_zoom()), "thu nhỏ có giới hạn")
	board.zoom_at(mid, 100.0)
	check(is_equal_approx(board._zoom, board.MAX_ZOOM), "phóng to có giới hạn")
	var pan: Vector2 = board._pan
	board.pan_by(Vector2(-40, -30))
	check(board._pan.is_equal_approx(pan + Vector2(-40, -30)), "kéo được mặt bảng")
	board.fit_view()

	# Kéo thả thật khi đã đổi cỡ nhìn: kéo từ ghim đỏ sang thẻ kia mở màn đối chiếu.
	var from: Vector2 = board._pan + board._pin_pos(A) * board._zoom
	var to: Vector2 = board._pan + (board._pin_pos(WRONG) + Vector2(0, 30)) * board._zoom
	board._press_at(from)
	check(board._drag_from == A, "bấm trúng ghim đỏ")
	board._drag_to(to)
	board._release_at(to)
	check(board._conclusion.visible, "thả lên thẻ kia thì mở đối chiếu")

	# Cảm ứng: ngón nhấc lên khi màn đối chiếu đã hiện vẫn phải được xoá, không thì bảng kẹt ở chụm hai ngón.
	board._conclusion._choose(false)
	var touch := InputEventScreenTouch.new()
	touch.index = 7
	touch.position = board._catcher.get_global_rect().get_center()
	touch.pressed = true
	board._input(touch)
	check(board._touches.has(7), "ghi nhận ngón chạm")
	board._try_link(A, WRONG)
	touch.pressed = false
	board._input(touch)
	check(board._touches.is_empty(), "nhấc ngón lúc đang đối chiếu vẫn xoá")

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
