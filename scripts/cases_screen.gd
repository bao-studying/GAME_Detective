class_name CasesScreen
extends CanvasLayer
## Màn hình máy tính trên bàn văn phòng: danh sách vụ án đã nhận (bên trái), hồ sơ vụ án đang chọn (bên phải)
## và nút "Đi đến hiện trường". Dựng hoàn toàn bằng code, dữ liệu lấy từ data/cases.json.

signal closed
## Bấm "Tắt máy" ở menu Start: main lưu game rồi quay về trang đầu.
signal menu_requested
signal travel_requested(case_data: Dictionary)
## Mở hộp mail công an.
signal mail_requested
## Xem lại trang truyện nhân vật.
signal stories_requested

const C_AMBER := ComputerUI.C_GOLD
const C_TEXT := ComputerUI.C_TEXT
const C_DIM := ComputerUI.C_DIM
const C_CARD := ComputerUI.C_CARD
const C_CARD_SEL := Color(0.20, 0.18, 0.11)
## Khe hồ sơ chưa mở, chỉ để danh sách giống tủ hồ sơ của phòng.
const PLACEHOLDERS := ["HS-002 - CHƯA TIẾP NHẬN", "HS-003 - LƯU TRỮ"]

var _cases: Array = []
var _state: CaseProgress
var _selected := -1
## Vùng bên phải đang hiện gì: "" (hồ sơ vụ án / lời nhắc), "evidence", "summons".
var _view := ""
var _list: VBoxContainer
var _buttons: Array[Button] = []
var _empty: Control
var _detail_box: VBoxContainer
var _title: Label
var _meta: Label
var _file_scroll: ScrollContainer
var _file_box: VBoxContainer
var _records: VBoxContainer
var _records_title: Label
var _records_box: VBoxContainer
var _mail: Button
var _evidence_btn: Button
var _summons_btn: Button
var _progress: Label
var _go: Button
var _start_menu: PanelContainer
var _start_btn: Button
var _clock: Label
var _clock_timer := 0.0


func _ready() -> void:
	layer = 30
	visible = false
	_build_ui()


func open(state: CaseProgress) -> void:
	_state = state
	_cases = CaseDatabase.all_cases()
	_selected = -1
	_view = ""
	refresh()
	_start_btn.button_pressed = false
	_start_menu.visible = false
	_update_clock()
	visible = true


## Vẽ lại (sau khi sang ngày mới hoặc có mail).
func refresh() -> void:
	_refresh_list()
	_show_detail()


## Đóng màn hình. `notify` = false khi đang chuyển cảnh (main tự xử lý việc trả quyền điều khiển).
func close(notify := true) -> void:
	if not visible:
		return
	visible = false
	if notify:
		closed.emit()


## Mở menu Hệ thống (dùng khi bấm MENU từ hộp thư).
func open_start_menu() -> void:
	_start_btn.button_pressed = true


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _start_menu.visible:
			_start_btn.button_pressed = false
		elif not _view.is_empty():
			_set_view("")
		else:
			close()


func _process(delta: float) -> void:
	if not visible:
		return
	_clock_timer += delta
	if _clock_timer >= 1.0:
		_clock_timer = 0.0
		_update_clock()


func _update_clock() -> void:
	_clock.text = Time.get_time_string_from_system().substr(0, 5)


# --- Dựng giao diện -----------------------------------------------------------------

