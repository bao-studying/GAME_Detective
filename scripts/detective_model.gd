class_name DetectiveModel
extends Node3D
## Mô hình thám tử dựng hoàn toàn bằng mesh gốc của Godot (không cần file ngoài).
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

@export_group("Màu sắc")
@export var skin_color := Color(0.93, 0.76, 0.62)
@export var hair_color := Color(0.18, 0.12, 0.09)
@export var cap_color := Color(0.36, 0.35, 0.30)
@export var coat_color := Color(0.31, 0.33, 0.28)
@export var coat_dark_color := Color(0.23, 0.25, 0.21)
@export var sweater_color := Color(0.72, 0.50, 0.16)
@export var shirt_color := Color(0.93, 0.90, 0.82)
@export var pants_color := Color(0.21, 0.23, 0.21)
@export var shoe_color := Color(0.42, 0.25, 0.14)
@export var leather_color := Color(0.45, 0.27, 0.13)
@export var glasses_color := Color(0.50, 0.28, 0.13)
@export var outline_color := Color(0.09, 0.08, 0.07)

@export_group("Nét viền")
## Độ dày viền tối quanh mô hình (0 để tắt).
@export var outline_width := 0.014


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


var _outline_mat: StandardMaterial3D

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
var _magnifier: Node3D

var _body: CharacterBody3D
var _run_weight := 0.0
var _phase := 0.0
var _idle_time := 0.0
var _action: StringName = ACTION_NONE
var _action_time := 0.0


func _ready() -> void:
	_body = get_parent() as CharacterBody3D

	_outline_mat = StandardMaterial3D.new()
	_outline_mat.albedo_color = outline_color
	_outline_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_outline_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	_outline_mat.grow = true
	_outline_mat.grow_amount = outline_width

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
			magnifier_visible = false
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
		_add(thigh, _capsule(0.09, 0.36), pants_color, Vector3(0.0, -0.14, 0.0))

		var knee := Node3D.new()
		knee.name = "Knee"
		knee.position = Vector3(0.0, -THIGH, 0.0)
		thigh.add_child(knee)
		_add(knee, _capsule(0.08, 0.34), pants_color, Vector3(0.0, -0.15, 0.0))
		_add(knee, _box(Vector3(0.15, 0.09, 0.27)), shoe_color, Vector3(0.0, -0.295, 0.05))

		if side > 0.0:
			_thigh_l = thigh
			_knee_l = knee
		else:
			_thigh_r = thigh
			_knee_r = knee


func _build_torso() -> void:
	var flat := Vector3(1.0, 1.0, 0.8)
	# Áo khoác dài thu nhỏ dần lên vai, cổ áo, thắt lưng.
	_add(_torso, _cylinder(0.23, 0.30, 0.70), coat_color, Vector3(0.0, 0.09, 0.0), Vector3.ZERO, flat)
	_add(_torso, _cylinder(0.20, 0.21, 0.05), coat_dark_color, Vector3(0.0, 0.44, 0.0), Vector3.ZERO, flat)
	_add(_torso, _cylinder(0.276, 0.276, 0.05), coat_dark_color, Vector3(0.0, 0.02, 0.0), Vector3.ZERO, flat)
	# Áo len và cổ sơ mi lộ ra ở ngực, hai ve áo tạo hình chữ V.
	_add(_torso, _box(Vector3(0.12, 0.30, 0.012)), sweater_color, Vector3(0.0, 0.25, 0.208))
	_add(_torso, _box(Vector3(0.13, 0.05, 0.04)), shirt_color, Vector3(0.0, 0.43, 0.19))
	for side: float in [1.0, -1.0]:
		_add(_torso, _box(Vector3(0.075, 0.30, 0.02)), coat_dark_color,
				Vector3(side * 0.075, 0.27, 0.208), Vector3(0.0, 0.0, -side * 0.35))
	# Cổ.
	_neck = Node3D.new()
	_neck.name = "Neck"
	_neck.position = Vector3(0.0, 0.44, 0.0)
	_torso.add_child(_neck)
	_add(_neck, _cylinder(0.07, 0.07, 0.10), skin_color, Vector3(0.0, 0.03, 0.0))


