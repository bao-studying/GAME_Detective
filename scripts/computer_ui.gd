class_name ComputerUI
extends RefCounted
## Phần dùng chung của giao diện máy tính văn phòng: màu, khung màn hình, nút, nhãn.
## Màn quản lý án (CasesScreen) và hộp thư công an (MailScreen) cùng dựng từ đây.

const MONO := preload("res://art/fonts/XanhMono-Regular.ttf")

const C_SCREEN := Color(0.055, 0.105, 0.150)
const C_PANEL := Color(0.085, 0.150, 0.205)
const C_HEADER := Color(0.135, 0.235, 0.320)
const C_CARD := Color(0.105, 0.180, 0.240)
const C_LINE := Color(0.27, 0.40, 0.49)
const C_TAN := Color(0.78, 0.68, 0.46)
const C_GOLD := Color(0.93, 0.75, 0.37)
const C_TEXT := Color(0.90, 0.92, 0.89)
const C_DIM := Color(0.58, 0.69, 0.74)
const C_RED := Color(0.82, 0.25, 0.20)
const C_GREEN := Color(0.36, 0.86, 0.46)
const C_INK := Color(0.12, 0.09, 0.05)


static func box(bg: Color, border := Color(0, 0, 0, 0), border_w := 0, radius := 4, pad := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


static func label(text: String, size := 18, color := C_TEXT, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Nút phẳng. `gold`: nút chính nền vàng. `icon_kind`: hình vẽ đứng trước chữ.
static func button(text: String, gold := false, icon_kind := "", size := 18) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	var bg := C_GOLD if gold else C_CARD
	var fg := C_INK if gold else C_TEXT
	var edge := C_TAN if gold else C_LINE
	var styles := {"normal": box(bg, edge, 2), "hover": box(bg.lightened(0.12), C_GOLD, 2),
			"pressed": box(bg.darkened(0.15), C_GOLD, 2), "hover_pressed": box(bg.darkened(0.15), C_GOLD, 2),
			"disabled": box(Color(C_CARD, 0.45), Color(C_LINE, 0.4), 1)}
	for key in styles:
		var s: StyleBoxFlat = styles[key]
		if not icon_kind.is_empty():
			s.content_margin_left = 42
		s.content_margin_right = 14
		b.add_theme_stylebox_override(key, s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, fg)
	b.add_theme_color_override("font_disabled_color", Color(C_DIM, 0.6))
	b.add_theme_font_size_override("font_size", size)
	if not icon_kind.is_empty():
		var i := ComputerIcon.new(icon_kind, fg)
		i.anchor_top = 0.5
		i.anchor_bottom = 0.5
		i.offset_left = 12
		i.offset_right = 34
		i.offset_top = -11
		i.offset_bottom = 11
		b.add_child(i)
	return b


## Thanh tác vụ dùng chung cho mọi màn của máy tính: cùng thứ tự, cùng cỡ, cùng chỗ.
## `active`: "cases" hoặc "mail". Trả về {menu, cases, mail, stories, clock} để màn tự nối tín hiệu.
static func build_taskbar(col: VBoxContainer, active: String) -> Dictionary:
	var bar := PanelContainer.new()
	bar.theme = mono_theme()
	bar.add_theme_stylebox_override("panel", box(Color(0.03, 0.06, 0.09), Color(C_TAN, 0.6), 2, 3, 5))
	col.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	var out := {}
	for item in [["menu", "MENU", "grid", 120], ["cases", "Vụ án", "folder", 170],
			["mail", "Mail công an", "mail", 210], ["stories", "Câu chuyện", "book", 190]]:
		var key: String = item[0]
		var b := button(item[1], key == active, item[2])
		b.name = "Tab_%s" % key
		b.custom_minimum_size = Vector2(item[3], 42)
		row.add_child(b)
		out[key] = b
		if key == "menu":
			row.add_child(VSeparator.new())
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	var bars := ComputerIcon.new("signal", C_GREEN)
	bars.custom_minimum_size = Vector2(28, 20)
	bars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bars)
	var clock := label("", 20)
	clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(clock)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(6, 0)
	row.add_child(pad)
	out["clock"] = clock
	return out


## Hàng thẻ con ngay dưới thanh tiêu đề, có đường kẻ ngang bên dưới. `items`: [[khoá, chữ], ...].
static func build_tabs(col: VBoxContainer, items: Array) -> Dictionary:
	var wrap := VBoxContainer.new()
	wrap.theme = mono_theme()
	wrap.add_theme_constant_override("separation", 0)
	col.add_child(wrap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	wrap.add_child(row)
	var out := {}
	for item in items:
		var b := Button.new()
		b.name = "Sub_%s" % item[0]
		b.text = item[1]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 34)
		var on := box(C_TAN, C_TAN, 1, 0, 3)
		var off := box(C_CARD, Color(C_TAN, 0.45), 1, 0, 3)
		var hover := box(C_CARD.lightened(0.12), C_GOLD, 1, 0, 3)
		for s: StyleBoxFlat in [on, off, hover]:
			s.corner_radius_top_left = 8
			s.corner_radius_top_right = 8
			s.content_margin_left = 16
			s.content_margin_right = 16
		b.add_theme_stylebox_override("normal", off)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", on)
		b.add_theme_stylebox_override("hover_pressed", on)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		for k in ["font_color", "font_hover_color"]:
			b.add_theme_color_override(k, C_TEXT)
		for k in ["font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(k, C_INK)
		b.add_theme_font_size_override("font_size", 16)
		row.add_child(b)
		out[item[0]] = b
	var rule := ColorRect.new()
	rule.color = Color(C_TAN, 0.7)
	rule.custom_minimum_size = Vector2(0, 2)
	wrap.add_child(rule)
	return out


static func mono_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = MONO
	theme.default_font_size = 20
	return theme


## Dấu "!" đỏ ở góc nút: có thư mới.
static func set_alert(host: Control, on: bool) -> void:
	set_badge(host, 1 if on else 0)
	var badge := host.get_node("Badge") as Label
	badge.text = "!"
	badge.add_theme_font_size_override("font_size", 17)


## Chấm đỏ có số ở góc trên phải của nút. Số 0 thì ẩn.
static func set_badge(host: Control, count: int) -> void:
	var badge := host.get_node_or_null("Badge") as Label
	if badge == null:
		badge = label("", 13, Color.WHITE)
		badge.name = "Badge"
		badge.add_theme_stylebox_override("normal", box(C_RED, Color(0, 0, 0, 0), 0, 11, 2))
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.anchor_left = 1.0
		badge.anchor_right = 1.0
		badge.offset_left = -14
		badge.offset_right = 8
		badge.offset_top = -9
		badge.offset_bottom = 13
		host.add_child(badge)
	badge.text = str(count)
	badge.visible = count > 0


## Cả chiếc máy tính: nền tối, vỏ màn hình, cằm máy. Trả về cột nội dung bên trong màn hình.
static func build_monitor(root: Control) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.5)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	var casing := PanelContainer.new()
	casing.set_anchors_preset(Control.PRESET_FULL_RECT)
	casing.offset_left = 44
	casing.offset_right = -44
	casing.offset_top = 8
	casing.offset_bottom = -8
	var shell := box(Color(0.165, 0.170, 0.175), Color(0.36, 0.36, 0.35), 3, 16, 12)
	shell.content_margin_bottom = 4
	shell.shadow_color = Color(0, 0, 0, 0.6)
	shell.shadow_size = 18
	casing.add_theme_stylebox_override("panel", shell)
	root.add_child(casing)
	var case_col := VBoxContainer.new()
	case_col.add_theme_constant_override("separation", 3)
	casing.add_child(case_col)

	var bezel := PanelContainer.new()
	bezel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bezel.add_theme_stylebox_override("panel", box(Color(0.02, 0.022, 0.026), Color.BLACK, 2, 8, 9))
	case_col.add_child(bezel)
	var screen := PanelContainer.new()
	screen.add_theme_stylebox_override("panel", box(C_SCREEN, Color(C_TAN, 0.55), 2, 4, 10))
	bezel.add_child(screen)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	screen.add_child(col)
	_add_scanlines(screen)
	_build_chin(case_col)
	return col


## Thanh tiêu đề: huy hiệu, tên hệ thống, nút đóng. Trả về nút đóng.
static func build_header(col: VBoxContainer, title: String, size := 22) -> Button:
	var bar := PanelContainer.new()
	bar.theme = mono_theme()
	bar.add_theme_stylebox_override("panel", box(C_HEADER, Color(C_TAN, 0.6), 1, 3, 5))
	col.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	bar.add_child(row)
	var badge := ComputerIcon.new("emblem", C_GOLD)
	badge.custom_minimum_size = Vector2(34, 36)
	row.add_child(badge)
	var t := label(title, size)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(t)
	var close_btn := button("X", false, "", 20)
	close_btn.name = "CloseButton"
	close_btn.custom_minimum_size = Vector2(44, 40)
	row.add_child(close_btn)
	return close_btn


static func _build_chin(case_col: VBoxContainer) -> void:
	var chin := HBoxContainer.new()
	chin.custom_minimum_size = Vector2(0, 22)
	chin.add_theme_constant_override("separation", 8)
	case_col.add_child(chin)
	var name_label := label("RONK-86  -  MÁY TÍNH VĂN PHÒNG", 13, Color(0.62, 0.62, 0.58))
	name_label.add_theme_font_override("font", MONO)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chin.add_child(name_label)
	for kind in ["wifi", "signal"]:
		var i := ComputerIcon.new(kind, Color(C_GREEN, 0.85))
		i.custom_minimum_size = Vector2(18, 16)
		i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chin.add_child(i)
	var led := PanelContainer.new()
	led.add_theme_stylebox_override("panel", box(C_GREEN, Color(C_GREEN, 0.25), 3, 8, 0))
	led.custom_minimum_size = Vector2(12, 12)
	led.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chin.add_child(led)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(10, 0)
	chin.add_child(gap)


## Vạch quét mờ cho giống màn hình CRT (không chặn chuột).
static func _add_scanlines(screen: PanelContainer) -> void:
	var overlay := ColorRect.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvoid fragment() { float l = mod(FRAGCOORD.y, 3.0) < 1.0 ? 0.07 : 0.0; COLOR = vec4(0.0, 0.0, 0.0, l); }"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	overlay.material = mat
	screen.add_child(overlay)
