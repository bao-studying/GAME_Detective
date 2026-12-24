class_name GlassButton
extends Button
## Nút tròn chỉ có icon trên nền kính mờ. `set_state` quyết định sáng (dùng được ngay) hay mờ.

const AMBER := Color(0.949, 0.722, 0.294)
const CREAM := Color(0.957, 0.922, 0.851)
const INK := Color(0.11, 0.153, 0.2)

var _glass: Glass
var _icon: TextureRect


func _init(icon_name: String, side: float, tip: String) -> void:
	custom_minimum_size = Vector2(side, side)
	size = custom_minimum_size
	tooltip_text = tip
	focus_mode = Control.FOCUS_NONE
	for k in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())
	_glass = Glass.new()
	_glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_glass)
	_icon = TextureRect.new()
	_icon.texture = load("res://art/ui/icons/%s.svg" % icon_name)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	for edge in [["left", 0.26], ["top", 0.26], ["right", -0.26], ["bottom", -0.26]]:
		_icon.set("offset_" + edge[0], side * edge[1])
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.modulate = CREAM
	add_child(_icon)
	button_down.connect(func() -> void: scale = Vector2(0.92, 0.92))
	button_up.connect(func() -> void: scale = Vector2.ONE)
	pivot_offset = custom_minimum_size / 2.0


func set_state(lit: bool, available := true) -> void:
	_glass.set_lit(lit)
	_icon.modulate = INK if lit else CREAM
	modulate.a = 1.0 if available else 0.55
