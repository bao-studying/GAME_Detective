class_name DetectiveModel
extends Node3D
## Mô hình thám tử dạng mascot (khoảng 4 đầu), dựng hoàn toàn bằng mesh gốc của Godot, không dùng file ngoài.
## Khối tròn nhẵn (cầu, viên nang, vòng xuyến, mặt tròn xoay, ống) với bóng mịn, không viền.
## Trang phục: mũ newsboy có đường may, kính tròn gọng đậm, khăn vàng, áo măng tô nâu có ve áo (tách lớp khỏi
## vest bên trong), đai lưng, quần jeans xắn gấu, bốt da, túi đeo chéo. Dáng đứng chủ động lệch trục, chạy có đà.
## Gốc toạ độ nằm ở chân, mặt nhìn về +Z, cao khoảng 1,55 m để khớp capsule va chạm.
## Chuyển động là hoạt ảnh thủ tục: đứng thở, chạy (theo vận tốc của CharacterBody3D cha),
## cúi nhặt đồ và khám xét bằng kính lúp. Hoạt ảnh chạy trong _physics_process để
## khớp với nội suy vật lý của dự án.

## Phát khi một hành động (pick_up / inspect) chạy xong.
signal action_finished(action: StringName)

const ACTION_NONE := &""
const ACTION_PICK_UP := &"pick_up"
const ACTION_INSPECT := &"inspect"
const ACTION_GRAB := &"grab"   # giữ chặt chân một người (kéo dài tới khi gọi end_grab)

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

## Bán kính các chi (mét): mỗi chi một bán kính duy nhất để chỗ gập liền mạch.
const LEG_RADIUS := 0.08
const ARM_RADIUS := 0.07

## Hồ sơ áo khoác (bán kính, độ cao) trong hệ toạ độ thân, từ đỉnh vai xuống gấu áo.
## Được làm mượt bằng spline rồi quay quanh trục y, ép dẹt theo z bởi COAT_Z_SCALE.
const COAT_PROFILE := [
	Vector2(0.0, 0.48), Vector2(0.10, 0.47), Vector2(0.17, 0.44), Vector2(0.22, 0.39),
	Vector2(0.245, 0.32), Vector2(0.25, 0.23), Vector2(0.235, 0.10), Vector2(0.225, 0.02),
	Vector2(0.25, -0.08), Vector2(0.285, -0.20), Vector2(0.30, -0.30), Vector2(0.29, -0.345),
	Vector2(0.0, -0.36),
]
const COAT_Z_SCALE := 0.84

@export_group("Hình dáng")
## Phóng to/thu nhỏ đầu quanh tâm đầu: 0,95 cho tỉ lệ khoảng 4 đầu (mascot); từ 1,2 trở lên là kiểu chibi.
@export_range(0.8, 1.5, 0.01) var head_scale := 0.95

@export_group("Màu sắc")
@export var skin_color := Color(0.96, 0.76, 0.60)
@export var hair_color := Color(0.27, 0.16, 0.10)
@export var cap_color := Color(0.52, 0.50, 0.41)
@export var cap_dark_color := Color(0.37, 0.35, 0.28)
@export var coat_color := Color(0.64, 0.46, 0.28)
@export var coat_dark_color := Color(0.50, 0.34, 0.19)
@export var vest_color := Color(0.31, 0.21, 0.14)
@export var scarf_color := Color(0.94, 0.72, 0.22)
@export var sweater_color := Color(1.0, 0.66, 0.18)
@export var pants_color := Color(0.27, 0.40, 0.60)
@export var pants_cuff_color := Color(0.58, 0.72, 0.86)
@export var shoe_color := Color(0.44, 0.26, 0.14)
@export var sole_color := Color(0.22, 0.14, 0.09)
@export var leather_color := Color(0.34, 0.20, 0.11)
@export var bag_color := Color(0.52, 0.31, 0.15)
@export var glasses_color := Color(0.20, 0.12, 0.08)
@export var brass_color := Color(1.0, 0.82, 0.30)
@export var eye_white_color := Color(0.98, 0.96, 0.93)
@export var iris_color := Color(0.38, 0.22, 0.11)
@export var eye_color := Color(0.10, 0.07, 0.07)
@export var mouth_color := Color(0.52, 0.24, 0.22)
@export var blush_color := Color(0.98, 0.62, 0.54)
@export var shadow_alpha := 0.22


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
	## Góc xoay của vạt áo quanh đai lưng: dương = gấu áo bay ra sau.
	var skirt := 0.0
	## Xoay quanh trục dọc: vai (thân trên) và hông xoay ngược nhau cho dáng lệch trục. Dương = vai phải đưa ra trước.
	var torso_yaw := 0.0
	var hips_yaw := 0.0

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
		skirt = lerpf(skirt, o.skirt, w)
		torso_yaw = lerpf(torso_yaw, o.torso_yaw, w)
		hips_yaw = lerpf(hips_yaw, o.hips_yaw, w)


