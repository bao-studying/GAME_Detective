extends Node3D
## Màn thử nghiệm (prototype): nhân vật đi lại, khám xét một vật, lưu/tải tiến trình.
## Nội dung ở đây chỉ để kiểm tra đường ống build/deploy, sẽ thay bằng game thật sau.

@onready var player: Player = $Player
@onready var camera_rig: CameraRig = $CameraRig
@onready var hud: Hud = $HUD

var found_clues: Array[String] = []


func _ready() -> void:
	player.camera_rig = camera_rig
	camera_rig.target = player
	camera_rig.global_position = player.global_position

	for node in get_tree().get_nodes_in_group("interactable"):
		var item := node as Interactable
		item.interacted.connect(_on_interacted.bind(item))
		item.too_far.connect(_on_too_far)

	var saved := SaveManager.load_game()
	for clue_id in saved.get("found_clues", []):
		found_clues.append(str(clue_id))
	if not found_clues.is_empty():
		hud.show_message("Tiếp tục điều tra: đã có %d manh mối." % found_clues.size())


func _on_interacted(clue_id: StringName, item: Interactable) -> void:
	var id := String(clue_id)
	if id not in found_clues:
		found_clues.append(id)
		SaveManager.save_game({"found_clues": found_clues})
	hud.show_message("Đã khám xét: %s" % item.display_name)


func _on_too_far(_clue_id: StringName) -> void:
	hud.show_message("Lại gần hơn để khám xét.")