## Dây đeo chéo từ vai phải xuống hông trái (chạy dọc mặt áo, cả trước lẫn sau) và túi đeo.
func _build_strap_and_bag() -> void:
	var top := Vector2(-0.17, 0.40)
	var bottom := Vector2(0.25, -0.02)
	var d := bottom - top
	var count := 6
	var seg_len := d.length() / float(count) * 1.2
	var tilt := atan2(d.x, -d.y)
	for i in count:
		var pos := top + d * ((float(i) + 0.5) / float(count))
		var r := 0.30 - 0.07 * (pos.y + 0.26) / 0.70
		var phi := asin(clampf(pos.x / r, -0.95, 0.95))
		var z_half := 0.8 * sqrt(maxf(r * r - pos.x * pos.x, 0.0004))
		for face: float in [1.0, -1.0]:
			var yaw := phi if face > 0.0 else PI - phi
			var roll := tilt if face > 0.0 else -tilt
			_add(_torso, _box(Vector3(0.045, seg_len, 0.014)), leather_color,
					Vector3(pos.x, pos.y, face * (z_half + 0.006)), Vector3(0.0, yaw, roll))
	_add(_torso, _box(Vector3(0.20, 0.17, 0.09)), leather_color, Vector3(0.26, -0.04, 0.16))
	_add(_torso, _box(Vector3(0.21, 0.04, 0.10)), coat_dark_color, Vector3(0.26, 0.04, 0.16))


func _build_arms() -> void:
	for side: float in [1.0, -1.0]:
		var shoulder := Node3D.new()
		shoulder.name = "ShoulderL" if side > 0.0 else "ShoulderR"
		shoulder.position = Vector3(side * 0.30, 0.38, 0.0)
		_torso.add_child(shoulder)
		_add(shoulder, _capsule(0.08, 0.32), coat_color, Vector3(0.0, -0.12, 0.0))

		var elbow := Node3D.new()
		elbow.name = "Elbow"
		elbow.position = Vector3(0.0, -0.24, 0.0)
		shoulder.add_child(elbow)
		_add(elbow, _capsule(0.07, 0.32), coat_color, Vector3(0.0, -0.12, 0.0))
		_add(elbow, _cylinder(0.078, 0.078, 0.04), coat_dark_color, Vector3(0.0, -0.20, 0.0))

		var hand := Node3D.new()
		hand.name = "Hand"
		hand.position = Vector3(0.0, -0.27, 0.0)
		elbow.add_child(hand)
		_add(hand, _sphere(0.065), skin_color)

		if side > 0.0:
			_shoulder_l = shoulder
			_elbow_l = elbow
		else:
			_shoulder_r = shoulder
			_elbow_r = elbow
			_hand_r = hand


