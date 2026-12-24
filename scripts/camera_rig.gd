class_name CameraRig
extends Node3D
## Giá đỡ camera. Hai chế độ (phím V hoặc nút chuyển):
## - POV: camera phối cảnh sau vai nhân vật, xoay bằng chuột phải / Q E / kéo ngón tay.
## - Isometric: camera trực giao xoay cố định 45° như bản cũ.

@export var target: Node3D
@export var follow_speed: float = 8.0
enum Mode { FIRST, THIRD, ISO }
@export var mode: Mode = Mode.FIRST
@export var eye_height: float = 1.5
var pov_mode: bool:
	get: return mode != Mode.ISO
@export var pov_offset: Vector3 = Vector3(0.55, 2.5, 4.2)
@export var pov_pitch_deg: float = -17.0
@export var pov_fov: float = 68.0
@export var look_sensitivity: float = 0.006
@export var touch_sensitivity: float = 0.0018
@export var key_turn_speed: float = 2.2


const MENU_CAM_POS := Vector3(-3.9, 1.85, 3.3)
const MENU_CAM_TARGET := Vector3(2.0, 0.95, -1.2)

var _yaw: float = 0.0
var _looking := false
var _look_finger := -1
var _touch_yaw := 0.0
var _touch_pitch := 0.0
var _yaw_init := false
## Trang đầu: camera đứng yên nhìn văn phòng từ góc cửa, trôi chậm.
var menu_mode := false
var _menu_t := 0.0
var _pitch := 0.0
var _cam: Camera3D
var _iso_transform: Transform3D
var _focus: Transform3D
var _focus_weight := 0.0
var _focus_tween: Tween


func _ready() -> void:
	_cam = get_node_or_null("Camera3D") as Camera3D
	if _cam != null:
		_iso_transform = _cam.transform
	_yaw = deg_to_rad(45.0)
	_apply_mode()


## Gắn đèn pin + tay góc nhìn thứ nhất vào camera (một lần, khi đã có target là Player).
func _ensure_viewmodel() -> void:
	var p := target as Player
	if p == null or p.viewmodel != null or _cam == null:
		return
	var vm := FlashlightViewmodel.new()
	_cam.add_child(vm)
	vm.setup(p, _cam)
	p.viewmodel = vm


## Thoát trang đầu: trả camera về chế độ chơi.
func end_menu() -> void:
	menu_mode = false
	_yaw_init = false
	_apply_mode()


func toggle_mode() -> void:
	mode = ((mode as int + 1) % 3) as Mode
	if mode != Mode.ISO and target != null:
		_yaw = target.rotation.y + PI
	_apply_mode()


## Sau khi dịch chuyển nhân vật sang cảnh khác: đưa camera về ngay sau lưng nhân vật, không trượt qua.
func snap_behind() -> void:
	if target == null:
		return
	_yaw = target.rotation.y + PI
	_pitch = 0.0
	_touch_yaw = 0.0
	_touch_pitch = 0.0
	global_position = target.global_position
	if mode != Mode.ISO:
		rotation = Vector3(0, _yaw, 0)


func _set_model_hidden(hidden: bool) -> void:
	# Góc nhìn thứ nhất: tắt hẳn các mesh thân người (~200 draw call + đổ bóng), chỉ giữ đèn pin cầm tay.
	if target == null:
		return
	for n in target.find_children("*", "MeshInstance3D", true, false):
		var path := str(n.get_path())
		if path.contains("FlashlightBeam"):
			continue
		var mi := n as MeshInstance3D
		if hidden:
			if not mi.has_meta("fp_prev"):
				mi.set_meta("fp_prev", mi.visible)
			mi.visible = false
		elif mi.has_meta("fp_prev"):
			mi.visible = mi.get_meta("fp_prev")
			mi.remove_meta("fp_prev")


func _apply_mode() -> void:
	if _cam == null:
		return
	var p := target as Player
	if p != null:
		p.lock_facing = mode == Mode.FIRST
	_set_model_hidden(mode == Mode.FIRST)
	if pov_mode:
		_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		_cam.fov = pov_fov
		_cam.near = 0.05
		_cam.far = 60.0
	else:
		rotation = Vector3(0, deg_to_rad(45.0), 0)
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_cam.size = 12.0
		_cam.transform = _iso_transform


