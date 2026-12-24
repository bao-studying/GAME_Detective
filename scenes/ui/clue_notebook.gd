class_name ClueNotebook
extends CanvasLayer
## Sổ ghi chú: cuốn sổ tay thám tử mở hai trang đặt giữa màn hình.
## Cùng một danh sách với bảng liên kết (CaseProgress.note_ids): vật chứng, đồ đối chiếu, hồ sơ, lời khai.
## Trang trái là danh sách ghi chú (kẻ dòng như giấy vở, mục đang chọn được tô như bút dạ quang),
## trang phải là chi tiết manh mối đang chọn. Chữ viết tay lớn để dễ đọc trên cả điện thoại.

signal closed

const INK := Color(0.13, 0.11, 0.16, 1)
const RULE := Color(0.40, 0.47, 0.66, 0.45)
const HIGHLIGHT := Color(1.0, 0.88, 0.25, 0.55)
const HOVER := Color(1.0, 0.95, 0.55, 0.25)
const ROW_HEIGHT := 56.0
const MIN_ROWS := 8    # số dòng kẻ tối thiểu, để trang luôn trông như giấy vở dù ít manh mối

@onready var _book: Control = %Book
@onready var _dim: ColorRect = %Dim
@onready var _list: VBoxContainer = %ClueList
@onready var _scroll: ScrollContainer = %Scroll
@onready var _count: Label = %CountLabel
@onready var _detail: Control = %Detail
@onready var _title: Label = %TitleLabel
@onready var _description: Label = %DescriptionLabel
@onready var _area_box: Control = %AreaBox
@onready var _area: Label = %AreaLabel
@onready var _stamp: Label = %StampLabel
@onready var _empty: Label = %EmptyLabel
@onready var _stitches: Control = %Stitches

var _rows: Dictionary = {}      # id -> Button
var _state: CaseProgress
var _group := ButtonGroup.new()
var _tween: Tween
var _detail_tween: Tween


func _ready() -> void:
	%CloseButton.pressed.connect(close)
	_dim.gui_input.connect(_on_dim_input)
	_stitches.draw.connect(_draw_stitches)
	visible = false


## Mở sổ; vật chứng ghi gần nhất được chọn sẵn.
func open(state: CaseProgress, case_id := "case_demo_house") -> void:
	_state = state
	var found_ids := state.note_ids(case_id)
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	for i in found_ids.size():
		var id := str(found_ids[i])
		var row := _make_row(id)
		_list.add_child(row)
		_rows[id] = row
	for i in range(found_ids.size(), MIN_ROWS):
		_list.add_child(_make_filler())
	_count.text = tr("%d ghi chú") % found_ids.size()
	var has_any := not found_ids.is_empty()
	_empty.visible = not has_any
	_detail.visible = has_any
	visible = true
	_scroll.scroll_vertical = 0
	if has_any:
		var latest := found_ids[found_ids.size() - 1]
		if not state.found_clues.is_empty() and state.found_clues[-1] in found_ids:
			latest = state.found_clues[-1]
		_select(latest, false)
		(_rows[latest] as Button).grab_focus()
		_scroll.ensure_control_visible.call_deferred(_rows[latest])
	_play_open()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _on_dim_input(event: InputEvent) -> void:
	# Chạm ra ngoài cuốn sổ thì gấp sổ lại.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close()


# --- Trang trái: danh sách ----------------------------------------------------------

func _make_row(id: String) -> Button:
	var row := Button.new()
	row.toggle_mode = true
	row.button_group = _group
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var number := int(ClueDatabase.get_clue(id).get("no", 0))
	row.text = ("%d.  " % number if number > 0 else "•  ") + CaseProgress.card_label(id)
	if _state.pins.has(id):
		row.text += "  (trên bảng)"
	row.clip_text = true
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	row.add_theme_font_size_override("font_size", 34)
	row.add_theme_stylebox_override("normal", _row_style(Color(0, 0, 0, 0)))
	row.add_theme_stylebox_override("hover", _row_style(HOVER))
	row.add_theme_stylebox_override("pressed", _row_style(HIGHLIGHT))
	row.add_theme_stylebox_override("hover_pressed", _row_style(HIGHLIGHT))
	row.add_theme_stylebox_override("focus", _row_style(HOVER))
	row.pressed.connect(_select.bind(id))
	row.focus_entered.connect(_select.bind(id))
	return row


func _make_filler() -> Control:
	var line := Panel.new()
	line.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_stylebox_override("panel", _row_style(Color(0, 0, 0, 0)))
	return line


## Một dòng kẻ ngang ở đáy; `fill` là màu nền (dạ quang khi được chọn).
func _row_style(fill: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_width_bottom = 2
	s.border_color = RULE
	s.set_corner_radius_all(4)
	s.content_margin_left = 10
	s.content_margin_right = 6
	return s


# --- Trang phải: chi tiết -----------------------------------------------------------

func _select(id: String, animate := true) -> void:
	var row := _rows.get(id) as Button
	if row != null:
		row.set_pressed_no_signal(true)
	var card := CaseProgress.card_info(id)
	_title.text = str(card.get("name", id))
	var description := str(card.get("description", ""))
	_description.text = description
	_description.visible = not description.is_empty()
	var area := str(card.get("area", ""))
	_area.text = area if id.begins_with("who_") else tr("Tìm thấy ở: %s") % area
	_area_box.visible = not area.is_empty()
	_stamp.text = str(card.get("header", ""))
	if animate:
		if _detail_tween != null and _detail_tween.is_valid():
			_detail_tween.kill()
		_detail.modulate.a = 0.0
		_detail_tween = create_tween()
		_detail_tween.tween_property(_detail, "modulate:a", 1.0, 0.16)
	else:
		_detail.modulate.a = 1.0


# --- Hiệu ứng và vẽ --------------------------------------------------------------------

func _play_open() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_book.pivot_offset = _book.size / 2.0
	_book.scale = Vector2(0.95, 0.95)
	_book.modulate.a = 0.0
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_book, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_book, "modulate:a", 1.0, 0.14)


## Đường khâu dọc gáy sổ.
func _draw_stitches() -> void:
	var x := _stitches.size.x / 2.0
	var y := 22.0
	while y < _stitches.size.y - 22.0:
		_stitches.draw_line(Vector2(x, y), Vector2(x, y + 11.0), Color(0.82, 0.68, 0.44, 0.75), 2.0)
		y += 20.0
