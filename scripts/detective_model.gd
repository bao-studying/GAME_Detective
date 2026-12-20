class_name DetectiveModel
extends Node3D
## Mô hình thám tử dáng người lớn trẻ (khoảng 7 đầu, cao khoảng 1,70 m), dựng hoàn toàn bằng mesh gốc của Godot,
## không dùng file ngoài. Khối mềm nhẵn, tô bóng mịn, không viền, hơi thiên về tạo hình hoạt hoạ 3D.
## Trang phục: mũ newsboy xanh olive có đường may, sơ mi kem xắn tay, áo len vest cam cổ V có đường gân len,
## dây đeo da chéo có khoá kèm túi đeo, quần xanh than xắn gấu, tất và bốt da buộc dây.
## Gốc toạ độ nằm ở chân, mặt nhìn về +Z.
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
const THIGH := 0.44
const SHIN := 0.42
const STAND_WAIST_Y := 0.90
const ARM_SPLAY := 0.10
const UPPER_ARM := 0.29
const FOREARM := 0.26

## Tốc độ chạy tham chiếu (khớp Player.speed) và nhịp bước.
const RUN_REFERENCE_SPEED := 5.0
const STRIDE_RATE := 1.9

## Hồ sơ thân trên (bán kính, độ cao) trong hệ toạ độ thân (gốc ở hông), từ cổ xuống tới hông.
## Quay quanh trục y rồi ép dẹt theo z bởi BODY_Z_SCALE; áo len phủ lên trên, dày hơn VEST_GROW.
const BODY_PROFILE := [
	Vector2(0.0, 0.505), Vector2(0.055, 0.50), Vector2(0.09, 0.49), Vector2(0.13, 0.475),
	Vector2(0.165, 0.45), Vector2(0.183, 0.415), Vector2(0.186, 0.36), Vector2(0.18, 0.28),
	Vector2(0.171, 0.19), Vector2(0.163, 0.10), Vector2(0.159, 0.02), Vector2(0.164, -0.06),
	Vector2(0.17, -0.12), Vector2(0.0, -0.13),
]
const BODY_Z_SCALE := 0.68
const VEST_GROW := 0.010

@export_group("Hình dáng")
## Phóng to/thu nhỏ đầu quanh tâm đầu: 1,0 là tỉ lệ người lớn (khoảng 7 đầu); lớn hơn thì ra dáng hoạt hình.
@export_range(0.8, 1.5, 0.01) var head_scale := 1.0

@export_group("Màu sắc")
@export var skin_color := Color(0.89, 0.68, 0.55)
@export var hair_color := Color(0.16, 0.10, 0.07)
@export var cap_color := Color(0.52, 0.54, 0.31)
@export var cap_dark_color := Color(0.35, 0.37, 0.20)
@export var shirt_color := Color(0.88, 0.82, 0.70)
@export var shirt_shade_color := Color(0.78, 0.71, 0.58)
@export var vest_color := Color(0.95, 0.68, 0.22)
@export var vest_dark_color := Color(0.80, 0.52, 0.14)
@export var pants_color := Color(0.19, 0.25, 0.34)
@export var pants_cuff_color := Color(0.47, 0.54, 0.62)
@export var sock_color := Color(0.62, 0.54, 0.42)
@export var shoe_color := Color(0.55, 0.33, 0.17)
@export var sole_color := Color(0.24, 0.15, 0.09)
@export var lace_color := Color(0.82, 0.74, 0.58)
@export var leather_color := Color(0.42, 0.24, 0.12)
@export var bag_color := Color(0.57, 0.34, 0.17)
@export var brass_color := Color(0.88, 0.68, 0.28)
@export var flashlight_color := Color(0.95, 0.68, 0.22)
@export var eye_white_color := Color(0.96, 0.94, 0.90)
@export var iris_color := Color(0.30, 0.18, 0.10)
@export var mouth_color := Color(0.58, 0.32, 0.30)
@export var shadow_alpha := 0.22


## Một tư thế: góc (radian) của từng khớp. Dương = đưa về phía trước,
## riêng gối thì dương = gập ra sau, khuỷu thì dương = gập về phía trước.
class Pose:
	var waist_y := 0.90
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
	## Xoay quanh trục dọc: vai (thân trên) và hông xoay ngược nhau. Dương = vai phải đưa ra trước.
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
		torso_yaw = lerpf(torso_yaw, o.torso_yaw, w)
		hips_yaw = lerpf(hips_yaw, o.hips_yaw, w)


