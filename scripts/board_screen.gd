class_name BoardScreen
extends CanvasLayer
## Bảng chứng cứ ở văn phòng (nhấn D để xem): mở rộng ra toàn màn hình, hiện tiến trình của màn đang chơi.
## - Mỗi vật chứng là một thẻ ghim trên bảng; chưa tìm thấy thì thẻ để trống ("?").
## - Kéo từ thẻ này sang thẻ kia để nối chỉ đỏ: nối đúng cặp ăn khớp thì suy ra một điều, ghi vào góc "Sự thật vụ án".
## - Đủ số suy luận thì mở nút "Kết luận vụ án": trả lời một câu hỏi để qua màn.
## Dữ liệu (bố cục thẻ, các cặp hợp lệ, câu hỏi) nằm trong data/deductions.json.

signal closed
signal deduction_confirmed(link_id: String)
signal case_solved(case_id: String)

const FONT := preload("res://art/fonts/XanhMono-Regular.ttf")
const CARD_SIZE := Vector2(206, 168)
const PAD_W := 320.0
const C_WOOD := Color(0.20, 0.12, 0.07)
const C_CORK := Color(0.50, 0.34, 0.20)
const C_PAPER := Color(0.93, 0.88, 0.73)
const C_INK := Color(0.16, 0.12, 0.09)
const C_STAMP := Color(0.62, 0.12, 0.10)
const C_STRING := Color(0.80, 0.09, 0.09)
const C_AMBER := Color(1.0, 0.78, 0.28)
const C_TEXT := Color(0.92, 0.9, 0.84)
const C_DIM := Color(0.62, 0.58, 0.5)

var case_id := "case_demo_house"

var _data: Dictionary = {}
var _found: Array = []
var _confirmed: Array = []
var _solved := false

var _theme: Theme
var _frame: Control
var _board: Control
var _strings: _StringLayer
var _catcher: _StringLayer
var _holders := {}          # clue_id -> Control (thẻ + ghim)
var _pad: PanelContainer
var _truth_box: VBoxContainer
var _truth_empty: Label
var _final_btn: Button
var _progress: Label
var _toast: Label
var _toast_tween: Tween
var _quiz: Control
var _drag_from := ""
var _drag_pos := Vector2.ZERO
var _flash_a := Vector2.ZERO
var _flash_b := Vector2.ZERO
var _flash_alpha := 0.0
var _open_tween: Tween


func _ready() -> void:
	layer = 31
	visible = false
	_build_ui()


## Mở bảng. `found`: id vật chứng đã thu thập; `confirmed`: id các suy luận đã nối đúng; `solved`: đã kết luận vụ án.
func open(found: Array, confirmed: Array, solved: bool, for_case := "case_demo_house") -> void:
	case_id = for_case
	_data = DeductionDatabase.get_case(case_id)
	_found = found
	_confirmed = confirmed.duplicate()
	_solved = solved
	_rebuild_cards()
	_refresh_truth()
	_update_progress()
	visible = true
	_layout.call_deferred()
	_play_open()


func close(notify := true) -> void:
	if not visible:
		return
	if _quiz != null:
		_quiz.queue_free()
		_quiz = null
	visible = false
	_drag_from = ""
	if notify:
		closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _quiz != null:
			_quiz.queue_free()
			_quiz = null
		else:
			close()


# --- Dựng giao diện ----------------------------------------------------------------------