func _build_ui() -> void:
	var theme := Theme.new()
	theme.default_font = ComputerUI.MONO
	theme.default_font_size = 20
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = theme
	add_child(root)

	var col := ComputerUI.build_monitor(root)
	ComputerUI.build_header(col, "HỆ THỐNG QUẢN LÝ ÁN - PHÒNG CẢNH SÁT ĐIỀU TRA").pressed.connect(close)

	# Thẻ "DANH SÁCH VỤ ÁN" kèm đường kẻ ngang.
	var tabs := VBoxContainer.new()
	tabs.add_theme_constant_override("separation", 0)
	col.add_child(tabs)
	var tab := ComputerUI.label("DANH SÁCH VỤ ÁN", 16, ComputerUI.C_INK)
	var tab_style := ComputerUI.box(ComputerUI.C_TAN, Color(0, 0, 0, 0), 0, 0, 3)
	tab_style.corner_radius_top_left = 8
	tab_style.corner_radius_top_right = 8
	tab_style.content_margin_left = 16
	tab_style.content_margin_right = 16
	tab.add_theme_stylebox_override("normal", tab_style)
	tab.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tabs.add_child(tab)
	var rule := ColorRect.new()
	rule.color = Color(ComputerUI.C_TAN, 0.7)
	rule.custom_minimum_size = Vector2(0, 2)
	tabs.add_child(rule)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	col.add_child(body)

	# Trái: danh sách vụ án.
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(310, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)

	# Phải: bàn làm việc trên màn hình (nền kẻ ô).
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.clip_contents = true
	right.add_theme_stylebox_override("panel", ComputerUI.box(ComputerUI.C_PANEL, ComputerUI.C_LINE, 1, 3, 0))
	body.add_child(right)
	var grid_bg := Control.new()
	grid_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid_bg.draw.connect(func() -> void:
		for x in range(24, int(grid_bg.size.x), 24):
			grid_bg.draw_line(Vector2(x, 0), Vector2(x, grid_bg.size.y), Color(1, 1, 1, 0.035), 1.0)
		for y in range(24, int(grid_bg.size.y), 24):
			grid_bg.draw_line(Vector2(0, y), Vector2(grid_bg.size.x, y), Color(1, 1, 1, 0.035), 1.0))
	right.add_child(grid_bg)
	var rm := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		rm.add_theme_constant_override("margin_" + side, 14)
	right.add_child(rm)

	_empty = _build_empty()
	rm.add_child(_empty)

	_detail_box = VBoxContainer.new()
	_detail_box.add_theme_constant_override("separation", 6)
	rm.add_child(_detail_box)
	_title = ComputerUI.label("", 24, C_AMBER, true)
	_detail_box.add_child(_title)
	_meta = ComputerUI.label("", 17, C_DIM)
	_detail_box.add_child(_meta)
	_detail_box.add_child(HSeparator.new())
	_file_scroll = ScrollContainer.new()
	_file_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_file_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_box.add_child(_file_scroll)
	_file_box = VBoxContainer.new()
	_file_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_box.add_theme_constant_override("separation", 12)
	_file_scroll.add_child(_file_box)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	_detail_box.add_child(foot)
	_progress = ComputerUI.label("", 15, C_TEXT)
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_progress.clip_text = true
	_progress.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	foot.add_child(_progress)
	_go = ComputerUI.button("Đi đến hiện trường  >", true, "", 20)
	_go.custom_minimum_size = Vector2(270, 44)
	_go.pressed.connect(_on_go_pressed)
	foot.add_child(_go)

	_records = VBoxContainer.new()
	_records.add_theme_constant_override("separation", 8)
	rm.add_child(_records)
	var head := HBoxContainer.new()
	_records.add_child(head)
	_records_title = ComputerUI.label("", 22, C_AMBER)
	_records_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_records_title)
	var back := ComputerUI.button("‹ Quay lại", false, "", 16)
	back.pressed.connect(_set_view.bind(""))
	head.add_child(back)
	var records_scroll := ScrollContainer.new()
	records_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	records_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_records.add_child(records_scroll)
	_records_box = VBoxContainer.new()
	_records_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_records_box.add_theme_constant_override("separation", 8)
	records_scroll.add_child(_records_box)

	_build_taskbar(col, root)


