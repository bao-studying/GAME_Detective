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


func _physics_process(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")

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

	if move_dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(move_dir.x, move_dir.z), turn_speed * delta)
