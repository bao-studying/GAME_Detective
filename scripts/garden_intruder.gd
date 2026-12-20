class_name GardenIntruder
extends Node3D
## Sự kiện 1 (sân sau): lần đầu soi đèn pin về phía cây dừa và giàn phơi đồ sát tường Đông,
## một bóng đen hoàn toàn đen hiện ra đang trèo tường bỏ trốn. Nhấn D kịp lúc để nhân vật chạy tới
## giữ chân hắn, giằng co 3 giây rồi hắn giật chân ra và biến mất sau bức tường.
## Không nhấn D kịp thì hắn tự trèo qua tường.

enum State { WAITING, APPEARED, CUTSCENE, DONE }

## Chân tường Đông (mặt trong ở x = 18). Bóng đen bám tường tại đây, sau giàn phơi và cây dừa.
const WALL_POS := Vector3(17.7, 0.0, -3.0)
const REVEAL_RANGE := 9.5
const REVEAL_HALF_ANGLE_DEG := 30.0
const ESCAPE_WINDOW := 7.0
const GRAB_DURATION := 3.0
const RUN_SPEED := 7.5

var player: Player
var camera_rig: CameraRig
var hud: Hud

var _state := State.WAITING
var _figure: Node3D
var _climb: Tween


func _ready() -> void:
	_build_figure()
	_figure.visible = false


# --- Tương tác (nhóm "usable": phím D) ------------------------------------------------

func can_use(_p: Node3D) -> bool:
	return _state == State.APPEARED


func prompt() -> String:
	return "Kéo chân hắn lại!"


func use() -> void:
	if _state != State.APPEARED:
		return
	_state = State.CUTSCENE
	_run_cutscene()


# --- Kích hoạt khi đèn pin quét tới --------------------------------------------------------

func _process(_delta: float) -> void:
	if _state != State.WAITING or player == null:
		return
	if not player.flashlight_on or player.global_position.x < 6.5:
		return
	var anchor := WALL_POS + Vector3(0, 0, 0)
	var to_it := anchor - player.global_position
	to_it.y = 0.0
	var dist := to_it.length()
	if dist > REVEAL_RANGE or dist < 0.5:
		return
	if rad_to_deg(player.facing().angle_to(to_it / dist)) > REVEAL_HALF_ANGLE_DEG:
		return
	_appear()


func _appear() -> void:
	_state = State.APPEARED
	_figure.visible = true
	_figure.position.y = 0.0
	hud.show_message("Có người đang trèo tường! Nhấn D để kéo hắn lại!", 4.0)
	# Hắn leo dần lên đỉnh tường; hết thời gian thì trèo qua mất.
	_climb = create_tween()
	_climb.tween_property(_figure, "position:y", 0.45, ESCAPE_WINDOW)
	_climb.tween_callback(_escape_alone)


func _escape_alone() -> void:
	if _state != State.APPEARED:
		return
	_state = State.DONE
	await _go_over_wall(0.8)
	hud.show_message("Kẻ lạ đã trèo qua tường và biến mất…", 3.5)


func _go_over_wall(duration: float) -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_figure, "position:y", _figure.position.y + 1.1, duration)
	tw.tween_property(_figure, "position:x", 1.4, duration).as_relative()
	await tw.finished
	_figure.visible = false


# --- Cảnh cắt: chạy tới, giữ chân, giằng co, tuột mất -----------------------------------