func _build_head() -> void:
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0.0, 0.20, 0.0)
	_neck.add_child(_head)

	_add(_head, _sphere(0.19), skin_color, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.02, 0.97))
	# Tóc ở gáy và hai bên, tai, mũi.
	_add(_head, _sphere(0.195), hair_color, Vector3(0.0, 0.035, -0.035), Vector3.ZERO, Vector3(1.0, 0.8, 1.0))
	_add(_head, _sphere(0.04), skin_color, Vector3(0.0, -0.035, 0.19), Vector3.ZERO, Vector3(1.0, 0.9, 1.0))
	for side: float in [1.0, -1.0]:
		_add(_head, _sphere(0.04), skin_color, Vector3(side * 0.19, -0.01, 0.0), Vector3.ZERO, Vector3(0.5, 1.0, 0.8))
		# Mắt lim dim: tròng đen và mi trên bằng màu da phủ nửa trên.
		_add(_head, _sphere(0.026), outline_color, Vector3(side * 0.075, -0.005, 0.172), Vector3.ZERO,
				Vector3(1.0, 0.55, 0.5), false)
		_add(_head, _sphere(0.03), skin_color, Vector3(side * 0.075, 0.017, 0.176), Vector3.ZERO,
				Vector3(1.1, 0.45, 0.6), false)
		_add(_head, _box(Vector3(0.06, 0.012, 0.012)), hair_color, Vector3(side * 0.078, 0.062, 0.182),
				Vector3(0.0, 0.0, -side * 0.1), Vector3.ONE, false)
		# Kính tròn gọng nâu và gọng đeo tới tai.
		_add(_head, _torus(0.050, 0.068), glasses_color, Vector3(side * 0.075, 0.0, 0.172),
				Vector3(PI / 2.0, 0.0, 0.0), Vector3.ONE, false)
		_add(_head, _box(Vector3(0.01, 0.01, 0.12)), glasses_color, Vector3(side * 0.185, 0.01, 0.10),
				Vector3.ZERO, Vector3.ONE, false)
	_add(_head, _box(Vector3(0.04, 0.012, 0.012)), glasses_color, Vector3(0.0, 0.012, 0.19),
			Vector3.ZERO, Vector3.ONE, false)
	_add(_head, _box(Vector3(0.05, 0.008, 0.01)), Color(0.55, 0.30, 0.27), Vector3(0.0, -0.085, 0.18),
			Vector3.ZERO, Vector3.ONE, false)

	# Mũ newsboy: chỏm dẹt, lưỡi trai ngắn cúi nhẹ về phía trước, núm trên đỉnh.
	_add(_head, _sphere(0.215), cap_color, Vector3(0.0, 0.085, -0.005), Vector3.ZERO, Vector3(1.0, 0.6, 1.05))
	_add(_head, _box(Vector3(0.22, 0.02, 0.13)), coat_dark_color, Vector3(0.0, 0.05, 0.215), Vector3(0.15, 0.0, 0.0))
	_add(_head, _sphere(0.02), coat_dark_color, Vector3(0.0, 0.212, 0.0))


## Kính lúp cầm ở tay phải, chỉ hiện khi khám xét.
## Cán nối tiếp hướng cẳng tay; vành kính nằm ở đầu cán, mặt kính quay về phía người cầm.
func _build_magnifier() -> void:
	_magnifier = Node3D.new()
	_magnifier.name = "Magnifier"
	_magnifier.visible = false
	_hand_r.add_child(_magnifier)
	_add(_magnifier, _cylinder(0.012, 0.012, 0.14), shoe_color, Vector3(0.0, -0.07, 0.0))
	var brass := Color(0.80, 0.60, 0.20)
	_add(_magnifier, _torus(0.07, 0.09), brass, Vector3(0.0, -0.22, 0.0), Vector3(PI / 2.0, 0.0, 0.0), Vector3.ONE, false)

	var lens := MeshInstance3D.new()
	lens.mesh = _cylinder(0.075, 0.075, 0.006)
	lens.position = Vector3(0.0, -0.22, 0.0)
	lens.rotation = Vector3(PI / 2.0, 0.0, 0.0)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.80, 0.92, 1.0, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.2
	lens.set_surface_override_material(0, glass)
	_magnifier.add_child(lens)


# --- Hàm hỗ trợ dựng mesh ----------------------------------------------------

func _add(parent: Node3D, mesh: Mesh, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO,
		scl := Vector3.ONE, outline := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if outline and outline_width > 0.0:
		mat.next_pass = _outline_mat
	mi.set_surface_override_material(0, mat)
	parent.add_child(mi)
	return mi


func _sphere(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 24
	m.rings = 12
	return m


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = 16
	m.rings = 4
	return m


func _cylinder(top_radius: float, bottom_radius: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_radius
	m.bottom_radius = bottom_radius
	m.height = height
	m.radial_segments = 24
	m.rings = 1
	return m


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _torus(inner_radius: float, outer_radius: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner_radius
	m.outer_radius = outer_radius
	m.rings = 24
	m.ring_segments = 8
	return m