var _material_cache: Dictionary = {}
var _mesh_cache: Dictionary = {}
var _coat_cache := PackedVector2Array()

var _hips: Node3D
var _skirt: Node3D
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

	_build_shadow()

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


## Hai tay giữ chặt phía trước và giằng co, cho tới khi gọi end_grab().
func start_grab() -> void:
	_action = ACTION_GRAB
	_action_time = 0.0


func end_grab() -> void:
	if _action == ACTION_GRAB:
		_action = ACTION_NONE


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

	if _action == ACTION_GRAB:
		_action_time += delta
		pose.mix(_grab_pose(_action_time), smoothstep(0.0, 0.25, _action_time))
		_magnifier.visible = false
		_apply(pose)
		return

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


## Dáng đứng chủ động, không phải "khúc gỗ": trọng tâm dồn về phía trước, chân trái bước lên còn chân phải lùi sau,
## vai xoay chéo ngược với hông, đầu quay nhẹ, hai tay buông lệch (trái ra sau, phải ra trước).
## Nhờ vậy sang dáng chạy chỉ cần nhấn thêm đà, không phải đổi cả bộ khung.
func _idle_pose() -> Pose:
	var p := Pose.new()
	var breath := sin(_idle_time * 2.0)
	p.waist_y = 0.63
	p.lean = 0.10 + 0.012 * breath
	p.torso_yaw = 0.20
	p.hips_yaw = -0.10
	p.head_yaw = -0.14 + 0.03 * sin(_idle_time * 0.9)
	p.head_pitch = -0.05 + 0.025 * sin(_idle_time * 1.1)
	p.th_l = 0.24
	p.kn_l = 0.16
	p.th_r = -0.20
	p.kn_r = 0.02
	p.sh_l = -0.30 + 0.02 * breath
	p.el_l = 0.55
	p.sh_r = 0.38 + 0.02 * breath
	p.el_r = 0.85
	p.skirt = 0.06 + 0.02 * breath
	return p


## Chạy có đà: người chúi về trước, vai và hông xoay ngược nhau theo nhịp bước, tay co mạnh vung ngược chân.
func _run_pose() -> Pose:
	var p := Pose.new()
	var s := sin(_phase)
	var c := cos(_phase)
	p.waist_y = 0.59 + 0.035 * absf(s)
	p.lean = 0.30
	p.torso_yaw = 0.30 * s
	p.hips_yaw = -0.16 * s
	p.head_pitch = -0.22
	p.head_yaw = -0.12 * s
	p.th_l = 0.85 * s
	p.th_r = -0.85 * s
	p.kn_l = 0.25 + 1.0 * clampf(c, 0.0, 1.0)
	p.kn_r = 0.25 + 1.0 * clampf(-c, 0.0, 1.0)
	p.sh_l = -0.95 * s
	p.sh_r = 0.95 * s
	p.el_l = 1.35
	p.el_r = 1.35
	# Vạt áo bay ra sau khi chạy và đung đưa theo nhịp bước.
	p.skirt = 0.45 + 0.12 * sin(_phase * 2.0 + 0.6)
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
	# Cúi sâu thì hất vạt áo ra sau cho khỏi chạm sàn.
	p.skirt = 1.1
	return p


## Đứng, hơi cúi người, tay phải giơ kính lúp ra trước (cẳng tay hướng về phía trước, kính ở trên cán),
## tay trái buông, đầu quét qua lại.
func _inspect_pose(t: float) -> Pose:
	var p := Pose.new()
	p.lean = 0.12
	p.head_pitch = 0.15
	p.head_yaw = 0.35 * sin(t * 3.2)
	p.sh_r = 0.95 + 0.05 * sin(t * 5.0)
	p.el_r = 0.75
	p.sh_l = 0.15
	p.el_l = 0.2
	p.skirt = 0.12
	return p