func _build_ui() -> void:
	_theme = Theme.new()
	_theme.default_font = FONT
	_theme.default_font_size = 22

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = _theme
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	# Khung gỗ: phần được phóng to từ nhỏ ra toàn màn hình khi mở.
	_frame = PanelContainer.new()
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.offset_left = 6
	_frame.offset_right = -6
	_frame.offset_top = 6
	_frame.offset_bottom = -6
	_frame.add_theme_stylebox_override("panel", _flat(C_WOOD, 18, Color(0.36, 0.22, 0.11), 6))
	root.add_child(_frame)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	_frame.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	col.add_child(head)
	var title := Label.new()
	title.text = "BẢNG CHỨNG CỨ"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", C_AMBER)
	head.add_child(title)
	_progress = Label.new()
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_progress.add_theme_color_override("font_color", C_TEXT)
	head.add_child(_progress)
	var close_btn := _button("Đóng", false)
	close_btn.custom_minimum_size = Vector2(120, 46)
	close_btn.pressed.connect(close)
	head.add_child(close_btn)

	# Tấm bảng bần.
	_board = Control.new()
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board.clip_contents = true
	_board.resized.connect(_layout)
	col.add_child(_board)
	var cork := Panel.new()
	cork.set_anchors_preset(Control.PRESET_FULL_RECT)
	cork.add_theme_stylebox_override("panel", _flat(C_CORK, 8, Color(0.28, 0.18, 0.1), 4))
	cork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(cork)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.09
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	var grain := TextureRect.new()
	grain.texture = tex
	grain.set_anchors_preset(Control.PRESET_FULL_RECT)
	grain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grain.stretch_mode = TextureRect.STRETCH_SCALE
	grain.modulate = Color(0.25, 0.14, 0.07, 0.55)
	grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(grain)

	var hint := Label.new()
	hint.text = "Giữ chuột kéo từ thẻ này sang thẻ kia để nối chỉ đỏ."
	hint.add_theme_color_override("font_color", Color(0.12, 0.08, 0.05, 0.85))
	hint.add_theme_font_size_override("font_size", 18)
	hint.position = Vector2(18, 0)
	hint.name = "Hint"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(hint)

	_build_pad()

	_strings = _StringLayer.new()
	_strings.set_anchors_preset(Control.PRESET_FULL_RECT)
	_strings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strings.draw_cb = _draw_strings
	_board.add_child(_strings)
	# Chỉ đỏ luồn dưới thẻ (chỉ lộ ra ở khoảng trống giữa các thẻ), ghim nằm trên cùng.
	# Lớp bắt thao tác kéo thả nằm trên cùng, chừa phần tờ "Sự thật vụ án" để còn cuộn được.
	_catcher = _StringLayer.new()
	_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_catcher.input_cb = _string_input
	_board.add_child(_catcher)

	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_FULL_RECT)
	_toast.offset_left = 20
	_toast.offset_right = -(PAD_W + 40)
	_toast.offset_bottom = -22
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_theme_font_size_override("font_size", 22)
	_toast.add_theme_color_override("font_color", Color(1.0, 0.96, 0.8))
	_toast.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.02))
	_toast.add_theme_constant_override("outline_size", 10)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	_board.add_child(_toast)


## Góc phải: tờ giấy "Sự thật vụ án" ghim trên bảng.
func _build_pad() -> void:
	_pad = PanelContainer.new()
	_pad.add_theme_stylebox_override("panel", _flat(C_PAPER, 6, Color(0.55, 0.45, 0.28), 3))
	_pad.mouse_filter = Control.MOUSE_FILTER_PASS
	_board.add_child(_pad)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 14)
	_pad.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	var t := Label.new()
	t.name = "TruthTitle"
	t.text = "SỰ THẬT VỤ ÁN"
	t.add_theme_font_size_override("font_size", 26)
	t.add_theme_color_override("font_color", C_STAMP)
	v.add_child(t)
	v.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_truth_box = VBoxContainer.new()
	_truth_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_truth_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_truth_box)
	_truth_empty = Label.new()
	_truth_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_truth_empty.add_theme_font_size_override("font_size", 18)
	_truth_empty.add_theme_color_override("font_color", C_INK.lightened(0.35))
	_truth_box.add_child(_truth_empty)
	_final_btn = _button("Kết luận vụ án", true)
	_final_btn.custom_minimum_size = Vector2(0, 54)
	_final_btn.pressed.connect(_open_quiz)
	v.add_child(_final_btn)


