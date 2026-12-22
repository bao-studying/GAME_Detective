class_name CasesScreen
extends CanvasLayer
## Màn hình máy tính trên bàn văn phòng: danh sách vụ án đã nhận (bên trái), hồ sơ vụ án đang chọn (bên phải)
## và nút "Đi đến hiện trường". Dựng hoàn toàn bằng code, dữ liệu lấy từ data/cases.json.

signal closed
## Bấm "Tắt máy" ở menu Start: main lưu game rồi quay về trang đầu.
signal menu_requested
signal travel_requested(case_data: Dictionary)

const FONT := preload("res://art/fonts/XanhMono-Regular.ttf")
const C_BG := Color(0.04, 0.07, 0.10)
const C_PANEL := Color(0.07, 0.11, 0.15)
const C_CARD := Color(0.10, 0.16, 0.21)
const C_CARD_SEL := Color(0.20, 0.17, 0.08)
const C_AMBER := Color(1.0, 0.78, 0.28)
const C_TEXT := Color(0.86, 0.90, 0.88)
const C_DIM := Color(0.55, 0.64, 0.66)

var _cases: Array = []
var _found: Array = []
var _selected := -1
var _list: VBoxContainer
var _buttons: Array[Button] = []
var _detail_box: VBoxContainer
var _empty_label: Label
var _title: Label
var _meta: Label
var _file_scroll: ScrollContainer
var _file_box: VBoxContainer
var _deductions: Array = []
var _solved: Array = []
var _stuck := false
var _progress: Label
var _go: Button
var _theme: Theme
var _start_menu: PanelContainer
var _start_btn: Button
var _clock: Label
var _clock_timer := 0.0


func _ready() -> void:
	layer = 30
	visible = false
	_build_ui()


## `stuck`: người chơi đã lâu không tiến triển, các ô chính còn trống hiện gợi ý mềm (không trừ điểm).
func open(found_clues: Array, deductions: Array = [], solved_cases: Array = [], stuck := false) -> void:
	_stuck = stuck
	_found = found_clues
	_deductions = deductions
	_solved = solved_cases
	_cases = CaseDatabase.all_cases()
	_selected = -1
	_refresh_list()
	_show_detail()
	_start_menu.visible = false
	_update_clock()
	visible = true


## Đóng màn hình. `notify` = false khi đang chuyển cảnh (main tự xử lý việc trả quyền điều khiển).
func close(notify := true) -> void:
	if not visible:
		return
	visible = false
	if notify:
		closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _start_menu.visible:
			_start_menu.visible = false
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
	_theme = Theme.new()
	_theme.default_font = FONT
	_theme.default_font_size = 24

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = _theme
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 56
	frame.offset_right = -56
	frame.offset_top = 8
	frame.offset_bottom = -8
	frame.add_theme_stylebox_override("panel", _box(C_BG, 22, C_AMBER, 4))
	root.add_child(frame)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	frame.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	margin.add_child(col)

	# Thanh tiêu đề giống cửa sổ phần mềm.
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "HỒ SƠ VỤ ÁN  ·  VỤ ĐÃ NHẬN"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", C_AMBER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_btn := _button("Đóng", false)
	close_btn.custom_minimum_size = Vector2(120, 44)
	close_btn.pressed.connect(close)
	head.add_child(close_btn)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	col.add_child(body)
	_build_taskbar(col, root)

	# Trái: danh sách vụ án.
	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(360, 0)
	left.add_theme_stylebox_override("panel", _box(C_PANEL, 14))
	body.add_child(left)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)

	# Phải: hồ sơ vụ án.
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_stylebox_override("panel", _box(C_PANEL, 14))
	body.add_child(right)
	var rm := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		rm.add_theme_constant_override("margin_" + side, 14)
	right.add_child(rm)

	_empty_label = Label.new()
	_empty_label.text = "Chọn một vụ án ở danh sách bên trái để xem hồ sơ."
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_label.add_theme_color_override("font_color", C_DIM)
	rm.add_child(_empty_label)

	_detail_box = VBoxContainer.new()
	_detail_box.add_theme_constant_override("separation", 8)
	rm.add_child(_detail_box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 28)
	_title.add_theme_color_override("font_color", C_AMBER)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(_title)
	_meta = Label.new()
	_meta.add_theme_color_override("font_color", C_DIM)
	_meta.add_theme_font_size_override("font_size", 20)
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
	_progress = Label.new()
	_progress.add_theme_color_override("font_color", C_TEXT)
	_progress.add_theme_font_size_override("font_size", 18)
	_progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(_progress)
	_go = _button("Đi đến hiện trường  >", true)
	_go.custom_minimum_size = Vector2(0, 48)
	_go.pressed.connect(_on_go_pressed)
	_detail_box.add_child(_go)


