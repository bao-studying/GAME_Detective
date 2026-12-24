class_name Player
extends CharacterBody3D
## Thám tử: di chuyển bằng WASD/mũi tên (PC) hoặc joystick ảo (mobile).
## Joystick ảo của Godot điều khiển cùng các action move_*, nên chỉ cần đọc Input.
## Hướng di chuyển được xoay theo camera isometric nên "lên" luôn là lên màn hình.

@export var speed: float = 5.0
@export var acceleration: float = 30.0
@export var turn_speed: float = 12.0
@export var gravity: float = 20.0
@export var camera_rig: Node3D
## Góc nhìn người thứ nhất: nhân vật luôn quay mặt theo hướng camera.
var lock_facing := false
var lock_yaw := 0.0

## Đèn pin: chỉ bật được sau khi nhặt. Góc chiếu và tầm xa dùng chung với LightReveal.
const FLASHLIGHT_RANGE := 7.0
const FLASHLIGHT_HALF_ANGLE_DEG := 30.0

signal flashlight_toggled(on: bool)

var has_flashlight: bool = false
## Id món đang cầm trên tay ("" là tay không).
var held_id := ""
var flashlight_on: bool = false

## Đang làm hành động (cúi nhặt, khám xét): đứng yên tới khi xong.
var _acting: bool = false

@onready var _flashlight: SpotLight3D = $Flashlight
@onready var _model: DetectiveModel = $Model
## Đèn pin + tay ở góc nhìn thứ nhất (do CameraRig gắn vào camera).
var viewmodel: FlashlightViewmodel


## Đang cúi nhặt / khám xét.
func is_acting_now() -> bool:
	return _acting


func _ready() -> void:
	_model.action_finished.connect(_on_action_finished)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_flashlight"):
		toggle_flashlight()


## Bật/tắt đèn pin. Trả về trạng thái sau khi đổi (false nếu chưa có đèn).
## Nút cảm ứng trên giao diện gọi hàm này.
func toggle_flashlight() -> bool:
	if not has_flashlight:
		return false
	flashlight_on = not flashlight_on
	_flashlight.visible = flashlight_on
	flashlight_toggled.emit(flashlight_on)
	return flashlight_on


## Hướng nhìn trên mặt phẳng ngang (mũi nhân vật chỉ về +Z cục bộ).
func facing() -> Vector3:
	var f := global_transform.basis.z
	f.y = 0.0
	return f.normalized()


## Quay mặt về `target_pos` (trên mặt phẳng ngang), cúi xuống nhặt đồ.
func play_pick_up(target_pos: Vector3) -> void:
	if _acting:
		return
	_acting = true
	_face_point(target_pos)
	_model.play_pick_up()


## Quay mặt về `target_pos`, giơ kính lúp khám xét.
func play_inspect(target_pos: Vector3) -> void:
	if _acting:
		return
	_acting = true
	_face_point(target_pos)
	_model.play_inspect()


## Giữ chặt phía trước (cắt cảnh sự kiện): hai tay giơ nắm, giằng co cho tới khi end_grab().
func start_grab() -> void:
	_model.start_grab()


func end_grab() -> void:
	_model.end_grab()


func _face_point(point: Vector3) -> void:
	var d := point - global_position
	d.y = 0.0
	if d.length() > 0.05:
		rotation.y = atan2(d.x, d.z)


func _on_action_finished(_action: StringName) -> void:
	_acting = false


func _physics_process(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if _acting:
		input_dir = Vector2.ZERO

	var move_dir := Vector3(input_dir.x, 0.0, input_dir.y)
	if camera_rig != null:
		move_dir = camera_rig.global_transform.basis * move_dir
	move_dir.y = 0.0
	move_dir = move_dir.normalized() * minf(input_dir.length(), 1.0)

	var target_velocity := move_dir * speed
	velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta
	move_and_slide()

	if lock_facing:
		rotation.y = lock_yaw
	elif move_dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(move_dir.x, move_dir.z), turn_speed * delta)
