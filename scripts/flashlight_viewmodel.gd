class_name FlashlightViewmodel
extends Node3D
## Đèn pin vàng và bàn tay cầm đèn ở góc nhìn thứ nhất (gắn làm con của Camera3D), như ảnh tham chiếu:
## bàn tay trái ló lên từ góc dưới bên phải màn hình, ngón cuộn quanh thân đèn, ngón cái trên nút bấm,
## đầu đèn chĩa chếch lên phía trước. Mô hình dựng bởi FlashlightMesh.
## Chỉ hiện khi đang ở góc nhìn thứ nhất và nhân vật đã nhặt đèn. Bật/tắt đèn: ngón cái ấn nút, đèn khựng nhẹ,
## kính sáng lên; khi đi bộ đèn đung đưa theo nhịp bước.
##
## Đèn chiếu thật (SpotLight3D "Flashlight" của Player) được kéo về đúng đầu đèn và hướng theo camera
## (có cả góc ngẩng/cúi) khi ở góc nhìn thứ nhất; ra khỏi góc này thì trả về vị trí cũ.

const REST_POS := Vector3(0.2, -0.2, -0.36)
## Chếch vào giữa (yaw) và ngẩng lên (pitch) so với hướng nhìn, độ.
const AIM_YAW_DEG := 11.0
const AIM_PITCH_DEG := 16.0
const BOB_SPEED := 9.0

var player: Player
var camera: Camera3D

var _torch: Node3D
var _button: Node3D
var _lens_mat: StandardMaterial3D
var _core_mat: StandardMaterial3D
var _fill: OmniLight3D
var _spot: SpotLight3D
var _spot_home: Transform3D
var _spot_home_set := false
var _weight := 0.0          # 0 = hạ xuống/ẩn, 1 = đã nâng lên
var _on_weight := 0.0       # độ sáng của kính
var _press := 0.0           # hoạt ảnh ấn nút/khựng đèn, 1 -> 0
var _bob_phase := 0.0
var _bob_amount := 0.0
var _prev_on := false
var _sway := Vector2.ZERO    # trễ nhẹ khi xoay nhìn, cho đỡ cứng
var _last_look := Vector2.ZERO