var _material_cache: Dictionary = {}
var _mesh_cache: Dictionary = {}
var _body_cache := PackedVector2Array()
var _knit_texture: ImageTexture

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


## Dáng đứng tự nhiên, nghiêm nghị: người thẳng, dồn nhẹ trọng lượng sang một chân, đầu hơi nghiêng,
## hai tay buông tự nhiên và khuỷu hơi gập.
func _idle_pose() -> Pose:
	var p := Pose.new()
	var breath := sin(_idle_time * 2.0)
	p.waist_y = STAND_WAIST_Y - 0.005
	p.lean = 0.03 + 0.008 * breath
	p.torso_yaw = 0.05
	p.hips_yaw = -0.04
	p.head_yaw = -0.06 + 0.025 * sin(_idle_time * 0.9)
	p.head_pitch = 0.0 + 0.015 * sin(_idle_time * 1.1)
	p.th_l = 0.05
	p.kn_l = 0.06
	p.th_r = -0.05
	p.kn_r = 0.02
	p.sh_l = -0.04 + 0.01 * breath
	p.el_l = 0.18
	p.sh_r = 0.06 + 0.01 * breath
	p.el_r = 0.22
	return p


## Chạy bước dài: người chúi về trước, vai và hông xoay ngược nhau theo nhịp bước, tay co vung ngược chân.
func _run_pose() -> Pose:
	var p := Pose.new()
	var s := sin(_phase)
	var c := cos(_phase)
	p.waist_y = 0.84 + 0.035 * absf(s)
	p.lean = 0.22
	p.torso_yaw = 0.24 * s
	p.hips_yaw = -0.12 * s
	p.head_pitch = -0.16
	p.head_yaw = -0.08 * s
	p.th_l = 0.78 * s
	p.th_r = -0.78 * s
	p.kn_l = 0.25 + 1.05 * clampf(c, 0.0, 1.0)
	p.kn_r = 0.25 + 1.05 * clampf(-c, 0.0, 1.0)
	p.sh_l = -0.85 * s
	p.sh_r = 0.85 * s
	p.el_l = 1.35
	p.el_r = 1.35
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
	p.lean = 0.8
	p.head_pitch = 0.1
	var reach := smoothstep(0.15, 0.5, t) * (1.0 - smoothstep(0.62, 0.95, t))
	p.sh_l = 0.9
	p.el_l = 0.3
	p.sh_r = lerpf(1.0, 1.35, reach)
	p.el_r = lerpf(0.3, 0.15, reach)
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
	p.sh_l = 0.12
	p.el_l = 0.2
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


## Chân: đùi và cẳng chân thon dần, gối tròn, gấu quần xắn màu xanh nhạt, tất, bốt da buộc dây.
func _build_legs() -> void:
	for side: float in [1.0, -1.0]:
		var thigh := Node3D.new()
		thigh.name = "ThighL" if side > 0.0 else "ThighR"
		thigh.position = Vector3(side * 0.082, 0.0, 0.0)
		_hips.add_child(thigh)
		_add(thigh, _tapered(0.078, 0.066, THIGH), pants_color)

		var knee := Node3D.new()
		knee.name = "Knee"
		knee.position = Vector3(0.0, -THIGH, 0.0)
		thigh.add_child(knee)
		_add(knee, _tapered(0.066, 0.050, 0.31), pants_color)
		# Gấu quần xắn lên: vòng dày màu xanh nhạt phía trên cổ chân.
		_add(knee, _torus(0.047, 0.076), pants_cuff_color, Vector3(0.0, -0.285, 0.0))
		# Tất.
		_add(knee, _tapered(0.045, 0.043, 0.07), sock_color, Vector3(0.0, -0.30, 0.0))
		# Bốt da buộc dây: cổ bốt, bàn bốt chìa mũi ra trước, đế dày sẫm màu, ba dây buộc.
		_add(knee, _tapered(0.053, 0.050, 0.09), shoe_color, Vector3(0.0, -0.335, 0.0))
		_blob(knee, Vector3(0.052, 0.042, 0.118), shoe_color, Vector3(0.0, -0.405, 0.038), Vector3.ZERO, 20, 10)
		_blob(knee, Vector3(0.054, 0.014, 0.124), sole_color, Vector3(0.0, -0.447, 0.04), Vector3.ZERO, 20, 8)
		for lace: Array in [[-0.352, 0.054], [-0.375, 0.062], [-0.398, 0.074]]:
			var ly: float = lace[0]
			var lz: float = lace[1]
			_add_tube(knee, PackedVector3Array([Vector3(-0.028, ly, lz), Vector3(0.0, ly + 0.004, lz + 0.005),
					Vector3(0.028, ly, lz)]), 0.0034, lace_color)

		if side > 0.0:
			_thigh_l = thigh
			_knee_l = knee
		else:
			_thigh_r = thigh
			_knee_r = knee


