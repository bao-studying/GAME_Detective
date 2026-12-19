class_name DetectiveModel
extends Node3D
## Mô hình thám tử phong cách low-poly isometric hyper-casual, dựng hoàn toàn bằng mesh gốc của Godot.
## Mỗi khối là mesh nguyên thuỷ ít mặt (cầu 8 cạnh, viên nang 6-8 cạnh, vòng xuyến thô) được
## "ép phẳng" lúc chạy: mỗi mặt tam giác có pháp tuyến riêng nên ánh sáng tạo các mảng sáng tối rõ nét.
## Không dùng file ngoài, không viền, màu rực và gọn để đọc rõ ở góc nhìn isometric.
## Gốc toạ độ nằm ở chân, mặt nhìn về +Z, cao khoảng 1,55 m để khớp capsule va chạm.
## Chuyển động là hoạt ảnh thủ tục: đứng thở, chạy (theo vận tốc của CharacterBody3D cha),
## cúi nhặt đồ và khám xét bằng kính lúp. Hoạt ảnh chạy trong _physics_process để
## khớp với nội suy vật lý của dự án.

## Phát khi một hành động (pick_up / inspect) chạy xong.
signal action_finished(action: StringName)

const ACTION_NONE := &""
const ACTION_PICK_UP := &"pick_up"
const ACTION_INSPECT := &"inspect"

const PICK_UP_DURATION := 1.1
const INSPECT_DURATION := 1.6

## Kích thước khung xương (mét).
const FOOT_Y := 0.04
const THIGH := 0.30
const SHIN := 0.30
const STAND_WAIST_Y := 0.64
const ARM_SPLAY := 0.14

## Tốc độ chạy tham chiếu (khớp Player.speed) và nhịp bước.
const RUN_REFERENCE_SPEED := 5.0
const STRIDE_RATE := 2.2

@export_group("Hình dáng")
## Phóng to/thu nhỏ đầu quanh tâm đầu (1,0 = vừa phải, 1,3 = đầu to kiểu hyper-casual).
@export_range(0.8, 1.5, 0.01) var head_scale := 1.15

@export_group("Màu sắc")
@export var skin_color := Color(1.0, 0.80, 0.62)
@export var hair_color := Color(0.30, 0.18, 0.12)
@export var cap_color := Color(0.50, 0.48, 0.40)
@export var cap_dark_color := Color(0.36, 0.34, 0.28)
@export var coat_color := Color(0.36, 0.52, 0.34)
@export var coat_dark_color := Color(0.24, 0.36, 0.25)
@export var sweater_color := Color(1.0, 0.65, 0.16)
@export var shirt_color := Color(1.0, 0.96, 0.88)
@export var pants_color := Color(0.26, 0.30, 0.40)
@export var shoe_color := Color(0.62, 0.34, 0.16)
@export var leather_color := Color(0.78, 0.46, 0.18)
@export var glasses_color := Color(0.62, 0.32, 0.12)
@export var brass_color := Color(1.0, 0.80, 0.28)
@export var eye_color := Color(0.14, 0.10, 0.10)


## Một tư thế: góc (radian) của từng khớp. Dương = đưa về phía trước,
## riêng gối thì dương = gập ra sau, khuỷu thì dương = gập về phía trước.
class Pose:
	var waist_y := 0.64
	var waist_z := 0.0
	var lean := 0.0
	var head_pitch := 0.0
	var head_yaw := 0.0
	var sh_l := 0.0
	var el_l := 0.0
	var sh_r := 0.0
	var el_r := 0.0
	var th_l := 0.0
	var kn_l := 0.0
	var th_r := 0.0
	var kn_r := 0.0

	## Trộn tư thế này về phía `o` với trọng số w (0..1).
	func mix(o: Pose, w: float) -> void:
		waist_y = lerpf(waist_y, o.waist_y, w)
		waist_z = lerpf(waist_z, o.waist_z, w)
		lean = lerpf(lean, o.lean, w)
		head_pitch = lerpf(head_pitch, o.head_pitch, w)
		head_yaw = lerpf(head_yaw, o.head_yaw, w)
		sh_l = lerpf(sh_l, o.sh_l, w)
		el_l = lerpf(el_l, o.el_l, w)
		sh_r = lerpf(sh_r, o.sh_r, w)
		el_r = lerpf(el_r, o.el_r, w)
		th_l = lerpf(th_l, o.th_l, w)
		kn_l = lerpf(kn_l, o.kn_l, w)
		th_r = lerpf(th_r, o.th_r, w)
		kn_r = lerpf(kn_r, o.kn_r, w)