## Giằng co: thân nghiêng hẳn về trước, hai tay giơ cao nắm chặt, chân chống rộng, người giật theo nhịp.
func _grab_pose(t: float) -> Pose:
	var p := Pose.new()
	var tug := sin(t * 11.0)
	p.waist_y = 0.58
	p.waist_z = 0.03 * tug
	p.lean = 0.45 + 0.10 * tug
	p.head_pitch = -0.35
	p.head_yaw = 0.0
	p.torso_yaw = 0.12 * sin(t * 7.0)
	p.hips_yaw = 0.0
	p.th_l = 0.55
	p.kn_l = 0.55
	p.th_r = -0.35
	p.kn_r = 0.35
	p.sh_l = 1.40 + 0.08 * tug
	p.el_l = 0.15
	p.sh_r = 1.40 - 0.08 * tug
	p.el_r = 0.15
	p.skirt = 0.25
	return p


func _apply(p: Pose) -> void:
	_hips.position = Vector3(0.0, p.waist_y, p.waist_z)
	_hips.rotation.y = p.hips_yaw
	_torso.rotation = Vector3(p.lean, p.torso_yaw, 0.0)
	_neck.rotation = Vector3(p.head_pitch, p.head_yaw, 0.0)
	_shoulder_l.rotation = Vector3(-p.sh_l, 0.0, ARM_SPLAY)
	_elbow_l.rotation.x = -p.el_l
	_shoulder_r.rotation = Vector3(-p.sh_r, 0.0, -ARM_SPLAY)
	_elbow_r.rotation.x = -p.el_r
	_thigh_l.rotation.x = -p.th_l
	_knee_l.rotation.x = p.kn_l
	_thigh_r.rotation.x = -p.th_r
	_knee_r.rotation.x = p.kn_r
	_skirt.rotation.x = p.skirt


# --- Dựng mô hình ------------------------------------------------------------

## Bóng đổ mềm dưới chân: đĩa dẹt màu đen trong suốt, không bị ánh sáng làm đổi màu.
func _build_shadow() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "BlobShadow"
	mi.mesh = _sphere(0.5, 24, 6)
	mi.position = Vector3(0.0, 0.015, 0.0)
	mi.scale = Vector3(0.95, 0.01, 0.95)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.0, 0.0, 0.0, shadow_alpha)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.set_surface_override_material(0, mat)
	add_child(mi)


func _build_legs() -> void:
	for side: float in [1.0, -1.0]:
		var thigh := Node3D.new()
		thigh.name = "ThighL" if side > 0.0 else "ThighR"
		thigh.position = Vector3(side * 0.11, 0.0, 0.0)
		_hips.add_child(thigh)
		# Hai khúc chân cùng bán kính, hai mũ tròn trùng tâm tại gối nên chỗ gập liền mạch ở mọi góc.
		_limb(thigh, LEG_RADIUS, THIGH, pants_color)

		var knee := Node3D.new()
		knee.name = "Knee"
		knee.position = Vector3(0.0, -THIGH, 0.0)
		thigh.add_child(knee)
		# Cẳng chân ngắn hơn SHIN một chút để mũ tròn dưới cùng chạm sàn (bốt che phần này).
		_limb(knee, LEG_RADIUS, SHIN - 0.04, pants_color)
		# Gấu quần jeans xắn lên: vòng sáng màu ngay trên cổ bốt.
		_add(knee, _torus(0.07, 0.108), pants_cuff_color, Vector3(0.0, -0.13, 0.0))
		# Bốt da: cổ bốt, bàn bốt mập bo tròn chìa mũi ra trước, đế dày sẫm màu.
		_add(knee, _capsule(0.092, 0.17), shoe_color, Vector3(0.0, -0.235, 0.0))
		_blob(knee, Vector3(0.10, 0.075, 0.165), shoe_color, Vector3(0.0, -0.275, 0.05))
		_blob(knee, Vector3(0.105, 0.022, 0.175), sole_color, Vector3(0.0, -0.327, 0.05))

		if side > 0.0:
			_thigh_l = thigh
			_knee_l = knee
		else:
			_thigh_r = thigh
			_knee_r = knee