## Thân trên: sơ mi kem (kín, thấy ở cổ chữ V, cổ áo và tay áo), phủ ngoài là áo len vest cam cổ V có gân len
## và viền gấu áo sẫm màu. Hông quần đặt dưới gấu áo.
func _build_torso() -> void:
	_texture_knit()

	_blob(_hips, Vector3(0.148, 0.085, 0.098), pants_color, Vector3(0.0, -0.065, 0.0))

	var shirt := MeshInstance3D.new()
	shirt.name = "Shirt"
	shirt.mesh = _garment_mesh(0.505, -0.13, 0.0, 0.2, 0.0, 0.2, 0.0)
	shirt.scale = Vector3(1.0, 1.0, BODY_Z_SCALE)
	shirt.set_surface_override_material(0, _cloth_material(shirt_color))
	_torso.add_child(shirt)

	var vest := MeshInstance3D.new()
	vest.name = "Vest"
	vest.mesh = _garment_mesh(0.458, -0.075, 0.56, 0.455, 0.0, 0.21, VEST_GROW)
	vest.scale = Vector3(1.0, 1.0, BODY_Z_SCALE)
	vest.set_surface_override_material(0, _knit_material(vest_color))
	_torso.add_child(vest)

	# Gấu áo len: dải gân dày hơn một chút và sẫm màu.
	var hem := MeshInstance3D.new()
	hem.name = "VestHem"
	hem.mesh = _garment_mesh(-0.052, -0.118, 0.0, 0.2, 0.0, 0.2, VEST_GROW + 0.007)
	hem.scale = Vector3(1.0, 1.0, BODY_Z_SCALE)
	hem.set_surface_override_material(0, _knit_material(vest_dark_color))
	_torso.add_child(hem)

	# Viền cổ chữ V: hai dải sẫm màu chạy dọc mép cổ áo len.
	for side: float in [1.0, -1.0]:
		_add_strip(_torso, _surface_strip(Vector2(side * 0.101, 0.462), Vector2(0.0, 0.205), 0.011, 0.011, 0.0, 0.006, false),
				vest_dark_color)

	# Cổ áo sơ mi: hai cánh bẻ ra ngoài áo len.
	for side: float in [1.0, -1.0]:
		_add(_torso, _sphere(0.036, 14, 8), shirt_color, Vector3(side * 0.05, 0.478, 0.05),
				Vector3(0.55, side * -0.5, side * 0.45), Vector3(1.0, 0.22, 0.7))

	# Cổ.
	_neck = Node3D.new()
	_neck.name = "Neck"
	_neck.position = Vector3(0.0, 0.49, 0.0)
	_torso.add_child(_neck)
	_add(_neck, _capsule(0.05, 0.16), skin_color, Vector3(0.0, 0.03, 0.005))


## Dây đeo chéo từ vai trái xuống hông phải là một dải liền bám theo mặt áo (cả trước lẫn sau),
## thu nhỏ dần ở đầu vai, có khoá đồng ở ngực; cuối dây là chiếc túi đeo da có nắp, khoá và vòng đồng.
func _build_strap_and_bag() -> void:
	_add_strip(_torso, _surface_strip(Vector2(-0.12, 0.468), Vector2(0.165, 0.03), 0.021, 0.021, 0.10, 0.006), leather_color)
	# Khoá dây ở ngực: khung đồng nhỏ nằm trên dây.
	_blob(_torso, Vector3(0.017, 0.019, 0.007), brass_color, Vector3(-0.015, 0.352, 0.138), Vector3(0.0, 0.0, -0.74), 12, 6)
	# Túi đeo: thân túi, nắp túi phủ phía trên, khoá và vòng đồng.
	_blob(_torso, Vector3(0.078, 0.066, 0.03), bag_color, Vector3(0.226, -0.055, 0.025), Vector3.ZERO, 16, 8)
	_blob(_torso, Vector3(0.082, 0.04, 0.034), leather_color, Vector3(0.226, -0.012, 0.027), Vector3.ZERO, 16, 8)
	_blob(_torso, Vector3(0.014, 0.017, 0.006), brass_color, Vector3(0.226, -0.034, 0.058), Vector3.ZERO, 12, 6)
	_add(_torso, _torus(0.008, 0.018), brass_color, Vector3(0.226, 0.018, 0.062), Vector3(PI / 2.0, 0.0, 0.0))