func _unhandled_input(event: InputEvent) -> void:
	if menu_mode:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V:
		toggle_mode()
		return
	if not pov_mode:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_looking = event.pressed
	elif event is InputEventMouseMotion and _looking:
		_yaw -= event.relative.x * look_sensitivity * GameSettings.look
		_pitch = clampf(_pitch - event.relative.y * look_sensitivity * GameSettings.look, -1.0, 1.0)
	elif event is InputEventScreenTouch:
		# Chỉ một ngón ở nửa phải màn hình điều khiển góc nhìn; ngón joystick (bên trái) không bao giờ xoay camera.
		var half := get_viewport().get_visible_rect().size.x * 0.5
		if event.pressed:
			if _look_finger == -1 and event.position.x > half:
				_look_finger = event.index
		elif event.index == _look_finger:
			_look_finger = -1
	elif event is InputEventScreenDrag and event.index == _look_finger:
		# Gom độ xoay vào bộ đệm rồi xả dần mỗi khung hình để không bị giật cục theo từng sự kiện.
		var rel: Vector2 = event.relative.limit_length(30.0)
		_touch_yaw -= rel.x * touch_sensitivity * GameSettings.look
		_touch_pitch -= rel.y * touch_sensitivity * GameSettings.look


## Đưa camera tới một góc nhìn cố định (cúi nhìn ngăn kéo...), bất kể đang ở chế độ nào.
func focus(view: Transform3D, seconds: float) -> void:
	_focus = view
	if _cam != null:
		_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		_cam.near = 0.05
		_cam.fov = 55.0
	_blend_focus(1.0, seconds)


## Trả camera về nhân vật.
func unfocus(seconds: float) -> void:
	_blend_focus(0.0, seconds).finished.connect(_apply_mode)


func _blend_focus(target_weight: float, seconds: float) -> Tween:
	if _focus_tween != null and _focus_tween.is_valid():
		_focus_tween.kill()
	_focus_tween = create_tween()
	_focus_tween.tween_property(self, "_focus_weight", target_weight, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return _focus_tween


func _process(delta: float) -> void:
	_follow(delta)
	if _focus_weight > 0.0 and _cam != null:
		_cam.global_transform = _cam.global_transform.interpolate_with(_focus, _focus_weight)


func _follow(delta: float) -> void:
	if target == null:
		return
	_ensure_viewmodel()
	if menu_mode:
		_menu_t += delta
		_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		_cam.fov = 58.0
		_cam.global_position = MENU_CAM_POS + Vector3(sin(_menu_t * 0.15) * 0.18, 0.0, cos(_menu_t * 0.12) * 0.1)
		_cam.look_at(MENU_CAM_TARGET, Vector3.UP)
		return
	var tpos := target.get_global_transform_interpolated().origin
	if not _yaw_init:
		_yaw_init = true
		_yaw = target.rotation.y + PI
		_apply_mode()
	if not pov_mode:
		var weight := 1.0 - exp(-follow_speed * delta)
		global_position = global_position.lerp(tpos, weight)
		return
	var w := 1.0 - exp(-18.0 * delta)
	_yaw += _touch_yaw * w
	_pitch = clampf(_pitch + _touch_pitch * w, -1.0, 1.0)
	_touch_yaw *= 1.0 - w
	_touch_pitch *= 1.0 - w
	if Input.is_key_pressed(KEY_Q):
		_yaw += key_turn_speed * delta
	if Input.is_key_pressed(KEY_E):
		_yaw -= key_turn_speed * delta
	# W/S: nhìn lên / xuống.
	if Input.is_action_pressed("look_up"):
		_pitch = minf(_pitch + key_turn_speed * 0.6 * delta, 1.0)
	if Input.is_action_pressed("look_down"):
		_pitch = maxf(_pitch - key_turn_speed * 0.6 * delta, -1.0)
	global_position = tpos
	rotation = Vector3(0, _yaw, 0)
	if mode == Mode.FIRST:
		var pl := target as Player
		if pl != null:
			pl.lock_yaw = _yaw + PI
		_cam.global_position = tpos + Vector3(0, eye_height, 0)
		_cam.global_rotation = Vector3(_pitch, _yaw, 0)
		return
	var pivot := tpos + Vector3(0, 1.5, 0)
	var desired := global_transform * pov_offset
	# Tránh xuyên tường: bắn tia từ đầu nhân vật tới camera, gặp vật cản thì kéo camera lại gần.
	var query := PhysicsRayQueryParameters3D.create(pivot, desired)
	if target is CollisionObject3D:
		query.exclude = [(target as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		desired = (hit["position"] as Vector3).lerp(pivot, 0.12)
	_cam.global_position = desired
	_cam.global_rotation = Vector3(deg_to_rad(pov_pitch_deg) + _pitch * 0.5, _yaw, 0)
