class_name InventoryScreen
extends CanvasLayer
## Giỏ đồ: hình túi đeo chéo bên trái, bảy ô đồ bên phải, bấm vào ô để xem mô tả; vật chứng có thể "Bỏ ra khỏi túi".

signal closed
signal drop_requested(item_id: String)
signal hold_requested(item_id: String)

const FONT := preload("res://art/fonts/XanhMono-Regular.ttf")
const C_BG := Color(0.04, 0.07, 0.10)
const C_PANEL := Color(0.07, 0.11, 0.15)
const C_CARD := Color(0.10, 0.16, 0.21)
const C_SEL := Color(0.20, 0.17, 0.08)
const C_AMBER := Color(1.0, 0.78, 0.28)
const C_TEXT := Color(0.86, 0.90, 0.88)
const C_DIM := Color(0.55, 0.64, 0.66)

var _inv: Inventory
var _selected := -1
var _slots: Array[Button] = []
var _count: Label
var _name: Label
var _desc: Label
var _drop: Button
var _hold: Button
## Id món đang cầm trên tay ("" là tay không).
var held_id := ""


func setup(inv: Inventory) -> void:
	_inv = inv
	_inv.changed.connect(_refresh)


func _ready() -> void:
	layer = 30
	visible = false
	_build_ui()


func open() -> void:
	_selected = -1
	_refresh()
	visible = true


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


func _build_ui() -> void:
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 24
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = theme
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.72)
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

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "TÚI ĐEO CHÉO"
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

	# Trái: hình túi và số đồ đang mang.
	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(300, 0)
	left.add_theme_stylebox_override("panel", _box(C_PANEL, 14))
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_child(lv)
	var icon := SatchelIcon.new()
	icon.custom_minimum_size = Vector2(240, 240)
	lv.add_child(icon)
	_count = Label.new()
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.add_theme_font_size_override("font_size", 30)
	_count.add_theme_color_override("font_color", C_AMBER)
	lv.add_child(_count)

	# Phải: lưới 7 ô + mô tả.
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_stylebox_override("panel", _box(C_PANEL, 14))
	body.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 14)
	right.add_child(rv)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	rv.add_child(grid)
	for i in Inventory.CAPACITY:
		var b := Button.new()
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(150, 130)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_stylebox_override("normal", _box(C_CARD, 10, Color(0.2, 0.3, 0.36), 2))
		b.add_theme_stylebox_override("hover", _box(C_CARD.lightened(0.1), 10, C_AMBER, 2))
		b.add_theme_stylebox_override("pressed", _box(C_SEL, 10, C_AMBER, 3))
		b.add_theme_stylebox_override("hover_pressed", _box(C_SEL, 10, C_AMBER, 3))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.add_theme_color_override("font_color", C_TEXT)
		b.add_theme_color_override("font_pressed_color", C_AMBER)
		b.pressed.connect(_select.bind(i))
		grid.add_child(b)
		_slots.append(b)
	rv.add_child(HSeparator.new())
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 30)
	_name.add_theme_color_override("font_color", C_AMBER)
	rv.add_child(_name)
	_desc = Label.new()
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_desc.add_theme_color_override("font_color", C_TEXT)
	rv.add_child(_desc)
	_hold = _button("Cầm trên tay", true)
	_hold.custom_minimum_size = Vector2(0, 64)
	_hold.pressed.connect(_on_hold)
	rv.add_child(_hold)
	_drop = _button("Bỏ ra khỏi túi", false)
	_drop.custom_minimum_size = Vector2(0, 56)
	_drop.pressed.connect(_on_drop)
	rv.add_child(_drop)


func _refresh() -> void:
	if _inv == null or _slots.is_empty():
		return
	_count.text = "%d / %d món" % [_inv.count(), Inventory.CAPACITY]
	if _selected >= _inv.count():
		_selected = -1
	for i in _slots.size():
		var b := _slots[i]
		b.set_pressed_no_signal(i == _selected)
		b.disabled = i >= _inv.count()
		if i < _inv.count():
			var it := _inv.items[i]
			b.text = ("Vật chứng #%d\n%s" % [it.get("no", 0), it["name"]]) if it["kind"] == "clue" else "Công cụ\n%s" % it["name"]
		else:
			b.text = "(trống)"
	var has := _selected >= 0
	_name.text = _inv.items[_selected]["name"] if has else "Chọn một món để xem"
	_desc.text = str(_inv.items[_selected].get("desc", "")) if has else ""
	_drop.visible = has and _inv.items[_selected]["kind"] == "clue"
	_hold.visible = has
	if has:
		_hold.text = "Cất lại vào giỏ" if _inv.items[_selected]["id"] == held_id else "Cầm trên tay"


func _select(i: int) -> void:
	_selected = i
	_refresh()


func _on_hold() -> void:
	if _selected >= 0 and _selected < _inv.count():
		var id := str(_inv.items[_selected]["id"])
		hold_requested.emit("" if id == held_id else id)
		close()


func _on_drop() -> void:
	if _selected >= 0 and _selected < _inv.count():
		drop_requested.emit(str(_inv.items[_selected]["id"]))


func _button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	var base := C_AMBER if primary else C_CARD
	var fg := Color(0.1, 0.07, 0.02) if primary else C_TEXT
	b.add_theme_stylebox_override("normal", _box(base, 12, C_AMBER, 2))
	b.add_theme_stylebox_override("hover", _box(base.lightened(0.15), 12, C_AMBER, 2))
	b.add_theme_stylebox_override("pressed", _box(base.darkened(0.15), 12, C_AMBER, 2))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, fg)
	return b


func _box(color: Color, radius: int, border := Color(0, 0, 0, 0), border_w := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(border_w)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s
