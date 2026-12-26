class_name MainMenu
extends CanvasLayer
## Trang đầu khi mở game, vẽ chồng lên cảnh văn phòng 3D. Logic:
## - TIẾP TỤC: chỉ dùng được khi đã có file lưu; vào văn phòng với tiến trình đã lưu.
## - TRÒ CHƠI MỚI: nếu đã có file lưu thì hỏi xác nhận (sẽ xoá tiến trình cũ) rồi mới bắt đầu lại.
## - TÙY CHỌN: chất lượng hình ảnh, độ nhạy xoay camera, âm lượng (lưu lại).
## - HƯỚNG DẪN: điều khiển và mục tiêu.
## - THOÁT: đóng game (ẩn trên bản web vì trình duyệt không cho tự đóng tab).

signal continue_pressed
signal new_game_pressed

const FONT := preload("res://art/fonts/Lora-Bold.ttf")
const BODY := preload("res://art/fonts/XanhMono-Regular.ttf")
const C_GOLD := Color(1.0, 0.82, 0.38)
const C_CREAM := Color(0.97, 0.92, 0.80)
const C_PANEL := Color(0.05, 0.07, 0.10, 0.96)
const C_TEXT := Color(0.88, 0.9, 0.86)
const C_DIM := Color(0.6, 0.66, 0.66)

@export var title_top := "THÁM VỤ"
@export var title_main := "TỬ ÁN"

var _items: VBoxContainer
var _continue_btn: Button
var _overlay: Control
var _panel_box: VBoxContainer
var _theme: Theme


func _ready() -> void:
	layer = 50
	_theme = Theme.new()
	_theme.default_font = FONT
	_theme.default_font_size = 26
	_build()


func refresh() -> void:
	var has_save := SaveManager.has_save()
	_continue_btn.disabled = not has_save
	_continue_btn.focus_mode = Control.FOCUS_ALL if has_save else Control.FOCUS_NONE
	_close_panel()


func open() -> void:
	visible = true
	refresh()
	for b in _items.get_children():
		if b is Button and not (b as Button).disabled:
			(b as Button).grab_focus()
			break


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = _theme
	add_child(root)

	# Lớp tối dần từ trái sang phải để chữ nổi trên nền văn phòng.
	var grad := Gradient.new()
	grad.set_color(0, Color(0.02, 0.015, 0.01, 0.88))
	grad.set_color(1, Color(0.02, 0.015, 0.01, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0.5)
	gt.fill_to = Vector2(1, 0.5)
	var shade := TextureRect.new()
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.anchor_right = 0.62
	shade.offset_right = 0
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)

	var col := VBoxContainer.new()
	col.position = Vector2(64, 56)
	col.custom_minimum_size = Vector2(430, 0)
	col.add_theme_constant_override("separation", 0)
	root.add_child(col)

	var t1 := Label.new()
	t1.text = title_top
	t1.add_theme_font_size_override("font_size", 46)
	t1.add_theme_color_override("font_color", C_CREAM)
	t1.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.02))
	t1.add_theme_constant_override("outline_size", 8)
	col.add_child(t1)
	var t2 := Label.new()
	t2.text = title_main
	t2.add_theme_font_size_override("font_size", 92)
	t2.add_theme_color_override("font_color", C_GOLD)
	t2.add_theme_color_override("font_outline_color", Color(0.35, 0.16, 0.02))
	t2.add_theme_constant_override("outline_size", 12)
	col.add_child(t2)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 34)
	col.add_child(gap)

	_items = VBoxContainer.new()
	_items.add_theme_constant_override("separation", 4)
	col.add_child(_items)
	_continue_btn = _menu_button("TIẾP TỤC")
	_continue_btn.add_child(_DocIcon.new())
	_continue_btn.pressed.connect(func() -> void: continue_pressed.emit())
	_menu_button("TRÒ CHƠI MỚI").pressed.connect(_on_new_game)
	_menu_button("TÙY CHỌN").pressed.connect(_show_options)
	_menu_button("HƯỚNG DẪN").pressed.connect(_show_guide)
	if not OS.has_feature("web"):
		_menu_button("THOÁT").pressed.connect(func() -> void: get_tree().quit())

	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	_overlay.theme = _theme
	add_child(_overlay)


