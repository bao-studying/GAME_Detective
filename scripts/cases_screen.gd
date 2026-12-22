class_name CasesScreen
extends CanvasLayer
## Màn hình máy tính trên bàn văn phòng: danh sách vụ án đã nhận (bên trái), hồ sơ vụ án đang chọn (bên phải)
## và nút "Đi đến hiện trường". Dựng hoàn toàn bằng code, dữ liệu lấy từ data/cases.json.

signal closed
## Bấm "Tắt máy" ở menu Start: main lưu game rồi quay về trang đầu.
signal menu_requested
signal travel_requested(case_data: Dictionary)
signal end_day_requested

const FONT := preload("res://art/fonts/XanhMono-Regular.ttf")
const C_BG := Color(0.04, 0.07, 0.10)
const C_PANEL := Color(0.07, 0.11, 0.15)
const C_CARD := Color(0.10, 0.16, 0.21)
const C_CARD_SEL := Color(0.20, 0.17, 0.08)
const C_AMBER := Color(1.0, 0.78, 0.28)
const C_TEXT := Color(0.86, 0.90, 0.88)
const C_DIM := Color(0.55, 0.64, 0.66)

var _cases: Array = []
var _state: CaseProgress
var _selected := -1
var _list: VBoxContainer
var _buttons: Array[Button] = []
var _detail_box: VBoxContainer
var _empty_label: Label
var _title: Label
var _meta: Label
var _file_scroll: ScrollContainer
var _file_box: VBoxContainer
var _day_label: Label
var _end_day: Button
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
func open(state: CaseProgress, stuck := false) -> void:
	_stuck = stuck
	_state = state
	_cases = CaseDatabase.all_cases()
	_selected = -1
	_refresh_list()
	_show_detail()
	_start_menu.visible = false
	_update_clock()
	visible = true