func _refresh_list() -> void:
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	for i in _cases.size():
		var c: Dictionary = _cases[i]
		var b := Button.new()
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 96)
		b.text = "%s  ·  %s\n%s" % [c.get("code", "?"), str(c.get("status", "")).to_upper(), c.get("title", "")]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_stylebox_override("normal", _box(C_CARD, 10, Color(0.2, 0.3, 0.36), 2))
		b.add_theme_stylebox_override("hover", _box(C_CARD.lightened(0.1), 10, C_AMBER, 2))
		b.add_theme_stylebox_override("pressed", _box(C_CARD_SEL, 10, C_AMBER, 3))
		b.add_theme_stylebox_override("hover_pressed", _box(C_CARD_SEL, 10, C_AMBER, 3))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.add_theme_color_override("font_color", C_TEXT)
		b.add_theme_color_override("font_pressed_color", C_AMBER)
		b.add_theme_color_override("font_hover_color", C_AMBER)
		b.add_theme_color_override("font_hover_pressed_color", C_AMBER)
		b.pressed.connect(_select.bind(i))
		_list.add_child(b)
		_buttons.append(b)


func _select(i: int) -> void:
	_selected = i
	for j in _buttons.size():
		_buttons[j].set_pressed_no_signal(j == i)
	_show_detail()


func _show_detail() -> void:
	var has := _selected >= 0 and _selected < _cases.size()
	_detail_box.visible = has
	_empty_label.visible = not has
	if not has:
		return
	var c: Dictionary = _cases[_selected]
	_title.text = str(c.get("title", ""))
	var status := "Đã kết luận" if str(c.get("id", "")) in _solved else str(c.get("status", ""))
	_meta.text = "%s  ·  %s  ·  %s" % [c.get("code", "?"), status, c.get("location", "")]
	_build_case_file(c)
	var cid := str(c.get("id", ""))
	var main := CaseDatabase.main_progress(cid, _deductions)
	var bonus := CaseDatabase.bonus_progress(cid, _deductions)
	var lines := "Hồ sơ: %d/%d ô chính  ·  ô thưởng %d/%d" % [main.x, main.y, bonus.x, bonus.y]
	if cid in _solved:
		lines += "  ·  ĐÃ KẾT LUẬN"
		_progress.add_theme_color_override("font_color", C_AMBER)
	elif CaseDatabase.ready_to_conclude(cid, _deductions):
		lines += "  ·  ĐỦ ĐIỀU KIỆN KẾT LUẬN (bảng chứng cứ, phím D)"
		_progress.add_theme_color_override("font_color", C_AMBER)
	else:
		_progress.add_theme_color_override("font_color", C_TEXT)
	_progress.text = lines
	_go.disabled = str(c.get("scene", "")).is_empty()


## Hồ sơ vụ án: phần điền sẵn (nạn nhân, giờ phát hiện, địa chỉ, ảnh, câu chuyện ban đầu) và sáu ô câu hỏi.
## Ô để trống ("Chưa rõ") sẽ tự điền khi người chơi nối đúng chỉ đỏ ở bảng chứng cứ.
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
	var filled := CaseDatabase.filled_fields(str(c.get("id", "")), _deductions)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_file_box.add_child(grid)
	var cid := str(c.get("id", ""))
	for f in CaseDatabase.FILE_FIELDS:
		var is_main := CaseDatabase.is_main_field(cid, str(f[0]))
		var hint := ""
		if _stuck and is_main and not filled.has(f[0]) and cid not in _solved:
			hint = CaseDatabase.hint_for_field(cid, str(f[0]), _found, _deductions)
		grid.add_child(_field_cell(f[1], filled.get(f[0], []), is_main, hint))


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


func _field_cell(label: String, texts: Array, is_main := false, hint := "") -> PanelContainer:
	var has := not texts.is_empty()
	var cell := PanelContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.custom_minimum_size = Vector2(0, 78)
	cell.add_theme_stylebox_override("panel", _box(C_CARD_SEL if has else C_CARD, 10, C_AMBER if has else Color(0.2, 0.3, 0.36), 2 if has else 1))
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
	if not hint.is_empty():
		var h2 := Label.new()
		h2.text = hint
		h2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h2.add_theme_font_size_override("font_size", 16)
		h2.add_theme_color_override("font_color", C_AMBER)
		v.add_child(h2)
	return cell


func _victim_photo(path: String) -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(110, 140)
	frame.add_theme_stylebox_override("panel", _box(Color(0.93, 0.88, 0.73), 6, Color(0.5, 0.4, 0.25), 3))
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