## Thân người bên trong (vest nâu sẫm, hông quần) và áo măng tô nâu là các phần RỜI nhau:
## thân trên áo (hở cổ chữ V, có ve áo), vạt áo (hở phía trước, xoay riêng quanh đai lưng nên đung đưa được),
## đai lưng, cổ áo dựng, khăn vàng. Vest lộ ra qua chỗ hở nên nhìn thấy rõ hai lớp.
func _build_torso() -> void:
	# Thân trong.
	_add(_torso, _capsule(0.19, 0.50), vest_color, Vector3(0.0, 0.20, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.82))
	_blob(_hips, Vector3(0.19, 0.12, 0.15), pants_color, Vector3(0.0, -0.02, 0.0))

	# Thân trên áo măng tô: kín, chỉ hở cổ chữ V, kết thúc dưới đai lưng.
	var bodice := MeshInstance3D.new()
	bodice.name = "CoatBodice"
	bodice.mesh = _garment_mesh(0.48, -0.04, 0.75, 0.44, 0.0, 0.18, 0.0)
	bodice.scale = Vector3(1.0, 1.0, COAT_Z_SCALE)
	bodice.set_surface_override_material(0, _cloth_material(coat_color))
	_torso.add_child(bodice)

	# Vạt áo: một nút riêng đặt ở đai lưng, xoay độc lập (xem Pose.skirt), hở phía trước và xoè dần xuống gấu.
	_skirt = Node3D.new()
	_skirt.name = "CoatSkirt"
	_skirt.position = Vector3(0.0, 0.03, 0.0)
	_hips.add_child(_skirt)
	var skirt_mesh := MeshInstance3D.new()
	skirt_mesh.mesh = _garment_mesh(0.08, -0.345, 0.20, 0.08, 0.55, -0.345, -0.03)
	skirt_mesh.scale = Vector3(1.02, 1.0, COAT_Z_SCALE * 1.02)
	skirt_mesh.set_surface_override_material(0, _cloth_material(coat_color))
	_skirt.add_child(skirt_mesh)

	# Ve áo: hai dải sẫm màu chạy dọc hai mép chỗ hở chữ V, nằm trên phần áo kín cạnh mép.
	for side: float in [1.0, -1.0]:
		_add_strip(_torso, _surface_strip(Vector2(side * 0.133, 0.44), Vector2(side * 0.101, 0.30), 0.017, 0.017, 0.0, 0.012, false), coat_dark_color)
		_add_strip(_torso, _surface_strip(Vector2(side * 0.101, 0.30), Vector2(side * 0.031, 0.18), 0.017, 0.015, 0.0, 0.012, false), coat_dark_color)

	# Đai lưng da và khoá đồng, cổ áo dựng: các vật riêng gắn lên áo.
	_add(_torso, _torus(0.225, 0.268), leather_color, Vector3(0.0, 0.03, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, COAT_Z_SCALE))
	_blob(_torso, Vector3(0.046, 0.04, 0.016), brass_color, Vector3(0.0, 0.03, 0.226), Vector3.ZERO, 12, 6)
	_add(_torso, _torus(0.115, 0.17), coat_dark_color, Vector3(0.0, 0.455, 0.0), Vector3(-0.2, 0.0, 0.0), Vector3(1.0, 1.0, COAT_Z_SCALE))

	# Khăn quàng vàng: vòng dày quanh cổ, nút thắt và hai đuôi khăn rủ xuống ngực.
	_add(_torso, _torus(0.06, 0.16), scarf_color, Vector3(0.0, 0.46, 0.01), Vector3(-0.15, 0.0, 0.0), Vector3(1.0, 1.0, 0.9))
	_blob(_torso, Vector3(0.055, 0.06, 0.045), scarf_color, Vector3(0.05, 0.415, 0.14))
	_add(_torso, _capsule(0.03, 0.20), scarf_color, Vector3(0.055, 0.31, 0.15), Vector3(0.10, 0.0, 0.06))
	_add(_torso, _capsule(0.03, 0.15), scarf_color, Vector3(0.02, 0.34, 0.145), Vector3(0.10, 0.0, -0.10))

	# Cổ.
	_neck = Node3D.new()
	_neck.name = "Neck"
	_neck.position = Vector3(0.0, 0.44, 0.0)
	_torso.add_child(_neck)
	_add(_neck, _capsule(0.07, 0.16), skin_color, Vector3(0.0, 0.03, 0.0))


## Dây đeo chéo từ vai trái xuống hông phải là một dải liền bám theo mặt áo (cả trước lẫn sau),
## thu nhỏ dần ở đầu vai; cuối dây là chiếc túi đeo da có nắp và khoá đồng.
func _build_strap_and_bag() -> void:
	_add_strip(_torso, _surface_strip(Vector2(-0.17, 0.40), Vector2(0.20, 0.06), 0.030, 0.030, 0.12, 0.011), leather_color)
	_blob(_torso, Vector3(0.125, 0.105, 0.068), bag_color, Vector3(0.275, -0.075, 0.09))
	_blob(_torso, Vector3(0.13, 0.06, 0.072), leather_color, Vector3(0.275, 0.005, 0.095))
	_blob(_torso, Vector3(0.026, 0.028, 0.014), brass_color, Vector3(0.275, -0.03, 0.158), Vector3.ZERO, 12, 6)


