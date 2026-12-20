class_name CasesScreen
extends CanvasLayer
## Màn hình máy tính trên bàn văn phòng: danh sách vụ án đã nhận (bên trái), hồ sơ vụ án đang chọn (bên phải)
## và nút "Đi đến hiện trường". Dựng hoàn toàn bằng code, dữ liệu lấy từ data/cases.json.

signal closed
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
var _summary: Label
var _progress: Label
var _go: Button
var _theme: Theme


func _ready() -> void:
	layer = 30
	visible = false
	_build_ui()


func open(found_clues: Array) -> void:
	_found = found_clues
	_cases = CaseDatabase.all_cases()
	_selected = -1
	_refresh_list()
	_show_detail()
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
		close()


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
	frame.offset_top = 32
	frame.offset_bottom = -32
	frame.add_theme_stylebox_override("panel", _box(C_BG, 22, C_AMBER, 4))
	root.add_child(frame)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	frame.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)

	# Thanh tiêu đề giống cửa sổ phần mềm.
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "HỒ SƠ VỤ ÁN  ·  VỤ ĐÃ NHẬN"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", C_AMBER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_btn := _button("Đóng", false)
	close_btn.custom_minimum_size = Vector2(130, 52)
	close_btn.pressed.connect(close)
	head.add_child(close_btn)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	col.add_child(body)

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
		rm.add_theme_constant_override("margin_" + side, 20)
	right.add_child(rm)

	_empty_label = Label.new()
	_empty_label.text = "Chọn một vụ án ở danh sách bên trái để xem hồ sơ."
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_label.add_theme_color_override("font_color", C_DIM)
	rm.add_child(_empty_label)

	_detail_box = VBoxContainer.new()
	_detail_box.add_theme_constant_override("separation", 12)
	rm.add_child(_detail_box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 34)
	_title.add_theme_color_override("font_color", C_AMBER)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(_title)
	_meta = Label.new()
	_meta.add_theme_color_override("font_color", C_DIM)
	_detail_box.add_child(_meta)
	_detail_box.add_child(HSeparator.new())
	_summary = Label.new()
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.add_theme_color_override("font_color", C_TEXT)
	_summary.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_box.add_child(_summary)
	_progress = Label.new()
	_progress.add_theme_color_override("font_color", C_TEXT)
	_detail_box.add_child(_progress)
	_go = _button("Đi đến hiện trường  >", true)
	_go.custom_minimum_size = Vector2(0, 66)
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
	_meta.text = "Mã hồ sơ: %s\nTrạng thái: %s\nĐịa điểm: %s" % [c.get("code", "?"), c.get("status", ""), c.get("location", "")]
	_summary.text = str(c.get("summary", ""))
	var p := CaseDatabase.clue_progress(c, _found)
	_progress.text = "Manh mối đã thu thập: %d / %d" % [p.x, p.y]
	_go.disabled = str(c.get("scene", "")).is_empty()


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
