class_name Note
extends PanelContainer
## Ô chú thích dùng chung (tương tác, kiểm tra / suy diễn, ý tưởng / nhiệm vụ, vật chứng / tài liệu):
## chữ trắng dịu, nét mảnh, nền tối mờ ôm theo nét chữ; đặt ở giữa phía trên màn hình.

const TEXT_COLOR := Color(0.98, 0.98, 0.96, 1.0)
## Nền tối đi theo nét chữ (không phải khung hộp).
const HALO_COLOR := Color(0.03, 0.03, 0.05, 0.6)
const HALO_SIZE := 6
const MAX_WIDTH := 760.0
## Chừa hai bên cho nút giỏ đồ / nút đóng.
const SIDE_ROOM := 260.0

const ITALIC := preload("res://art/fonts/Inter-LightItalic.otf")

var label := Label.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Chữ nghiêng nét mảnh; đủ dấu tiếng Việt.
	label.add_theme_font_override("font", ITALIC)
	# Màn điện thoại thu nhỏ cả khung 1280x720 nên chữ cần to hơn.
	label.add_theme_font_size_override("font_size", 28 if DisplayServer.is_touchscreen_available() else 22)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	label.add_theme_constant_override("outline_size", HALO_SIZE)
	label.add_theme_color_override("font_outline_color", HALO_COLOR)
	# Quầng ngoài rộng và nhạt để viền tối mềm, không gắt.
	label.add_theme_color_override("font_shadow_color", Color(HALO_COLOR, 0.22))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 0)
	label.add_theme_constant_override("shadow_outline_size", HALO_SIZE * 2)
	add_child(label)


## Khung ôm vừa chữ, dài quá thì xuống dòng.
func set_text(text: String) -> void:
	label.text = text
	var width := label.get_theme_font("font").get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	var room := MAX_WIDTH
	if is_inside_tree():
		room = minf(MAX_WIDTH, get_viewport_rect().size.x - SIDE_ROOM)
	label.custom_minimum_size.x = minf(width + 8.0, room)
	reset_size()


## Cột chú thích bám giữa mép trên, cách mép `top` pixel.
static func column(top: float) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER_TOP)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.offset_top = top
	col.offset_bottom = top
	col.add_theme_constant_override("separation", 8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return col
