class_name CameraRig
extends Node3D
## Giá đỡ camera. Hai chế độ (phím V hoặc nút chuyển):
## - POV: camera phối cảnh sau vai nhân vật, xoay bằng chuột phải / Q E / kéo ngón tay.
## - Isometric: camera trực giao xoay cố định 45° như bản cũ.

@export var target: Node3D
@export var follow_speed: float = 8.0
@export var pov_mode: bool = true
@export var pov_offset: Vector3 = Vector3(0.55, 2.5, 4.2)
@export var pov_pitch_deg: float = -17.0
@export var pov_fov: float = 68.0
@export var look_sensitivity: float = 0.006
@export var key_turn_speed: float = 2.2


var _yaw: float = 0.0
var _looking := false
var _yaw_init := false
var _cam: Camera3D
var _iso_transform: Transform3D


func _ready() -> void:
	_cam = get_node_or_null("Camera3D") as Camera3D
	if _cam != null:
		_iso_transform = _cam.transform
	_yaw = deg_to_rad(45.0)
	_apply_mode()


func toggle_mode() -> void:
	pov_mode = not pov_mode
	if pov_mode and target != null:
		# Quay camera ra sau lưng nhân vật khi vào POV.
		_yaw = target.rotation.y + PI
	_apply_mode()


func _apply_mode() -> void:
	if _cam == null:
		return
	if pov_mode:
		_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		_cam.fov = pov_fov
		_cam.near = 0.1
		_cam.far = 60.0
	else:
		rotation = Vector3(0, deg_to_rad(45.0), 0)
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_cam.size = 12.0
		_cam.transform = _iso_transform


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V:
		toggle_mode()
		return
	if not pov_mode:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_looking = event.pressed
	elif event is InputEventMouseMotion and _looking:
		_yaw -= event.relative.x * look_sensitivity
	elif event is InputEventScreenDrag and event.position.x > get_viewport().get_visible_rect().size.x * 0.5:
		_yaw -= event.relative.x * look_sensitivity


func _process(delta: float) -> void:
	if target == null:
		return
	var tpos := target.get_global_transform_interpolated().origin
	if not _yaw_init:
		_yaw_init = true
		_yaw = target.rotation.y + PI
	if not pov_mode:
		var weight := 1.0 - exp(-follow_speed * delta)
		global_position = global_position.lerp(tpos, weight)
		return
	if Input.is_key_pressed(KEY_Q):
		_yaw += key_turn_speed * delta
	if Input.is_key_pressed(KEY_E):
		_yaw -= key_turn_speed * delta
	global_position = tpos
	rotation = Vector3(0, _yaw, 0)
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
	_cam.global_rotation = Vector3(deg_to_rad(pov_pitch_deg), _yaw, 0)
