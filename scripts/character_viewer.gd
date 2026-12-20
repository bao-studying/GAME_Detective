extends Node3D
## Trình xem và tinh chỉnh nhân vật thám tử (DetectiveModel) ngay trong Godot hoặc bản web.
## Kéo chuột (hoặc một ngón tay) để xoay, lăn chuột để phóng to/thu nhỏ. Bảng bên phải chọn tư thế
## (đứng, chạy, nhặt đồ, khám xét, đèn pin), đổi tỉ lệ đầu và màu từng bộ phận; nút cuối bảng sao chép
## các giá trị đã đổi để dán vào detective_model.gd. Mỗi lần đổi, mô hình được dựng lại từ đầu bằng chính
## mã của DetectiveModel nên thứ nhìn thấy ở đây giống hệt trong game.
## Chạy thử: mở scenes/dev/character_viewer.tscn rồi nhấn F6.

const COLOR_FIELDS := [
	["skin_color", "Da"],
	["hair_color", "Tóc, lông mày"],
	["cap_color", "Mũ"],
	["cap_dark_color", "Mũ (lưỡi trai, đường may)"],
	["shirt_color", "Sơ mi"],
	["shirt_shade_color", "Sơ mi (cổ tay xắn)"],
	["vest_color", "Áo len vest"],
	["vest_dark_color", "Áo len (viền cổ, gấu)"],
	["pants_color", "Quần"],
	["pants_cuff_color", "Gấu quần xắn"],
	["sock_color", "Tất"],
	["shoe_color", "Bốt"],
	["sole_color", "Đế bốt"],
	["lace_color", "Dây buộc giày"],
	["leather_color", "Da (dây đeo, nắp túi)"],
	["bag_color", "Thân túi"],
	["brass_color", "Khoá, vòng đồng"],
	["flashlight_color", "Thân đèn pin"],
	["iris_color", "Tròng mắt"],
	["mouth_color", "Miệng"],
]

const VIEWS := {
	"Toàn thân": [Vector3(0.0, 0.85, 0.0), 4.6],
	"Thân trên": [Vector3(0.0, 1.2, 0.0), 2.3],
	"Mặt": [Vector3(0.0, 1.56, 0.0), 1.05],
}

var _rig: CharacterBody3D
var _model: DetectiveModel
var _values := {}
var _defaults := {}

var _run := false
var _run_speed := 5.0
var _flash := false

var _camera: Camera3D
var _target := Vector3(0.0, 0.85, 0.0)
var _yaw := 0.55
var _pitch := 0.18
var _dist := 4.6
var _auto_rotate := false

var _rebuild_timer: Timer
var _panel: PanelContainer
var _output: TextEdit
var _sun: DirectionalLight3D
var _env: Environment
var _color_buttons := {}
var _head_slider: HSlider
var _head_label: Label


func _ready() -> void:
	_read_defaults()
	_build_world()
	_build_ui()
	_rebuild()


func _read_defaults() -> void:
	var probe := DetectiveModel.new()
	_defaults["head_scale"] = probe.head_scale
	for field: Array in COLOR_FIELDS:
		_defaults[field[0]] = probe.get(field[0])
	probe.free()
	_values = _defaults.duplicate()


# --- Thế giới 3D -------------------------------------------------------------

func _build_world() -> void:
	# Ánh sáng và nền lấy theo scenes/main.tscn để nhìn giống trong game.
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.07, 0.095, 0.13)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.62, 0.66, 0.85)
	_env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-55.0, 30.0, 0.0)
	_sun.light_color = Color(0.8, 0.85, 1.0)
	_sun.light_energy = 0.6
	add_child(_sun)

	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = 1.6
	floor_mesh.bottom_radius = 1.6
	floor_mesh.height = 0.04
	floor_mesh.radial_segments = 48
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.16, 0.18, 0.23)
	floor_mat.roughness = 1.0
	floor_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	floor_node.position = Vector3(0.0, -0.02, 0.0)
	floor_node.set_surface_override_material(0, floor_mat)
	add_child(floor_node)

	_rig = CharacterBody3D.new()
	_rig.name = "Rig"
	_rig.set_script(load("res://scripts/viewer_rig.gd"))
	add_child(_rig)

	_camera = Camera3D.new()
	_camera.fov = 32.0
	_camera.current = true
	add_child(_camera)
	_update_camera()

	_rebuild_timer = Timer.new()
	_rebuild_timer.one_shot = true
	_rebuild_timer.wait_time = 0.15
	_rebuild_timer.timeout.connect(_rebuild)
	add_child(_rebuild_timer)