func _build_arms() -> void:
	for side: float in [1.0, -1.0]:
		var shoulder := Node3D.new()
		shoulder.name = "ShoulderL" if side > 0.0 else "ShoulderR"
		shoulder.position = Vector3(side * 0.265, 0.345, 0.0)
		_torso.add_child(shoulder)
		# Cánh tay là hai khúc cùng bán kính, mũ tròn trùng tâm tại vai và khuỷu nên liền mạch khi gập.
		_limb(shoulder, ARM_RADIUS + 0.005, 0.24, coat_color)

		var elbow := Node3D.new()
		elbow.name = "Elbow"
		elbow.position = Vector3(0.0, -0.24, 0.0)
		shoulder.add_child(elbow)
		_limb(elbow, ARM_RADIUS + 0.005, 0.27, coat_color)
		# Gấu tay áo măng tô xắn lên: vòng sẫm màu riêng quanh cổ tay áo.
		_add(elbow, _torus(0.07, 0.102), coat_dark_color, Vector3(0.0, -0.205, 0.0))

		var hand := Node3D.new()
		hand.name = "Hand"
		hand.position = Vector3(0.0, -0.27, 0.0)
		elbow.add_child(hand)
		_blob(hand, Vector3(0.082, 0.082, 0.082), skin_color)

		if side > 0.0:
			_shoulder_l = shoulder
			_elbow_l = elbow
			_hand_l = hand
		else:
			_shoulder_r = shoulder
			_elbow_r = elbow
			_hand_r = hand


## Đầu tròn nhẵn với gương mặt có hồn: mắt (tròng trắng, tròng đen, đồng tử, ánh sáng), lông mày, kính tròn gọng đậm,
## mũi, miệng cười, má hồng, tóc mai; mũ newsboy có đường may và núm.
## Mọi toạ độ tính theo tâm đầu, bán kính gốc 0,2; head_scale phóng đại cả đầu quanh tâm.
func _build_head() -> void:
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0.0, 0.21, 0.0)
	_head.scale = Vector3.ONE * head_scale
	_neck.add_child(_head)

	_blob(_head, Vector3(0.20, 0.205, 0.195), skin_color, Vector3.ZERO, Vector3.ZERO, 28, 14)
	# Tóc ở gáy và hai bên.
	_blob(_head, Vector3(0.205, 0.17, 0.20), hair_color, Vector3(0.0, 0.04, -0.03), Vector3.ZERO, 28, 14)
	for side: float in [1.0, -1.0]:
		# Tai và tóc mai.
		_blob(_head, Vector3(0.03, 0.045, 0.04), skin_color, Vector3(side * 0.198, -0.03, 0.0), Vector3.ZERO, 12, 6)
		_blob(_head, Vector3(0.03, 0.075, 0.045), hair_color, Vector3(side * 0.178, 0.0, 0.06), Vector3.ZERO, 12, 6)
		# Mắt: tròng trắng, tròng đen nâu, đồng tử, chấm sáng.
		var ex := side * 0.075
		_blob(_head, Vector3(0.036, 0.038, 0.016), eye_white_color, Vector3(ex, -0.012, 0.171), Vector3.ZERO, 14, 8)
		_blob(_head, Vector3(0.023, 0.027, 0.012), iris_color, Vector3(ex, -0.012, 0.181), Vector3.ZERO, 14, 8)
		_blob(_head, Vector3(0.012, 0.015, 0.01), eye_color, Vector3(ex, -0.012, 0.187), Vector3.ZERO, 12, 6)
		_blob(_head, Vector3(0.007, 0.007, 0.006), eye_white_color, Vector3(ex + 0.008, -0.003, 0.192), Vector3.ZERO, 8, 4)
		# Kính tròn gọng đậm và gọng đeo tới tai.
		_add(_head, _torus(0.043, 0.071), glasses_color, Vector3(ex, -0.012, 0.192), Vector3(PI / 2.0, 0.0, 0.0))
		_add_tube(_head, PackedVector3Array([Vector3(side * 0.13, -0.012, 0.19), Vector3(side * 0.17, -0.01, 0.12),
				Vector3(side * 0.196, -0.005, 0.03)]), 0.007, glasses_color)
		# Lông mày hơi vòng cung, má hồng.
		_add_tube(_head, PackedVector3Array([_head_point(side * 0.04, 0.066, 0.004), _head_point(side * 0.078, 0.082, 0.004),
				_head_point(side * 0.114, 0.066, 0.004)]), 0.0075, hair_color)
		_blob(_head, Vector3(0.034, 0.02, 0.01), blush_color, _head_point(side * 0.125, -0.07, 0.0),
				Vector3(0.0, side * 0.7, 0.0), 12, 6)
	# Sống mũi kính, mũi, miệng cười.
	_add_tube(_head, PackedVector3Array([Vector3(-0.025, 0.0, 0.196), Vector3(0.0, 0.013, 0.202), Vector3(0.025, 0.0, 0.196)]),
			0.008, glasses_color)
	_blob(_head, Vector3(0.03, 0.028, 0.03), skin_color * 0.97, _head_point(0.0, -0.05, 0.0), Vector3.ZERO, 12, 6)
	var smile := PackedVector3Array()
	for i in 9:
		var x := -0.055 + 0.0138 * float(i)
		var t := x / 0.055
		smile.push_back(_head_point(x, -0.078 - 0.024 * (1.0 - t * t), 0.004))
	_add_tube(_head, smile, 0.0065, mouth_color)

	# Mũ newsboy: chỏm tròn dẹt, lưỡi trai ngắn bo tròn cúi nhẹ, núm nhỏ trên đỉnh, sáu đường may từ núm xuống vành.
	_blob(_head, Vector3(0.222, 0.125, 0.232), cap_color, Vector3(0.0, 0.125, -0.005), Vector3.ZERO, 28, 14)
	_blob(_head, Vector3(0.11, 0.022, 0.085), cap_dark_color, Vector3(0.0, 0.062, 0.205), Vector3(0.12, 0.0, 0.0), 20, 8)
	_blob(_head, Vector3(0.024, 0.024, 0.024), cap_dark_color, Vector3(0.0, 0.25, 0.0), Vector3.ZERO, 12, 6)
	var center := Vector3(0.0, 0.125, -0.005)
	var rad := Vector3(0.222, 0.125, 0.232) * 1.006
	for k in 6:
		var phi := TAU * (float(k) + 0.5) / 6.0
		var seam := PackedVector3Array()
		for i in 9:
			var theta := 1.95 * float(i) / 8.0
			seam.push_back(center + Vector3(rad.x * sin(theta) * cos(phi), rad.y * cos(theta), rad.z * sin(theta) * sin(phi)))
		_add_tube(_head, seam, 0.0032, cap_dark_color)


