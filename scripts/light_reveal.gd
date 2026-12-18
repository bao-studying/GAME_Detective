class_name LightReveal
extends Node3D
## Chi tiết ẩn: chỉ hiện khi đèn pin của nhân vật đang bật và chiếu trúng (trong tầm và trong hình nón).
## Con của node này là phần hiển thị; chúng bị ẩn cho tới khi được chiếu.

signal revealed(item: LightReveal)

@export var display_name: String = "Chi tiết ẩn"

var _found: bool = false


func _ready() -> void:
	_set_shown(false)


func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	var lit := player.flashlight_on and _is_lit_by(player)
	_set_shown(lit)
	if lit and not _found:
		_found = true
		revealed.emit(self)


func _is_lit_by(player: Player) -> bool:
	var to_me := global_position - player.global_position
	to_me.y = 0.0
	var dist := to_me.length()
	if dist > Player.FLASHLIGHT_RANGE:
		return false
	if dist < 0.01:
		return true
	return rad_to_deg(player.facing().angle_to(to_me / dist)) <= Player.FLASHLIGHT_HALF_ANGLE_DEG


func _set_shown(shown: bool) -> void:
	for child in get_children():
		if child is Node3D:
			(child as Node3D).visible = shown