## Vẽ lại hồ sơ đang xem (sau khi sang ngày mới).
func refresh() -> void:
	_show_detail()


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

	# Vỏ máy góc cạnh: thân nhựa, khung kính tối, màn hình hơi lõm, cằm máy có đèn nguồn và khe tản nhiệt.
	var casing := PanelContainer.new()
	casing.set_anchors_preset(Control.PRESET_FULL_RECT)
	casing.offset_left = CASE_X
	casing.offset_right = -CASE_X
	casing.offset_top = CASE_Y
	casing.offset_bottom = -CASE_Y
	casing.add_theme_stylebox_override("panel", _angular(C_CASE, C_CASE_EDGE, 3, 20))
	root.add_child(casing)
	var case_col := VBoxContainer.new()
	case_col.add_theme_constant_override("separation", 8)
	casing.add_child(case_col)
	var bezel := PanelContainer.new()
	bezel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bezel.add_theme_stylebox_override("panel", _angular(Color(0.025, 0.027, 0.03), Color(0.0, 0.0, 0.0), 6, 8))
	case_col.add_child(bezel)
	var screen := PanelContainer.new()
	screen.add_theme_stylebox_override("panel", _angular(C_BG, Color(0.12, 0.26, 0.28), 2, 14))
	bezel.add_child(screen)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	screen.add_child(col)
	_build_chin(case_col)

	# Thanh tiêu đề giống cửa sổ phần mềm.
	var head_bar := PanelContainer.new()
	var head_style := _angular(Color(0.10, 0.17, 0.20), Color(C_AMBER, 0.5), 1, 6)
	head_style.content_margin_left = 14
	head_style.content_margin_right = 6
	head_bar.add_theme_stylebox_override("panel", head_style)
	col.add_child(head_bar)
	var head := HBoxContainer.new()
	head_bar.add_child(head)
	var title := Label.new()
	title.text = "HỒ SƠ VỤ ÁN  ·  VỤ ĐÃ NHẬN"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", C_AMBER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(title)
	var close_btn := _flat_button("X  ĐÓNG", false)
	close_btn.custom_minimum_size = Vector2(120, 38)
	close_btn.pressed.connect(close)
	head.add_child(close_btn)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	col.add_child(body)
	_build_taskbar(col, root)
	_add_scanlines(screen)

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
	_day_label = Label.new()
	_day_label.add_theme_color_override("font_color", C_AMBER)
	_day_label.add_theme_font_size_override("font_size", 18)
	_day_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(_day_label)
	_end_day = _button("Kết thúc ngày", false)
	_end_day.custom_minimum_size = Vector2(0, 48)
	_end_day.pressed.connect(func() -> void: end_day_requested.emit())
	_detail_box.add_child(_end_day)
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
	var status := "Đã kết luận" if str(c.get("id", "")) in _state.solved_cases else str(c.get("status", ""))
	_meta.text = "%s  ·  %s  ·  %s" % [c.get("code", "?"), status, c.get("location", "")]
	_build_case_file(c)
	var cid := str(c.get("id", ""))
	var main := CaseDatabase.main_progress(cid, _state.deductions)
	var bonus := CaseDatabase.bonus_progress(cid, _state.deductions)
	var lines := "Hồ sơ: %d/%d ô chính  ·  ô thưởng %d/%d" % [main.x, main.y, bonus.x, bonus.y]
	if cid in _state.solved_cases:
		lines += "  ·  ĐÃ KẾT LUẬN"
		_progress.add_theme_color_override("font_color", C_AMBER)
	elif _state.ready_to_conclude(cid):
		lines += "  ·  ĐỦ ĐIỀU KIỆN KẾT LUẬN (bảng chứng cứ, phím D)"
		_progress.add_theme_color_override("font_color", C_AMBER)
	else:
		_progress.add_theme_color_override("font_color", C_TEXT)
	_progress.text = lines
	_go.disabled = str(c.get("scene", "")).is_empty()
	var day_lines := "Ngày %d" % _state.day
	for id in _state.summons:
		var w := InterrogationDatabase.get_witness(str(id))
		if str(w.get("case", "")) == cid:
			var arrival := "đang chờ ở văn phòng" if _state.is_present(str(id)) else "sẽ đến vào ngày %d" % int(_state.summons[id])
			day_lines += "\nGiấy triệu tập: %s, %s." % [w.get("name", id), arrival]
	_day_label.text = day_lines
	_end_day.visible = _state.can_end_day()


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
	var filled := _state.filled_fields(str(c.get("id", "")))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_file_box.add_child(grid)
	var cid := str(c.get("id", ""))
	for f in CaseDatabase.FILE_FIELDS:
		var is_main := CaseDatabase.is_main_field(cid, str(f[0]))
		var hint := ""
		if _stuck and is_main and not filled.has(f[0]) and cid not in _state.solved_cases:
			hint = CaseDatabase.hint_for_field(cid, str(f[0]), _state.found_clues, _state.deductions)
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
	s.set_corner_radius_all(mini(radius, 3))
	s.border_color = border
	s.set_border_width_all(border_w)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


# --- Vỏ máy, thanh tác vụ kiểu máy tính để bàn: nút Menu (logo cửa sổ), menu Tắt máy, đồng hồ -------------

const CASE_X := 36
const CASE_Y := 6
const C_CASE := Color(0.21, 0.20, 0.18)
const C_CASE_EDGE := Color(0.46, 0.43, 0.36)

## Khung góc cạnh (không bo góc) với viền một màu và lề trong đều.
func _angular(bg: Color, border: Color, border_w: int, margin: int) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(border_w)
	st.set_corner_radius_all(0)
	st.set_content_margin_all(margin)
	return st


