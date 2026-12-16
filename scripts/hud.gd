class_name Hud
extends CanvasLayer
## Giao diện chồng lên màn chơi: thông báo ngắn và joystick ảo (chỉ hiện trên thiết bị cảm ứng).

@onready var joystick: VirtualJoystick = $UIRoot/Joystick
@onready var message_label: Label = $UIRoot/MessageLabel

var _tween: Tween


func _ready() -> void:
	message_label.modulate.a = 0.0
	joystick.visible = DisplayServer.is_touchscreen_available()


func show_message(text: String, duration: float = 2.5) -> void:
	message_label.text = text
	if _tween != null and _tween.is_valid():
		_tween.kill()
	message_label.modulate.a = 1.0
	_tween = create_tween()
	_tween.tween_interval(duration)
	_tween.tween_property(message_label, "modulate:a", 0.0, 0.4)