func _run_cutscene() -> void:
	if _climb != null and _climb.is_valid():
		_climb.kill()
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	var saved_pitch: float = camera_rig._pitch
	camera_rig.set_process_unhandled_input(false)
	var spot := Vector3(WALL_POS.x - 0.95, player.global_position.y, WALL_POS.z)
	var facing_yaw := PI / 2.0   # nhìn về phía +X, tường Đông
	# Camera: sang góc sau vai để thấy cả nhân vật lẫn bóng đen.
	camera_rig.mode = CameraRig.Mode.THIRD
	camera_rig._pitch = 0.0
	camera_rig._apply_mode()
	camera_rig._yaw = facing_yaw + PI + 1.1

	# Đèn phụ chỉ có trong cảnh cắt, để thấy rõ nhân vật giằng co với bóng đen trên nền tường.
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.85, 0.9, 1.0)
	fill.light_energy = 2.2
	fill.omni_range = 6.0
	fill.position = Vector3(WALL_POS.x - 2.2, 2.4, WALL_POS.z + 1.6)
	add_child(fill)

	# 1) Chạy tới.
	while true:
		await get_tree().physics_frame
		var d := spot - player.global_position
		d.y = 0.0
		var step := RUN_SPEED * get_physics_process_delta_time()
		if d.length() <= step:
			player.global_position = Vector3(spot.x, player.global_position.y, spot.z)
			break
		player.velocity = d.normalized() * RUN_SPEED
		player.global_position += d.normalized() * step
		player.rotation.y = atan2(d.x, d.z)
	player.velocity = Vector3.ZERO
	player.rotation.y = facing_yaw

	# 2) Giữ chân và giằng co.
	player.start_grab()
	hud.show_message("Giữ chặt!", 2.5)
	var t := 0.0
	var base_y := _figure.position.y
	while t < GRAB_DURATION:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		player.global_position.x = spot.x - 0.12 * (0.5 + 0.5 * sin(t * 11.0))
		_figure.position.y = base_y - 0.10 * absf(sin(t * 5.5))
		_figure.position.z = WALL_POS.z + 0.04 * sin(t * 31.0)
		_figure.rotation.x = 0.10 * sin(t * 17.0)

	# 3) Hắn giật chân ra và vượt tường; nhân vật loạng choạng lùi lại.
	player.end_grab()
	var stagger := create_tween()
	stagger.tween_property(player, "global_position:x", spot.x - 0.7, 0.35).set_ease(Tween.EASE_OUT)
	_figure.rotation.x = 0.0
	_figure.position.z = WALL_POS.z
	hud.show_message("Hắn giật chân ra và trèo qua tường mất!", 3.5)
	await _go_over_wall(0.45)
	await get_tree().create_timer(1.2).timeout

	# 4) Trả camera và điều khiển.
	fill.queue_free()
	camera_rig.mode = CameraRig.Mode.FIRST
	camera_rig._yaw = player.rotation.y + PI
	camera_rig._pitch = saved_pitch
	camera_rig._apply_mode()
	camera_rig.set_process_unhandled_input(true)
	player.set_physics_process(true)
	_state = State.DONE


# --- Hình người đen (hoàn toàn đen, không nhận sáng) -----------------------------------------

func _build_figure() -> void:
	_figure = Node3D.new()
	_figure.name = "Figure"
	_figure.position = WALL_POS
	_figure.rotation.y = PI / 2.0   # mặt hướng tường (+X)
	add_child(_figure)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.BLACK
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Thân và đầu (đầu nhô lên trên đỉnh tường cao 2,6 m).
	_part(_box_mesh(Vector3(0.40, 0.62, 0.22)), mat, Vector3(0, 2.05, 0))
	_part(_sphere_mesh(0.13), mat, Vector3(0, 2.52, 0.02))
	# Hai tay vươn lên bám mép tường.
	_part(_box_mesh(Vector3(0.10, 0.50, 0.10)), mat, Vector3(-0.15, 2.42, 0.1), Vector3(0.25, 0, 0.0))
	_part(_box_mesh(Vector3(0.10, 0.50, 0.10)), mat, Vector3(0.15, 2.42, 0.1), Vector3(0.25, 0, 0.0))
	# Chân trái buông thõng (chân bị nắm); chân phải co gối đạp vào tường.
	_part(_box_mesh(Vector3(0.14, 0.78, 0.14)), mat, Vector3(-0.11, 1.36, 0.0))
	_part(_box_mesh(Vector3(0.14, 0.40, 0.14)), mat, Vector3(0.11, 1.62, 0.12), Vector3(-0.9, 0, 0))
	_part(_box_mesh(Vector3(0.14, 0.38, 0.14)), mat, Vector3(0.11, 1.45, 0.26), Vector3(0.6, 0, 0))


func _box_mesh(size: Vector3) -> Mesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _sphere_mesh(radius: float) -> Mesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 12
	m.rings = 6
	return m


func _part(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_merge", true)
	_figure.add_child(mi)
