extends Node3D
## Màn thử nghiệm (prototype): nhân vật đi lại, khám xét một vật, lưu/tải tiến trình.
## Nội dung ở đây chỉ để kiểm tra đường ống build/deploy, sẽ thay bằng game thật sau.

const DIALOGUE_REOPEN_DELAY_MS := 300

@onready var player: Player = $Player
@onready var camera_rig: CameraRig = $CameraRig
@onready var hud: Hud = $HUD
@onready var notebook: ClueNotebook = $ClueNotebook

var found_clues: Array[String] = []
## Công cụ đã nhặt (chưa lưu vào file save; định dạng save sẽ chốt ở task 09).
var tools: Array[String] = []
## Tên khu vực nhân vật đang đứng (rỗng khi chưa xác định).
var current_area: String = ""

var _zones: Array[AreaZone] = []
var _dialogue_ended_at: int = -DIALOGUE_REOPEN_DELAY_MS



## Điện thoại / máy cảm ứng: render 3D ở 75% độ phân giải để nhẹ máy (giao diện 2D vẫn nét).
const MOBILE_3D_SCALE := 0.75


func _apply_mobile_quality() -> void:
	var touch := OS.has_feature("mobile")
	if not touch and OS.has_feature("web"):
		touch = bool(JavaScriptBridge.eval("(navigator.maxTouchPoints || 0) > 0 && window.matchMedia('(pointer: coarse)').matches", true))
	if touch:
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		get_viewport().scaling_3d_scale = MOBILE_3D_SCALE


func _ready() -> void:
	_apply_mobile_quality()
	player.camera_rig = camera_rig
	camera_rig.target = player
	camera_rig.global_position = player.global_position

	for node in get_tree().get_nodes_in_group("interactable"):
		var item := node as Interactable
		item.interacted.connect(_on_interacted)
		item.too_far.connect(_on_too_far)
	Dialogic.timeline_ended.connect(_on_dialogue_ended)

	hud.notebook_pressed.connect(_toggle_notebook)
	hud.flashlight_pressed.connect(player.toggle_flashlight)
	player.flashlight_toggled.connect(hud.set_flashlight_on)
	notebook.closed.connect(_on_notebook_closed)

	for node in get_tree().get_nodes_in_group("light_reveal"):
		(node as LightReveal).revealed.connect(_on_revealed)

	for node in get_tree().get_nodes_in_group("area_zones"):
		_zones.append(node as AreaZone)

	var saved := SaveManager.load_game()
	for clue_id in saved.get("found_clues", []):
		found_clues.append(str(clue_id))
	if not found_clues.is_empty():
		hud.show_message("Tiếp tục điều tra: đã có %d manh mối." % found_clues.size())


func _process(_delta: float) -> void:
	for zone in _zones:
		if zone.contains(player.global_position):
			if zone.display_name != current_area:
				# Lần đầu (vừa vào game) chỉ ghi nhận, không báo.
				var first := current_area.is_empty()
				current_area = zone.display_name
				if not first:
					hud.show_message("Khu vực: %s" % current_area)
			break


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_notebook"):
		_toggle_notebook()


## Mở/đóng sổ manh mối (nút trên HUD hoặc phím J). Không mở khi đang hội thoại.
func _toggle_notebook() -> void:
	if notebook.visible:
		notebook.close()
		return
	if Dialogic.current_timeline != null:
		return
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	notebook.open(found_clues)


func _on_notebook_closed() -> void:
	player.set_physics_process(true)


## Một điểm vào chung cho mọi tương tác; chia việc theo loại.
func _on_interacted(item: Interactable) -> void:
	if _in_dialogue():
		return
	match item.kind:
		Interactable.Kind.OBJECT:
			_examine(item)
		Interactable.Kind.NPC:
			_talk(item as DialogueTrigger)
		Interactable.Kind.TOOL:
			_pick_up(item as ToolPickup)


func _examine(item: Interactable) -> void:
	player.play_inspect(item.global_position)
	var id := String(item.clue_id)
	var clue := ClueDatabase.get_clue(id)
	if clue.is_empty():
		push_warning("Manh mối %s chưa có trong data/clues.json" % id)
	var clue_name := str(clue.get("name", item.display_name))
	if id in found_clues:
		hud.show_message(tr("Đã có trong sổ: %s") % clue_name)
		return
	found_clues.append(id)
	SaveManager.save_game({"found_clues": found_clues})
	hud.show_message(tr("Tìm thấy manh mối: %s") % clue_name)


func _talk(npc: DialogueTrigger) -> void:
	# Đứng yên và ẩn HUD (kể cả joystick) trong lúc nói chuyện.
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	hud.hide()
	Dialogic.start(npc.timeline_path)


func _pick_up(tool: ToolPickup) -> void:
	player.play_pick_up(tool.global_position)
	var id := String(tool.tool_id)
	if id not in tools:
		tools.append(id)
	tool.queue_free()
	if tool.tool_id == &"flashlight":
		player.has_flashlight = true
		hud.show_flashlight_button(true)
		hud.show_message("Đã nhặt: %s (nhấn F hoặc nút Đèn pin)" % tool.display_name)
	else:
		hud.show_message("Đã nhặt: %s" % tool.display_name)


func _on_revealed(item: LightReveal) -> void:
	hud.show_message("Đèn pin chiếu ra: %s" % item.display_name)


func _on_dialogue_ended() -> void:
	player.set_physics_process(true)
	hud.show()
	_dialogue_ended_at = Time.get_ticks_msec()


## Đang hội thoại, hoặc vừa đóng: cú chạm đóng hội thoại không được mở lại ngay.
func _in_dialogue() -> bool:
	return notebook.visible or Dialogic.current_timeline != null or Time.get_ticks_msec() - _dialogue_ended_at < DIALOGUE_REOPEN_DELAY_MS


func _on_too_far(_item: Interactable) -> void:
	if _in_dialogue():
		return
	hud.show_message("Lại gần hơn để khám xét.")