func _layout() -> void:
	if _board == null or not visible:
		return
	var bs := _board.size
	_pad.position = Vector2(bs.x - PAD_W - 14, 14)
	_pad.size = Vector2(PAD_W, bs.y - 28)
	_catcher.position = Vector2.ZERO
	_catcher.size = Vector2(bs.x - PAD_W - 28, bs.y)
	var hint := _board.get_node("Hint") as Label
	hint.position.y = bs.y - 34
	var area_w := bs.x - PAD_W - 40
	var layout: Dictionary = _data.get("layout", {})
	var i := 0
	for id in _holders:
		var h: Control = _holders[id]
		var n: Array = layout.get(id, [0.1 + 0.2 * (i % 4), 0.25 + 0.4 * (i / 4)])
		var center := Vector2(20 + area_w * float(n[0]), 30 + (bs.y - 100) * float(n[1])) + Vector2(0, CARD_SIZE.y * 0.25)
		h.position = center - CARD_SIZE / 2.0
		i += 1
	_strings.queue_redraw()


func _play_open() -> void:
	var vs := get_viewport().get_visible_rect().size
	_frame.pivot_offset = (vs - Vector2(12, 12)) / 2.0
	_frame.scale = Vector2(0.28, 0.28)
	_frame.modulate.a = 0.0
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	_open_tween = create_tween().set_parallel(true)
	_open_tween.tween_property(_frame, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(_frame, "modulate:a", 1.0, 0.2)


# --- Thẻ vật chứng -----------------------------------------------------------------------

func _rebuild_cards() -> void:
	for id in _holders:
		(_holders[id] as Node).queue_free()
	_holders.clear()
	var ids: Array = (_data.get("layout", {}) as Dictionary).keys()
	for id in ids:
		var h := _make_card(str(id))
		_board.add_child(h)
		_board.move_child(h, _strings.get_index() + 1)   # thẻ nằm trên lớp chỉ đỏ
		_holders[str(id)] = h
	_strings.queue_redraw()


func _make_card(id: String) -> Control:
	var found := id in _found
	var clue := ClueDatabase.get_clue(id)
	var holder := Control.new()
	holder.custom_minimum_size = CARD_SIZE
	holder.size = CARD_SIZE
	holder.pivot_offset = CARD_SIZE / 2.0
	holder.rotation = deg_to_rad(float((id.hash() % 7) - 3) * 0.7)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := C_PAPER if found else Color(0.17, 0.14, 0.12)
	var border := Color(0.55, 0.45, 0.28) if found else Color(0.34, 0.28, 0.22)
	card.add_theme_stylebox_override("panel", _flat(bg, 4, border, 2))
	holder.add_child(card)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 12)
	m.add_theme_constant_override("margin_top", 22)
	m.add_theme_constant_override("margin_bottom", 8)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	if found:
		v.add_child(_card_label("VẬT CHỨNG %d" % int(clue.get("no", 0)), 15, C_STAMP))
		v.add_child(_card_label(str(clue.get("name", id)), 22, C_INK))
		v.add_child(_card_label(str(clue.get("area", "")), 15, C_INK.lightened(0.4)))
		var d := _card_label(str(clue.get("description", "")), 15, C_INK.lightened(0.15))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.max_lines_visible = 4
		d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(d)
	else:
		var q := _card_label("?", 64, C_DIM)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(q)
		var c := _card_label("Chưa tìm thấy", 17, C_DIM)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(c)
		var a := _card_label(str(clue.get("area", "")), 14, C_DIM.darkened(0.2))
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(a)
	# Ghim đỏ ở giữa mép trên.
	var pin := Panel.new()
	pin.size = Vector2(22, 22)
	pin.position = Vector2(CARD_SIZE.x / 2.0 - 11, -4)
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pin.add_theme_stylebox_override("panel", _flat(Color(0.85, 0.14, 0.12) if found else Color(0.4, 0.4, 0.4), 11, Color(0.3, 0.04, 0.04), 2))
	holder.add_child(pin)
	return holder


func _card_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _pin_pos(id: String) -> Vector2:
	var h: Control = _holders[id]
	var g := h.get_global_transform() * Vector2(CARD_SIZE.x / 2.0, 7.0)
	return _strings.get_global_transform().affine_inverse() * g


# --- Chỉ đỏ: vẽ và kéo thả -----------------------------------------------------------------

func _link_by_pair(a: String, b: String) -> Dictionary:
	for link in _data.get("links", []):
		var la := str(link.get("a", ""))
		var lb := str(link.get("b", ""))
		if (la == a and lb == b) or (la == b and lb == a):
			return link
	return {}


