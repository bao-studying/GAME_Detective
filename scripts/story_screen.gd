class_name StoryScreen
extends ModalPanel
## Trang truyện tranh: các khung ảnh kèm lời dẫn. Tự hiện khi lần đầu đến hiện trường, xem lại từ máy tính.

## Một trang vừa được xem (main lưu game).
signal changed

var _state: CaseProgress


func _ready() -> void:
	super()
	layer = 33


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
	_clear()
	_text("CÂU CHUYỆN ĐÃ XEM", 28, C_STAMP)
	var ids := _state.unlocked_stories()
	if ids.is_empty():
		_text("Chưa có trang nào. Hãy đến hiện trường.")
	for id in ids:
		_button(str(StoryDatabase.get_story(id).get("title", id)), _show_story.bind(id, true))
	_button("Đóng", close)


func _show_story(story_id: String, from_list: bool) -> void:
	_clear()
	var story := StoryDatabase.get_story(story_id)
	_text(str(story.get("title", story_id)), 28, C_STAMP)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	body.add_child(grid)
	for panel in story.get("panels", []):
		grid.add_child(_panel(panel))
	if from_list:
		_button("Quay lại danh sách", func() -> void: _show_list.call_deferred())
	_button("Đóng trang", close)
	_state.see_story(story_id)
	changed.emit()


func _panel(data: Dictionary) -> Control:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := _flat(Color(0.97, 0.94, 0.84))
	style.border_color = C_INK
	style.set_border_width_all(4)
	style.set_corner_radius_all(2)
	style.set_content_margin_all(10)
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
		r.custom_minimum_size = Vector2(0, 180)
		v.add_child(r)
	else:
		var empty := ColorRect.new()
		empty.color = Color(0.55, 0.52, 0.45)
		empty.custom_minimum_size = Vector2(0, 180)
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
	caption.add_theme_font_size_override("font_size", 19)
	caption.add_theme_color_override("font_color", C_INK)
	v.add_child(caption)
	return frame
