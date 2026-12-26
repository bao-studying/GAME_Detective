class_name MailScreen
extends CanvasLayer
## Hộp thư công an trên máy tính, dạng trò chuyện: bên trái là các hộp thư, bên phải là thư qua lại.
## Soạn yêu cầu triệu tập trong popup (họ tên, vật chứng tuỳ ý), xem Chờ duyệt / Đã duyệt / Từ chối.

signal closed
## Gửi thư hoặc đọc phản hồi (main lưu game và cập nhật người ở văn phòng).
signal changed
## Nút trên thanh tác vụ của hộp thư.
signal stories_requested
signal menu_opened

const OFFICER := "Trung tá Nguyễn Văn Hùng (Phòng HS-001)"
const TEAM := "Đội Điều tra Hình sự (Phòng HS-001)"
const C_MINE := Color(0.15, 0.27, 0.38)
const C_THEIRS := Color(0.17, 0.23, 0.29)
const C_APPROVED := Color(0.22, 0.21, 0.14)
const THREADS := {
	"inbox": {"title": "Đội Điều tra Hình sự", "header": TEAM, "icon": "mail"},
	"heir": {"title": "Xác minh người thừa kế", "header": TEAM, "icon": "person"},
	"archive": {"title": "Lưu trữ hồ sơ", "header": "Lưu trữ hồ sơ vụ án HS-001", "icon": "folder"},
}

var _state: CaseProgress
var _thread := "inbox"
var _notice := ""
## Đang viết dở (giữ lại khi hộp thư vẽ lại).
var _person := ""
var _attach: Array[String] = []
var _popup: Control
var _name_field: LineEdit
var _picker: HFlowContainer
var _popup_error: Label
var _confirm: Button
var _search := ""

var _threads_box: VBoxContainer
var _chat_title: Label
var _scroll: ScrollContainer
var _messages: VBoxContainer
var _composer: VBoxContainer
var _clock: Label
var _clock_timer := 0.0


func _ready() -> void:
	layer = 32
	visible = false
	_build_ui()


func open(state: CaseProgress) -> void:
	_state = state
	_notice = ""
	_popup.visible = false
	# Thư xác minh chưa đọc thì mở ngay, còn lại vào hộp thư chính.
	_thread = "heir" if _state.has_heir_mail() and not _state.heir.get("seen", false) else "inbox"
	_update_clock()
	refresh()
	visible = true


func close(notify := true) -> void:
	if not visible:
		return
	visible = false
	if notify:
		closed.emit()


func refresh() -> void:
	var typing := get_viewport().gui_get_focus_owner() as LineEdit
	var focus_name := str(typing.name) if typing != null and _composer.is_ancestor_of(typing) else ""
	_empty(_messages)
	_empty(_composer)
	match _thread:
		"heir":
			_heir_thread()
		"archive":
			_archive_thread()
		_:
			_inbox_thread()
	_chat_title.text = THREADS[_thread]["header"]
	_refresh_threads()
	if not focus_name.is_empty():
		var field := _composer.find_child(focus_name, true, false) as LineEdit
		if field != null:
			field.grab_focus()
			field.caret_column = field.text.length()
	_scroll_to_end()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _popup.visible:
			_close_popup()
		else:
			close()


func _process(delta: float) -> void:
	if not visible:
		return
	_clock_timer += delta
	if _clock_timer >= 1.0:
		_clock_timer = 0.0
		_update_clock()


func _update_clock() -> void:
	_clock.text = Time.get_time_string_from_system().substr(0, 5)


func _scroll_to_end() -> void:
	# Chờ khung tính xong chiều cao rồi mới cuộn (hai nhịp vì chữ tự xuống dòng).
	for i in 2:
		await get_tree().process_frame
	var from_top := _thread == "archive" or (_thread == "heir" and not _state.heir.has("pick"))
	_scroll.scroll_vertical = 0 if from_top else int(_messages.size.y)


# --- Khung cửa sổ ----------------------------------------------------------------------