func _draw_strings(layer: Control) -> void:
	for link in _data.get("links", []):
		if str(link["id"]) not in _confirmed:
			continue
		var a := str(link["a"])
		var b := str(link["b"])
		if _holders.has(a) and _holders.has(b):
			_draw_thread(layer, _pin_pos(a), _pin_pos(b), 1.0)
	if _flash_alpha > 0.01:
		_draw_thread(layer, _flash_a, _flash_b, _flash_alpha, true)
	if _drag_from != "" and _holders.has(_drag_from):
		_draw_thread(layer, _pin_pos(_drag_from), _drag_pos, 0.85)


func _draw_thread(layer: Control, from: Vector2, to: Vector2, alpha: float, wrong := false) -> void:
	var mid := (from + to) / 2.0 + Vector2(0, 26.0 + from.distance_to(to) * 0.06)
	var pts := PackedVector2Array()
	for i in 21:
		var t := float(i) / 20.0
		pts.append(from.lerp(mid, t).lerp(mid.lerp(to, t), t))
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(2, 4))
	layer.draw_polyline(shadow, Color(0, 0, 0, 0.35 * alpha), 5.0, true)
	var col := Color(0.55, 0.55, 0.55) if wrong else C_STRING
	layer.draw_polyline(pts, Color(col, alpha), 4.0, true)


func _string_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position
		if event.pressed:
			var id := _card_at(pos)
			if id != "" and id in _found:
				_drag_from = id
				_drag_pos = pos
				_strings.queue_redraw()
		elif _drag_from != "":
			var target := _card_at(pos)
			var from := _drag_from
			_drag_from = ""
			if target != "" and target != from and target in _found:
				_try_link(from, target)
			_strings.queue_redraw()
	elif event is InputEventMouseMotion and _drag_from != "":
		_drag_pos = event.position
		_strings.queue_redraw()


func _card_at(local_pos: Vector2) -> String:
	var g := _strings.get_global_transform() * local_pos
	for id in _holders:
		var h: Control = _holders[id]
		var p := h.get_global_transform().affine_inverse() * g
		if Rect2(Vector2.ZERO, CARD_SIZE).has_point(p):
			return str(id)
	return ""


func _try_link(a: String, b: String) -> void:
	var link := _link_by_pair(a, b)
	if link.is_empty():
		_flash_a = _pin_pos(a)
		_flash_b = _pin_pos(b)
		_flash_alpha = 0.9
		var tw := create_tween()
		tw.tween_method(func(v: float) -> void:
			_flash_alpha = v
			_strings.queue_redraw(), 0.9, 0.0, 0.7)
		_say("Hai vật này chưa cho thấy điều gì mới. Thử cặp khác.")
		return
	var id := str(link["id"])
	if id in _confirmed:
		_say("Hai vật này đã được nối rồi.")
		return
	_confirmed.append(id)
	deduction_confirmed.emit(id)
	_refresh_truth()
	_update_progress()
	_strings.queue_redraw()
	_say("Suy ra: %s" % str(link.get("title", "")))


# --- Góc "Sự thật vụ án", tiến trình, kết luận --------------------------------------------------

func _refresh_truth() -> void:
	for c in _truth_box.get_children():
		if c != _truth_empty:
			c.queue_free()
	_truth_empty.text = str(_data.get("truth_empty", ""))
	_truth_empty.visible = _confirmed.is_empty()
	for link in _data.get("links", []):
		if str(link["id"]) not in _confirmed:
			continue
		var l := Label.new()
		l.text = "• " + str(link.get("conclusion", ""))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_color", C_INK)
		_truth_box.add_child(l)
	if _solved:
		var s := Label.new()
		s.text = str((_data.get("final", {}) as Dictionary).get("success_text", ""))
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s.add_theme_font_size_override("font_size", 19)
		s.add_theme_color_override("font_color", C_STAMP)
		_truth_box.add_child(s)
	_final_btn.visible = not _data.is_empty()
	# Mở khi hồ sơ trên máy tính đã điền đủ các ô chính (Ai, Vì sao, Bằng cách nào).
	_final_btn.disabled = _solved or not CaseDatabase.ready_to_conclude(case_id, _confirmed)
	_final_btn.text = "Đã kết luận" if _solved else str((_data.get("final", {}) as Dictionary).get("button", "Kết luận vụ án"))


