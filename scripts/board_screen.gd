class_name BoardScreen
extends CanvasLayer
## Bảng liên kết ở văn phòng (nhấn D để xem): mở rộng ra toàn màn hình, hiện tiến trình của màn đang chơi.
## - Không có ô cố định: chọn món ở khay (ghi chú trong sổ, đồ đã xem xét) để ghim, kéo thân thẻ để đặt tuỳ ý,
##   kéo từ ghim đỏ sang thẻ khác để đối chiếu, bấm X để gỡ (thẻ về khay).
## - Đối chiếu: kéo chỉ từ thẻ này sang thẻ kia, chọn "Liên quan" hoặc "Không liên quan" (ConclusionScreen).
##   Chỉ cặp đúng được chọn "Liên quan" mới ghi vào góc "Suy luận tạm thời". Thẻ "đối chiếu" là đồ trong nhà.
## - Điền đủ các ô chính thì mở nút "Kết luận vụ án": sang màn buộc tội (AccusationScreen).
## - Mặt bảng rộng hơn màn hình: kéo chỗ trống để di chuyển; lăn chuột, chụm hai ngón hoặc nút − + để thu phóng.
## Dữ liệu (bố cục thẻ, các cặp hợp lệ, nghi phạm) nằm trong data/deductions.json.

signal closed
## Thẻ được ghim, dời hoặc gỡ: main lưu game.
signal board_changed
signal deduction_confirmed(link_id: String)
signal accuse_requested(case_id: String)

const FONT := preload("res://art/fonts/XanhMono-Regular.ttf")
const CARD_SIZE := Vector2(184, 146)
const PIN_POINT := Vector2(92, 7)
const PIN_GRAB := 30.0
const CLOSE_RECT := Rect2(144, 0, 40, 40)
## Bảng không có khung cố định: mép bảng luôn cách ghi chú ngoài cùng ít nhất 10 cm (378 điểm ở 96 dpi).
const MARGIN := 378.0
## Cỡ bảng khi còn trống hoặc ghi chú còn gọn ở góc.
const BASE := Vector2(900, 560)
const MIN_ZOOM := 0.15
## Đơn vị của vị trí đã lưu: điểm trên bảng = tỉ lệ x REF (tỉ lệ được phép âm hoặc lớn hơn 1).
const REF := Vector2(1616, 954)
## Kéo ghi chú sát mép màn hình thì bảng tự trượt theo.
const EDGE := 48.0
const EDGE_SPEED := 520.0
const MAX_ZOOM := 1.6
## Cỡ nhìn mặc định khi mở; nhiều thẻ thì tự lùi ra cho thấy hết.
const OPEN_ZOOM := 0.9
const ZOOM_STEP := 1.15
const TRAY_H := 74.0
const PAD_W := 320.0
const C_WOOD := Color(0.20, 0.12, 0.07)
const C_CORK := Color(0.50, 0.34, 0.20)
const C_PAPER := Color(0.93, 0.88, 0.73)
const C_REF := Color(0.80, 0.86, 0.86)
const C_INK := Color(0.16, 0.12, 0.09)
const C_STAMP := Color(0.62, 0.12, 0.10)
const C_STRING := Color(0.80, 0.09, 0.09)
const C_AMBER := Color(1.0, 0.78, 0.28)
const C_TEXT := Color(0.92, 0.9, 0.84)
const C_DIM := Color(0.62, 0.58, 0.5)
## Màu dải phân loại và viền của ba loại mảnh giấy.
const KIND_COLORS := {"person": Color(0.20, 0.36, 0.20), "evidence": Color(0.55, 0.13, 0.11), "lead": Color(0.14, 0.27, 0.45)}

var case_id := "case_demo_house"

var _data: Dictionary = {}
var _state: CaseProgress

var _conclusion: ConclusionScreen
var _theme: Theme
var _frame: Control
var _board: Control
var _strings: _StringLayer
var _catcher: _StringLayer
var _holders := {}          # id -> Control (thẻ + ghim), chỉ các thẻ đang ghim
var _cards: Control
var _zoom := OPEN_ZOOM
var _pan := Vector2.ZERO
var _world: Control
var _cork: Panel
var _grain: TextureRect
var _rect := Rect2(Vector2.ZERO, BASE)
var _pointer := Vector2.ZERO
var _zoom_bar: HBoxContainer
var _panning := false
var _need_fit := false
## Người chơi vừa đổi góc nhìn, chờ nhấc tay rồi lưu.
var _view_dirty := false
## Cảm ứng: ngón -> vị trí trên màn hình. Đủ hai ngón là chụm, bỏ qua chuột giả lập tới khi nhấc hết.
var _touches := {}
var _pinching := false
var _overlay: _StringLayer
var _tray: PanelContainer
var _tray_box: HBoxContainer
var _move_id := ""
var _grab := Vector2.ZERO
var _press := Vector2.ZERO
var _moved := false
var _pad: PanelContainer
var _truth_box: VBoxContainer
var _truth_empty: Label
var _final_btn: Button
var _progress: Label
var _toast: Note
var _toast_tween: Tween
var _drag_from := ""
var _drag_pos := Vector2.ZERO
var _flash_a := Vector2.ZERO
var _flash_b := Vector2.ZERO
var _flash_alpha := 0.0
var _open_tween: Tween