var _material_cache: Dictionary = {}
var _mesh_cache: Dictionary = {}

var _hips: Node3D
var _torso: Node3D
var _neck: Node3D
var _head: Node3D
var _thigh_l: Node3D
var _knee_l: Node3D
var _thigh_r: Node3D
var _knee_r: Node3D
var _shoulder_l: Node3D
var _elbow_l: Node3D
var _shoulder_r: Node3D
var _elbow_r: Node3D
var _hand_r: Node3D
var _hand_l: Node3D
var _flashlight_held: Node3D
## Đèn pin đang bật: giơ tay trái cầm đèn ra phía trước.
var _flashlight_on := false
var _light_weight := 0.0
var _magnifier: Node3D

var _body: CharacterBody3D
var _run_weight := 0.0
var _phase := 0.0
var _idle_time := 0.0
var _action: StringName = ACTION_NONE
var _action_time := 0.0


func _ready() -> void:
	_body = get_parent() as CharacterBody3D

	_hips = Node3D.new()
	_hips.name = "Hips"
	add_child(_hips)
	_torso = Node3D.new()
	_torso.name = "Torso"
	_hips.add_child(_torso)

	_build_legs()
	_build_torso()
	_build_strap_and_bag()
	_build_arms()
	_build_head()
	_build_magnifier()
	_build_flashlight_held()
	if _body != null and _body.has_signal("flashlight_toggled"):
		_body.connect("flashlight_toggled", _on_flashlight_toggled)
	_apply(_idle_pose())


## Cúi xuống nhặt đồ. Bỏ qua nếu đang làm hành động khác.
func play_pick_up() -> void:
	_start_action(ACTION_PICK_UP)


## Giơ kính lúp khám xét. Bỏ qua nếu đang làm hành động khác.
func play_inspect() -> void:
	_start_action(ACTION_INSPECT)


func is_acting() -> bool:
	return _action != ACTION_NONE


func _start_action(action: StringName) -> void:
	if is_acting():
		return
	_action = action
	_action_time = 0.0


func _physics_process(delta: float) -> void:
	var speed := 0.0
	if _body != null:
		speed = Vector2(_body.velocity.x, _body.velocity.z).length()
	var run_target := 0.0
	if speed > 0.3:
		run_target = clampf(speed / RUN_REFERENCE_SPEED, 0.0, 1.0)
	_run_weight = move_toward(_run_weight, run_target, delta * 8.0)
	_phase = fposmod(_phase + delta * speed * STRIDE_RATE, TAU)
	_idle_time += delta

	var pose := _idle_pose()
	pose.mix(_run_pose(), _run_weight)

	# Cầm đèn pin: tay trái giơ ra trước (hành động nhặt/khám xét ghi đè lên bên dưới).
	_light_weight = move_toward(_light_weight, 1.0 if _flashlight_on else 0.0, delta * 6.0)
	if _light_weight > 0.0:
		pose.sh_l = lerpf(pose.sh_l, 1.1, _light_weight)
		pose.el_l = lerpf(pose.el_l, 0.45, _light_weight)
	_flashlight_held.visible = _light_weight > 0.02 and not is_acting()

	var magnifier_visible := false
	if is_acting():
		_action_time += delta
		var duration := PICK_UP_DURATION
		var weight := 0.0
		var target: Pose
		if _action == ACTION_PICK_UP:
			weight = _envelope(_action_time, duration, 0.35, 0.4)
			target = _pick_up_pose(_action_time)
		else:
			duration = INSPECT_DURATION
			weight = _envelope(_action_time, duration, 0.35, 0.35)
			target = _inspect_pose(_action_time)
			magnifier_visible = weight > 0.02
		pose.mix(target, weight)
		if _action_time >= duration:
			var finished := _action
			_action = ACTION_NONE
			_magnifier.visible = false
			_apply(pose)
			action_finished.emit(finished)
			return
	_magnifier.visible = magnifier_visible
	_apply(pose)