## Nút phẳng góc cạnh dùng trong màn hình máy tính.
func _flat_button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	var base := C_AMBER if primary else Color(0.12, 0.19, 0.23)
	var fg := Color(0.1, 0.07, 0.02) if primary else C_TEXT
	b.add_theme_stylebox_override("normal", _angular(base, C_AMBER, 2, 8))
	b.add_theme_stylebox_override("hover", _angular(base.lightened(0.15), C_AMBER, 2, 8))
	b.add_theme_stylebox_override("pressed", _angular(base.darkened(0.2), C_AMBER, 2, 8))
	b.add_theme_stylebox_override("hover_pressed", _angular(base.darkened(0.2), C_AMBER, 2, 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, fg)
	b.add_theme_font_size_override("font_size", 22)
	return b


## Cằm máy: tên máy bên trái, khe tản nhiệt và đèn nguồn xanh bên phải.
func _build_chin(case_col: VBoxContainer) -> void:
	var chin := HBoxContainer.new()
	chin.custom_minimum_size = Vector2(0, 26)
	chin.add_theme_constant_override("separation", 6)
	case_col.add_child(chin)
	var name_label := Label.new()
	name_label.text = "RONK-86  ·  MÁY TÍNH VĂN PHÒNG"
	name_label.add_theme_font_size_override("font_size", 15)
	name_label.add_theme_color_override("font_color", Color(0.62, 0.58, 0.48))
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chin.add_child(name_label)
	for i in 6:
		var slit := ColorRect.new()
		slit.color = Color(0.09, 0.085, 0.075)
		slit.custom_minimum_size = Vector2(4, 16)
		slit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chin.add_child(slit)
	var led := ColorRect.new()
	led.color = Color(0.35, 0.95, 0.5)
	led.custom_minimum_size = Vector2(12, 12)
	led.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chin.add_child(led)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(8, 0)
	chin.add_child(gap)


## Vạch quét mờ phủ lên màn hình cho giống màn hình CRT (không chặn chuột).
func _add_scanlines(screen: PanelContainer) -> void:
	var overlay := ColorRect.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvoid fragment() { float l = mod(FRAGCOORD.y, 3.0) < 1.0 ? 0.11 : 0.0; COLOR = vec4(0.0, 0.0, 0.0, l); }"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	overlay.material = mat
	screen.add_child(overlay)


## Logo bốn ô vuông (giống ký hiệu cửa sổ) vẽ thành ảnh để làm icon của nút.
func _logo_icon() -> Texture2D:
	var img := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	var cols := [Color(1.0, 0.62, 0.2), Color(1.0, 0.82, 0.38), Color(0.9, 0.45, 0.2), Color(1.0, 0.72, 0.28)]
	for i in 4:
		var ox := 1 + (i % 2) * 11
		var oy := 1 + (i / 2) * 11
		for x in 9:
			for y in 9:
				img.set_pixel(ox + x, oy + y, cols[i])
	return ImageTexture.create_from_image(img)


func _build_taskbar(col: VBoxContainer, root: Control) -> void:
	var bar := PanelContainer.new()
	bar.custom_minimum_size = Vector2(0, 50)
	var bar_style := _angular(Color(0.03, 0.05, 0.07), Color(C_AMBER, 0.45), 2, 5)
	bar.add_theme_stylebox_override("panel", bar_style)
	col.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	bar.add_child(row)

	_start_btn = _flat_button("MENU", false)
	_start_btn.toggle_mode = true
	_start_btn.custom_minimum_size = Vector2(150, 38)
	_start_btn.icon = _logo_icon()
	_start_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_start_btn.add_theme_constant_override("h_separation", 12)
	_start_btn.toggled.connect(func(on: bool) -> void: _start_menu.visible = on)
	row.add_child(_start_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override("panel", _angular(Color(0.06, 0.09, 0.11), Color(0.2, 0.3, 0.34), 1, 6))
	row.add_child(tray)
	_clock = Label.new()
	_clock.add_theme_font_size_override("font_size", 22)
	_clock.add_theme_color_override("font_color", C_DIM)
	tray.add_child(_clock)

	# Menu Start mở lên phía trên nút, neo góc dưới trái (khớp vị trí nút Menu trong vỏ máy).
	_start_menu = PanelContainer.new()
	_start_menu.visible = false
	_start_menu.anchor_left = 0.0
	_start_menu.anchor_right = 0.0
	_start_menu.anchor_top = 1.0
	_start_menu.anchor_bottom = 1.0
	_start_menu.offset_left = 82.0
	_start_menu.offset_right = 82.0 + 400.0
	_start_menu.offset_bottom = -140.0
	_start_menu.offset_top = -140.0 - 110.0
	_start_menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_start_menu.add_theme_stylebox_override("panel", _angular(Color(0.05, 0.08, 0.11), C_AMBER, 2, 10))
	root.add_child(_start_menu)
	var items := VBoxContainer.new()
	items.add_theme_constant_override("separation", 8)
	_start_menu.add_child(items)
	var head := Label.new()
	head.text = "RONK-86  ·  HỆ THỐNG"
	head.add_theme_font_size_override("font_size", 16)
	head.add_theme_color_override("font_color", C_DIM)
	items.add_child(head)
	items.add_child(HSeparator.new())
	var off := _flat_button("Lưu tiến trình · Về menu chính", true)
	off.custom_minimum_size = Vector2(0, 46)
	off.pressed.connect(func() -> void:
		_start_btn.button_pressed = false
		menu_requested.emit())
	items.add_child(off)