## Lời nhắc khi chưa chọn hồ sơ: huy hiệu chìm, xấp giấy tờ và khung chữ ở giữa.
func _build_empty() -> Control:
	var area := Control.new()
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var emblem := ComputerIcon.new("emblem", Color(0.6, 0.75, 0.85, 0.12))
	_place(area, emblem, Vector2(0.5, 0.5), Rect2(-130, -150, 260, 300))
	var photo := PanelContainer.new()
	photo.add_theme_stylebox_override("panel", ComputerUI.box(Color(0.83, 0.77, 0.62), Color(0.5, 0.42, 0.28), 2, 2, 10))
	var photo_row := HBoxContainer.new()
	photo_row.add_theme_constant_override("separation", 8)
	photo.add_child(photo_row)
	for kind in ["person", "file"]:
		var i := ComputerIcon.new(kind, Color(0.3, 0.24, 0.16))
		i.custom_minimum_size = Vector2(56, 64)
		photo_row.add_child(i)
	photo.rotation = -0.06
	_place(area, photo, Vector2(0, 0), Rect2(22, 26, 140, 90))
	for n in 2:
		var clip := ComputerIcon.new("clipboard", Color(ComputerUI.C_DIM, 0.45))
		_place(area, clip, Vector2(1, 1), Rect2(-190 + n * 92, -118, 76, 100))
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", ComputerUI.box(Color(ComputerUI.C_SCREEN, 0.9), ComputerUI.C_TAN, 2, 2, 16))
	var inner := VBoxContainer.new()
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	frame.add_child(inner)
	var lens := ComputerIcon.new("search", C_AMBER)
	lens.custom_minimum_size = Vector2(34, 34)
	lens.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	inner.add_child(lens)
	var text := ComputerUI.label("CHỌN MỘT VỤ ÁN Ở DANH SÁCH BÊN TRÁI\nĐỂ XEM HỒ SƠ", 21)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(text)
	_place(area, frame, Vector2(0.5, 0.5), Rect2(-240, -62, 480, 124))
	return area


## Đặt một món trang trí theo điểm neo, `r` là vị trí và cỡ tính từ điểm neo đó.
func _place(parent: Control, child: Control, anchor: Vector2, r: Rect2) -> void:
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	child.anchor_left = anchor.x
	child.anchor_right = anchor.x
	child.anchor_top = anchor.y
	child.anchor_bottom = anchor.y
	child.offset_left = r.position.x
	child.offset_top = r.position.y
	child.offset_right = r.end.x
	child.offset_bottom = r.end.y
	parent.add_child(child)


func _refresh_list() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_buttons.clear()
	for i in _cases.size():
		_buttons.append(_case_card(i))
	for text in PLACEHOLDERS:
		var b := ComputerUI.button(text, false, "", 17)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 40)
		b.disabled = true
		_list.add_child(b)


## Thẻ vụ án: mã, dấu trạng thái, tên, nạn nhân, địa điểm, tiến độ.
func _case_card(i: int) -> Button:
	var c: Dictionary = _cases[i]
	var cid := str(c.get("id", ""))
	var solved := cid in _state.solved_cases
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 176)
	var normal := ComputerUI.box(C_CARD, ComputerUI.C_TAN, 2)
	var picked := ComputerUI.box(C_CARD_SEL, C_AMBER, 3)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", ComputerUI.box(C_CARD.lightened(0.08), C_AMBER, 2))
	b.add_theme_stylebox_override("pressed", picked)
	b.add_theme_stylebox_override("hover_pressed", picked)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.set_pressed_no_signal(i == _selected)
	b.pressed.connect(_select.bind(i))
	_list.add_child(b)

	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 10
	v.offset_right = -10
	v.offset_top = 8
	v.offset_bottom = -8
	v.add_theme_constant_override("separation", 2)
	b.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var code := ComputerUI.label("%s · %s" % [c.get("code", "?"), str(c.get("status", "")).to_upper()], 15, C_DIM)
	code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(code)
	var stamp := ComputerUI.label("ĐÃ KẾT LUẬN" if solved else "ĐANG ĐIỀU TRA", 12, ComputerUI.C_RED)
	stamp.add_theme_stylebox_override("normal", ComputerUI.box(Color(0, 0, 0, 0), ComputerUI.C_RED, 2, 3, 3))
	top.add_child(stamp)
	v.add_child(ComputerUI.label(str(c.get("title", "")), 19, ComputerUI.C_TEXT, true))
	var victim := str((c.get("file", {}) as Dictionary).get("victim", ""))
	for line in ["Nạn nhân: %s" % (victim if not victim.is_empty() else "chưa rõ"), "Địa điểm: %s" % c.get("location", "")]:
		var l := ComputerUI.label(line, 14, C_DIM)
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(l)

	# Giai đoạn: 1 chưa khám nghiệm (đỏ), 2 đang thu thập / chờ kết luận (vàng), 3 đã kết luận (xanh).
	var stage := "Chưa khám nghiệm"
	var dot := ComputerUI.C_RED
	if solved:
		stage = "Đã kết luận"
		dot = ComputerUI.C_GREEN
	elif _state.ready_to_conclude(cid):
		stage = "Chờ kết luận"
		dot = C_AMBER
	elif _state.has_visited(cid):
		stage = "Thu thập manh mối"
		dot = C_AMBER
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 5)
	v.add_child(bottom)
	var st := ComputerUI.label(stage, 14)
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(st)
	for n in 3:
		var tone: Color = [ComputerUI.C_GREEN, C_AMBER, ComputerUI.C_RED][n]
		var led := PanelContainer.new()
		led.mouse_filter = Control.MOUSE_FILTER_IGNORE
		led.add_theme_stylebox_override("panel", ComputerUI.box(tone if tone == dot else Color(tone, 0.2), Color(0, 0, 0, 0), 0, 6, 0))
		led.custom_minimum_size = Vector2(10, 10)
		led.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bottom.add_child(led)
	return b