func _ready() -> void:
	layer = 31
	visible = false
	_build_ui()
	_conclusion = ConclusionScreen.new()
	add_child(_conclusion)
	_conclusion.answered.connect(_on_answered)


## Mở bảng, đọc trạng thái trực tiếp từ tiến trình vụ án.
func open(state: CaseProgress, for_case := "case_demo_house") -> void:
	case_id = for_case
	_state = state
	_data = DeductionDatabase.get_case(case_id)
	_rebuild_cards()
	_refresh_tray()
	_refresh_truth()
	_update_progress()
	visible = true
	_need_fit = true
	_touches.clear()
	_pinching = false
	_panning = false
	_layout.call_deferred()
	_play_open()


func close(notify := true) -> void:
	if not visible:
		return
	_save_view()
	visible = false
	_conclusion.close(false)
	_drag_from = ""
	_move_id = ""
	if notify:
		closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


# --- Dựng giao diện ----------------------------------------------------------------------

func _build_ui() -> void:
	_theme = Theme.new()
	_theme.default_font = FONT
	_theme.default_font_size = 22

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = _theme
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	# Khung gỗ: phần được phóng to từ nhỏ ra toàn màn hình khi mở.
	_frame = PanelContainer.new()
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.offset_left = 6
	_frame.offset_right = -6
	_frame.offset_top = 6
	_frame.offset_bottom = -6
	_frame.add_theme_stylebox_override("panel", _flat(C_WOOD, 18, Color(0.36, 0.22, 0.11), 6))
	root.add_child(_frame)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	_frame.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	col.add_child(head)
	var title := Label.new()
	title.text = "BẢNG LIÊN KẾT"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", C_AMBER)
	head.add_child(title)
	_progress = Label.new()
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_progress.add_theme_color_override("font_color", C_TEXT)
	head.add_child(_progress)
	var close_btn := _button("Đóng", false)
	close_btn.custom_minimum_size = Vector2(120, 46)
	close_btn.pressed.connect(close)
	head.add_child(close_btn)

	# Tấm bảng bần.
	_board = Control.new()
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board.clip_contents = true
	_board.resized.connect(_layout)
	col.add_child(_board)
	var back := Panel.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_theme_stylebox_override("panel", _flat(C_WOOD.darkened(0.35), 8, Color(0.28, 0.18, 0.1), 4))
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(back)
	_world = Control.new()
	_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(_world)
	_cork = Panel.new()
	_cork.add_theme_stylebox_override("panel", _flat(C_CORK, 8, Color(0.28, 0.18, 0.1), 6))
	_cork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.add_child(_cork)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.09
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	_grain = TextureRect.new()
	_grain.texture = tex
	_grain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_grain.stretch_mode = TextureRect.STRETCH_TILE
	_grain.modulate = Color(0.25, 0.14, 0.07, 0.55)
	_grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.add_child(_grain)

	var hint := Label.new()
	hint.text = "Kéo thẻ để dời · kéo ghim đỏ để đối chiếu · kéo chỗ trống để di chuyển bảng."
	hint.add_theme_color_override("font_color", Color(1.0, 0.93, 0.78, 0.55))
	hint.add_theme_font_size_override("font_size", 17)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.position = Vector2(18, 8)
	hint.size = Vector2(890, 0)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(hint)
	_strings = _StringLayer.new()
	_strings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strings.draw_cb = _draw_strings
	_world.add_child(_strings)
	_cards = Control.new()
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.add_child(_cards)
	_overlay = _StringLayer.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw_cb = _draw_drag
	_world.add_child(_overlay)
	# Lớp bắt thao tác kéo thả chỉ phủ vùng ghim, chừa khay và tờ "Suy luận tạm thời".
	_catcher = _StringLayer.new()
	_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_catcher.input_cb = _board_input
	_board.add_child(_catcher)
	_build_zoom_bar()
	_build_pad()
	_build_tray()

	# Cùng ô chú thích với HUD, nằm giữa phía trên, dưới hàng tiêu đề.
	var notes := Note.column(76.0)
	_toast = Note.new()
	_toast.modulate.a = 0.0
	notes.add_child(_toast)
	root.add_child(notes)


