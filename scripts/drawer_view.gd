class_name DrawerView
extends CanvasLayer
## Cảnh mở ngăn kéo: camera cúi xuống, tay kéo ngăn ra, mỗi món có nhãn kính mờ; nút lấy ở góc phải dưới (hoặc phím D).
## Người gọi chỉ cần `open()` và nghe `taken` / `closed`.

signal taken(item_id: String)
signal closed

const LABELS := {
	"tool_notebook": ["Sổ tay", "look"],
}
## Camera so với gốc ngăn kéo lúc đóng.
const EYE := Vector3(0.0, 0.66, 0.82)
const AIM := Vector3(0.0, 0.02, 0.13)
const OPEN_TIME := 0.7

var active := false

var _drawer: DeskDrawer
var _rig: CameraRig
var _ids: Array = []
var _selected := 0
var _cards: Dictionary = {}
var _close: GlassButton
var _take_button: GlassButton
var _hand: Node3D
var _progress := 0.0
var _tween: Tween


func _ready() -> void:
	layer = 20
	visible = false
	_close = GlassButton.new("close", 64, "Đóng ngăn kéo (Esc)")
	_close.position = Vector2(24, 24)
	_close.pressed.connect(close)
	add_child(_close)
	# Cùng chỗ với nút Nhặt của cụm điều khiển (HUD ẩn trong lúc mở ngăn kéo).
	_take_button = GlassButton.new("pick", 96, "Lấy (D)")
	_take_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_take_button.offset_left = -120
	_take_button.offset_right = -24
	_take_button.offset_top = -120
	_take_button.offset_bottom = -24
	_take_button.pressed.connect(func() -> void:
		if _progress > 0.85 and not _ids.is_empty():
			_take(_ids[_selected]))
	add_child(_take_button)


## `ids`: các món còn trong ngăn kéo.
func open(drawer: DeskDrawer, rig: CameraRig, ids: Array) -> void:
	if active:
		return
	active = true
	visible = true
	_drawer = drawer
	_rig = rig
	_ids = ids.duplicate()
	_selected = 0
	_drawer.set_contents(_ids)
	var origin := drawer.global_position
	_rig.focus(Transform3D(Basis(), origin + EYE).looking_at(origin + AIM, Vector3.UP), OPEN_TIME)
	_hand = _build_hand()
	_drawer.add_child(_hand)
	_rebuild_cards()
	_animate(1.0)


func close() -> void:
	if not active:
		return
	active = false
	visible = false
	_drawer.highlight("")
	_rig.unfocus(OPEN_TIME * 0.7)
	_animate(0.0).finished.connect(func() -> void:
		if is_instance_valid(_hand):
			_hand.queue_free())
	closed.emit()


func _animate(target: float) -> Tween:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	# Chờ camera cúi xuống một nhịp rồi mới kéo.
	if target > 0.0:
		_tween.tween_interval(OPEN_TIME * 0.35)
	_tween.tween_method(func(t: float) -> void:
		_progress = t
		_drawer.set_open(t)
		, _progress, target, OPEN_TIME).set_trans(Tween.TRANS_BACK if target > 0.0 else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return _tween


func _process(_delta: float) -> void:
	if not active:
		return
	if is_instance_valid(_hand):
		_hand.global_position = _drawer.handle_position()
	var cam := get_viewport().get_camera_3d()
	var screen := get_viewport().get_visible_rect().size
	for i in _ids.size():
		var card := _cards[_ids[i]] as Control
		card.visible = _progress > 0.85
		var anchor := cam.unproject_position(_drawer.item_position(_ids[i]))
		var side := -1.0 if _ids[i] == "tool_notebook" else 1.0
		var pos := anchor + Vector2(side * 150.0, -190.0) - card.size / 2.0
		card.position = pos.clamp(Vector2(12, 100), screen - card.size - Vector2(12, 12))


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("interact") or event.is_action_pressed("pick_up"):
		if _ids.is_empty():
			close()
		elif _progress > 0.85:
			_take(_ids[_selected])
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		if not _ids.is_empty():
			_selected = (_selected + 1) % _ids.size()
			_rebuild_cards()
	else:
		return
	get_viewport().set_input_as_handled()


func _take(id: String) -> void:
	if not active or id not in _ids:
		return
	taken.emit(id)


## Người gọi báo đã cất được món vào giỏ.
func remove_item(id: String) -> void:
	_ids.erase(id)
	_selected = 0
	_drawer.set_contents(_ids)
	_rebuild_cards()


func _rebuild_cards() -> void:
	for card in _cards.values():
		card.queue_free()
	_cards.clear()
	_drawer.highlight(_ids[_selected] if not _ids.is_empty() else "")
	_take_button.visible = not _ids.is_empty()
	_take_button.set_state(true, true)
	var touch := DisplayServer.is_touchscreen_available()
	for i in _ids.size():
		var id: String = _ids[i]
		var chosen := i == _selected
		var sub := "Bấm nút Lấy" if touch else ("Nhấn D để lấy" if chosen else "←/→ để chọn")
		_cards[id] = _card(LABELS[id][0], sub, LABELS[id][1], chosen)


func _card(title: String, subtitle: String, icon_name: String, chosen: bool) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	card.visible = false
	card.add_child(Glass.new(18.0))
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	card.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	margin.add_child(row)
	var badge := GlassButton.new(icon_name, 52, "")
	badge.set_state(chosen)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(badge)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	row.add_child(text)
	for part in [[title, 24, GlassButton.CREAM, preload("res://art/fonts/BlackOpsOne-Regular.ttf")], [subtitle, 20, Color(0.957, 0.922, 0.851, 0.85), Hud.SMALL_FONT]]:
		var label := Label.new()
		label.text = part[0]
		label.add_theme_font_override("font", part[3])
		label.add_theme_font_size_override("font_size", part[1])
		label.add_theme_color_override("font_color", part[2])
		text.add_child(label)
	add_child(card)
	return card


## Bàn tay trái nắm tay kéo, cùng màu tay với tay cầm đèn pin.
func _build_hand() -> Node3D:
	var hand := Node3D.new()
	var skin := Color(0.96, 0.76, 0.58)
	var coat := Color(0.66, 0.47, 0.24)
	var part := func(pos: Vector3, radius: float, length: float, rot: Vector3, color: Color) -> void:
		var mesh := CapsuleMesh.new()
		mesh.radius = radius
		mesh.height = length
		var mi := DeskItemMesh._add(hand, pos, mesh, color)
		mi.rotation_degrees = rot
	for i in 4:
		part.call(Vector3(-0.036 + i * 0.024, 0.012, -0.006), 0.012, 0.065, Vector3(70, 0, 0), skin)
	part.call(Vector3(0, 0.002, 0.04), 0.038, 0.11, Vector3(80, 0, 0), skin)
	part.call(Vector3(0.048, -0.012, 0.014), 0.014, 0.07, Vector3(70, 0, 30), skin)
	part.call(Vector3(-0.05, -0.03, 0.2), 0.045, 0.26, Vector3(76, -20, 0), coat)
	return hand