## Tăng mượt lên 1, giữ, rồi giảm mượt về 0 ở cuối.
func _envelope(t: float, duration: float, rise: float, fall: float) -> float:
	return smoothstep(0.0, rise, t) * (1.0 - smoothstep(duration - fall, duration, t))


func _idle_pose() -> Pose:
	var p := Pose.new()
	var breath := sin(_idle_time * 2.0)
	p.lean = 0.012 * breath
	p.head_pitch = 0.025 * sin(_idle_time * 1.1)
	p.sh_l = 0.03 + 0.02 * breath
	p.sh_r = 0.03 + 0.02 * breath
	p.el_l = 0.12
	p.el_r = 0.12
	return p


func _run_pose() -> Pose:
	var p := Pose.new()
	var s := sin(_phase)
	var c := cos(_phase)
	p.waist_y = 0.60 + 0.03 * absf(s)
	p.lean = 0.14
	p.head_pitch = -0.08
	p.th_l = 0.8 * s
	p.th_r = -0.8 * s
	p.kn_l = 0.2 + 0.9 * clampf(c, 0.0, 1.0)
	p.kn_r = 0.2 + 0.9 * clampf(-c, 0.0, 1.0)
	p.sh_l = -0.75 * s
	p.sh_r = 0.75 * s
	p.el_l = 1.0
	p.el_r = 1.0
	return p


## Cúi gập gối, nghiêng người, tay phải với xuống đất rồi nhấc lên.
func _pick_up_pose(t: float) -> Pose:
	var p := Pose.new()
	var hip := 1.25
	var knee := 2.4
	p.th_l = hip
	p.th_r = hip
	p.kn_l = knee
	p.kn_r = knee
	# Giữ bàn chân đứng yên dưới sàn: tính độ cao và độ lệch của hông từ góc chân.
	p.waist_y = FOOT_Y + THIGH * cos(hip) + SHIN * cos(hip - knee)
	p.waist_z = -(THIGH * sin(hip) + SHIN * sin(hip - knee))
	p.lean = 0.9
	p.head_pitch = 0.1
	var reach := smoothstep(0.15, 0.5, t) * (1.0 - smoothstep(0.62, 0.95, t))
	p.sh_l = 1.0
	p.el_l = 0.3
	p.sh_r = lerpf(1.0, 1.35, reach)
	p.el_r = lerpf(0.3, 0.15, reach)
	return p


## Đứng, hơi cúi người, tay phải giơ kính lúp trước mặt, tay trái đặt gần cằm, đầu quét qua lại.
func _inspect_pose(t: float) -> Pose:
	var p := Pose.new()
	p.lean = 0.18
	p.head_pitch = 0.12
	p.head_yaw = 0.35 * sin(t * 3.2)
	p.sh_r = 0.55 + 0.05 * sin(t * 5.0)
	p.el_r = 2.0
	p.sh_l = 0.9
	p.el_l = 2.3
	return p


func _apply(p: Pose) -> void:
	_hips.position = Vector3(0.0, p.waist_y, p.waist_z)
	_torso.rotation.x = p.lean
	_neck.rotation = Vector3(p.head_pitch, p.head_yaw, 0.0)
	_shoulder_l.rotation = Vector3(-p.sh_l, 0.0, ARM_SPLAY)
	_elbow_l.rotation.x = -p.el_l
	_shoulder_r.rotation = Vector3(-p.sh_r, 0.0, -ARM_SPLAY)
	_elbow_r.rotation.x = -p.el_r
	_thigh_l.rotation.x = -p.th_l
	_knee_l.rotation.x = p.kn_l
	_thigh_r.rotation.x = -p.th_r
	_knee_r.rotation.x = p.kn_r