## Góc dưới phải vùng ghim: thu nhỏ, phóng to, xem toàn bộ.
func _build_zoom_bar() -> void:
	_zoom_bar = HBoxContainer.new()
	_zoom_bar.add_theme_constant_override("separation", 8)
	_board.add_child(_zoom_bar)
	for spec in [["ZoomOut", "–", func() -> void: _zoom_step(1.0 / ZOOM_STEP)],
			["ZoomIn", "+", func() -> void: _zoom_step(ZOOM_STEP)], ["ZoomFit", "Xem hết", fit_view]]:
		var b := _button(spec[1], false)
		b.name = spec[0]
		b.custom_minimum_size = Vector2(54, 48)
		b.pressed.connect(spec[2])
		_zoom_bar.add_child(b)


## Góc phải: tờ giấy "Suy luận tạm thời" ghim trên bảng.
func _build_pad() -> void:
	_pad = PanelContainer.new()
	_pad.add_theme_stylebox_override("panel", _flat(C_PAPER, 6, Color(0.55, 0.45, 0.28), 3))
	_pad.mouse_filter = Control.MOUSE_FILTER_PASS
	_board.add_child(_pad)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 14)
	_pad.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	var t := Label.new()
	t.name = "TruthTitle"
	t.text = "SUY LUẬN TẠM THỜI"
	t.add_theme_font_size_override("font_size", 26)
	t.add_theme_color_override("font_color", C_STAMP)
	v.add_child(t)
	v.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_truth_box = VBoxContainer.new()
	_truth_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_truth_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_truth_box)
	_truth_empty = Label.new()
	_truth_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_truth_empty.add_theme_font_size_override("font_size", 18)
	_truth_empty.add_theme_color_override("font_color", C_INK.lightened(0.35))
	_truth_box.add_child(_truth_empty)
	_final_btn = _button("Kết luận vụ án", true)
	_final_btn.custom_minimum_size = Vector2(0, 54)
	_final_btn.pressed.connect(func() -> void: accuse_requested.emit(case_id))
	v.add_child(_final_btn)


## Khay dưới bảng: những thẻ có thể ghim (ghi chú vật chứng, đồ trong nhà đã xem xét).
func _build_tray() -> void:
	_tray = PanelContainer.new()
	_tray.add_theme_stylebox_override("panel", _flat(Color(0.14, 0.09, 0.05, 0.92), 8, Color(0.36, 0.22, 0.11), 2))
	_board.add_child(_tray)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tray.add_child(scroll)
	_tray_box = HBoxContainer.new()
	_tray_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_tray_box)


func _layout() -> void:
	if _board == null or not visible:
		return
	var bs := _board.size
	_pad.position = Vector2(bs.x - PAD_W - 14, 14)
	_pad.size = Vector2(PAD_W, bs.y - 28)
	_catcher.position = Vector2(10, 40)
	_catcher.size = Vector2(bs.x - PAD_W - 34, bs.y - TRAY_H - 60)
	_tray.position = Vector2(10, bs.y - TRAY_H - 10)
	_tray.size = Vector2(bs.x - PAD_W - 34, TRAY_H)
	_zoom_bar.reset_size()
	_zoom_bar.position = _catcher.position + _catcher.size - _zoom_bar.size - Vector2(8, 4)
	_update_board()
	if _need_fit and _catcher.size.x > 0.0 and _catcher.size.y > 0.0:
		_need_fit = false
		_open_view()
	else:
		_apply_view()


## Mở bảng: thấy được mọi thẻ đã ghim, không phóng quá cỡ mặc định.
func _open_view() -> void:
	var saved: Array = _state.board_views.get(case_id, [])
	if saved.size() != 3:
		_frame_cards(OPEN_ZOOM)
		return
	_zoom = clampf(float(saved[0]), _min_zoom(), MAX_ZOOM)
	_pan = _catcher.position + _catcher.size / 2.0 - Vector2(float(saved[1]), float(saved[2])) * _zoom
	_apply_view()


## Ghi góc nhìn hiện tại vào tiến trình (lưu theo điểm giữa khung nên đổi cỡ màn vẫn đúng chỗ).
func _save_view() -> void:
	if not _view_dirty:
		return
	_view_dirty = false
	var center := _to_world(_catcher.position + _catcher.size / 2.0)
	_state.board_views[case_id] = [_zoom, center.x, center.y]
	board_changed.emit()


## Nút "Xem hết": gom mọi thẻ vào khung nhìn; bảng trống thì thấy cả mặt bảng.
func fit_view() -> void:
	if _holders.is_empty():
		_zoom = minf(_min_zoom(), 1.0)
		_pan = _catcher.position + _catcher.size / 2.0 - _rect.get_center() * _zoom
		_apply_view()
	else:
		_frame_cards(1.0)
	_view_dirty = true