func _button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	var base := C_AMBER if primary else C_CARD
	var fg := Color(0.1, 0.07, 0.02) if primary else C_TEXT
	b.add_theme_stylebox_override("normal", _box(base, 12, C_AMBER, 2))
	b.add_theme_stylebox_override("hover", _box(base.lightened(0.15), 12, C_AMBER, 2))
	b.add_theme_stylebox_override("pressed", _box(base.darkened(0.15), 12, C_AMBER, 2))
	b.add_theme_stylebox_override("disabled", _box(Color(0.2, 0.2, 0.2), 12))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, fg)
	b.add_theme_font_size_override("font_size", 28 if primary else 24)
	return b


func _box(color: Color, radius: int, border := Color(0, 0, 0, 0), border_w := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(border_w)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


# --- Thanh tác vụ kiểu máy tính để bàn: nút Start (logo cửa sổ), menu Tắt máy, đồng hồ ---------

func _build_taskbar(col: VBoxContainer, root: Control) -> void:
	var bar := PanelContainer.new()
	bar.custom_minimum_size = Vector2(0, 50)
	var bar_style := _box(Color(0.03, 0.05, 0.07), 12, Color(C_AMBER, 0.35), 2)
	bar_style.content_margin_top = 4
	bar_style.content_margin_bottom = 4
	bar.add_theme_stylebox_override("panel", bar_style)
	col.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	bar.add_child(row)

	_start_btn = Button.new()
	_start_btn.toggle_mode = true
	_start_btn.custom_minimum_size = Vector2(140, 38)
	_start_btn.text = "      Menu"
	_start_btn.focus_mode = Control.FOCUS_NONE
	_start_btn.add_theme_font_size_override("font_size", 24)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		_start_btn.add_theme_color_override(k, C_TEXT)
	_start_btn.add_theme_stylebox_override("normal", _box(C_CARD, 8, Color(C_AMBER, 0.5), 2))
	_start_btn.add_theme_stylebox_override("hover", _box(C_CARD.lightened(0.12), 8, C_AMBER, 2))
	_start_btn.add_theme_stylebox_override("pressed", _box(C_CARD_SEL, 8, C_AMBER, 2))
	_start_btn.add_theme_stylebox_override("hover_pressed", _box(C_CARD_SEL, 8, C_AMBER, 2))
	_start_btn.toggled.connect(func(on: bool) -> void: _start_menu.visible = on)
	row.add_child(_start_btn)
	# Logo bốn ô vuông (giống ký hiệu cửa sổ) đặt chồng lên bên trái nút.
	var logo := GridContainer.new()
	logo.columns = 2
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.add_theme_constant_override("h_separation", 2)
	logo.add_theme_constant_override("v_separation", 2)
	logo.position = Vector2(14, 8)
	for c in [Color(1.0, 0.62, 0.2), Color(1.0, 0.82, 0.38), Color(0.9, 0.45, 0.2), Color(1.0, 0.72, 0.28)]:
		var sq := ColorRect.new()
		sq.color = c
		sq.custom_minimum_size = Vector2(10, 10)
		sq.mouse_filter = Control.MOUSE_FILTER_IGNORE
		logo.add_child(sq)
	_start_btn.add_child(logo)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_clock = Label.new()
	_clock.add_theme_font_size_override("font_size", 24)
	_clock.add_theme_color_override("font_color", C_DIM)
	row.add_child(_clock)

	# Menu Start mở lên phía trên nút (neo góc dưới trái khung máy tính).
	_start_menu = PanelContainer.new()
	_start_menu.visible = false
	_start_menu.anchor_left = 0.0
	_start_menu.anchor_right = 0.0
	_start_menu.anchor_top = 1.0
	_start_menu.anchor_bottom = 1.0
	_start_menu.offset_left = 70.0
	_start_menu.offset_right = 70.0 + 360.0
	_start_menu.offset_bottom = -78.0
	_start_menu.offset_top = -78.0 - 190.0
	_start_menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_start_menu.add_theme_stylebox_override("panel", _box(Color(0.05, 0.08, 0.11), 12, C_AMBER, 2))
	root.add_child(_start_menu)
	var items := VBoxContainer.new()
	items.add_theme_constant_override("separation", 8)
	_start_menu.add_child(items)
	var head := Label.new()
	head.text = "VĂN PHÒNG THÁM TỬ"
	head.add_theme_font_size_override("font_size", 18)
	head.add_theme_color_override("font_color", C_DIM)
	items.add_child(head)
	items.add_child(HSeparator.new())
	var back := _button("Quay lại hồ sơ", false)
	back.pressed.connect(func() -> void:
		_start_btn.button_pressed = false)
	items.add_child(back)
	var off := _button("Tắt máy · Về menu chính", true)
	off.pressed.connect(func() -> void:
		_start_btn.button_pressed = false
		menu_requested.emit())
	items.add_child(off)
