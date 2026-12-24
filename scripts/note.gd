class_name Note
extends PanelContainer
## Ô chú thích dùng chung (tương tác, kiểm tra / suy diễn, ý tưởng / nhiệm vụ, vật chứng / tài liệu):
## chữ trắng dịu, không viền, nền hơi tối; đặt ở giữa phía trên màn hình.

const TEXT_COLOR := Color(0.96, 0.96, 0.94, 0.92)
const BG_COLOR := Color(0.04, 0.05, 0.07, 0.62)
const MAX_WIDTH := 760.0
## Chừa hai bên cho nút giỏ đồ / nút đóng.
const SIDE_ROOM := 260.0

const ITALIC := preload("res://art/fonts/OpenSans-Italic.ttf")

var label := Label.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box := StyleBoxFlat.new()
	box.bg_color = BG_COLOR
	box.set_corner_radius_all(16)
	box.content_margin_left = 20
	box.content_margin_right = 20
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	add_theme_stylebox_override("panel", box)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Chữ nghiêng, nét vừa (theo ảnh mẫu của chủ dự án); đủ dấu tiếng Việt.
	var font := FontVariation.new()
	font.base_font = ITALIC
	font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 500}
	label.add_theme_font_override("font", font)
	# Màn điện thoại thu nhỏ cả khung 1280x720 nên chữ cần to hơn.
	label.add_theme_font_size_override("font_size", 28 if DisplayServer.is_touchscreen_available() else 22)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	label.add_theme_constant_override("outline_size", 0)
	label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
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
