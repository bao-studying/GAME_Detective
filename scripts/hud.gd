class_name Hud
extends CanvasLayer
## Giao diện chồng lên màn chơi: thông báo ngắn và joystick ảo (chỉ hiện trên thiết bị cảm ứng).

signal notebook_pressed
signal flashlight_pressed

@onready var joystick: VirtualJoystick = $UIRoot/Joystick
@onready var message_label: Label = $UIRoot/MessageLabel
@onready var notebook_button: Button = $UIRoot/NotebookButton
@onready var flashlight_button: Button = $UIRoot/FlashlightButton

var _tween: Tween


func _ready() -> void:
	message_label.modulate.a = 0.0
	joystick.visible = DisplayServer.is_touchscreen_available()
	notebook_button.pressed.connect(notebook_pressed.emit)
	flashlight_button.pressed.connect(flashlight_pressed.emit)


## Nút đèn pin chỉ hiện sau khi nhặt được đèn.
func show_flashlight_button(shown: bool) -> void:
	flashlight_button.visible = shown


## Cập nhật trạng thái nút theo đèn (đèn có thể được bật bằng phím F).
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