func _frame_cards(limit: float) -> void:
	var box := Rect2()
	for id in _holders:
		var r := Rect2(_world_pos(str(id)), CARD_SIZE)
		box = r if box.size == Vector2.ZERO else box.merge(r)
	if box.size == Vector2.ZERO:
		_zoom = limit
		_pan = _catcher.position
	else:
		box = box.grow(40)
		_zoom = clampf(minf(_catcher.size.x / box.size.x, _catcher.size.y / box.size.y), _min_zoom(), limit)
		_pan = _catcher.position + _catcher.size / 2.0 - box.get_center() * _zoom
	_apply_view()


## Thu nhỏ hết cỡ là thấy trọn bảng.
func _min_zoom() -> float:
	return clampf(minf(_catcher.size.x / _rect.size.x, _catcher.size.y / _rect.size.y), MIN_ZOOM, MAX_ZOOM)


## Tính lại khung bảng theo các ghi chú. Đang kéo thì chỉ nới ra, để mép không co giật dưới con trỏ.
func _update_board(grow_only := false) -> void:
	var rect := Rect2(Vector2.ZERO, BASE)
	for id in _holders:
		rect = rect.merge(Rect2(_world_pos(str(id)), CARD_SIZE).grow(MARGIN))
	_rect = rect.merge(_rect) if grow_only else rect
	for node in [_cork, _grain]:
		(node as Control).position = _rect.position
		(node as Control).size = _rect.size


## Đổi cỡ nhìn, giữ nguyên điểm của mặt bảng đang nằm dưới at (toạ độ màn bảng).
func zoom_at(at: Vector2, factor: float) -> void:
	var under := _to_world(at)
	_zoom = clampf(_zoom * factor, _min_zoom(), MAX_ZOOM)
	_pan = at - under * _zoom
	_apply_view()
	_view_dirty = true


func _zoom_step(factor: float) -> void:
	zoom_at(_catcher.position + _catcher.size / 2.0, factor)


func pan_by(delta: Vector2) -> void:
	_pan += delta
	_apply_view()
	_view_dirty = true


## Bảng lớn hơn khung nhìn thì không để hở mép; nhỏ hơn thì nằm đâu cũng được, miễn còn trọn trong khung.
func _apply_view() -> void:
	for i in 2:
		var a: float = _catcher.position[i] - _rect.position[i] * _zoom
		var b: float = _catcher.position[i] + _catcher.size[i] - _rect.end[i] * _zoom
		_pan[i] = clampf(_pan[i], minf(a, b), maxf(a, b))
	_world.position = _pan
	_world.scale = Vector2(_zoom, _zoom)
	_redraw()


func _to_world(pos: Vector2) -> Vector2:
	return (pos - _pan) / _zoom


func _world_pos(id: String) -> Vector2:
	return _state.pin_pos(id) * REF


func _place(id: String) -> void:
	(_holders[id] as Control).position = _world_pos(id)


## Đổi một điểm trên màn bảng sang toạ độ riêng của thẻ (tính cả thu phóng và độ nghiêng).
func _to_card(h: Control, pos: Vector2) -> Vector2:
	return h.get_transform().affine_inverse() * _to_world(pos)


func _redraw() -> void:
	_strings.queue_redraw()
	_overlay.queue_redraw()