## Tay: vai tròn, cánh tay áo sơ mi kem thon dần, tay áo xắn lên dưới khuỷu thành vòng dày, cẳng tay và bàn tay để trần.
func _build_arms() -> void:
	for side: float in [1.0, -1.0]:
		var shoulder := Node3D.new()
		shoulder.name = "ShoulderL" if side > 0.0 else "ShoulderR"
		shoulder.position = Vector3(side * 0.198, 0.445, 0.0)
		_torso.add_child(shoulder)
		_add(shoulder, _tapered(0.053, 0.047, UPPER_ARM), shirt_color)

		var elbow := Node3D.new()
		elbow.name = "Elbow"
		elbow.position = Vector3(0.0, -UPPER_ARM, 0.0)
		shoulder.add_child(elbow)
		# Phần tay áo còn lại trên cẳng tay, vòng xắn gấu, rồi cẳng tay để trần.
		_add(elbow, _tapered(0.047, 0.048, 0.085), shirt_color)
		_add(elbow, _torus(0.04, 0.066), shirt_shade_color, Vector3(0.0, -0.085, 0.0))
		_add(elbow, _tapered(0.040, 0.030, FOREARM), skin_color, Vector3(0.0, -0.02, 0.0))

		var hand := Node3D.new()
		hand.name = "Hand"
		hand.position = Vector3(0.0, -FOREARM - 0.02, 0.0)
		elbow.add_child(hand)
		_build_hand(hand)

		if side > 0.0:
			_shoulder_l = shoulder
			_elbow_l = elbow
			_hand_l = hand
		else:
			_shoulder_r = shoulder
			_elbow_r = elbow
			_hand_r = hand


## Bàn tay thả lỏng: lòng bàn tay, bốn ngón khép hơi cong, ngón cái.
func _build_hand(hand: Node3D) -> void:
	_blob(hand, Vector3(0.034, 0.05, 0.02), skin_color, Vector3(0.0, -0.038, 0.0), Vector3.ZERO, 14, 8)
	_add(hand, _tapered(0.0155, 0.012, 0.062), skin_color, Vector3(0.0, -0.075, 0.006), Vector3(-0.22, 0.0, 0.0))
	_blob(hand, Vector3(0.012, 0.032, 0.014), skin_color, Vector3(0.028, -0.045, 0.018), Vector3(-0.2, 0.0, 0.5), 10, 6)