# --- Dựng mô hình ------------------------------------------------------------

func _build_legs() -> void:
	for side: float in [1.0, -1.0]:
		var thigh := Node3D.new()
		thigh.name = "ThighL" if side > 0.0 else "ThighR"
		thigh.position = Vector3(side * 0.11, 0.0, 0.0)
		_hips.add_child(thigh)
		_add(thigh, _capsule(0.095, 0.36, 6), pants_color, Vector3(0.0, -0.14, 0.0))

		var knee := Node3D.new()
		knee.name = "Knee"
		knee.position = Vector3(0.0, -THIGH, 0.0)
		thigh.add_child(knee)
		_add(knee, _capsule(0.085, 0.34, 6), pants_color, Vector3(0.0, -0.15, 0.0))
		# Giày: khối đa giác dẹt, mũi chìa ra phía trước.
		_blob(knee, Vector3(0.10, 0.065, 0.15), shoe_color, Vector3(0.0, -0.275, 0.045))

		if side > 0.0:
			_thigh_l = thigh
			_knee_l = knee
		else:
			_thigh_r = thigh
			_knee_r = knee


## Áo khoác dài: thân viên nang 8 cạnh, vạt xoè là một khối cầu dẹt, thắt lưng và cổ áo là vòng xuyến thô.
func _build_torso() -> void:
	_add(_torso, _capsule(0.25, 0.72, 8), coat_color, Vector3(0.0, 0.12, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.84))
	_blob(_torso, Vector3(0.29, 0.22, 0.245), coat_color, Vector3(0.0, -0.10, 0.0))
	_add(_torso, _torus(0.23, 0.27, 8, 4), coat_dark_color, Vector3(0.0, 0.04, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.84))
	_add(_torso, _torus(0.14, 0.195, 8, 4), coat_dark_color, Vector3(0.0, 0.415, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.84))
	# Áo len cam rực lộ ở ngực, cổ sơ mi trắng và hai ve áo tạo hình chữ V.
	_blob(_torso, Vector3(0.075, 0.14, 0.04), sweater_color, Vector3(0.0, 0.25, 0.200))
	for side: float in [1.0, -1.0]:
		_blob(_torso, Vector3(0.05, 0.035, 0.035), shirt_color, Vector3(side * 0.045, 0.385, 0.165),
				Vector3(0.0, 0.0, -side * 0.5))
		_add(_torso, _capsule(0.035, 0.27, 4), coat_dark_color, Vector3(side * 0.085, 0.25, 0.205),
				Vector3(0.0, 0.0, -side * 0.32))
	# Cổ.
	_neck = Node3D.new()
	_neck.name = "Neck"
	_neck.position = Vector3(0.0, 0.44, 0.0)
	_torso.add_child(_neck)
	_add(_neck, _capsule(0.07, 0.16, 6), skin_color, Vector3(0.0, 0.03, 0.0))


## Nửa bề dày theo z của áo khoác tại (x, y) trong hệ toạ độ thân (xấp xỉ, đủ để dây đeo bám áo).
func _coat_surface_z(x: float, y: float) -> float:
	# Thân viên nang: đoạn thẳng y 0.01..0.23, hai đầu là chỏm cầu bán kính 0.25, ép z còn 0.84.
	var dy := 0.0
	if y > 0.23:
		dy = y - 0.23
	elif y < 0.01:
		dy = y - 0.01
	var torso_z := 0.84 * sqrt(maxf(0.25 * 0.25 - dy * dy - x * x, 0.0))
	# Vạt áo: ellipsoid bán kính (0.29, 0.22, 0.245) tâm y = -0.10.
	var u := x / 0.29
	var v := (y + 0.10) / 0.22
	var skirt_z := 0.245 * sqrt(maxf(1.0 - u * u - v * v, 0.0))
	# Mặt áo là đa giác nên thấp hơn mặt cong một chút: nhân 0,97 rồi cộng nửa bề dày dây.
	return maxf(torso_z, skirt_z) * 0.97 + 0.012