func _play_open() -> void:
	var vs := get_viewport().get_visible_rect().size
	_frame.pivot_offset = (vs - Vector2(12, 12)) / 2.0
	_frame.scale = Vector2(0.28, 0.28)
	_frame.modulate.a = 0.0
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	_open_tween = create_tween().set_parallel(true)
	_open_tween.tween_property(_frame, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(_frame, "modulate:a", 1.0, 0.2)


# --- Thẻ vật chứng -----------------------------------------------------------------------

func _rebuild_cards() -> void:
	for id in _holders:
		(_holders[id] as Node).queue_free()
	_holders.clear()
	for id in _state.pins:
		if str(id) in CaseProgress.case_card_ids(case_id):
			_add_card(str(id))
			_place(str(id))
	_update_board()
	_redraw()


func _add_card(id: String) -> void:
	var h := _make_card(id)
	_cards.add_child(h)
	_holders[id] = h


func _refresh_tray() -> void:
	for c in _tray_box.get_children():
		_tray_box.remove_child(c)
		c.queue_free()
	for key in CaseProgress.case_card_ids(case_id):
		if _state.pins.has(key) or not _state.has_card(key):
			continue
		var b := Button.new()
		b.text = "+ " + CaseProgress.card_label(key)
		b.custom_minimum_size = Vector2(0, 54)
		var bg := _card_color(key)
		b.add_theme_stylebox_override("normal", _flat(bg, 6, KIND_COLORS[CaseProgress.card_kind(key)], 3))
		b.add_theme_stylebox_override("hover", _flat(bg.lightened(0.15), 6, C_AMBER, 2))
		b.add_theme_stylebox_override("pressed", _flat(C_AMBER, 6, C_AMBER, 2))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		for k in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(k, C_INK)
		b.add_theme_font_size_override("font_size", 20)
		b.set_meta("card_id", key)
		b.pressed.connect(_pin.bind(key))
		_tray_box.add_child(b)
	if _tray_box.get_child_count() == 0:
		var l := Label.new()
		l.text = "Khay trống. Nhân vật, vật chứng và manh mối mới sẽ hiện ở đây."
		l.add_theme_color_override("font_color", C_DIM)
		l.add_theme_font_size_override("font_size", 19)
		_tray_box.add_child(l)


## Chỗ trống đầu tiên đang nhìn thấy (không đè thẻ khác); hết chỗ thì xếp so le giữa khung nhìn.
func _free_spot() -> Vector2:
	var from := _to_world(_catcher.position) + Vector2(4, 4)
	var to := (_to_world(_catcher.position + _catcher.size) - CARD_SIZE).max(from)
	var y := from.y
	while y <= to.y:
		var x := from.x
		while x <= to.x:
			var free := true
			for id in _holders:
				if Rect2(_world_pos(str(id)), CARD_SIZE).grow(4).intersects(Rect2(Vector2(x, y), CARD_SIZE)):
					free = false
					break
			if free:
				return Vector2(x, y) / REF
			x += 20.0
		y += 20.0
	var n := _holders.size()
	return (from.lerp(to, 0.5) + Vector2(n % 5, n % 7) * 18.0) / REF


func _pin(id: String) -> void:
	if not _state.pin(id, _free_spot()):
		return
	_add_card(id)
	_place(id)
	_update_board()
	_apply_view()
	_after_change()


func _unpin(id: String) -> void:
	if not _state.unpin(id):
		return
	(_holders[id] as Node).queue_free()
	_holders.erase(id)
	_update_board()
	_apply_view()
	_after_change()


func _after_change() -> void:
	_refresh_tray()
	_update_progress()
	_redraw()
	board_changed.emit()


func _card_color(id: String) -> Color:
	match CaseProgress.card_kind(id):
		"person":
			return Color(0.84, 0.89, 0.74)
		"lead":
			return C_REF
	return C_PAPER


func _make_card(id: String) -> Control:
	var clue := CaseProgress.card_info(id)
	var kind := CaseProgress.card_kind(id)
	var holder := Control.new()
	holder.custom_minimum_size = CARD_SIZE
	holder.size = CARD_SIZE
	holder.pivot_offset = CARD_SIZE / 2.0
	holder.rotation = deg_to_rad(float((id.hash() % 7) - 3) * 0.7)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := _card_color(id)
	var border: Color = KIND_COLORS[kind]
	card.add_theme_stylebox_override("panel", _flat(bg, 4, border, 2))
	holder.add_child(card)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 6)
	m.add_theme_constant_override("margin_right", 6)
	m.add_theme_constant_override("margin_top", 20)
	m.add_theme_constant_override("margin_bottom", 8)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	# Dải màu ghi rõ loại mảnh giấy.
	var tag := _card_label(str(clue.get("header", "")), 13, Color(0.98, 0.95, 0.86))
	tag.name = "Kind"
	var band := _flat(border, 2, border, 0)
	band.set_content_margin_all(1)
	tag.add_theme_stylebox_override("normal", band)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.clip_text = true
	v.add_child(tag)
	if kind == "person":
		var full := _card_label(str(clue.get("name", id)), 17, C_INK)
		full.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(full)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(row)
		row.add_child(_portrait(_state.card_photo(id)))
		var role := _wrapped(str(clue.get("area", "")), 14, C_INK.lightened(0.25), 3)
		role.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(role)
	else:
		var n := _card_label(str(clue.get("name", id)), 17, C_INK)
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS   # tên dài không làm thẻ phình ra
		v.add_child(n)
		if not str(clue.get("area", "")).is_empty():
			v.add_child(_card_label(str(clue.get("area", "")), 15, C_INK.lightened(0.4)))
		v.add_child(_wrapped(str(clue.get("description", "")), 15, C_INK.lightened(0.15), 2))
	# Ghim đỏ ở giữa mép trên.
	var pin := Panel.new()
	pin.size = Vector2(22, 22)
	pin.position = Vector2(CARD_SIZE.x / 2.0 - 11, -4)
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pin.add_theme_stylebox_override("panel", _flat(Color(0.85, 0.14, 0.12), 11, Color(0.3, 0.04, 0.04), 2))
	holder.add_child(pin)
	var x := _card_label("X", 18, C_STAMP)
	x.position = Vector2(CARD_SIZE.x - 20, 0)
	holder.add_child(x)
	return holder