## Đầu tỉ lệ người lớn: sọ và hàm, tóc nâu đen, mũ newsboy xanh olive kéo thấp, mắt có tròng, lông mày nghiêm nghị,
## mũi, miệng, tai. Mọi toạ độ tính theo tâm đầu; head_scale phóng đại cả đầu quanh tâm.
func _build_head() -> void:
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0.0, 0.17, 0.012)
	_head.scale = Vector3.ONE * head_scale
	_neck.add_child(_head)

	# Sọ và hàm.
	_blob(_head, Vector3(0.078, 0.112, 0.092), skin_color, Vector3.ZERO, Vector3.ZERO, 28, 14)
	_blob(_head, Vector3(0.066, 0.06, 0.078), skin_color, Vector3(0.0, -0.052, 0.012), Vector3.ZERO, 24, 10)
	# Tóc ở gáy và hai bên thái dương.
	_blob(_head, Vector3(0.081, 0.102, 0.096), hair_color, Vector3(0.0, 0.012, -0.016), Vector3.ZERO, 28, 14)
	for side: float in [1.0, -1.0]:
		# Tai và tóc mai.
		_blob(_head, Vector3(0.010, 0.024, 0.017), skin_color, Vector3(side * 0.077, -0.012, -0.004), Vector3.ZERO, 10, 6)
		_blob(_head, Vector3(0.009, 0.032, 0.016), hair_color, Vector3(side * 0.073, 0.002, 0.034), Vector3.ZERO, 10, 6)
		# Mắt: tròng trắng, tròng nâu, đồng tử, mí trên.
		var ex := side * 0.034
		_blob(_head, Vector3(0.0155, 0.0098, 0.008), eye_white_color, _head_point(ex, 0.004, -0.004), Vector3.ZERO, 14, 8)
		_blob(_head, Vector3(0.0085, 0.0085, 0.005), iris_color, _head_point(ex, 0.004, 0.0), Vector3.ZERO, 12, 8)
		_blob(_head, Vector3(0.0042, 0.0042, 0.003), Color(0.04, 0.03, 0.03), _head_point(ex, 0.004, 0.003), Vector3.ZERO, 8, 6)
		_add_tube(_head, PackedVector3Array([_head_point(ex - side * 0.015, 0.0085, 0.001), _head_point(ex, 0.0135, 0.003),
				_head_point(ex + side * 0.0145, 0.0085, 0.001)]), 0.0024, skin_color * 0.55)
		# Lông mày dày, hạ thấp ở đầu mày: nét mặt nghiêm nghị.
		_add_tube(_head, PackedVector3Array([_head_point(side * 0.011, 0.030, 0.004), _head_point(side * 0.034, 0.0355, 0.005),
				_head_point(side * 0.058, 0.0345, 0.003)]), 0.0048, hair_color)
	# Mũi: sống mũi, đầu mũi, hai cánh mũi.
	_blob(_head, Vector3(0.0065, 0.02, 0.008), skin_color * 0.97, _head_point(0.0, -0.012, 0.0), Vector3.ZERO, 10, 6)
	_blob(_head, Vector3(0.0095, 0.0075, 0.0095), skin_color * 0.96, _head_point(0.0, -0.030, 0.003), Vector3.ZERO, 12, 8)
	for side: float in [1.0, -1.0]:
		_blob(_head, Vector3(0.0045, 0.0045, 0.005), skin_color * 0.95, _head_point(side * 0.0085, -0.031, 0.0), Vector3.ZERO, 8, 6)
	# Miệng mím nhẹ, môi dưới đầy hơn.
	_add_tube(_head, PackedVector3Array([_head_point(-0.021, -0.057, 0.001), _head_point(0.0, -0.059, 0.003),
			_head_point(0.021, -0.057, 0.001)]), 0.0028, mouth_color)
	_blob(_head, Vector3(0.0145, 0.0048, 0.006), skin_color * Color(1.0, 0.92, 0.92), _head_point(0.0, -0.066, 0.002), Vector3.ZERO, 10, 6)

	# Mũ newsboy: chỏm phồng dẹt, lưỡi trai ngắn bo tròn cúi nhẹ, núm trên đỉnh, sáu đường may từ núm xuống vành.
	var crown_center := Vector3(0.0, 0.078, -0.004)
	var crown_radii := Vector3(0.097, 0.058, 0.114)
	_blob(_head, crown_radii, cap_color, crown_center, Vector3(0.08, 0.0, 0.0), 28, 14)
	_blob(_head, Vector3(0.064, 0.009, 0.05), cap_dark_color, Vector3(0.0, 0.061, 0.095), Vector3(0.28, 0.0, 0.0), 20, 8)
	_blob(_head, Vector3(0.012, 0.012, 0.012), cap_dark_color, crown_center + Vector3(0.0, 0.058, 0.0), Vector3.ZERO, 10, 6)
	for k in 6:
		var phi := TAU * (float(k) + 0.5) / 6.0
		var seam := PackedVector3Array()
		for i in 9:
			var theta := 1.85 * float(i) / 8.0
			seam.push_back(crown_center + Vector3(crown_radii.x * sin(theta) * cos(phi), crown_radii.y * cos(theta),
					crown_radii.z * sin(theta) * sin(phi)) * 1.006)
		_add_tube(_head, seam, 0.0018, cap_dark_color)