## Dây đeo chéo từ vai phải xuống hông trái, vẽ bằng chuỗi khối dẹt bám theo mặt áo (cả trước lẫn sau),
## và chiếc túi đeo có nắp.
func _build_strap_and_bag() -> void:
	var top := Vector2(-0.17, 0.38)
	var bottom := Vector2(0.25, -0.02)
	var count := 9
	for i in count:
		var pos := top.lerp(bottom, float(i) / float(count - 1))
		var z := _coat_surface_z(pos.x, pos.y)
		var yaw := clampf(pos.x / 0.29, -0.95, 0.95)
		_blob(_torso, Vector3(0.04, 0.04, 0.014), leather_color, Vector3(pos.x, pos.y, z), Vector3(0.0, yaw, 0.0))
		_blob(_torso, Vector3(0.04, 0.04, 0.014), leather_color, Vector3(pos.x, pos.y, -z), Vector3(0.0, -yaw, 0.0))
	_blob(_torso, Vector3(0.11, 0.095, 0.06), leather_color, Vector3(0.27, -0.06, 0.13))
	_blob(_torso, Vector3(0.113, 0.05, 0.063), coat_dark_color, Vector3(0.27, 0.01, 0.135))
	_blob(_torso, Vector3(0.022, 0.022, 0.014), brass_color, Vector3(0.27, -0.025, 0.19))


func _build_arms() -> void:
	for side: float in [1.0, -1.0]:
		var shoulder := Node3D.new()
		shoulder.name = "ShoulderL" if side > 0.0 else "ShoulderR"
		shoulder.position = Vector3(side * 0.30, 0.38, 0.0)
		_torso.add_child(shoulder)
		_add(shoulder, _capsule(0.085, 0.32, 6), coat_color, Vector3(0.0, -0.12, 0.0))

		var elbow := Node3D.new()
		elbow.name = "Elbow"
		elbow.position = Vector3(0.0, -0.24, 0.0)
		shoulder.add_child(elbow)
		_add(elbow, _capsule(0.075, 0.32, 6), coat_color, Vector3(0.0, -0.12, 0.0))
		# Cổ tay áo là một vòng xuyến thô.
		_add(elbow, _torus(0.062, 0.095, 6, 4), coat_dark_color, Vector3(0.0, -0.205, 0.0))

		var hand := Node3D.new()
		hand.name = "Hand"
		hand.position = Vector3(0.0, -0.27, 0.0)
		elbow.add_child(hand)
		_blob(hand, Vector3(0.07, 0.07, 0.07), skin_color)

		if side > 0.0:
			_shoulder_l = shoulder
			_elbow_l = elbow
			_hand_l = hand
		else:
			_shoulder_r = shoulder
			_elbow_r = elbow
			_hand_r = hand