func _select(i: int) -> void:
	_selected = i
	_view = ""
	for j in _buttons.size():
		_buttons[j].set_pressed_no_signal(j == i)
	_show_detail()


func _set_view(view: String) -> void:
	_view = view
	_show_detail()


func _show_detail() -> void:
	var has := _selected >= 0 and _selected < _cases.size()
	_records.visible = not _view.is_empty()
	_detail_box.visible = has and _view.is_empty()
	_empty.visible = not has and _view.is_empty()
	ComputerUI.set_badge(_mail, _state.unread_replies())
	_evidence_btn.set_pressed_no_signal(_view == "evidence")
	_summons_btn.set_pressed_no_signal(_view == "summons")
	if not _view.is_empty():
		_build_records()
		return
	if not has:
		return
	var c: Dictionary = _cases[_selected]
	_title.text = str(c.get("title", ""))
	var status := "Đã kết luận" if str(c.get("id", "")) in _state.solved_cases else str(c.get("status", ""))
	_meta.text = "%s  ·  %s  ·  %s" % [c.get("code", "?"), status, c.get("location", "")]
	_build_case_file(c)
	var cid := str(c.get("id", ""))
	var main := CaseDatabase.main_progress(cid, _state.deductions)
	var bonus := CaseDatabase.bonus_progress(cid, _state.deductions)
	var lines := "Ngày %d  ·  Chính %d/%d  ·  Thưởng %d/%d" % [_state.day, main.x, main.y, bonus.x, bonus.y]
	var color := C_TEXT
	# Dòng thứ hai: kết luận, hoặc giấy triệu tập của vụ này.
	var notes: Array[String] = []
	if cid in _state.solved_cases:
		notes.append("ĐÃ KẾT LUẬN")
		color = C_AMBER
	elif _state.ready_to_conclude(cid):
		notes.append("ĐỦ ĐIỀU KIỆN KẾT LUẬN (bảng, phím D)")
		color = C_AMBER
	for id in _state.petitions:
		var w := InterrogationDatabase.get_witness(str(id))
		if str(w.get("case", "")) != cid or cid in _state.solved_cases:
			continue
		if _state.is_present(str(id)):
			notes.append("%s: đang chờ ở văn phòng" % w.get("name", id))
		elif _state.petition_status(str(id)) == "waiting":
			notes.append("%s: đơn chờ duyệt" % w.get("name", id))
	if not notes.is_empty():
		lines += "\n" + "  ·  ".join(notes)
	_progress.add_theme_color_override("font_color", color)
	_progress.text = lines
	_progress.tooltip_text = lines
	_go.disabled = str(c.get("scene", "")).is_empty()