func _build_ui() -> void:
	var theme := Theme.new()
	theme.default_font = ThemeDB.fallback_font
	theme.default_font_size = 17
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = theme
	add_child(root)
	# Che kín màn quản lý án phía sau.
	var back := ColorRect.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.color = Color(0.015, 0.018, 0.022)
	root.add_child(back)

	var col := ComputerUI.build_monitor(root)
	ComputerUI.build_header(col, "HỘP THƯ LIÊN LẠC - CƠ QUAN CẢNH SÁT ĐIỀU TRA (ĐỘI HS-001)", 21).pressed.connect(close)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	col.add_child(body)

	# Trái: danh sách hộp thư.
	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(290, 0)
	left.add_theme_stylebox_override("panel", ComputerUI.box(ComputerUI.C_PANEL, ComputerUI.C_LINE, 1, 3, 8))
	body.add_child(left)
	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 8)
	left.add_child(left_col)
	left_col.add_child(ComputerUI.label("Danh sách trò chuyện / Hộp thư", 17))
	var search := _field("Search", "Tìm kiếm hộp thư...", "", 36)
	search.text_changed.connect(func(t: String) -> void:
		_search = t
		_refresh_threads())
	left_col.add_child(search)
	var list_scroll := ScrollContainer.new()
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(list_scroll)
	_threads_box = VBoxContainer.new()
	_threads_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_threads_box.add_theme_constant_override("separation", 6)
	list_scroll.add_child(_threads_box)

	# Phải: cuộc trò chuyện và ô soạn thư.
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_stylebox_override("panel", ComputerUI.box(ComputerUI.C_PANEL, ComputerUI.C_LINE, 1, 3, 8))
	body.add_child(right)
	var chat := VBoxContainer.new()
	chat.add_theme_constant_override("separation", 6)
	right.add_child(chat)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	chat.add_child(head)
	var icon := ComputerIcon.new("mail", ComputerUI.C_GOLD)
	icon.custom_minimum_size = Vector2(24, 22)
	head.add_child(icon)
	_chat_title = ComputerUI.label("", 17)
	head.add_child(_chat_title)
	head.add_child(ComputerUI.label("• Trực tuyến", 14, ComputerUI.C_GREEN))
	chat.add_child(HSeparator.new())
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat.add_child(_scroll)
	_messages = VBoxContainer.new()
	_messages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_messages.add_theme_constant_override("separation", 10)
	_scroll.add_child(_messages)
	_composer = VBoxContainer.new()
	_composer.add_theme_constant_override("separation", 6)
	chat.add_child(_composer)

	_build_taskbar(col)
	_build_popup(root)


func _build_taskbar(col: VBoxContainer) -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", ComputerUI.box(Color(0.03, 0.06, 0.09), Color(ComputerUI.C_TAN, 0.6), 2, 3, 4))
	col.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	var menu := ComputerUI.button("MENU", false, "grid", 16)
	menu.pressed.connect(func() -> void:
		close()
		menu_opened.emit())
	row.add_child(menu)
	var cases := ComputerUI.button("Vụ án", false, "folder", 16)
	cases.pressed.connect(close)
	row.add_child(cases)
	var mail := ComputerUI.button("Mail công an", false, "mail", 16)
	mail.toggle_mode = true
	mail.button_pressed = true
	mail.pressed.connect(func() -> void: mail.set_pressed_no_signal(true))
	row.add_child(mail)
	var stories := ComputerUI.button("Câu chuyện", false, "book", 16)
	stories.pressed.connect(func() -> void:
		close()
		stories_requested.emit())
	row.add_child(stories)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	_clock = ComputerUI.label("", 17)
	_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_clock)
	var clock_gap := Control.new()
	clock_gap.custom_minimum_size = Vector2(6, 0)
	row.add_child(clock_gap)


func _empty(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


# --- Danh sách hộp thư -----------------------------------------------------------------

func _refresh_threads() -> void:
	_empty(_threads_box)
	for id in THREADS:
		if id == "heir" and not _state.has_heir_mail():
			continue
		var title: String = THREADS[id]["title"]
		var preview := _preview(id)
		var needle := CaseProgress._plain(_search)
		if not needle.is_empty() and needle not in CaseProgress._plain(title + " " + preview):
			continue
		var b := Button.new()
		b.name = "Thread_%s" % id
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 66)
		var on: bool = id == _thread
		var style := ComputerUI.box(C_APPROVED if on else ComputerUI.C_CARD, ComputerUI.C_GOLD if on else ComputerUI.C_LINE, 2 if on else 1)
		for state_name in ["normal", "pressed"]:
			b.add_theme_stylebox_override(state_name, style)
		b.add_theme_stylebox_override("hover", ComputerUI.box(ComputerUI.C_CARD.lightened(0.1), ComputerUI.C_GOLD, 1))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.pressed.connect(_open_thread.bind(id))
		_threads_box.add_child(b)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10
		row.offset_right = -12
		row.add_theme_constant_override("separation", 10)
		b.add_child(row)
		var icon := ComputerIcon.new(THREADS[id]["icon"], ComputerUI.C_GOLD)
		icon.custom_minimum_size = Vector2(26, 26)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var texts := VBoxContainer.new()
		texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texts.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(texts)
		for pair in [[title, 16, ComputerUI.C_TEXT], [preview, 13, ComputerUI.C_DIM]]:
			var l := ComputerUI.label(pair[0], pair[1], pair[2])
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			texts.add_child(l)
		var unread := 0
		if id == "inbox":
			unread = _state.unread_replies()
		elif id == "heir" and not _state.heir.get("seen", false):
			unread = 1
		ComputerUI.set_badge(b, unread)
		var badge := b.get_node("Badge") as Label
		badge.offset_left = -30
		badge.offset_right = -8
		badge.offset_top = 6
		badge.offset_bottom = 28