func _menu_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(400, 68)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size", 34)
	b.add_theme_color_override("font_color", C_CREAM)
	b.add_theme_color_override("font_hover_color", C_GOLD)
	b.add_theme_color_override("font_focus_color", C_GOLD)
	b.add_theme_color_override("font_pressed_color", C_GOLD)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.32))
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	var bar := StyleBoxFlat.new()
	bar.bg_color = Color(1.0, 0.8, 0.3, 0.16)
	bar.border_color = C_GOLD
	bar.border_width_top = 2
	bar.border_width_bottom = 2
	for k in ["hover", "focus", "pressed"]:
		b.add_theme_stylebox_override(k, bar)
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			b.grab_focus())
	_items.add_child(b)
	return b


# --- Trò chơi mới -------------------------------------------------------------------

func _on_new_game() -> void:
	if not SaveManager.has_save():
		new_game_pressed.emit()
		return
	_open_panel("Bắt đầu lại?")
	_text("Bạn đã có một tiến trình được lưu. Bắt đầu trò chơi mới sẽ xoá toàn bộ tiến trình đó (vật chứng, suy luận, hồ sơ). Không thể hoàn tác.")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_panel_box.add_child(row)
	var back := _panel_button("Giữ tiến trình cũ", false)
	back.pressed.connect(_close_panel)
	row.add_child(back)
	var ok := _panel_button("Xoá và chơi mới", true)
	ok.pressed.connect(func() -> void:
		_close_panel()
		new_game_pressed.emit())
	row.add_child(ok)
	back.grab_focus()


# --- Tuỳ chọn -------------------------------------------------------------------------

func _show_options() -> void:
	GameSettings.ensure_loaded()
	_open_panel("Tùy chọn")
	_label("Chất lượng hình ảnh")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_panel_box.add_child(row)
	var names := ["Tự động", "Thấp", "Vừa", "Cao"]
	var btns: Array[Button] = []
	for i in names.size():
		var b := _panel_button(names[i], false)
		b.toggle_mode = true
		b.button_pressed = i == GameSettings.quality
		b.pressed.connect(func() -> void:
			GameSettings.quality = i
			GameSettings.save_settings()
			GameSettings.apply(get_viewport())
			for j in btns.size():
				btns[j].set_pressed_no_signal(j == i))
		row.add_child(b)
		btns.append(b)
	_text("Thấp hơn thì nhẹ máy hơn nhưng hình hơi mờ. Tự động: điện thoại 75%, máy tính 100%.")
	_slider("Độ nhạy xoay camera", 0.5, 2.0, GameSettings.look, func(v: float) -> void:
		GameSettings.look = v
		GameSettings.save_settings(), "x%.1f")
	_slider("Âm lượng", 0.0, 1.0, GameSettings.volume, func(v: float) -> void:
		GameSettings.volume = v
		GameSettings.save_settings()
		GameSettings.apply(get_viewport()), "%d%%", 100.0)
	_fullscreen_option()
	var back := _panel_button("Quay lại", true)
	back.pressed.connect(_close_panel)
	_panel_box.add_child(back)
	btns[GameSettings.quality].grab_focus()


func _fullscreen_option() -> void:
	_label("Toàn màn hình")
	if not Fullscreen.supported():
		_text(Fullscreen.UNSUPPORTED)
		return
	var on := [Fullscreen.is_on()]
	var b := _panel_button("", false)
	var caption := func() -> void: b.text = "Tắt toàn màn hình" if on[0] else "Bật toàn màn hình"
	caption.call()
	b.pressed.connect(func() -> void:
		Fullscreen.toggle()
		# Trình duyệt đổi chế độ chậm một nhịp nên đổi chữ theo ý vừa bấm.
		on[0] = not on[0]
		caption.call())
	_panel_box.add_child(b)


func _slider(title: String, lo: float, hi: float, val: float, on_change: Callable, fmt: String, mult := 1.0) -> void:
	var head := HBoxContainer.new()
	_panel_box.add_child(head)
	var l := Label.new()
	l.text = title
	l.add_theme_font_override("font", BODY)
	l.add_theme_color_override("font_color", C_GOLD)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(l)
	var v := Label.new()
	v.add_theme_font_override("font", BODY)
	v.add_theme_color_override("font_color", C_TEXT)
	v.text = fmt % (val * mult)
	head.add_child(v)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05 if hi <= 2.0 else 0.01
	s.value = val
	s.custom_minimum_size = Vector2(0, 36)
	s.value_changed.connect(func(x: float) -> void:
		v.text = fmt % (x * mult)
		on_change.call(x))
	_panel_box.add_child(s)


# --- Hướng dẫn ------------------------------------------------------------------------