## Kính lúp cầm ở tay phải, chỉ hiện khi khám xét.
## Trong hệ toạ độ bàn tay: -Y là hướng cẳng tay, nên khi giơ tay ra trước thì +Z hướng lên và +Y hướng về phía người cầm.
## Cán dọc theo +Z (chỉ lên), vành kính ở đầu cán nằm trong mặt phẳng XZ nên mặt kính quay về phía người cầm.
func _build_magnifier() -> void:
	_magnifier = Node3D.new()
	_magnifier.name = "Magnifier"
	_magnifier.visible = false
	_hand_r.add_child(_magnifier)
	_add(_magnifier, _capsule(0.014, 0.16), shoe_color, Vector3(0.0, -0.03, 0.08), Vector3(PI / 2.0, 0.0, 0.0))
	_add(_magnifier, _torus(0.058, 0.082), brass_color, Vector3(0.0, -0.03, 0.2))

	var lens := MeshInstance3D.new()
	lens.mesh = _sphere(0.07, 20, 8)
	lens.position = Vector3(0.0, -0.03, 0.2)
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
	_add(_flashlight_held, _capsule(0.034, 0.24), flashlight_color, Vector3(0.0, -0.06, 0.0))
	var head := CylinderMesh.new()
	head.top_radius = 0.058
	head.bottom_radius = 0.042
	head.height = 0.07
	head.radial_segments = 16
	head.rings = 1
	_add(_flashlight_held, head, Color(0.36, 0.40, 0.48), Vector3(0.0, -0.205, 0.0), Vector3(PI, 0.0, 0.0))
	var lens := _blob(_flashlight_held, Vector3(0.048, 0.01, 0.048), Color(1.0, 0.97, 0.75), Vector3(0.0, -0.243, 0.0))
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


## Khúc chi thon dần: mũ tròn trên bán kính r0 có tâm tại y = 0, mũ tròn dưới bán kính r1 có tâm tại y = -length.
## Ghép hai khúc tại một khớp (khúc dưới có r0 bằng r1 của khúc trên) thì hai mũ trùng khít nên không lộ đường nối.
func _tapered(r0: float, r1: float, length: float) -> ArrayMesh:
	var key := "p|%s|%s|%s" % [snappedf(r0, 0.0001), snappedf(r1, 0.0001), snappedf(length, 0.0001)]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var pts := PackedVector2Array()
	var n := 6
	for i in n + 1:
		var a := 0.5 * PI * float(i) / float(n)
		pts.append(Vector2(r0 * sin(a), r0 * cos(a)))
	for i in n + 1:
		var b := 0.5 * PI * float(i) / float(n)
		pts.append(Vector2(r1 * cos(b), -length - r1 * sin(b)))
	var m := _garment_from_points(pts, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 20)
	_mesh_cache[key] = m
	return m


## Các điểm mẫu (bán kính, độ cao) của hồ sơ thân sau khi làm mượt bằng spline Catmull-Rom.
func _body_samples() -> PackedVector2Array:
	if not _body_cache.is_empty():
		return _body_cache
	var pts: Array = BODY_PROFILE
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
			_body_cache.append(Vector2(maxf(p.x, 0.0), p.y))
	_body_cache.append(pts[n - 1])
	return _body_cache


## Bán kính (theo trục x) của thân tại độ cao y, nội suy từ các điểm mẫu.
func _body_radius(y: float) -> float:
	var s := _body_samples()
	if y >= s[0].y:
		return s[0].x
	for i in s.size() - 1:
		var a := s[i]
		var b := s[i + 1]
		if y <= a.y and y >= b.y:
			return lerpf(a.x, b.x, (a.y - y) / maxf(a.y - b.y, 0.000001))
	return s[s.size() - 1].x


## Nửa bề dày theo z của lớp áo len (thân + VEST_GROW) tại (x, y), khớp với mặt tròn xoay đã ép dẹt.
func _body_z(x: float, y: float) -> float:
	var r := _body_radius(y) + VEST_GROW
	return BODY_Z_SCALE * sqrt(maxf(r * r - x * x, 0.0))


