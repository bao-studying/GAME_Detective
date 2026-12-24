class_name Hud
extends CanvasLayer
## Giao diện chồng lên màn chơi: nút kính mờ chỉ có icon, giỏ đồ, gợi ý phím, thông báo ngắn và joystick ảo (cảm ứng).

## Chữ số và phím dùng font này vì Black Ops One khó đọc ở cỡ nhỏ.
const SMALL_FONT := preload("res://art/fonts/XanhMono-Regular.ttf")

signal bag_pressed
signal pick_pressed
signal use_pressed
signal throw_pressed

@onready var joystick: VirtualJoystick = $UIRoot/Joystick

var _tween: Tween
var _message: PanelContainer
var _message_label: Label
var _hints: HBoxContainer
var _bag_button: Button
var _badge: Label
var _badge_box := StyleBoxFlat.new()
var _pick_button: GlassButton
var _use_button: GlassButton
var _throw_button: GlassButton
var _idea_button: GlassButton
var _idea_text := ""
var _announced := ""
var _hint_key := ""
## Chú thích phía trên: đứng gần thì biết bấm vào sẽ mở / nhặt cái gì.
var _caption: PanelContainer
var _caption_label: Label


func _ready() -> void:
	joystick.visible = DisplayServer.is_touchscreen_available()
	_pick_button = _corner_button("pick", 96, Vector2(24, 24), "Nhặt (F)")
	_use_button = _corner_button("use", 80, Vector2(32, 136), "Dùng (D)")
	_throw_button = _corner_button("throw", 80, Vector2(136, 32), "Ném (G)")
	_idea_button = _corner_button("idea", 64, Vector2(40, 232), "Ý tưởng")
	_pick_button.pressed.connect(pick_pressed.emit)
	_use_button.pressed.connect(use_pressed.emit)
	_throw_button.pressed.connect(throw_pressed.emit)
	_idea_button.pressed.connect(func() -> void: show_message(_idea_text, 7.0))
	_idea_button.visible = false
	set_actions("", "", false)
	_build_bag_button()
	_build_message()
	_build_caption()
	_hints = HBoxContainer.new()
	_hints.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hints.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hints.offset_top = -32
	_hints.offset_bottom = -32
	_hints.add_theme_constant_override("separation", 12)
	_hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$UIRoot.add_child(_hints)


## Nút ở góc dưới phải; `margin` là khoảng cách tới mép phải và mép dưới.
func _corner_button(icon: String, side: float, margin: Vector2, tip: String) -> GlassButton:
	var b := GlassButton.new(icon, side, tip)
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.offset_left = -margin.x - side
	b.offset_right = -margin.x
	b.offset_top = -margin.y - side
	b.offset_bottom = -margin.y
	$UIRoot.add_child(b)
	return b


## Giỏ da cũ đứng một mình ở góc phải trên, kèm chấm số món đang mang.
func _build_bag_button() -> void:
	_bag_button = Button.new()
	_bag_button.name = "BagButton"
	_bag_button.focus_mode = Control.FOCUS_NONE
	_bag_button.tooltip_text = "Túi đồ (B)"
	_bag_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_bag_button.offset_left = -112
	_bag_button.offset_right = -16
	_bag_button.offset_top = 16
	_bag_button.offset_bottom = 112
	for k in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		_bag_button.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	_bag_button.pressed.connect(bag_pressed.emit)
	var icon := SatchelIcon.new()
	icon.position = Vector2(8, 16)
	icon.size = Vector2(80, 80)
	_bag_button.add_child(icon)
	_badge = Label.new()
	_badge.position = Vector2(66, 34)
	_badge.size = Vector2(30, 30)
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_theme_font_override("font", SMALL_FONT)
	_badge.add_theme_font_size_override("font_size", 22)
	_badge.add_theme_constant_override("outline_size", 0)
	_badge_box.set_corner_radius_all(15)
	_badge.add_theme_stylebox_override("normal", _badge_box)
	_bag_button.add_child(_badge)
	$UIRoot.add_child(_bag_button)
	set_bag_count(0, Inventory.CAPACITY)


func _build_message() -> void:
	_message = PanelContainer.new()
	_message.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_message.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message.offset_top = 88
	_message.offset_bottom = 88
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message.add_child(Glass.new(28.0))
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	_message.add_child(margin)
	_message_label = Label.new()
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_label.add_theme_constant_override("outline_size", 6)
	margin.add_child(_message_label)
	_message.modulate.a = 0.0
	$UIRoot.add_child(_message)


