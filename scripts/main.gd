extends Node3D
## Màn thử nghiệm (prototype): nhân vật đi lại, khám xét một vật, lưu/tải tiến trình.
## Nội dung ở đây chỉ để kiểm tra đường ống build/deploy, sẽ thay bằng game thật sau.

const DIALOGUE_REOPEN_DELAY_MS := 300

@onready var player: Player = $Player
@onready var camera_rig: CameraRig = $CameraRig
@onready var hud: Hud = $HUD

var found_clues: Array[String] = []
var _dialogue_ended_at: int = -DIALOGUE_REOPEN_DELAY_MS



func _ready() -> void:
	player.camera_rig = camera_rig
	camera_rig.target = player
	camera_rig.global_position = player.global_position

	for node in get_tree().get_nodes_in_group("interactable"):
		var item := node as Interactable
		item.interacted.connect(_on_interacted.bind(item))
		item.too_far.connect(_on_too_far)

	for node in get_tree().get_nodes_in_group("talkable"):
		var npc := node as DialogueTrigger
		npc.interacted.connect(_on_talk.bind(npc))
		npc.too_far.connect(_on_too_far)
	Dialogic.timeline_ended.connect(_on_dialogue_ended)

	var saved := SaveManager.load_game()
	for clue_id in saved.get("found_clues", []):
		found_clues.append(str(clue_id))
	if not found_clues.is_empty():
		hud.show_message("Tiếp tục điều tra: đã có %d manh mối." % found_clues.size())


func _on_interacted(clue_id: StringName, item: Interactable) -> void:
	if _in_dialogue():
		return
	var id := String(clue_id)
	if id not in found_clues:
		found_clues.append(id)
		SaveManager.save_game({"found_clues": found_clues})
	hud.show_message("Đã khám xét: %s" % item.display_name)


func _on_talk(_clue_id: StringName, npc: DialogueTrigger) -> void:
	if _in_dialogue():
		return
	# Đứng yên và ẩn HUD (kể cả joystick) trong lúc nói chuyện.
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	hud.hide()
	Dialogic.start(npc.timeline_path)


func _on_dialogue_ended() -> void:
	player.set_physics_process(true)
	hud.show()
	_dialogue_ended_at = Time.get_ticks_msec()


## Đang hội thoại, hoặc vừa đóng: cú chạm đóng hội thoại không được mở lại ngay.
func _in_dialogue() -> bool:
	return Dialogic.current_timeline != null or Time.get_ticks_msec() - _dialogue_ended_at < DIALOGUE_REOPEN_DELAY_MS


func _on_too_far(_clue_id: StringName) -> void:
	if _in_dialogue():
		return
	hud.show_message("Lại gần hơn để khám xét.")