## Một phần thân (tròn xoay trơn) lấy từ hồ sơ thân trong khoảng độ cao [y_bottom, y_top], phình thêm `grow`.
## Phía trước (+Z) để hở một khe: nửa góc hở nội suy tuyến tính từ gap_a (tại y_a) tới gap_b (tại y_b),
## kẹp trong khoảng đó. Pháp tuyến tính từ hồ sơ nên bóng mượt. Vẽ hai mặt (xem _cloth_material).
func _garment_mesh(y_top: float, y_bottom: float, gap_a: float, y_a: float, gap_b: float, y_b: float,
		grow: float) -> ArrayMesh:
	var pts := PackedVector2Array()
	pts.append(Vector2(_body_radius(y_top), y_top))
	for sample in _body_samples():
		if sample.y < y_top - 0.001 and sample.y > y_bottom + 0.001:
			pts.append(sample)
	pts.append(Vector2(_body_radius(y_bottom), y_bottom))
	return _garment_from_points(pts, gap_a, y_a, gap_b, y_b, grow, 0.0, 40)


## Quay một đường (bán kính, độ cao) quanh trục y, kèm toạ độ UV để dán hoạ tiết gân len.
func _garment_from_points(pts_in: PackedVector2Array, gap_a: float, y_a: float, gap_b: float, y_b: float,
		grow: float, y_shift: float, segments: int) -> ArrayMesh:
	var pts := PackedVector2Array()
	for p in pts_in:
		pts.append(Vector2(p.x + (grow if p.x > 0.0 else 0.0), p.y))
	var rings := pts.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in rings:
		var p := pts[i]
		var tangent := pts[mini(i + 1, rings - 1)] - pts[maxi(i - 1, 0)]
		var n2 := Vector2(-tangent.y, tangent.x).normalized()
		var gap := 0.0
		if absf(y_b - y_a) > 0.000001:
			gap = lerpf(gap_a, gap_b, clampf((p.y - y_a) / (y_b - y_a), 0.0, 1.0))
		var a0 := PI * 0.5 + gap
		var a1 := PI * 0.5 + TAU - gap
		for j in segments + 1:
			var f := float(j) / float(segments)
			var a := lerpf(a0, a1, f)
			var ca := cos(a)
			var sa := sin(a)
			verts.push_back(Vector3(p.x * ca, p.y + y_shift, p.x * sa))
			norms.push_back(Vector3(n2.x * ca, n2.y, n2.x * sa))
			uvs.push_back(Vector2(f, p.y))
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
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Dải phẳng bám theo mặt áo len, đi từ `top` tới `bottom` (toạ độ x, y trên áo), ở cả mặt trước lẫn mặt sau.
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
				var dzdx := (_body_z(p.x + e, p.y) - _body_z(p.x - e, p.y)) / (2.0 * e)
				var dzdy := (_body_z(p.x, p.y + e) - _body_z(p.x, p.y - e)) / (2.0 * e)
				verts.push_back(Vector3(p.x, p.y, face * (_body_z(p.x, p.y) + lift)))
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


## Hoạ tiết gân len: các sọc dọc nhỏ với hàng chữ V so le, sinh bằng code (không dùng file ảnh).
func _texture_knit() -> void:
	if _knit_texture != null:
		return
	var size := 16
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var chevron := absf(fposmod(float(y) / 8.0, 1.0) - 0.5)
			var v := 0.5 + 0.5 * cos(TAU * (float(x) / 8.0 + 0.5 * chevron))
			var shade := 0.78 + 0.22 * v
			img.set_pixel(x, y, Color(shade, shade, shade))
	img.generate_mipmaps()
	_knit_texture = ImageTexture.create_from_image(img)


## Vật liệu áo len: màu nhân với hoạ tiết gân len; hai mặt, dùng chung theo màu.
func _knit_material(color: Color) -> StandardMaterial3D:
	var key := "k|" + color.to_html(true)
	if _material_cache.has(key):
		return _material_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = _knit_texture
	mat.uv1_scale = Vector3(14.0, 55.0, 1.0)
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


## Nửa bề dày theo z của mặt đầu (elip 0,078 x 0,112 x 0,092) tại (x, y), trong hệ toạ độ đầu.
func _head_z(x: float, y: float) -> float:
	return 0.092 * sqrt(maxf(1.0 - pow(x / 0.078, 2.0) - pow(y / 0.112, 2.0), 0.0))


## Điểm trên mặt đầu tại (x, y), nổi lên `lift` theo trục z (dùng cho mắt, lông mày, miệng).
func _head_point(x: float, y: float, lift: float) -> Vector3:
	return Vector3(x, y, _head_z(x, y) + lift)


## Ống tròn mảnh đi dọc một đường gấp khúc (đường may, lông mày, miệng, dây buộc), pháp tuyến mượt.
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