func _rebuild() -> void:
	if _model != null:
		_rig.remove_child(_model)
		_model.free()
	var m := DetectiveModel.new()
	m.name = "Model"
	for key: String in _values:
		m.set(key, _values[key])
	_rig.add_child(m)
	_model = m
	_rig.emit_signal("flashlight_toggled", _flash)


func _schedule_rebuild() -> void:
	_rebuild_timer.start()


func _physics_process(_delta: float) -> void:
	_rig.velocity = Vector3(0.0, 0.0, _run_speed) if _run else Vector3.ZERO


func _process(delta: float) -> void:
	if _auto_rotate:
		_yaw += delta * 0.6
	_update_camera()


func _update_camera() -> void:
	var offset := Vector3(cos(_pitch) * sin(_yaw), sin(_pitch), cos(_pitch) * cos(_yaw)) * _dist
	_camera.position = _target + offset
	_camera.look_at(_target, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_yaw -= event.relative.x * 0.01
		_pitch = clampf(_pitch + event.relative.y * 0.01, -0.5, 1.3)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist = clampf(_dist * 0.9, 0.6, 8.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = clampf(_dist / 0.9, 0.6, 8.0)
	elif event is InputEventMagnifyGesture:
		_dist = clampf(_dist / event.factor, 0.6, 8.0)


# --- Giao diện ---------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font_size = 17
	root.theme = theme
	layer.add_child(root)

	var toggle := Button.new()
	toggle.text = "Ẩn/hiện bảng"
	toggle.position = Vector2(12.0, 12.0)
	toggle.pressed.connect(func() -> void: _panel.visible = not _panel.visible)
	root.add_child(toggle)

	var hint := Label.new()
	hint.text = "Kéo để xoay · lăn chuột để zoom"
	hint.position = Vector2(12.0, 56.0)
	hint.modulate = Color(1.0, 1.0, 1.0, 0.6)
	root.add_child(hint)

	_panel = PanelContainer.new()
	root.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -350.0
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(320.0, 0.0)
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)

	box.add_child(_heading("Tư thế"))
	var pose_row := HFlowContainer.new()
	box.add_child(pose_row)
	pose_row.add_child(_button("Đứng", func() -> void: _run = false))
	pose_row.add_child(_button("Chạy", func() -> void: _run = true))
	pose_row.add_child(_button("Nhặt đồ", func() -> void: _model.play_pick_up()))
	pose_row.add_child(_button("Khám xét", func() -> void: _model.play_inspect()))
	var flash := CheckButton.new()
	flash.text = "Đèn pin"
	flash.toggled.connect(func(on: bool) -> void:
		_flash = on
		_rig.emit_signal("flashlight_toggled", on))
	box.add_child(flash)
	box.add_child(_slider_row("Tốc độ chạy", 0.3, 5.0, _run_speed, 0.1,
			func(v: float) -> void: _run_speed = v))

	box.add_child(_heading("Góc nhìn"))
	var view_row := HFlowContainer.new()
	box.add_child(view_row)
	for view_name: String in VIEWS:
		var cfg: Array = VIEWS[view_name]
		view_row.add_child(_button(view_name, func() -> void:
			_target = cfg[0]
			_dist = cfg[1]))
	var auto := CheckButton.new()
	auto.text = "Tự xoay"
	auto.toggled.connect(func(on: bool) -> void: _auto_rotate = on)
	box.add_child(auto)
	var bright := CheckButton.new()
	bright.text = "Ánh sáng sáng hơn (để soi chi tiết)"
	bright.toggled.connect(_on_bright_toggled)
	box.add_child(bright)

	box.add_child(_heading("Hình dáng"))
	var head_row := _slider_row("Tỉ lệ đầu", 0.8, 1.5, _values["head_scale"], 0.01, _on_head_scale)
	_head_slider = head_row.get_meta("slider")
	_head_label = head_row.get_meta("value_label")
	box.add_child(head_row)
	var head_hint := Label.new()
	head_hint.text = "1,0 là tỉ lệ người lớn (7 đầu); từ 1,2 trở lên ra dáng hoạt hình."
	head_hint.modulate = Color(1.0, 1.0, 1.0, 0.6)
	head_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(head_hint)

	box.add_child(_heading("Màu sắc"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	box.add_child(grid)
	for field: Array in COLOR_FIELDS:
		var label := Label.new()
		label.text = field[1]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		grid.add_child(label)
		var picker := ColorPickerButton.new()
		picker.color = _values[field[0]]
		picker.edit_alpha = false
		picker.custom_minimum_size = Vector2(70.0, 30.0)
		picker.color_changed.connect(_on_color_changed.bind(field[0]))
		grid.add_child(picker)
		_color_buttons[field[0]] = picker

	box.add_child(_heading("Lưu lại"))
	var out_row := HFlowContainer.new()
	box.add_child(out_row)
	out_row.add_child(_button("Sao chép thay đổi", _copy_changes))
	out_row.add_child(_button("Đặt lại tất cả", _reset_all))
	_output = TextEdit.new()
	_output.editable = false
	_output.custom_minimum_size = Vector2(0.0, 130.0)
	_output.placeholder_text = "Các giá trị đã đổi sẽ hiện ở đây."
	box.add_child(_output)


func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.3))
	return label


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	return b


## Hàng nhãn + thanh trượt + giá trị. Trả về hàng, kèm meta "slider" và "value_label".
func _slider_row(text: String, min_v: float, max_v: float, value: float, step: float, on_change: Callable) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(100.0, 0.0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(110.0, 24.0)
	row.add_child(slider)
	var value_label := Label.new()
	value_label.text = "%.2f" % value
	value_label.custom_minimum_size = Vector2(44.0, 0.0)
	row.add_child(value_label)
	slider.value_changed.connect(func(v: float) -> void:
		value_label.text = "%.2f" % v
		on_change.call(v))
	row.set_meta("slider", slider)
	row.set_meta("value_label", value_label)
	return row


# --- Sự kiện ----------------------------------------------------------------

func _on_head_scale(v: float) -> void:
	_values["head_scale"] = v
	_schedule_rebuild()


func _on_color_changed(c: Color, key: String) -> void:
	_values[key] = c
	_schedule_rebuild()


func _on_bright_toggled(on: bool) -> void:
	_env.ambient_light_energy = 1.1 if on else 0.5
	_sun.light_energy = 1.4 if on else 0.6


func _reset_all() -> void:
	_values = _defaults.duplicate()
	_head_slider.set_value_no_signal(_values["head_scale"])
	_head_label.text = "%.2f" % _values["head_scale"]
	for key: String in _color_buttons:
		(_color_buttons[key] as ColorPickerButton).color = _values[key]
	_output.text = ""
	_rebuild()


func _changed_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for key: String in _values:
		if _values[key] == _defaults[key]:
			continue
		if _values[key] is Color:
			var c: Color = _values[key]
			lines.append("@export var %s := Color(%.2f, %.2f, %.2f)" % [key, c.r, c.g, c.b])
		else:
			lines.append("@export var %s := %.2f" % [key, _values[key]])
	return lines


func _copy_changes() -> void:
	var lines := _changed_lines()
	if lines.is_empty():
		_output.text = "Chưa có thay đổi nào."
		return
	var text := "\n".join(lines)
	_output.text = text
	DisplayServer.clipboard_set(text)