## Kính lúp cầm ở tay phải, chỉ hiện khi khám xét.
## Trong hệ toạ độ bàn tay: -Y là hướng cẳng tay, nên khi giơ tay ra trước thì +Z hướng lên và +Y hướng về phía người cầm.
## Cán dọc theo +Z (chỉ lên), vành kính ở đầu cán nằm trong mặt phẳng XZ nên mặt kính quay về phía người cầm.
func _build_magnifier() -> void:
	_magnifier = Node3D.new()
	_magnifier.name = "Magnifier"
	_magnifier.visible = false
	_hand_r.add_child(_magnifier)
	_add(_magnifier, _capsule(0.016, 0.17), shoe_color, Vector3(0.0, 0.0, 0.085), Vector3(PI / 2.0, 0.0, 0.0))
	_add(_magnifier, _torus(0.066, 0.094), brass_color, Vector3(0.0, 0.0, 0.23))

	var lens := MeshInstance3D.new()
	lens.mesh = _sphere(0.08, 20, 8)
	lens.position = Vector3(0.0, 0.0, 0.23)
	lens.scale = Vector3(1.0, 0.08, 1.0)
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
	_add(_flashlight_held, _capsule(0.04, 0.26), sweater_color, Vector3(0.0, -0.06, 0.0))
	var head := CylinderMesh.new()
	head.top_radius = 0.068
	head.bottom_radius = 0.048
	head.height = 0.08
	head.radial_segments = 16
	head.rings = 1
	_add(_flashlight_held, head, Color(0.36, 0.40, 0.48), Vector3(0.0, -0.22, 0.0), Vector3(PI, 0.0, 0.0))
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


## Khối elip nhẵn: cầu bán kính lớn nhất ép theo `radii`.
func _blob(parent: Node3D, radii: Vector3, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO,
		segments := 20, rings := 10) -> MeshInstance3D:
	var r := maxf(radii.x, maxf(radii.y, radii.z))
	return _add(parent, _sphere(r, segments, rings), color, pos, rot, radii / r)


func _sphere(radius: float, segments: int, rings: int) -> SphereMesh:
	var key := "s|%s|%d|%d" % [snappedf(radius, 0.0001), segments, rings]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segments
	m.rings = rings
	_mesh_cache[key] = m
	return m


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var key := "c|%s|%s" % [snappedf(radius, 0.0001), snappedf(height, 0.0001)]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = 20
	m.rings = 6
	_mesh_cache[key] = m
	return m