func _build_caption() -> void:
	_caption = PanelContainer.new()
	_caption.name = "Caption"
	_caption.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_caption.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_caption.offset_top = 20
	_caption.offset_bottom = 20
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.add_child(Glass.new(28.0))
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	_caption.add_child(margin)
	_caption_label = Label.new()
	_caption_label.add_theme_constant_override("outline_size", 6)
	margin.add_child(_caption_label)
	_caption.modulate.a = 0.0
	$UIRoot.add_child(_caption)


## "" để ẩn.
func set_caption(text: String) -> void:
	_caption.modulate.a = 0.0 if text.is_empty() else 1.0
	if _caption_label.text != text:
		_caption_label.text = text
		_caption.reset_size()


## Lời nhắn mới thì tự hiện một lần; bấm bóng đèn để xem lại.
func announce_idea() -> void:
	if _idea_text != _announced and not _idea_text.is_empty():
		_announced = _idea_text
		show_message(_idea_text, 7.0)


## "" để ẩn bóng đèn.
func set_idea(text: String) -> void:
	_idea_text = text
	_idea_button.visible = not text.is_empty()
	_idea_button.set_state(true)


func set_bag_count(n: int, capacity: int) -> void:
	_badge.text = str(n)
	_badge.visible = n > 0
	var full := n >= capacity
	_badge_box.bg_color = Color(0.85, 0.42, 0.38) if full else GlassButton.CREAM
	_badge.add_theme_color_override("font_color", GlassButton.CREAM if full else Color(0.11, 0.15, 0.2))


## Ẩn cụm nút và gợi ý khi đang ở cảnh cận (ngăn kéo).
func set_controls_visible(shown: bool) -> void:
	for node in [_pick_button, _use_button, _throw_button, _hints, _caption]:
		node.visible = shown
	_idea_button.modulate.a = 1.0 if shown else 0.0
	joystick.modulate.a = 1.0 if shown else 0.0


## Sáng nút theo việc làm được lúc này: `pick` / `use` là tên icon của gợi ý ("" nếu không có gì ở gần).
func set_actions(pick: String, use: String, holding: bool) -> void:
	_pick_button.set_state(not pick.is_empty(), not pick.is_empty())
	_use_button.set_state(not use.is_empty(), not use.is_empty() or holding)
	_throw_button.set_state(false, holding)
	var key := "%s|%s" % [pick, use]
	if _hints == null or key == _hint_key:
		return
	_hint_key = key
	for child in _hints.get_children():
		child.queue_free()
	# Gợi ý phím chỉ cần cho bàn phím; trên cảm ứng các nút tự sáng.
	if DisplayServer.is_touchscreen_available():
		return
	if not pick.is_empty():
		_hints.add_child(_hint_pill("F", pick))
	if not use.is_empty():
		_hints.add_child(_hint_pill("D", use))


func _hint_pill(key: String, icon_name: String) -> Control:
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(Glass.new())
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	pill.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	margin.add_child(row)
	var cap := Label.new()
	cap.text = key
	cap.add_theme_font_override("font", SMALL_FONT)
	cap.add_theme_font_size_override("font_size", 24)
	cap.custom_minimum_size = Vector2(32, 32)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_theme_color_override("font_color", Color(0.11, 0.15, 0.2))
	cap.add_theme_constant_override("outline_size", 0)
	var box := StyleBoxFlat.new()
	box.bg_color = GlassButton.CREAM
	box.set_corner_radius_all(8)
	cap.add_theme_stylebox_override("normal", box)
	row.add_child(cap)
	var icon := TextureRect.new()
	icon.texture = load("res://art/ui/icons/%s.svg" % icon_name)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.custom_minimum_size = Vector2(32, 32)
	icon.modulate = GlassButton.CREAM
	row.add_child(icon)
	return pill


func show_message(text: String, duration: float = 2.5) -> void:
	_message_label.text = text
	var width := _message_label.get_theme_font("font").get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, _message_label.get_theme_font_size("font_size")).x
	_message_label.custom_minimum_size.x = minf(width + 8.0, 720.0)
	_message.reset_size()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_message.modulate.a = 1.0
	_tween = create_tween()
	_tween.tween_interval(duration)
	_tween.tween_property(_message, "modulate:a", 0.0, 0.4)