## Khung ảnh chân dung; chưa có ảnh thì vẽ bóng người.
func _portrait(path: String) -> Control:
	var frame := PanelContainer.new()
	frame.name = "Portrait"
	frame.custom_minimum_size = Vector2(56, 68)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := _flat(Color(0.55, 0.53, 0.46), 2, Color(0.97, 0.95, 0.88), 3)
	style.set_content_margin_all(3)
	frame.add_theme_stylebox_override("panel", style)
	if not path.is_empty() and ResourceLoader.exists(path):
		var pic := TextureRect.new()
		pic.texture = load(path) as Texture2D
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(pic)
	else:
		frame.add_child(ComputerIcon.new("person", Color(0.2, 0.18, 0.15)))
	return frame


func _wrapped(text: String, size: int, color: Color, lines: int) -> Label:
	var l := _card_label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.max_lines_visible = lines
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l


func _card_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Điểm ghim trên mặt bảng (lớp chỉ đỏ nằm cùng toạ độ).
func _pin_pos(id: String) -> Vector2:
	return (_holders[id] as Control).get_transform() * PIN_POINT


# --- Chỉ đỏ: vẽ và kéo thả -----------------------------------------------------------------

func _link_by_pair(a: String, b: String) -> Dictionary:
	for link in _data.get("links", []):
		var la := str(link.get("a", ""))
		var lb := str(link.get("b", ""))
		if (la == a and lb == b) or (la == b and lb == a):
			return link
	return {}


func _draw_strings(layer: Control) -> void:
	for link in _data.get("links", []):
		if str(link["id"]) not in _state.deductions:
			continue
		var a := str(link["a"])
		var b := str(link["b"])
		if _holders.has(a) and _holders.has(b):
			_draw_thread(layer, _pin_pos(a), _pin_pos(b), 1.0)
	if _flash_alpha > 0.01:
		_draw_thread(layer, _flash_a, _flash_b, _flash_alpha, true)


func _draw_drag(layer: Control) -> void:
	if _drag_from != "" and _holders.has(_drag_from):
		_draw_thread(layer, _pin_pos(_drag_from), _drag_pos, 0.85)


func _draw_thread(layer: Control, from: Vector2, to: Vector2, alpha: float, wrong := false) -> void:
	var mid := (from + to) / 2.0 + Vector2(0, 26.0 + from.distance_to(to) * 0.06)
	var pts := PackedVector2Array()
	for i in 21:
		var t := float(i) / 20.0
		pts.append(from.lerp(mid, t).lerp(mid.lerp(to, t), t))
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(2, 4))
	layer.draw_polyline(shadow, Color(0, 0, 0, 0.35 * alpha), 5.0, true)
	var col := Color(0.55, 0.55, 0.55) if wrong else C_STRING
	layer.draw_polyline(pts, Color(col, alpha), 4.0, true)


func _board_input(event: InputEvent) -> void:
	if event is InputEventMagnifyGesture:
		zoom_at(event.position + _catcher.position, event.factor)
	elif event is InputEventPanGesture:
		pan_by(-event.delta * 24.0)
	elif event is InputEventMouseButton:
		var pos: Vector2 = event.position + _catcher.position   # toạ độ của màn bảng
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_at(pos, ZOOM_STEP)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_at(pos, 1.0 / ZOOM_STEP)
		elif event.button_index == MOUSE_BUTTON_LEFT and not _pinching:
			if event.pressed:
				_press_at(pos)
			else:
				_release_at(pos)
	elif event is InputEventMouseMotion and not _pinching and (_drag_from != "" or _move_id != "" or _panning):
		_drag_to(event.position + _catcher.position)


## Chụm hai ngón: thu phóng quanh điểm giữa, kéo theo điểm giữa.
func _input(event: InputEvent) -> void:
	# Ngón nhấc lên thì luôn phải xoá, kể cả khi màn đối chiếu vừa mở đè lên: nhấc ngón sau khi nối
	# chỉ đến đây lúc màn đó đã hiện, bỏ qua thì ngón "kẹt" lại và lần chạm sau bị tính là chụm hai ngón.
	var lifted := event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed
	if not lifted and (not visible or _conclusion.visible):
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _on_cork(event.position):
				_touches[event.index] = event.position
			if _touches.size() >= 2:
				_pinching = true
				_drag_from = ""
				_move_id = ""
				_panning = false
				_redraw()
		else:
			_touches.erase(event.index)
			if _touches.is_empty():
				# Đợi chuột giả lập của ngón cuối đi qua rồi mới nhận chuột trở lại.
				set_deferred("_pinching", false)
	elif event is InputEventScreenDrag and _touches.has(event.index):
		if _touches.size() == 2:
			var keys := _touches.keys()
			var before_a: Vector2 = _touches[keys[0]]
			var before_b: Vector2 = _touches[keys[1]]
			_touches[event.index] = event.position
			var a: Vector2 = _touches[keys[0]]
			var b: Vector2 = _touches[keys[1]]
			var origin := _board.get_global_transform().affine_inverse()
			var mid_before := origin * ((before_a + before_b) / 2.0)
			var mid := origin * ((a + b) / 2.0)
			pan_by(mid - mid_before)
			zoom_at(mid, a.distance_to(b) / maxf(before_a.distance_to(before_b), 1.0))
		else:
			_touches[event.index] = event.position