func _update_progress() -> void:
	var total := (_data.get("layout", {}) as Dictionary).size()
	var got := 0
	for id in (_data.get("layout", {}) as Dictionary):
		if id in _found:
			got += 1
	var main := CaseDatabase.main_progress(case_id, _confirmed)
	_progress.text = "Vật chứng %d/%d  ·  Hồ sơ %d/%d ô chính" % [got, total, main.x, main.y]


func _say(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


func _open_quiz() -> void:
	if _quiz != null or _solved:
		return
	var final: Dictionary = _data.get("final", {})
	_quiz = Control.new()
	_quiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_quiz.mouse_filter = Control.MOUSE_FILTER_STOP
	_frame.get_parent().add_child(_quiz)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.6)
	_quiz.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(760, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.add_theme_stylebox_override("panel", _flat(C_PAPER, 8, Color(0.55, 0.45, 0.28), 4))
	_quiz.add_child(panel)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	var q := Label.new()
	q.text = str(final.get("question", ""))
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q.add_theme_font_size_override("font_size", 28)
	q.add_theme_color_override("font_color", C_STAMP)
	v.add_child(q)
	var feedback := Label.new()
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.add_theme_font_size_override("font_size", 19)
	feedback.add_theme_color_override("font_color", C_STAMP)
	for opt in final.get("options", []):
		var b := _button(str(opt.get("text", "")), false)
		b.custom_minimum_size = Vector2(0, 58)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(_on_answer.bind(bool(opt.get("correct", false)), feedback))
		v.add_child(b)
	v.add_child(feedback)
	var back := _button("Quay lại bảng", false)
	back.custom_minimum_size = Vector2(0, 46)
	back.pressed.connect(func() -> void:
		_quiz.queue_free()
		_quiz = null)
	v.add_child(back)


func _on_answer(correct: bool, feedback: Label) -> void:
	var final: Dictionary = _data.get("final", {})
	if not correct:
		feedback.text = str(final.get("wrong_text", ""))
		return
	_solved = true
	if _quiz != null:
		_quiz.queue_free()
		_quiz = null
	_refresh_truth()
	_say(str(final.get("success_text", "")))
	case_solved.emit(case_id)


# --- Tiện ích kiểu dáng -------------------------------------------------------------------------

func _button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	var base := C_AMBER if primary else Color(0.86, 0.80, 0.64)
	var fg := Color(0.1, 0.07, 0.02)
	if not primary and not text.begins_with("Đóng"):
		base = Color(0.86, 0.80, 0.64)
	if text.begins_with("Đóng"):
		base = Color(0.2, 0.15, 0.11)
		fg = C_TEXT
	b.add_theme_stylebox_override("normal", _flat(base, 10, C_AMBER if text.begins_with("Đóng") or primary else Color(0.55, 0.45, 0.28), 2))
	b.add_theme_stylebox_override("hover", _flat(base.lightened(0.15), 10, C_AMBER, 2))
	b.add_theme_stylebox_override("pressed", _flat(base.darkened(0.15), 10, C_AMBER, 2))
	b.add_theme_stylebox_override("disabled", _flat(Color(0.55, 0.52, 0.45), 10, Color(0.4, 0.38, 0.32), 2))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, fg)
	b.add_theme_color_override("font_disabled_color", Color(0.3, 0.28, 0.24))
	b.add_theme_font_size_override("font_size", 24 if primary else 21)
	return b


func _flat(color: Color, radius: int, border := Color(0, 0, 0, 0), border_w := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(border_w)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


## Lớp phủ vẽ chỉ đỏ và nhận thao tác kéo thả (uỷ quyền về BoardScreen).
class _StringLayer extends Control:
	var draw_cb: Callable
	var input_cb: Callable

	func _draw() -> void:
		if draw_cb.is_valid():
			draw_cb.call(self)

	func _gui_input(event: InputEvent) -> void:
		if input_cb.is_valid():
			input_cb.call(event)