func _preview(id: String) -> String:
	if id == "heir":
		return "Đã trả lời: %s" % _state.heir["pick"] if _state.heir.has("pick") else "Đang chờ bạn trả lời"
	if id == "archive":
		return "%d vật chứng đã ghi nhận" % _state.found_clues.size()
	if _state.petitions.is_empty():
		return "Chưa có thư triệu tập"
	var p: Dictionary = _state.petitions.values().back()
	var status := "Chờ duyệt"
	if p["status"] != "waiting":
		status = "Phản hồi mới" if not p["read"] else ("Đã duyệt" if p["status"] == "approved" else "Từ chối")
	return "%s: %s" % [status, p.get("name", "")]


func _open_thread(id: String) -> void:
	_thread = id
	_notice = ""
	refresh.call_deferred()


# --- Ba cuộc trò chuyện ------------------------------------------------------------------

func _inbox_thread() -> void:
	_bubble(false, "Từ: %s" % OFFICER, "Chào Thám tử. Cần triệu tập ai, cứ gửi họ tên đầy đủ của người đó cho chúng tôi.")
	for id in _state.petitions:
		var p: Dictionary = _state.petitions[id]
		var names: Array = (p.get("attach", []) as Array).map(func(c: Variant) -> String: return CaseProgress.clue_name(str(c)))
		var letter := "- Đối tượng: %s" % p.get("name", id)
		if not names.is_empty():
			letter += "\n- Vật chứng liên kết: %s" % ", ".join(names)
		_bubble(true, "Từ: Thám tử", letter, "ĐỀ XUẤT TRIỆU TẬP:")
		if p["status"] == "waiting":
			_bubble(false, TEAM, "Trạng thái: Chờ duyệt…")
		elif not p["read"]:
			var card := _bubble(false, "%s · Vừa xong" % TEAM, "", "Có phản hồi mới")
			var open_btn := ComputerUI.button("Xem phản hồi", true, "mail", 16)
			open_btn.name = "ReadReply"
			open_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			open_btn.pressed.connect(_read.bind(str(id)))
			card.add_child(open_btn)
		elif p["status"] == "approved":
			var text := "Chúng tôi đã gửi giấy triệu tập. %s đã có mặt tại văn phòng để lấy lời khai." % p.get("name", id)
			if str(id) == "heir_fake":
				text += "\n\n" + str(HeirData.get_data().get("wrong_note", ""))
			if str(id) == "heir_real" and _state.heir.get("escaped", false):
				text += "\n\n" + str(HeirData.get_data().get("twist", ""))
			_bubble(false, TEAM, text, "[XÁC NHẬN - ĐÃ DUYỆT ĐỀ XUẤT TRIỆU TẬP]", C_APPROVED, ComputerUI.C_GOLD)
		else:
			_bubble(false, TEAM, str(p.get("reason", "")), "[TỪ CHỐI]", C_THEIRS, ComputerUI.C_RED)
	_show_notice()
	_compose()


## Thư công an về ba người xưng là con trai: ảnh gia đình, ba ảnh, ô trả lời một chữ.
func _heir_thread() -> void:
	if not _state.heir.get("seen", false):
		_state.heir["seen"] = true
		changed.emit.call_deferred()
	var data := HeirData.get_data()
	var card := _bubble(false, "Từ: %s" % OFFICER, str(data.get("mail", "")), "THƯ XÁC MINH NGƯỜI THỪA KẾ")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	_photo(row, str(data.get("old_photo", "")), "Ảnh 2 năm trước")
	for letter in data.get("photos", {}):
		_photo(row, str(data["photos"][letter]), "Người %s" % letter)
	if _state.heir.has("pick"):
		_bubble(true, "Từ: Thám tử", "Bạn đã trả lời: %s" % _state.heir["pick"])
		if _state.can_summon_heir():
			_bubble(false, TEAM, "Ý TƯỞNG: %s" % data.get("idea", ""))
		_show_notice()
		return
	_show_notice()
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	_composer.add_child(line)
	var answer := _field("HeirReply", "Gõ A, B hoặc C rồi gửi", "", 44)
	answer.max_length = 1
	answer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	answer.text_submitted.connect(_reply_heir)
	line.add_child(answer)
	var send := ComputerUI.button("Gửi trả lời", true, "send", 16)
	send.pressed.connect(func() -> void: _reply_heir(answer.text))
	line.add_child(send)