## Vật chứng đã ghi vào sổ, hoặc hồ sơ các thư triệu tập đã gửi.
func _build_records() -> void:
	for child in _records_box.get_children():
		_records_box.remove_child(child)
		child.queue_free()
	if _view == "evidence":
		_records_title.text = "VẬT CHỨNG ĐÃ GHI NHẬN"
		for id in _state.found_clues:
			var info := CaseProgress.card_info(id)
			_record(str(info.get("name", id)), str(info.get("area", "")), str(info.get("description", "")))
		if _state.found_clues.is_empty():
			_records_box.add_child(ComputerUI.label("Chưa có vật chứng nào. Hãy đến hiện trường khám xét.", 17, C_DIM, true))
	else:
		_records_title.text = "HỒ SƠ TRIỆU TẬP"
		for id in _state.petitions:
			var p: Dictionary = _state.petitions[id]
			var status := "Chờ duyệt"
			if p["status"] != "waiting":
				if not p["read"]:
					status = "Có phản hồi mới, xem trong Mail công an"
				else:
					status = "Đã duyệt" if p["status"] == "approved" else "Từ chối"
			var w := InterrogationDatabase.get_witness(str(id))
			var role := str(w.get("role", "")) if p["read"] and p["status"] == "approved" else ""
			_record(str(p.get("name", id)), role, status)
		if _state.petitions.is_empty():
			_records_box.add_child(ComputerUI.label("Chưa gửi thư triệu tập nào.", 17, C_DIM, true))


func _record(title: String, tag: String, text: String) -> void:
	var cell := PanelContainer.new()
	cell.add_theme_stylebox_override("panel", ComputerUI.box(C_CARD, ComputerUI.C_LINE, 1, 3, 10))
	_records_box.add_child(cell)
	var v := VBoxContainer.new()
	cell.add_child(v)
	v.add_child(ComputerUI.label(title if tag.is_empty() else "%s  ·  %s" % [title, tag], 18, C_AMBER, true))
	v.add_child(ComputerUI.label(text, 16, C_TEXT, true))


## Hồ sơ vụ án: phần điền sẵn (nạn nhân, giờ phát hiện, địa chỉ, ảnh, câu chuyện ban đầu) và sáu ô câu hỏi.
## Ô để trống ("Chưa rõ") sẽ tự điền khi người chơi nối đúng chỉ đỏ ở bảng liên kết.
func _build_case_file(c: Dictionary) -> void:
	for child in _file_box.get_children():
		child.queue_free()
	var info: Dictionary = c.get("file", {})
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	_file_box.add_child(top)
	top.add_child(_victim_photo(str(info.get("victim_photo", ""))))
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", 6)
	top.add_child(lines)
	for row in [["Nạn nhân", "victim"], ["Giờ phát hiện", "found_time"], ["Địa chỉ", "address"]]:
		var txt := str(info.get(row[1], ""))
		lines.add_child(_info_line(row[0], txt))
	var story := Label.new()
	story.text = str(c.get("summary", ""))
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.add_theme_font_size_override("font_size", 17)
	story.add_theme_color_override("font_color", C_TEXT)
	lines.add_child(story)
	var filled := _state.filled_fields(str(c.get("id", "")))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_file_box.add_child(grid)
	var cid := str(c.get("id", ""))
	for f in CaseDatabase.FILE_FIELDS:
		var is_main := CaseDatabase.is_main_field(cid, str(f[0]))
		grid.add_child(_field_cell(f[1], filled.get(f[0], []), is_main))


func _info_line(label: String, value: String) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 18)
	if value.is_empty():
		l.text = "%s: chưa có thông tin" % label
		l.add_theme_color_override("font_color", C_DIM)
	else:
		l.text = "%s: %s" % [label, value]
		l.add_theme_color_override("font_color", C_TEXT)
	return l