## Đầu đa giác với gương mặt tối giản: hai chấm mắt, kính tròn thô, mũ newsboy.
## Mọi toạ độ tính theo tâm đầu, bán kính gốc 0,2; head_scale phóng đại cả đầu quanh tâm.
func _build_head() -> void:
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0.0, 0.21, 0.0)
	_head.scale = Vector3.ONE * head_scale
	_neck.add_child(_head)

	_blob(_head, Vector3(0.20, 0.205, 0.195), skin_color, Vector3.ZERO, Vector3.ZERO, 10, 5)
	# Tóc ở gáy và hai bên, tai.
	_blob(_head, Vector3(0.205, 0.17, 0.20), hair_color, Vector3(0.0, 0.04, -0.03), Vector3.ZERO, 10, 5)
	for side: float in [1.0, -1.0]:
		_blob(_head, Vector3(0.03, 0.045, 0.04), skin_color, Vector3(side * 0.198, -0.03, 0.0), Vector3.ZERO, 6, 3)
		# Mắt chỉ là hai chấm đen, hơi dẹt cho vẻ lim dim.
		_blob(_head, Vector3(0.03, 0.026, 0.016), eye_color, Vector3(side * 0.08, -0.015, 0.176), Vector3.ZERO, 6, 3)
		# Kính tròn gọng nâu thô và gọng đeo tới tai.
		_add(_head, _torus(0.05, 0.072, 10, 4), glasses_color, Vector3(side * 0.082, -0.012, 0.178),
				Vector3(PI / 2.0, 0.0, 0.0))
		_add(_head, _capsule(0.009, 0.15, 4), glasses_color, Vector3(side * 0.198, -0.005, 0.10),
				Vector3(PI / 2.0, 0.0, 0.0))
	_add(_head, _capsule(0.009, 0.045, 4), glasses_color, Vector3(0.0, -0.005, 0.19),
			Vector3(0.0, 0.0, PI / 2.0))
	# Mũi là một khối nhỏ.
	_blob(_head, Vector3(0.03, 0.028, 0.03), skin_color, Vector3(0.0, -0.06, 0.188), Vector3.ZERO, 6, 3)

	# Mũ newsboy: chỏm đa giác dẹt, lưỡi trai ngắn cúi nhẹ, núm nhỏ trên đỉnh.
	_blob(_head, Vector3(0.235, 0.13, 0.245), cap_color, Vector3(0.0, 0.13, -0.005), Vector3.ZERO, 10, 5)
	_blob(_head, Vector3(0.12, 0.024, 0.09), cap_dark_color, Vector3(0.0, 0.065, 0.215), Vector3(0.12, 0.0, 0.0), 8, 3)
	_blob(_head, Vector3(0.024, 0.024, 0.024), cap_dark_color, Vector3(0.0, 0.258, 0.0), Vector3.ZERO, 6, 3)


## Kính lúp cầm ở tay phải, chỉ hiện khi khám xét.
## Cán nối tiếp hướng cẳng tay; vành kính nằm ở đầu cán, mặt kính quay về phía người cầm.
func _build_magnifier() -> void:
	_magnifier = Node3D.new()
	_magnifier.name = "Magnifier"
	_magnifier.visible = false
	_hand_r.add_child(_magnifier)
	_add(_magnifier, _capsule(0.016, 0.17, 4), shoe_color, Vector3(0.0, -0.08, 0.0))
	_add(_magnifier, _torus(0.066, 0.094, 10, 4), brass_color, Vector3(0.0, -0.22, 0.0), Vector3(PI / 2.0, 0.0, 0.0))

	var lens := MeshInstance3D.new()
	lens.mesh = _sphere(0.08, 10, 4)
	lens.position = Vector3(0.0, -0.22, 0.0)
	lens.scale = Vector3(1.0, 1.0, 0.08)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.93, 1.0, 0.4)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 1.0
	glass.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	lens.set_surface_override_material(0, glass)
	_magnifier.add_child(lens)


## Đèn pin cầm tay: thân dọc theo -Y của bàn tay trái, nên khi giơ tay thì đầu đèn hướng ra trước.
func _build_flashlight_held() -> void:
	_flashlight_held = Node3D.new()
	_flashlight_held.name = "FlashlightHeld"
	_flashlight_held.visible = false
	_hand_l.add_child(_flashlight_held)
	_add(_flashlight_held, _capsule(0.04, 0.26, 6), sweater_color, Vector3(0.0, -0.06, 0.0))
	var head := CylinderMesh.new()
	head.top_radius = 0.068
	head.bottom_radius = 0.048
	head.height = 0.08
	head.radial_segments = 6
	head.rings = 1
	_add(_flashlight_held, _flatten(head), Color(0.36, 0.40, 0.48), Vector3(0.0, -0.22, 0.0), Vector3(PI, 0.0, 0.0))
	var lens := _blob(_flashlight_held, Vector3(0.055, 0.012, 0.055), Color(1.0, 0.97, 0.75), Vector3(0.0, -0.265, 0.0))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.97, 0.75)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.95, 0.6)
	lens.set_surface_override_material(0, glow)