func _ready() -> void:
	name = "FlashlightViewmodel"
	position = REST_POS
	_torch = FlashlightMesh.build(self, true, Color(0.84, 0.60, 0.46))
	_torch.basis = _aim_basis()
	_button = _torch.get_node("Button") as Node3D
	var lens_glass := _torch.get_node("LensGlass") as MeshInstance3D
	_lens_mat = (lens_glass.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	lens_glass.material_override = _lens_mat
	for n in _torch.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Ánh sáng bổ trợ nhỏ để bàn tay và thân đèn vẫn đọc được trong phòng tối.
	_fill = OmniLight3D.new()
	_fill.position = Vector3(-0.05, 0.12, 0.2)
	_fill.light_color = Color(1.0, 0.86, 0.62)
	_fill.light_energy = 0.15
	_fill.omni_range = 1.1
	_fill.shadow_enabled = false
	add_child(_fill)
	visible = false


func setup(p_player: Player, p_camera: Camera3D) -> void:
	player = p_player
	camera = p_camera
	_spot = player.get_node_or_null("Flashlight") as SpotLight3D
	if _spot != null:
		_spot_home = _spot.transform
		_spot_home_set = true
	player.flashlight_toggled.connect(_on_toggled)


## Hướng đèn trong hệ camera: thân đèn (trục -Y) chĩa ra phía trước (-Z), kèm góc chếch.
func _aim_basis() -> Basis:
	var b := Basis(Vector3.RIGHT, PI / 2.0)
	b = Basis(Vector3.UP, deg_to_rad(AIM_YAW_DEG)) * b
	b = Basis(Vector3.RIGHT, deg_to_rad(AIM_PITCH_DEG)) * b
	return b


func _on_toggled(on: bool) -> void:
	if on != _prev_on:
		_press = 1.0
	_prev_on = on


## Vị trí kính đèn trong toạ độ thế giới.
func lens_global_position() -> Vector3:
	return _torch.get_node("Lens").global_position


## Đang cúi nhìn đồ ở cự ly gần.
var lowered := false
var _aside := 0.0


func is_active() -> bool:
	return visible


func _process(delta: float) -> void:
	if player == null or camera == null:
		return
	var first := camera.get_parent() is CameraRig and (camera.get_parent() as CameraRig).mode == CameraRig.Mode.FIRST
	var want := first and player.visible and player.has_flashlight and player.held_id == "tool_flashlight" and not player.is_acting_now()
	_weight = move_toward(_weight, 1.0 if want else 0.0, delta * 5.0)
	visible = _weight > 0.01
	_on_weight = move_toward(_on_weight, 1.0 if player.flashlight_on else 0.0, delta * 9.0)
	_press = move_toward(_press, 0.0, delta * 4.5)

	# Đung đưa theo tốc độ chạy.
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	_bob_amount = move_toward(_bob_amount, clampf(speed / 5.0, 0.0, 1.0), delta * 6.0)
	_bob_phase += delta * BOB_SPEED * (0.4 + _bob_amount)
	var idle := sin(Time.get_ticks_msec() * 0.0014) * 0.0025
	var bob := Vector3(sin(_bob_phase * 0.5) * 0.012, absf(sin(_bob_phase)) * 0.014, 0.0) * _bob_amount
	# Khi cúi nhìn ngăn kéo: dạt đèn sang phải và hạ xuống để không che đồ, giảm sáng để giấy không cháy.
	_aside = move_toward(_aside, 1.0 if lowered else 0.0, delta * 3.0)
	bob += Vector3(0.09, -0.05, 0.0) * _aside
	var dip := sin(_press * PI)   # 0 -> 1 -> 0 khi ấn nút
	var raise := (1.0 - ease(_weight, 0.4))
	position = REST_POS + bob + Vector3(0.0, idle - 0.07 * dip - 0.45 * raise, 0.025 * dip + 0.15 * raise)
	_torch.basis = _aim_basis() * Basis(Vector3.UP, 0.0)
	_torch.rotation.x += deg_to_rad(-4.0) * dip
	var look := Vector2(camera.global_rotation.y, camera.global_rotation.x)
	var turn := Vector2(angle_difference(_last_look.x, look.x), look.y - _last_look.y)
	_last_look = look
	_sway = _sway.lerp(turn.limit_length(0.08), 1.0 - exp(-10.0 * delta))
	position += Vector3(_sway.x * 0.5, -_sway.y * 0.5, 0.0)
	rotation = Vector3(-_sway.y * 0.6, _sway.x * 0.8, 0.0)

	# Ngón cái ấn nút: nút lún vào trong thân (+Z cục bộ).
	_button.position.z = -0.038 + 0.007 * dip
	# Kính sáng lên khi bật.
	_lens_mat.emission_energy_multiplier = lerpf(0.0, 2.6, _on_weight)
	_lens_mat.albedo_color = Color(0.55, 0.52, 0.42).lerp(FlashlightMesh.LENS_COLOR, _on_weight)
	_lens_mat.emission_enabled = _on_weight > 0.02
	_fill.light_energy = lerpf(0.12, 0.35, _on_weight)

	_drive_spot(first)


## Đèn chiếu thật bám theo kính và hướng nhìn của camera.
func _drive_spot(first: bool) -> void:
	if _spot == null or not _spot_home_set:
		return
	if first:
		var forward := -camera.global_transform.basis.z
		# Chếch nhẹ theo hướng thân đèn để vệt sáng khớp với đầu đèn đang cầm.
		var aim := (-_torch.global_transform.basis.y).lerp(forward, 0.6).normalized()
		var origin := lens_global_position()
		_spot.global_transform = Transform3D(Basis.looking_at(aim, Vector3.UP), origin)
	else:
		_spot.transform = _spot_home