func _on_cork(screen_pos: Vector2) -> bool:
	return _catcher.get_global_rect().has_point(screen_pos)


func _press_at(pos: Vector2) -> void:
	_press = pos
	_pointer = pos
	_moved = false
	# Ghim đỏ được ưu tiên (vùng chạm rộng): kéo chỉ.
	var ids := _holders.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return (_holders[a] as Node).get_index() > (_holders[b] as Node).get_index())
	for id in ids:
		var h: Control = _holders[id]
		var local := _to_card(h, pos)
		if local.distance_to(PIN_POINT) <= PIN_GRAB / _zoom:   # vùng chạm ghim không nhỏ theo thẻ
			_drag_from = str(id)
			_drag_pos = _to_world(pos)
			_redraw()
			return
		if Rect2(Vector2.ZERO, CARD_SIZE).has_point(local):
			if CLOSE_RECT.has_point(local):
				_unpin(str(id))
				return
			_move_id = str(id)
			_grab = _to_world(pos) - h.position
			_cards.move_child(h, -1)
			return
	_panning = true


func _drag_to(pos: Vector2) -> void:
	if _panning:
		pan_by(pos - _press)
		_press = pos
		return
	_pointer = pos
	_drag_pos = _to_world(pos)
	if pos.distance_to(_press) > 8.0:
		_moved = true
	if _move_id != "" and _moved:
		_move_card()
	_redraw()


func _move_card() -> void:
	_state.move_pin(_move_id, (_drag_pos - _grab) / REF)
	_place(_move_id)
	_update_board(true)
	_apply_view()


## Giữ ghi chú (hoặc sợi chỉ) sát mép khung nhìn thì bảng trượt tiếp về phía đó.
func _process(delta: float) -> void:
	if visible and _view_dirty and not _panning and not _pinching and _touches.is_empty():
		_save_view()
	if not visible or (_drag_from == "" and not (_move_id != "" and _moved)):
		return
	var view := Rect2(_catcher.position, _catcher.size)
	var push := Vector2.ZERO
	for i in 2:
		if _pointer[i] < view.position[i] + EDGE:
			push[i] = 1.0
		elif _pointer[i] > view.end[i] - EDGE:
			push[i] = -1.0
	if push == Vector2.ZERO:
		return
	var step := push * EDGE_SPEED * delta
	if _move_id != "":
		# Nới bảng theo ghi chú trước, rồi mới trượt khung nhìn.
		_pan += step
		_drag_pos = _to_world(_pointer)
		_move_card()
	else:
		pan_by(step)
		_drag_pos = _to_world(_pointer)


func _release_at(pos: Vector2) -> void:
	var from := _drag_from
	var moved_id := _move_id
	_drag_from = ""
	_move_id = ""
	_panning = false
	if moved_id != "" and _moved:
		_update_board()   # thả ra thì bảng co về vừa đủ
		_apply_view()
	if from != "":
		var target := _card_at(pos, from)
		if target != "":
			_try_link(from, target)
		elif not _moved:
			_read(from)
	elif moved_id != "":
		if _moved:
			board_changed.emit()
		else:
			_read(moved_id)
	_redraw()


func _read(id: String) -> void:
	var card := CaseProgress.card_info(id)
	var note := str(card.get("description", ""))
	_say("[%s] %s%s" % [card.get("header", ""), card.get("name", id), "" if note.is_empty() else ": " + note], 6.0)


## Thẻ trên cùng tại điểm pos (toạ độ bảng), bỏ qua thẻ đang kéo chỉ.
func _card_at(pos: Vector2, skip := "") -> String:
	var best := ""
	var best_i := -1
	for id in _holders:
		var h: Control = _holders[id]
		var local := _to_card(h, pos)
		if id != skip and h.get_index() > best_i and Rect2(Vector2.ZERO, CARD_SIZE).grow(8).has_point(local):
			best = str(id)
			best_i = h.get_index()
	return best


## Kéo chỉ từ thẻ a sang thẻ b: cặp nào cũng mở màn đối chiếu, để việc mở màn không lộ đáp án.
func _try_link(a: String, b: String) -> void:
	var link := _link_by_pair(a, b)
	if not link.is_empty() and str(link["id"]) in _state.deductions:
		_say("Hai thứ này đã đối chiếu xong.")
		return
	_conclusion.open(a, b)


## "Liên quan" đúng cặp thì ghi suy luận; sai cặp hoặc "Không liên quan" thì không ghi, được thử lại.
func _on_answered(a: String, b: String, related: bool) -> void:
	if not related:
		_say("Chưa ghi gì. Có thể đối chiếu lại sau.")
		return
	var link := _link_by_pair(a, b)
	if link.is_empty():
		_flash_wrong(a, b)
		_say("Chưa đủ cơ sở để suy luận. Thử lại.")
		return
	deduction_confirmed.emit(str(link["id"]))   # main ghi vào tiến trình ngay (tín hiệu đồng bộ)
	_refresh_truth()
	_update_progress()
	_strings.queue_redraw()
	_say("Đã thêm suy luận: %s" % str(link.get("title", "")))


