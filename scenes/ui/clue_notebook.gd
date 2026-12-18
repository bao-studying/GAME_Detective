class_name ClueNotebook
extends CanvasLayer
## Sổ manh mối (kiểu A – sổ tay thám tử): giấy ố vàng, chữ mực nâu. Hiện danh sách manh mối đã nhặt.

signal closed

const INK := Color(0.231, 0.165, 0.102, 1)
const INK_SOFT := Color(0.353, 0.275, 0.188, 1)
const INK_ACCENT := Color(0.541, 0.42, 0.227, 1)
const ENTRY_BG := Color(0.863, 0.796, 0.612, 1)

@onready var _list: VBoxContainer = %ClueList
@onready var _empty: Label = %EmptyLabel
@onready var _count: Label = %CountLabel
@onready var _scroll: ScrollContainer = %Scroll


func _ready() -> void:
	%CloseButton.pressed.connect(close)
	visible = false


## Mở sổ và hiện các manh mối theo thứ tự đã nhặt.
func open(found_ids: Array) -> void:
	for child in _list.get_children():
		child.queue_free()
	for id in found_ids:
		_list.add_child(_make_entry(ClueDatabase.get_clue(str(id)), str(id)))
	_empty.visible = found_ids.is_empty()
	_scroll.visible = not found_ids.is_empty()
	_count.text = tr("%d manh mối") % found_ids.size()
	visible = true
	_scroll.scroll_vertical = 0


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _make_entry(clue: Dictionary, id: String) -> Control:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = ENTRY_BG
	style.set_corner_radius_all(12)
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	# Id lạ (chưa có trong dữ liệu) vẫn hiện được để không mất manh mối đã lưu.
	box.add_child(_make_label(str(clue.get("name", id)), 26, INK))
	var description := str(clue.get("description", ""))
	if not description.is_empty():
		box.add_child(_make_label(description, 20, INK_SOFT, true))
	var area := str(clue.get("area", ""))
	if not area.is_empty():
		box.add_child(_make_label(tr("Tìm thấy ở: %s") % area, 18, INK_ACCENT))
	return panel


func _make_label(text: String, font_size: int, color: Color, wrap: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 0)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 700
	return label