## Vòng xuyến: inner/outer là bán kính trong và ngoài của cả vành (ống dày = outer - inner).
func _torus(inner_radius: float, outer_radius: float) -> TorusMesh:
	var key := "t|%s|%s" % [snappedf(inner_radius, 0.0001), snappedf(outer_radius, 0.0001)]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := TorusMesh.new()
	m.inner_radius = inner_radius
	m.outer_radius = outer_radius
	m.rings = 28
	m.ring_segments = 12
	_mesh_cache[key] = m
	return m


## Một khúc chi dạng viên nang: hai mũ tròn có tâm đúng tại gốc khớp (y = 0) và đầu kia (y = -length).
## Ghép hai khúc cùng bán kính tại một khớp thì hai mũ tròn trùng khít nhau nên không lộ đường nối.
func _limb(parent: Node3D, radius: float, length: float, color: Color) -> MeshInstance3D:
	return _add(parent, _capsule(radius, length + radius * 2.0), color, Vector3(0.0, -length * 0.5, 0.0))


## Các điểm mẫu (bán kính, độ cao) của hồ sơ áo khoác sau khi làm mượt bằng spline Catmull-Rom.
func _coat_samples() -> PackedVector2Array:
	if not _coat_cache.is_empty():
		return _coat_cache
	var pts: Array = COAT_PROFILE
	var n := pts.size()
	var steps := 6
	for i in n - 1:
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(i + 2, n - 1)]
		for s in steps:
			var t := float(s) / float(steps)
			var p := 0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
					+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t)
			_coat_cache.append(Vector2(maxf(p.x, 0.0), p.y))
	_coat_cache.append(pts[n - 1])
	return _coat_cache


## Bán kính (theo trục x) của áo khoác tại độ cao y, nội suy từ các điểm mẫu.
func _coat_radius(y: float) -> float:
	var s := _coat_samples()
	if y >= s[0].y:
		return s[0].x
	for i in s.size() - 1:
		var a := s[i]
		var b := s[i + 1]
		if y <= a.y and y >= b.y:
			return lerpf(a.x, b.x, (a.y - y) / maxf(a.y - b.y, 0.000001))
	return s[s.size() - 1].x


## Nửa bề dày theo z của áo khoác tại (x, y), khớp với mặt tròn xoay đã ép dẹt.
func _coat_z(x: float, y: float) -> float:
	var r := _coat_radius(y)
	return COAT_Z_SCALE * sqrt(maxf(r * r - x * x, 0.0))