## Sợi chỉ xám hiện rồi mờ dần giữa hai thẻ ghép sai.
func _flash_wrong(a: String, b: String) -> void:
	_flash_a = _pin_pos(a)
	_flash_b = _pin_pos(b)
	_flash_alpha = 0.9
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		_flash_alpha = v
		_strings.queue_redraw(), 0.9, 0.0, 0.7)


# --- Góc "Suy luận tạm thời", tiến trình, kết luận --------------------------------------------------

func _refresh_truth() -> void:
	for c in _truth_box.get_children():
		if c != _truth_empty:
			c.queue_free()
	_truth_empty.text = str(_data.get("truth_empty", ""))
	_truth_empty.visible = _state.deductions.is_empty() and _state.testimonies.is_empty()
	for link in _data.get("links", []):
		if str(link["id"]) not in _state.deductions:
			continue
		var l := Label.new()
		l.text = "• " + str(link.get("conclusion", ""))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_color", C_INK)
		_truth_box.add_child(l)
	for line in InterrogationDatabase.testimony_lines(case_id, _state.testimonies):
		var t := Label.new()
		t.text = "Lời khai - " + line
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.add_theme_font_size_override("font_size", 17)
		t.add_theme_color_override("font_color", C_INK.lightened(0.15))
		_truth_box.add_child(t)
	var acc: Dictionary = _data.get("accusation", {})
	var solved := case_id in _state.solved_cases
	if solved:
		var endings: Dictionary = acc.get("endings", {})
		var s := Label.new()
		s.text = str(endings.get(_state.verdicts.get(case_id, "full"), ""))
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s.add_theme_font_size_override("font_size", 19)
		s.add_theme_color_override("font_color", C_STAMP)
		_truth_box.add_child(s)
	_final_btn.visible = not _data.is_empty()
	# Mở khi hồ sơ trên máy tính đã điền đủ các ô chính (Ai, Vì sao, Bằng cách nào).
	_final_btn.disabled = solved or not _state.ready_to_conclude(case_id)
	_final_btn.text = "Đã kết luận" if solved else str(acc.get("button", "Kết luận vụ án"))


func _update_progress() -> void:
	var total := (_data.get("layout", {}) as Dictionary).size()
	var got := 0
	for id in (_data.get("layout", {}) as Dictionary):
		if str(id).begins_with("ref_"):
			total -= 1
		elif id in _state.found_clues:
			got += 1
	var main := CaseDatabase.main_progress(case_id, _state.deductions)
	_progress.text = "Vật chứng %d/%d  ·  Hồ sơ %d/%d ô chính" % [got, total, main.x, main.y]


func _say(text: String, seconds := 2.6) -> void:
	_toast.set_text(text)
	_toast.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


# --- Tiện ích kiểu dáng -------------------------------------------------------------------------

func _button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	var base := C_AMBER if primary else Color(0.86, 0.80, 0.64)
	var fg := Color(0.1, 0.07, 0.02)
	if not primary and not text.begins_with("Đóng"):
		base = Color(0.86, 0.80, 0.64)
	if text.begins_with("Đóng"):
		base = Color(0.2, 0.15, 0.11)
		fg = C_TEXT
	b.add_theme_stylebox_override("normal", _flat(base, 10, C_AMBER if text.begins_with("Đóng") or primary else Color(0.55, 0.45, 0.28), 2))
	b.add_theme_stylebox_override("hover", _flat(base.lightened(0.15), 10, C_AMBER, 2))
	b.add_theme_stylebox_override("pressed", _flat(base.darkened(0.15), 10, C_AMBER, 2))
	b.add_theme_stylebox_override("disabled", _flat(Color(0.55, 0.52, 0.45), 10, Color(0.4, 0.38, 0.32), 2))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, fg)
	b.add_theme_color_override("font_disabled_color", Color(0.3, 0.28, 0.24))
	b.add_theme_font_size_override("font_size", 24 if primary else 21)
	return b


func _flat(color: Color, radius: int, border := Color(0, 0, 0, 0), border_w := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(border_w)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


## Lớp phủ vẽ chỉ đỏ và nhận thao tác kéo thả (uỷ quyền về BoardScreen).
class _StringLayer extends Control:
	var draw_cb: Callable
	var input_cb: Callable

	func _draw() -> void:
		if draw_cb.is_valid():
			draw_cb.call(self)

	func _gui_input(event: InputEvent) -> void:
		if input_cb.is_valid():
			input_cb.call(event)