func _archive_thread() -> void:
	if _state.found_clues.is_empty():
		_bubble(false, "Lưu trữ", "Chưa có vật chứng nào được ghi nhận.")
	for id in _state.found_clues:
		var info := CaseProgress.card_info(id)
		_bubble(false, str(info.get("area", "")), str(info.get("description", "")), str(info.get("name", id)))


# --- Bong bóng thư -----------------------------------------------------------------------

## Một lá thư. `mine`: thư của thám tử (bên phải). Trả về cột bên trong để thêm nút hay ảnh.
func _bubble(mine: bool, sender: String, text: String, title := "", bg := Color(0, 0, 0, 0), edge := Color(0, 0, 0, 0)) -> VBoxContainer:
	var row := HBoxContainer.new()
	_messages.add_child(row)
	var space := Control.new()
	space.custom_minimum_size = Vector2(110, 0)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := bg if bg.a > 0.0 else (C_MINE if mine else C_THEIRS)
	card.add_theme_stylebox_override("panel", ComputerUI.box(fill, edge, 2 if edge.a > 0.0 else 0, 8, 10))
	if mine:
		row.add_child(space)
		row.add_child(card)
	else:
		row.add_child(card)
		row.add_child(space)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	card.add_child(line)
	# Con tem thư ở đầu thư đến, cuối thư đi.
	var stamp := PanelContainer.new()
	stamp.add_theme_stylebox_override("panel", ComputerUI.box(Color(0.86, 0.82, 0.70), Color(0.55, 0.25, 0.2), 2, 2, 6))
	stamp.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var envelope := ComputerIcon.new("mail", Color(0.5, 0.2, 0.18))
	envelope.custom_minimum_size = Vector2(24, 26)
	stamp.add_child(envelope)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	if mine:
		line.add_child(v)
		line.add_child(stamp)
	else:
		line.add_child(stamp)
		line.add_child(v)
	v.add_child(ComputerUI.label(sender, 13, ComputerUI.C_DIM, true))
	if not title.is_empty():
		v.add_child(ComputerUI.label(title, 16, ComputerUI.C_GOLD, true))
	if not text.is_empty():
		v.add_child(ComputerUI.label(text, 16, ComputerUI.C_TEXT, true))
	return v


func _photo(row: HBoxContainer, path: String, caption: String) -> void:
	var box := VBoxContainer.new()
	row.add_child(box)
	var pic := TextureRect.new()
	pic.texture = load(path)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(150, 170)
	box.add_child(pic)
	var text := ComputerUI.label(caption, 14)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(text)


func _show_notice() -> void:
	if not _notice.is_empty():
		_composer.add_child(ComputerUI.label(_notice, 15, ComputerUI.C_GOLD, true))


# --- Soạn thư ----------------------------------------------------------------------------

## Đáy hộp thư chỉ có một nút mở popup soạn. Đang soạn dở thì nút đổi thành "Gửi yêu cầu triệu tập".
func _compose() -> void:
	var drafted := not _person.strip_edges().is_empty() or not _attach.is_empty()
	var write := ComputerUI.button("Gửi yêu cầu triệu tập" if drafted else "Nhập yêu cầu triệu tập", true, "send", 17)
	write.name = "ComposeButton"
	write.custom_minimum_size = Vector2(0, 46)
	write.size_flags_horizontal = Control.SIZE_SHRINK_END
	write.pressed.connect(_open_popup)
	_composer.add_child(write)