func _on_flashlight_toggled(on: bool) -> void:
	_flashlight_on = on


# --- Hàm hỗ trợ dựng mesh ----------------------------------------------------

## Thêm một MeshInstance3D với vật liệu mờ, không viền.
## Vật liệu dùng chung theo màu để không phải tạo hàng chục bản sao.
func _add(parent: Node3D, mesh: Mesh, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO,
		scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.set_surface_override_material(0, _material_for(color))
	parent.add_child(mi)
	return mi


func _material_for(color: Color) -> StandardMaterial3D:
	var key := color.to_html(true)
	if _material_cache.has(key):
		return _material_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_material_cache[key] = mat
	return mat


## Khối elip đa giác: cầu ít mặt (mặc định 8 cạnh x 4 vòng) ép theo `radii`.
func _blob(parent: Node3D, radii: Vector3, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO,
		segments := 8, rings := 4) -> MeshInstance3D:
	var r := maxf(radii.x, maxf(radii.y, radii.z))
	return _add(parent, _sphere(r, segments, rings), color, pos, rot, radii / r)


func _sphere(radius: float, segments: int, rings: int) -> Mesh:
	var key := "s|%s|%d|%d" % [snappedf(radius, 0.0001), segments, rings]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segments
	m.rings = rings
	var flat := _flatten(m)
	_mesh_cache[key] = flat
	return flat


func _capsule(radius: float, height: float, segments: int) -> Mesh:
	var key := "c|%s|%s|%d" % [snappedf(radius, 0.0001), snappedf(height, 0.0001), segments]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = segments
	m.rings = 2
	var flat := _flatten(m)
	_mesh_cache[key] = flat
	return flat


## Vòng xuyến: inner/outer là bán kính trong và ngoài của cả vành (ống dày = outer - inner).
## `segments` là số cạnh quanh vành, `tube_segments` là số cạnh quanh tiết diện ống.
func _torus(inner_radius: float, outer_radius: float, segments: int, tube_segments: int) -> Mesh:
	var key := "t|%s|%s|%d|%d" % [snappedf(inner_radius, 0.0001), snappedf(outer_radius, 0.0001), segments, tube_segments]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := TorusMesh.new()
	m.inner_radius = inner_radius
	m.outer_radius = outer_radius
	m.rings = segments
	m.ring_segments = tube_segments
	var flat := _flatten(m)
	_mesh_cache[key] = flat
	return flat


## Ép phẳng một mesh: tách mỗi tam giác thành 3 đỉnh riêng với pháp tuyến của chính mặt đó,
## nhờ vậy ánh sáng tạo các mảng sáng tối rõ nét kiểu low-poly.
func _flatten(source: Mesh) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var src_verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices := PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] != null:
		indices = arrays[Mesh.ARRAY_INDEX]
	else:
		for i in src_verts.size():
			indices.append(i)

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in range(0, indices.size() - 2, 3):
		var a := src_verts[indices[i]]
		var b := src_verts[indices[i + 1]]
		var c := src_verts[indices[i + 2]]
		# Godot coi mặt trước là chiều kim đồng hồ; Plane(a, b, c) cho đúng pháp tuyến đó.
		var n := (a - c).cross(a - b)
		if n.length_squared() < 0.0000000001:
			continue  # tam giác suy biến ở hai cực cầu
		n = n.normalized()
		verts.push_back(a)
		verts.push_back(b)
		verts.push_back(c)
		normals.push_back(n)
		normals.push_back(n)
		normals.push_back(n)

	var out := ArrayMesh.new()
	var flat_arrays := []
	flat_arrays.resize(Mesh.ARRAY_MAX)
	flat_arrays[Mesh.ARRAY_VERTEX] = verts
	flat_arrays[Mesh.ARRAY_NORMAL] = normals
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, flat_arrays)
	return out
