class_name StoryScreen
extends ModalPanel
## Trang truyện tranh: các khung ảnh kèm lời dẫn. Tự hiện khi lần đầu đến hiện trường, xem lại từ máy tính.
## Mỗi truyện là một trang cố định vừa màn hình (không cuộn): đóng bằng dấu X hoặc bấm ra ngoài trang.

## Một trang vừa được xem (main lưu game).
signal changed

var _state: CaseProgress
## Khung cuộn của ModalPanel (dùng cho danh sách) và trang truyện cố định.
var _list_root: Control
var _page_root: Control
var _page: VBoxContainer
var _press_outside := false


func _ready() -> void:
	super()
	layer = 33
	_list_root = get_child(0) as Control
	_build_page()


func _build_page() -> void:
	_page_root = Control.new()
	_page_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page_root.theme = _list_root.theme
	_page_root.visible = false
	add_child(_page_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.75)
	dim.gui_input.connect(_on_outside_input)
	_page_root.add_child(dim)
	var sheet := PanelContainer.new()
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.offset_left = 80
	sheet.offset_right = -80
	sheet.offset_top = 24
	sheet.offset_bottom = -24
	sheet.add_theme_stylebox_override("panel", _flat(C_PAPER))
	_page_root.add_child(sheet)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation", 10)
	sheet.add_child(_page)


## Đóng khi bấm và nhả ngoài trang (ngón tay đang giữ từ trước không tính).
func _on_outside_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		_press_outside = true
	elif _press_outside:
		_press_outside = false
		close()


## Xem một trang.
func open(state: CaseProgress, story_id: String) -> void:
	_state = state
	_show_story(story_id, false)
	visible = true


## Danh sách trang đã mở (xem lại trên máy tính).
func open_list(state: CaseProgress) -> void:
	_state = state
	_show_list()
	visible = true


func _show_list() -> void:
	_page_root.visible = false
	_list_root.visible = true
	_clear()
	_text("CÂU CHUYỆN ĐÃ XEM", 28, C_STAMP)
	var ids := _state.unlocked_stories()
	if ids.is_empty():
		_text("Chưa có trang nào. Hãy đến hiện trường.")
	for id in ids:
		_button(str(StoryDatabase.get_story(id).get("title", id)), _show_story.bind(id, true))
	_button("Đóng", close)


func _show_story(story_id: String, from_list: bool) -> void:
	_list_root.visible = false
	_page_root.visible = true
	_press_outside = false
	for child in _page.get_children():
		_page.remove_child(child)
		child.queue_free()
	var story := StoryDatabase.get_story(story_id)
	_page.add_child(_header(str(story.get("title", story_id)), from_list))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_page.add_child(grid)
	for panel in story.get("panels", []):
		grid.add_child(_panel(panel))
	_state.see_story(story_id)
	changed.emit()


## Hàng trên cùng: nút quay lại (khi xem từ danh sách), tên trang, dấu X ở góc.
func _header(title: String, from_list: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	if from_list:
		row.add_child(_header_button("<", func() -> void: _show_list.call_deferred()))
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", C_STAMP)
	row.add_child(label)
	row.add_child(_header_button("X", close))
	return row


func _header_button(text: String, on_press: Callable) -> Button:
	var b := _button(text, on_press)
	body.remove_child(b)
	b.custom_minimum_size = Vector2(72, 64)
	b.add_theme_font_size_override("font_size", 30)
	return b


func _panel(data: Dictionary) -> Control:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := _flat(Color(0.97, 0.94, 0.84))
	style.border_color = C_INK
	style.set_border_width_all(4)
	style.set_corner_radius_all(2)
	style.set_content_margin_all(8)
	frame.add_theme_stylebox_override("panel", style)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	frame.add_child(v)
	var image := str(data.get("image", ""))
	if not image.is_empty() and ResourceLoader.exists(image):
		var r := TextureRect.new()
		r.texture = load(image)
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		r.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(r)
	else:
		var empty := ColorRect.new()
		empty.color = Color(0.55, 0.52, 0.45)
		empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(empty)
		var note := Label.new()
		note.text = "(chờ ảnh)"
		note.set_anchors_preset(Control.PRESET_FULL_RECT)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.add_child(note)
	var caption := Label.new()
	caption.text = str(data.get("caption", ""))
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_font_size_override("font_size", 18)
	caption.add_theme_color_override("font_color", C_INK)
	v.add_child(caption)
	return frame