func _show_guide() -> void:
	_open_panel("Hướng dẫn")
	_label("Mục tiêu")
	_text("Nhận vụ ở máy tính, đến hiện trường khám xét, mang theo sổ tay (ngăn kéo bàn) thì mới ghi lại được phát hiện. Về văn phòng dán các ghi chú lên bảng, kéo từ ghim đỏ sang thẻ khác để đối chiếu, điền hồ sơ vụ án rồi buộc tội. Muốn hỏi ai: mở máy tính, vào Mail công an, viết họ tên người cần triệu tập rồi chờ công an trả lời.")
	_label("Máy tính / bàn phím")
	_text("Mũi tên: di chuyển.  Q E: xoay.  W S: nhìn lên xuống.  F: nhặt đồ, ghi chép vật chứng.  D: tương tác (máy tính, bảng liên kết, công tắc).  R: đèn pin.  V: đổi góc nhìn.  J: sổ manh mối.  B: túi đồ.")
	_label("Điện thoại (màn hình nằm ngang)")
	_text("Chạm nửa trái màn hình: joystick di chuyển. Kéo ngón tay ở nửa phải: xoay camera. Đứng gần đồ vật rồi bấm nút Nhặt / Dùng ở góc phải dưới; nút Túi ở góc phải trên. Sổ tay nằm trong ngăn kéo bàn ở văn phòng.")
	var back := _panel_button("Quay lại", true)
	back.pressed.connect(_close_panel)
	_panel_box.add_child(back)
	back.grab_focus()


# --- Khung phụ ------------------------------------------------------------------------

func _open_panel(title: String) -> void:
	for c in _overlay.get_children():
		c.queue_free()
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.6)
	_overlay.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(760, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_PANEL
	sb.set_corner_radius_all(20)
	sb.border_color = C_GOLD
	sb.set_border_width_all(3)
	for k in ["left", "right", "top", "bottom"]:
		sb.set("content_margin_" + k, 26)
	panel.add_theme_stylebox_override("panel", sb)
	_overlay.add_child(panel)
	_panel_box = VBoxContainer.new()
	_panel_box.add_theme_constant_override("separation", 12)
	panel.add_child(_panel_box)
	var h := Label.new()
	h.text = title.to_upper()
	h.add_theme_font_size_override("font_size", 36)
	h.add_theme_color_override("font_color", C_GOLD)
	_panel_box.add_child(h)
	_overlay.visible = true
	_items.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for b in _items.get_children():
		if b is Button:
			(b as Button).focus_mode = Control.FOCUS_NONE
			(b as Button).mouse_filter = Control.MOUSE_FILTER_IGNORE


func _close_panel() -> void:
	if _overlay == null or not _overlay.visible:
		return
	_overlay.visible = false
	for c in _overlay.get_children():
		c.queue_free()
	for b in _items.get_children():
		if b is Button:
			(b as Button).mouse_filter = Control.MOUSE_FILTER_STOP
			(b as Button).focus_mode = Control.FOCUS_NONE if (b as Button).disabled else Control.FOCUS_ALL
	for b in _items.get_children():
		if b is Button and not (b as Button).disabled:
			(b as Button).grab_focus()
			break


func _text(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", BODY)
	l.add_theme_font_size_override("font_size", 21)
	l.add_theme_color_override("font_color", C_TEXT)
	_panel_box.add_child(l)


func _label(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", C_GOLD)
	_panel_box.add_child(l)


func _panel_button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 54)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var base := C_GOLD if primary else Color(0.14, 0.2, 0.26)
	var fg := Color(0.12, 0.08, 0.02) if primary else C_CREAM
	for k in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = base.lightened(0.12) if k in ["hover", "focus"] else base
		s.set_corner_radius_all(12)
		s.border_color = C_GOLD
		s.set_border_width_all(2)
		b.add_theme_stylebox_override(k, s)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, fg)
	return b


## Biểu tượng tờ giấy nhỏ cạnh nút TIẾP TỤC (có file lưu).
class _DocIcon extends Control:
	func _ready() -> void:
		set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		custom_minimum_size = Vector2(26, 34)
		size = Vector2(26, 34)
		position = Vector2(400 - 56, 17)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Color(1.0, 0.82, 0.38) if not (get_parent() as Button).disabled else Color(1, 1, 1, 0.3)
		draw_rect(Rect2(2, 1, 22, 31), c, false, 2.5)
		for i in 3:
			draw_line(Vector2(7, 11 + i * 7), Vector2(19, 11 + i * 7), c, 2.0)
