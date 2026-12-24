class_name HeldItemView
extends Node
## Hiện món đang cầm trên tay (Player.held_id).
## Góc nhìn thứ nhất: bàn tay và món đồ gắn vào camera (đèn pin do FlashlightViewmodel lo).
## Góc khác: món đồ gắn vào tay trái nhân vật, không sửa mô hình thám tử.

const FP_POS := Vector3(0.22, -0.17, -0.46)
const SKIN := Color(0.84, 0.60, 0.46)
const COAT := Color(0.66, 0.47, 0.24)

var player: Player
var rig: CameraRig

var _fp: Node3D
var _tp: Node3D
var _shown := ""
var _raise := 0.0
var _phase := 0.0
var _sway := Vector2.ZERO
var _last_look := Vector2.ZERO


func setup(p_player: Player, p_rig: CameraRig) -> void:
	player = p_player
	rig = p_rig
	_fp = Node3D.new()
	_fp.name = "HeldViewmodel"
	_fp.visible = false
	rig.get_node("Camera3D").add_child(_fp)
	_tp = Node3D.new()
	_tp.name = "HeldInHand"
	_tp.visible = false
	var hand := player.get_node("Model").get("_hand_l") as Node3D
	(hand if hand != null else player).add_child(_tp)


func _process(delta: float) -> void:
	if player == null:
		return
	if player.held_id != _shown:
		_rebuild(player.held_id)
	var id := _shown
	var first := rig.mode == CameraRig.Mode.FIRST
	var busy := player.is_acting_now()
	var lowered := player.viewmodel != null and player.viewmodel.lowered
	# Đèn pin đang bật thì mô hình thám tử tự vẽ đèn trên tay giơ ra.
	_tp.visible = not first and not id.is_empty() and not busy \
			and not (id == "tool_flashlight" and player.flashlight_on)
	_fp.visible = first and player.visible and not id.is_empty() and id != "tool_flashlight" \
			and not busy and not lowered
	if not _fp.visible:
		_raise = 0.0
		return
	_raise = move_toward(_raise, 1.0, delta * 4.0)
	var run := clampf(Vector2(player.velocity.x, player.velocity.z).length() / 5.0, 0.0, 1.0)
	_phase += delta * 9.0 * (0.4 + run)
	var cam := _fp.get_parent() as Camera3D
	var look := Vector2(cam.global_rotation.y, cam.global_rotation.x)
	var turn := Vector2(angle_difference(_last_look.x, look.x), look.y - _last_look.y)
	_last_look = look
	_sway = _sway.lerp(turn.limit_length(0.08), 1.0 - exp(-10.0 * delta))
	var bob := Vector3(sin(_phase * 0.5) * 0.012, absf(sin(_phase)) * 0.014, 0.0) * run
	var idle := sin(Time.get_ticks_msec() * 0.0014) * 0.003
	_fp.position = FP_POS + bob + Vector3(_sway.x * 0.5, idle - _sway.y * 0.5 - (1.0 - _raise) * 0.3, 0.0)
	_fp.rotation = Vector3(-_sway.y * 0.6, _sway.x * 0.8, sin(_phase * 0.5) * 0.02 * run)


func _rebuild(id: String) -> void:
	_shown = id
	_raise = 0.0
	for holder in [_fp, _tp]:
		for child in holder.get_children():
			holder.remove_child(child)
			child.queue_free()
	if id.is_empty():
		return
	var carried := _item(_tp, id)
	if id != "tool_flashlight":
		# Sổ / giấy dựng đứng, kẹp trong tay buông bên hông.
		carried.position = Vector3(0.03, -0.09, 0.05)
		carried.rotation_degrees = Vector3(90, 40, 0)
		carried.scale = Vector3.ONE * 1.35
		_build_first_person(id)


func _build_first_person(id: String) -> void:
	var item := _item(_fp, id)
	item.scale = Vector3.ONE * 0.72
	item.rotation_degrees = Vector3(68, 14, 6)
	# Ngón cái đè lên mép bìa, các ngón đỡ phía sau, cổ tay đi xuống góc phải màn hình.
	_capsule(Vector3(0.078, -0.055, 0.04), 0.018, 0.085, Vector3(0, 0, 55), SKIN)
	for i in 3:
		_capsule(Vector3(0.082, -0.035 - i * 0.03, -0.035), 0.014, 0.085, Vector3(0, 0, 80), SKIN)
	_capsule(Vector3(0.12, -0.095, 0.0), 0.042, 0.12, Vector3(0, 0, 40), SKIN)
	_capsule(Vector3(0.21, -0.21, 0.03), 0.055, 0.28, Vector3(-10, 0, 40), COAT)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-0.06, 0.1, 0.2)
	fill.light_color = Color(1.0, 0.86, 0.62)
	fill.light_energy = 0.2
	fill.omni_range = 0.9
	_fp.add_child(fill)
	for n in _fp.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _item(parent: Node3D, id: String) -> Node3D:
	var node := Node3D.new()
	node.name = "Item"
	parent.add_child(node)
	if id == "tool_flashlight":
		FlashlightMesh.build(node, false)
	elif not DeskItemMesh.build(node, id):
		DeskItemMesh._box(node, Vector3.ZERO, Vector3(0.2, 0.02, 0.15), Color(0.85, 0.75, 0.52))
	return node


func _capsule(pos: Vector3, radius: float, length: float, rot: Vector3, color: Color) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = length
	DeskItemMesh._add(_fp, pos, mesh, color).rotation_degrees = rot