## Một phần áo (tròn xoay trơn) lấy từ hồ sơ áo khoác trong khoảng độ cao [y_bottom, y_top], dịch y một đoạn y_shift.
## Phía trước (+Z) để hở một khe: nửa góc hở nội suy tuyến tính từ gap_a (tại y_a) tới gap_b (tại y_b),
## kẹp trong khoảng đó. Pháp tuyến tính từ hồ sơ nên bóng mượt. Vẽ hai mặt (xem _cloth_material).
func _garment_mesh(y_top: float, y_bottom: float, gap_a: float, y_a: float, gap_b: float, y_b: float,
		y_shift: float) -> ArrayMesh:
	var pts := PackedVector2Array()
	pts.append(Vector2(_coat_radius(y_top), y_top))
	for sample in _coat_samples():
		if sample.y < y_top - 0.001 and sample.y > y_bottom + 0.001:
			pts.append(sample)
	pts.append(Vector2(_coat_radius(y_bottom), y_bottom))
	var segments := 32
	var rings := pts.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in rings:
		var p := pts[i]
		var tangent := pts[mini(i + 1, rings - 1)] - pts[maxi(i - 1, 0)]
		var n2 := Vector2(-tangent.y, tangent.x).normalized()
		var gap := lerpf(gap_a, gap_b, clampf((p.y - y_a) / (y_b - y_a), 0.0, 1.0))
		var a0 := PI * 0.5 + gap
		var a1 := PI * 0.5 + TAU - gap
		for j in segments + 1:
			var a := lerpf(a0, a1, float(j) / float(segments))
			var ca := cos(a)
			var sa := sin(a)
			verts.push_back(Vector3(p.x * ca, p.y + y_shift, p.x * sa))
			norms.push_back(Vector3(n2.x * ca, n2.y, n2.x * sa))
	for i in rings - 1:
		for j in segments:
			var a := i * (segments + 1) + j
			var b := a + 1
			var c := a + segments + 1
			var d := c + 1
			idx.append_array(PackedInt32Array([a, c, b, b, c, d]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Dải phẳng bám theo mặt áo, đi từ `top` tới `bottom` (toạ độ x, y trên áo), ở cả mặt trước lẫn mặt sau.
## Nửa bề rộng nội suy từ w_top tới w_bottom; taper > 0 thì thu nhỏ dần ở đầu `top` trong khoảng đó
## (tính theo tỉ lệ chiều dài). `lift` là độ nổi lên khỏi mặt áo. both_faces = false thì chỉ làm mặt trước (+Z).
func _surface_strip(top: Vector2, bottom: Vector2, w_top: float, w_bottom: float, taper: float,
		lift: float, both_faces := true) -> ArrayMesh:
	var dir := (bottom - top).normalized()
	var side := Vector2(dir.y, -dir.x)
	var steps := 28
	var columns := 8
	var e := 0.004
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var faces: Array = [1.0, -1.0] if both_faces else [1.0]
	for face: float in faces:
		var base := verts.size()
		for i in steps + 1:
			var t := float(i) / float(steps)
			var c := top.lerp(bottom, t)
			var hw := lerpf(w_top, w_bottom, t)
			if taper > 0.0:
				hw *= clampf(t / taper, 0.1, 1.0)
			for col in columns + 1:
				# Chia nhỏ theo bề ngang để dải bám sát mặt áo cong, không bị mặt áo che mất ở giữa.
				var k := -1.0 + 2.0 * float(col) / float(columns)
				var p := c + side * hw * k
				var dzdx := (_coat_z(p.x + e, p.y) - _coat_z(p.x - e, p.y)) / (2.0 * e)
				var dzdy := (_coat_z(p.x, p.y + e) - _coat_z(p.x, p.y - e)) / (2.0 * e)
				verts.push_back(Vector3(p.x, p.y, face * (_coat_z(p.x, p.y) + lift)))
				norms.push_back(Vector3(-dzdx, -dzdy, face).normalized())
		for i in steps:
			for col in columns:
				var v0 := base + i * (columns + 1) + col
				var v2 := v0 + columns + 1
				idx.append_array(PackedInt32Array([v0, v0 + 1, v2, v0 + 1, v2 + 1, v2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Vật liệu vải hai mặt (nhìn được cả mặt trong ở chỗ hở), dùng chung theo màu.
func _cloth_material(color: Color) -> StandardMaterial3D:
	var key := "d|" + color.to_html(true)
	if _material_cache.has(key):
		return _material_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material_cache[key] = mat
	return mat


## Gắn một dải (mặt hai chiều, vì dải mỏng nhìn được từ cả hai phía) vào `parent`.
func _add_strip(parent: Node3D, mesh: ArrayMesh, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.set_surface_override_material(0, _cloth_material(color))
	parent.add_child(mi)
	return mi


## Nửa bề dày theo z của mặt đầu (elip 0,2 x 0,205 x 0,195) tại (x, y), trong hệ toạ độ đầu.
func _head_z(x: float, y: float) -> float:
	return 0.195 * sqrt(maxf(1.0 - pow(x / 0.2, 2.0) - pow(y / 0.205, 2.0), 0.0))


## Điểm trên mặt đầu tại (x, y), nổi lên `lift` theo trục z (dùng cho lông mày, miệng, má).
func _head_point(x: float, y: float, lift: float) -> Vector3:
	return Vector3(x, y, _head_z(x, y) + lift)


## Ống tròn mảnh đi dọc một đường gấp khúc (đường may, lông mày, miệng, gọng kính), pháp tuyến mượt.
func _tube_mesh(points: PackedVector3Array, radius: float, sides := 6) -> ArrayMesh:
	var n := points.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in n:
		var tangent := (points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]).normalized()
		var ref := Vector3.UP if absf(tangent.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		var nrm := tangent.cross(ref).normalized()
		var bin := tangent.cross(nrm).normalized()
		for j in sides:
			var a := TAU * float(j) / float(sides)
			var dir := nrm * cos(a) + bin * sin(a)
			verts.push_back(points[i] + dir * radius)
			norms.push_back(dir)
	for i in n - 1:
		for j in sides:
			var a := i * sides + j
			var b := i * sides + (j + 1) % sides
			var c := a + sides
			var d := b + sides
			idx.append_array(PackedInt32Array([a, b, c, b, d, c]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add_tube(parent: Node3D, points: PackedVector3Array, radius: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _tube_mesh(points, radius)
	mi.set_surface_override_material(0, _cloth_material(color))
	parent.add_child(mi)
	return mi
