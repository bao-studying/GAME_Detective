class_name Hud
extends CanvasLayer
## Giao diện chồng lên màn chơi: thông báo ngắn và joystick ảo (chỉ hiện trên thiết bị cảm ứng).

signal notebook_pressed
signal flashlight_pressed
signal bag_pressed

@onready var joystick: VirtualJoystick = $UIRoot/Joystick
@onready var message_label: Label = $UIRoot/MessageLabel
@onready var notebook_button: Button = $UIRoot/NotebookButton
@onready var flashlight_button: Button = $UIRoot/FlashlightButton

var _tween: Tween
var _hint_label: Label
var _bag_button: Button
var _idea_button: Button
var _idea_text := ""
var _announced := ""


func _ready() -> void:
	message_label.modulate.a = 0.0
	joystick.visible = DisplayServer.is_touchscreen_available()
	notebook_button.pressed.connect(notebook_pressed.emit)
	flashlight_button.pressed.connect(flashlight_pressed.emit)
	_build_bag_button()
	_build_idea_button()
	_hint_label = Label.new()
	_hint_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_label.offset_left = -360
	_hint_label.offset_right = 360
	_hint_label.offset_top = -170
	_hint_label.offset_bottom = -80
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_hint_label.add_theme_font_size_override("font_size", 26)
	_hint_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.78))
	_hint_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03))
	_hint_label.add_theme_constant_override("outline_size", 10)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$UIRoot.add_child(_hint_label)


## Bóng đèn "ý tưởng" ở góc dưới phải, chỉ hiện khi có gợi ý.
func _build_idea_button() -> void:
	_idea_button = Button.new()
	_idea_button.name = "IdeaButton"
	_idea_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_idea_button.offset_left = -96
	_idea_button.offset_right = -16
	_idea_button.offset_top = -96
	_idea_button.offset_bottom = -16
	_idea_button.visible = false
	_idea_button.pressed.connect(func() -> void: show_message(_idea_text, 7.0))
	var icon := BulbIcon.new()
	icon.position = Vector2(10, 10)
	icon.size = Vector2(60, 60)
	_idea_button.add_child(icon)
	$UIRoot.add_child(_idea_button)
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Lời nhắn mới thì tự hiện một lần; bấm bóng đèn để xem lại.
func announce_idea() -> void:
	if _idea_text != _announced and not _idea_text.is_empty():
		_announced = _idea_text
		show_message(_idea_text, 7.0)


## "" để ẩn bóng đèn.
func set_idea(text: String) -> void:
	_idea_text = text
	_idea_button.visible = not text.is_empty()
	_idea_button.tooltip_text = text


## Nút túi đeo chéo (góc phải, dưới nút Sổ tay), kèm số món đang mang.
func _build_bag_button() -> void:
	_bag_button = Button.new()
	_bag_button.name = "BagButton"
	_bag_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_bag_button.offset_left = -184
	_bag_button.offset_right = -16
	_bag_button.offset_top = 92
	_bag_button.offset_bottom = 156
	_bag_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bag_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bag_button.pressed.connect(bag_pressed.emit)
	var icon := SatchelIcon.new()
	icon.position = Vector2(10, 6)
	icon.size = Vector2(52, 52)
	_bag_button.add_child(icon)
	$UIRoot.add_child(_bag_button)
	set_bag_count(0, Inventory.CAPACITY)


func set_bag_count(n: int, capacity: int) -> void:
	_bag_button.text = "Túi %d/%d" % [n, capacity]


## Gợi ý phím gần vật có thể nhặt/tương tác ("" để ẩn).
func set_hint(text: String) -> void:
	_hint_label.text = text


## Nút đèn pin chỉ hiện sau khi nhặt được đèn.
func show_flashlight_button(shown: bool) -> void:
	flashlight_button.visible = shown


## Cập nhật trạng thái nút theo đèn (đèn có thể được bật bằng phím R).
func set_flashlight_on(on: bool) -> void:
	flashlight_button.set_pressed_no_signal(on)


func show_message(text: String, duration: float = 2.5) -> void:
	message_label.text = text
	if _tween != null and _tween.is_valid():
		_tween.kill()
	message_label.modulate.a = 1.0
	_tween = create_tween()
	_tween.tween_interval(duration)
	_tween.tween_property(message_label, "modulate:a", 0.0, 0.4)