func _field_cell(label: String, texts: Array, is_main := false) -> PanelContainer:
	var has := not texts.is_empty()
	var cell := PanelContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.custom_minimum_size = Vector2(0, 78)
	cell.add_theme_stylebox_override("panel", _cell_box(C_CARD_SEL if has else C_CARD, 10, C_AMBER if has else Color(0.2, 0.3, 0.36), 2 if has else 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	cell.add_child(v)
	var h := Label.new()
	h.text = ("◆ %s  (CHÍNH)" % label) if is_main else label
	h.add_theme_font_size_override("font_size", 18)
	h.add_theme_color_override("font_color", C_AMBER if has else C_DIM)
	v.add_child(h)
	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 18)
	if has:
		body.text = "\n".join(texts.map(func(t): return "- " + str(t)))
		body.add_theme_color_override("font_color", C_TEXT)
	else:
		body.text = "Chưa rõ"
		body.add_theme_color_override("font_color", C_DIM)
	v.add_child(body)
	return cell


func _victim_photo(path: String) -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(110, 140)
	frame.add_theme_stylebox_override("panel", _cell_box(Color(0.93, 0.88, 0.73), 6, Color(0.5, 0.4, 0.25), 3))
	var tex: Texture2D = null
	if not path.is_empty() and ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex != null:
		var r := TextureRect.new()
		r.texture = tex
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		frame.add_child(r)
	else:
		var l := Label.new()
		l.text = "ẢNH NẠN NHÂN\n(chưa có)"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_color", Color(0.35, 0.28, 0.2))
		frame.add_child(l)
	return frame


func _on_go_pressed() -> void:
	if _selected < 0 or _selected >= _cases.size():
		return
	travel_requested.emit(_cases[_selected])


func _cell_box(color: Color, _radius: int, border := Color(0, 0, 0, 0), border_w := 0) -> StyleBoxFlat:
	return ComputerUI.box(color, border, border_w, 3, 12)


# --- Thanh tác vụ: Menu, Mail, Câu chuyện bên trái; Vật chứng, Hồ sơ triệu tập, đồng hồ bên phải -----------

func _build_taskbar(col: VBoxContainer, root: Control) -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", ComputerUI.box(Color(0.03, 0.06, 0.09), Color(ComputerUI.C_TAN, 0.6), 2, 3, 5))
	col.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)

	_start_btn = ComputerUI.button("MENU", false, "grid")
	_start_btn.toggle_mode = true
	_start_btn.custom_minimum_size = Vector2(0, 40)
	_start_btn.toggled.connect(func(on: bool) -> void: _start_menu.visible = on)
	row.add_child(_start_btn)
	_mail = ComputerUI.button("Mail công an", false, "mail")
	_mail.add_theme_stylebox_override("normal", _mail_style())
	_mail.pressed.connect(func() -> void: mail_requested.emit())
	row.add_child(_mail)
	var people := ComputerUI.button("Câu chuyện", false, "book")
	people.pressed.connect(func() -> void: stories_requested.emit())
	row.add_child(people)

	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	_evidence_btn = ComputerUI.button("VẬT CHỨNG", false, "search", 16)
	_summons_btn = ComputerUI.button("HỒ SƠ TRIỆU TẬP", false, "file", 16)
	for pair in [[_evidence_btn, "evidence"], [_summons_btn, "summons"]]:
		var b: Button = pair[0]
		var view: String = pair[1]
		b.toggle_mode = true
		b.pressed.connect(func() -> void: _set_view("" if _view == view else view))
		row.add_child(b)
	var bars := ComputerIcon.new("signal", ComputerUI.C_GREEN)
	bars.custom_minimum_size = Vector2(28, 20)
	bars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bars)
	_clock = ComputerUI.label("", 20, C_TEXT)
	_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_clock)

	# Menu Hệ thống mở lên phía trên nút MENU.
	_start_menu = PanelContainer.new()
	_start_menu.visible = false
	_start_menu.anchor_top = 1.0
	_start_menu.anchor_bottom = 1.0
	_start_menu.offset_left = 82.0
	_start_menu.offset_right = 82.0 + 420.0
	_start_menu.offset_top = -200.0
	_start_menu.offset_bottom = -104.0
	_start_menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_start_menu.add_theme_stylebox_override("panel", ComputerUI.box(Color(0.05, 0.09, 0.13), C_AMBER, 2, 3, 10))
	root.add_child(_start_menu)
	var items := VBoxContainer.new()
	items.add_theme_constant_override("separation", 8)
	_start_menu.add_child(items)
	items.add_child(ComputerUI.label("RONK-86  ·  HỆ THỐNG", 15, C_DIM))
	var off := ComputerUI.button("Lưu tiến trình · Về menu chính", true, "", 19)
	off.custom_minimum_size = Vector2(0, 46)
	off.pressed.connect(func() -> void:
		_start_btn.button_pressed = false
		menu_requested.emit())
	items.add_child(off)


## Nút Mail viền vàng sáng, luôn nổi bật trên thanh tác vụ.
func _mail_style() -> StyleBoxFlat:
	var s := ComputerUI.box(Color(0.20, 0.18, 0.11), C_AMBER, 2)
	s.content_margin_left = 42
	s.content_margin_right = 14
	return s