## Popup soạn yêu cầu: nằm phía trên màn hình để bàn phím ảo trên điện thoại không che.
func _build_popup(root: Control) -> void:
	_popup = ColorRect.new()
	_popup.name = "ComposePopup"
	(_popup as ColorRect).color = Color(0, 0, 0, 0.65)
	_popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_popup.visible = false
	root.add_child(_popup)
	var card := PanelContainer.new()
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.offset_left = -320
	card.offset_right = 320
	card.offset_top = 60
	card.add_theme_stylebox_override("panel", ComputerUI.box(ComputerUI.C_PANEL, ComputerUI.C_GOLD, 2, 6, 18))
	_popup.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	v.add_child(ComputerUI.label("YÊU CẦU TRIỆU TẬP", 20, ComputerUI.C_GOLD))
	v.add_child(ComputerUI.label("Họ và tên người cần triệu tập", 15, ComputerUI.C_DIM))
	_name_field = _field("PersonName", "", "", 46)
	_name_field.max_length = 80
	_name_field.text_changed.connect(func(t: String) -> void:
		_person = t
		_popup_error.text = ""
		_confirm.disabled = t.strip_edges().is_empty())
	_name_field.text_submitted.connect(func(_t: String) -> void: _send())
	v.add_child(_name_field)
	v.add_child(ComputerUI.label("Vật chứng đính kèm (không bắt buộc)", 15, ComputerUI.C_DIM))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 130)
	v.add_child(scroll)
	_picker = HFlowContainer.new()
	_picker.name = "Picker"
	_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_picker)
	_popup_error = ComputerUI.label("", 15, ComputerUI.C_GOLD, true)
	v.add_child(_popup_error)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var cancel := ComputerUI.button("Huỷ", false, "", 16)
	cancel.name = "CancelButton"
	cancel.custom_minimum_size = Vector2(110, 44)
	cancel.pressed.connect(_close_popup)
	row.add_child(cancel)
	_confirm = ComputerUI.button("Xác nhận và gửi", true, "send", 16)
	_confirm.name = "ConfirmButton"
	_confirm.custom_minimum_size = Vector2(0, 44)
	_confirm.pressed.connect(_send)
	row.add_child(_confirm)


func _open_popup() -> void:
	_name_field.text = _person
	_popup_error.text = ""
	_confirm.disabled = _person.strip_edges().is_empty()
	_fill_picker()
	_popup.visible = true
	_name_field.grab_focus()
	_name_field.caret_column = _person.length()


## Đóng popup, giữ lại phần đang soạn.
func _close_popup() -> void:
	_popup.visible = false
	refresh.call_deferred()


## Các vật chứng đã ghi nhận: bấm để chọn hoặc bỏ chọn (nút vàng là đang chọn).
func _fill_picker() -> void:
	_empty(_picker)
	for id in _state.found_clues:
		var chip := ComputerUI.button(CaseProgress.clue_name(id), id in _attach, "", 15)
		chip.custom_minimum_size = Vector2(0, 38)
		chip.pressed.connect(_toggle_attach.bind(id))
		_picker.add_child(chip)
	if _state.found_clues.is_empty():
		_picker.add_child(ComputerUI.label("Chưa có vật chứng nào để đính kèm.", 15, ComputerUI.C_DIM))


func _field(field_name: String, hint: String, text: String, height: int) -> LineEdit:
	var field := LineEdit.new()
	field.name = field_name
	field.placeholder_text = hint
	field.text = text
	field.custom_minimum_size = Vector2(0, height)
	field.add_theme_stylebox_override("normal", ComputerUI.box(ComputerUI.C_SCREEN, ComputerUI.C_LINE, 1, 4, 8))
	field.add_theme_stylebox_override("focus", ComputerUI.box(Color(0, 0, 0, 0), ComputerUI.C_GOLD, 2, 4, 8))
	field.add_theme_color_override("font_color", ComputerUI.C_TEXT)
	field.add_theme_color_override("font_placeholder_color", Color(ComputerUI.C_DIM, 0.75))
	return field


func _toggle_attach(id: String) -> void:
	if id in _attach:
		_attach.erase(id)
	else:
		_attach.append(id)
	_fill_picker.call_deferred()


func _reply_heir(letter: String) -> void:
	if _state.reply_heir(letter):
		_notice = "Đã gửi câu trả lời cho công an."
		changed.emit()
	else:
		_notice = "Chỉ trả lời bằng một chữ A, B hoặc C."
	refresh.call_deferred()


func _send() -> void:
	var problem := _state.send_mail(_person, _attach)
	if problem.is_empty():
		_person = ""
		_attach.clear()
		_popup.visible = false
		_notice = "Đã gửi. Công an sẽ phản hồi trong thời gian sớm nhất, hãy thường xuyên kiểm tra mail."
		changed.emit()
		refresh.call_deferred()
	else:
		_popup_error.text = problem


func _read(witness_id: String) -> void:
	var who := str(_state.petitions[witness_id].get("name", witness_id))
	if _state.read_reply(witness_id):
		_notice = "Thư được duyệt. Sang ngày %d: %s đã có mặt ở văn phòng. Sổ có thêm một mảnh ghi chú về người này." % [_state.day, who]
	else:
		_notice = "Công an từ chối: %s" % _state.petitions[witness_id]["reason"]
	changed.emit()
	refresh.call_deferred()
