class_name ModalPanel
extends CanvasLayer
## Khung chung cho các màn giấy hiện giữa màn hình (hỏi cung, buộc tội): nền tối, tờ giấy cuộn được,
## nút cao tối thiểu 64 px cho màn cảm ứng. Lớp con dựng nội dung vào `body`.

signal closed

const FONT := preload("res://art/fonts/XanhMono-Regular.ttf")
const C_PAPER := Color(0.93, 0.88, 0.73)
const C_INK := Color(0.16, 0.12, 0.09)
const C_STAMP := Color(0.62, 0.12, 0.10)
const C_AMBER := Color(1.0, 0.78, 0.28)

var body: VBoxContainer


func _ready() -> void:
	layer = 32
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 22
	root.theme = theme
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.75)
	root.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 180
	panel.offset_right = -180
	panel.offset_top = 36
	panel.offset_bottom = -36
	panel.add_theme_stylebox_override("panel", _flat(C_PAPER))
	root.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)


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


func _clear() -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()


func _text(text: String, size := 22, color := C_INK) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	body.add_child(l)
	return l


func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 64)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_stylebox_override("normal", _flat(Color(0.86, 0.80, 0.64)))
	b.add_theme_stylebox_override("hover", _flat(Color(0.96, 0.90, 0.72)))
	b.add_theme_stylebox_override("pressed", _flat(C_AMBER))
	b.add_theme_stylebox_override("hover_pressed", _flat(C_AMBER))
	b.add_theme_stylebox_override("disabled", _flat(Color(0.65, 0.62, 0.55)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, C_INK)
	b.pressed.connect(on_press)
	body.add_child(b)
	return b


func _flat(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(8)
	s.border_color = Color(0.55, 0.45, 0.28)
	s.set_border_width_all(2)
	s.set_content_margin_all(16)
	return s
