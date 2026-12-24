extends Node3D
## Màn thử nghiệm (prototype): nhân vật đi lại, khám xét một vật, lưu/tải tiến trình.
## Nội dung ở đây chỉ để kiểm tra đường ống build/deploy, sẽ thay bằng game thật sau.

const DIALOGUE_REOPEN_DELAY_MS := 300

@onready var player: Player = $Player
@onready var camera_rig: CameraRig = $CameraRig
@onready var hud: Hud = $HUD
@onready var notebook: ClueNotebook = $ClueNotebook

## Tiến trình vụ án (vật chứng, túi, suy luận, giấy triệu tập, lời khai, kết quả).
var progress := CaseProgress.new()
## Công cụ đã nhặt (chưa lưu vào file save; định dạng save sẽ chốt ở task 09).
var tools: Array[String] = []
## Tên khu vực nhân vật đang đứng (rỗng khi chưa xác định).
var current_area: String = ""
## Id món đang cầm trên tay ("" là tay không).
var held_id := ""

const OFFICE_SCENE := "res://scenes/locations/detective_office.tscn"
## Hiện trường tối ở mức 70% so với trước: ánh sáng môi trường hiện trường: 0,45 (đã hạ nhẹ từ 0,6; văn phòng 0,42).
const OFFICE_AMBIENT := 0.42
const SCENE_AMBIENT := 0.45
const OFFICE_START := Vector3(-0.4, 0.05, 3.2)

var cases_screen: CasesScreen
var drawer_view: DrawerView
var inventory_screen: InventoryScreen
var board_screen: BoardScreen
var accusation_screen: AccusationScreen
var interrogation_screen: InterrogationScreen
var petition_screen: PetitionScreen
var grid_screen: NotebookGridScreen
var mail_screen: MailScreen
var story_screen: StoryScreen
var _wait_save := 0.0
var _location: Node
var _traveling := false
var _fade: ColorRect
var _zones: Array[AreaZone] = []
var _dialogue_ended_at: int = -DIALOGUE_REOPEN_DELAY_MS



## Đặt true khi vừa chọn "Trò chơi mới" (cảnh nạp lại) để bỏ qua trang đầu.
static var skip_menu := false

var menu: MainMenu


func _ready() -> void:
	GameSettings.apply(get_viewport())
	player.camera_rig = camera_rig
	camera_rig.target = player
	camera_rig.global_position = player.global_position

	_location = get_node_or_null("Office")
	cases_screen = CasesScreen.new()
	cases_screen.name = "CasesScreen"
	add_child(cases_screen)
	cases_screen.closed.connect(_on_cases_closed)
	cases_screen.travel_requested.connect(_on_travel_requested)
	cases_screen.menu_requested.connect(_on_menu_requested)
	board_screen = BoardScreen.new()
	board_screen.name = "BoardScreen"
	add_child(board_screen)
	board_screen.closed.connect(_on_cases_closed)
	board_screen.deduction_confirmed.connect(_on_deduction_confirmed)
	board_screen.board_changed.connect(_save)
	board_screen.accuse_requested.connect(_on_accuse_requested)
	accusation_screen = AccusationScreen.new()
	accusation_screen.name = "AccusationScreen"
	add_child(accusation_screen)
	accusation_screen.closed.connect(_on_cases_closed)
	accusation_screen.concluded.connect(_on_concluded)
	interrogation_screen = InterrogationScreen.new()
	interrogation_screen.name = "InterrogationScreen"
	add_child(interrogation_screen)
	interrogation_screen.closed.connect(func() -> void:
		hud.set_controls_visible(true)
		_on_cases_closed())
	interrogation_screen.changed.connect(_on_interrogation_changed)
	petition_screen = PetitionScreen.new()
	petition_screen.name = "PetitionScreen"
	add_child(petition_screen)
	petition_screen.closed.connect(_on_cases_closed)
	petition_screen.changed.connect(func() -> void:
		_save()
		_refresh_idea())
	mail_screen = MailScreen.new()
	mail_screen.name = "MailScreen"
	cases_screen.add_child(mail_screen)
	mail_screen.changed.connect(_on_mail_changed)
	mail_screen.closed.connect(cases_screen.refresh)
	cases_screen.mail_requested.connect(func() -> void: mail_screen.open(progress))
	story_screen = StoryScreen.new()
	story_screen.name = "StoryScreen"
	add_child(story_screen)
	story_screen.changed.connect(_save)
	story_screen.closed.connect(_on_story_closed)
	cases_screen.stories_requested.connect(func() -> void: story_screen.open_list(progress))
	drawer_view = DrawerView.new()
	drawer_view.name = "DrawerView"
	add_child(drawer_view)
	drawer_view.taken.connect(_on_drawer_taken)
	drawer_view.closed.connect(_on_drawer_closed)
	inventory_screen = InventoryScreen.new()
	inventory_screen.name = "InventoryScreen"
	add_child(inventory_screen)
	inventory_screen.setup(progress.bag)
	inventory_screen.closed.connect(_on_cases_closed)
	inventory_screen.hold_requested.connect(_hold)
	var held_view := HeldItemView.new()
	held_view.name = "HeldItemView"
	add_child(held_view)
	held_view.setup(player, camera_rig)
	# Bấm R khi đèn đang trong túi thì tự lấy đèn ra cầm.
	player.flashlight_toggled.connect(func(on: bool) -> void:
		if on:
			_hold("tool_flashlight"))
	progress.bag.changed.connect(func() -> void:
		hud.set_bag_count(progress.bag.count(), Inventory.CAPACITY)
		if not held_id.is_empty() and not progress.bag.has_item(held_id):
			_hold(""))
	hud.pick_pressed.connect(_pick_nearest)
	hud.use_pressed.connect(_use)
	hud.throw_pressed.connect(_throw)
	hud.bag_pressed.connect(_toggle_bag)
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 60
	add_child(fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(_fade)
	_wire_location()
	Dialogic.timeline_ended.connect(_on_dialogue_ended)

	petition_screen.notebook_requested.connect(_open_notebook)
	grid_screen = NotebookGridScreen.new()
	grid_screen.name = "NotebookGridScreen"
	add_child(grid_screen)
	grid_screen.changed.connect(_save)
	grid_screen.closed.connect(_on_cases_closed)
	petition_screen.grid_requested.connect(func() -> void:
		petition_screen.close(false)
		grid_screen.open(progress))
	notebook.closed.connect(_on_notebook_closed)

	# Sự kiện 1: bóng đen trèo tường ở sân sau.
	var intruder := GardenIntruder.new()
	intruder.name = "GardenIntruder"
	intruder.player = player
	intruder.camera_rig = camera_rig
	intruder.hud = hud
	intruder.add_to_group("usable")
	add_child(intruder)

	var saved := SaveManager.load_game()
	progress.load_save(saved)
	# Sổ tay đã lấy thì vẫn mang theo khi chơi tiếp.
	if saved.get("notebook", false):
		progress.bag.add(_drawer_item("tool_notebook"))
	_refresh_visitors()
	_refresh_idea()
	menu = MainMenu.new()
	menu.name = "MainMenu"
	add_child(menu)
	menu.continue_pressed.connect(func() -> void: _begin_play(true))
	menu.new_game_pressed.connect(_on_menu_new_game)
	if skip_menu:
		skip_menu = false
		menu.visible = false
		_begin_play(false)
	else:
		_enter_menu()


## Nối tín hiệu cho mọi vật tương tác / vùng / điểm dùng của cảnh đang nạp (gọi lại sau mỗi lần đổi cảnh).
## Trang đầu: nhân vật và HUD tạm ẩn, camera nhìn văn phòng từ góc cửa.
func _enter_menu() -> void:
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	player.visible = false
	hud.hide()
	camera_rig.menu_mode = true
	menu.open()


func _begin_play(continuing: bool) -> void:
	menu.visible = false
	camera_rig.end_menu()
	player.visible = true
	player.set_physics_process(true)
	hud.show()
	if continuing and not progress.found_clues.is_empty():
		hud.show_message("Tiếp tục điều tra: đã có %d manh mối." % progress.found_clues.size())
	_announce_idea()


## Trò chơi mới: xoá file lưu (menu đã hỏi xác nhận) rồi nạp lại cảnh để mọi trạng thái về ban đầu.
func _on_menu_new_game() -> void:
	if SaveManager.has_save():
		SaveManager.delete_save()
		skip_menu = true
		get_tree().reload_current_scene()
		return
	_begin_play(false)


func _wire_location() -> void:
	for node in get_tree().get_nodes_in_group("interactable"):
		var item := node as Interactable
		if not item.interacted.is_connected(_on_interacted):
			item.interacted.connect(_on_interacted)
			item.too_far.connect(_on_too_far)
	for node in get_tree().get_nodes_in_group("light_reveal"):
		var lr := node as LightReveal
		if not lr.revealed.is_connected(_on_revealed):
			lr.revealed.connect(_on_revealed)
	for node in get_tree().get_nodes_in_group("use_points"):
		var up := node as UsePoint
		if not up.used.is_connected(_on_use_point):
			up.used.connect(_on_use_point)
	_zones.clear()
	for node in get_tree().get_nodes_in_group("area_zones"):
		_zones.append(node as AreaZone)
	current_area = ""


func _on_use_point(action: StringName) -> void:
	if _in_dialogue() or _traveling:
		return
	match action:
		&"open_computer":
			player.velocity = Vector3.ZERO
			player.set_physics_process(false)
			cases_screen.open(progress)
		&"open_drawer":
			_open_drawer()
		&"open_board":
			player.velocity = Vector3.ZERO
			player.set_physics_process(false)
			board_screen.open(progress)
		&"return_office":
			_change_location(OFFICE_SCENE, OFFICE_START, 180.0, "Về văn phòng thám tử", false)
		_:
			if String(action).begins_with(OfficeVisitor.ACTION_PREFIX):
				# Lời khai và hồ sơ cũng là ghi chú: phải mang sổ.
				if not _has_notebook():
					hud.show_message("Cần mang sổ tay để ghi lời khai. Lấy sổ trong ngăn kéo bàn.", 4.0)
					return
				player.velocity = Vector3.ZERO
				player.set_physics_process(false)
				hud.set_controls_visible(false)
				interrogation_screen.open(progress, String(action).trim_prefix(OfficeVisitor.ACTION_PREFIX))


## Những món lấy được từ ngăn kéo (dùng như đèn pin: cầm, ném, dùng).
const DRAWER_ITEMS := {
	"tool_notebook": ["Sổ tay", "Sổ tay thám tử. Cầm trên tay rồi bấm Dùng để mở."],
	"tool_petition": ["Đơn đề nghị triệu tập", "Tờ đơn có dấu đỏ. Cầm trên tay rồi bấm Dùng để viết."],
}


func _open_drawer() -> void:
	var drawers := get_tree().get_nodes_in_group("desk_drawers")
	if drawers.is_empty() or drawer_view.active:
		return
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	var thrown: Array = get_tree().get_nodes_in_group("thrown_items").map(func(n: Node) -> String: return (n as ThrownItem).item["id"])
	var inside := DRAWER_ITEMS.keys().filter(func(id: String) -> bool: return not progress.bag.has_item(id) and id not in thrown)
	# Góc nhìn thứ nhất giữ đèn pin trên tay; góc khác thì ẩn người để không che ngăn kéo.
	player.visible = camera_rig.mode == CameraRig.Mode.FIRST
	hud.set_controls_visible(false)
	_set_looking_close(true)
	drawer_view.open(drawers[0] as DeskDrawer, camera_rig, inside)


func _drawer_item(item_id: String) -> Dictionary:
	var info: Array = DRAWER_ITEMS[item_id]
	return {"id": item_id, "name": info[0], "kind": "tool", "desc": info[1], "no": 0}


func _on_drawer_taken(item_id: String) -> void:
	var info: Array = DRAWER_ITEMS[item_id]
	if not progress.bag.add(_drawer_item(item_id)):
		hud.show_message("Túi đã đầy (%d/%d). Mở túi và bỏ bớt đồ." % [progress.bag.count(), Inventory.CAPACITY])
		return
	drawer_view.remove_item(item_id)
	_hold(item_id)
	_save()
	hud.show_message("Đã cho vào giỏ: %s" % info[0])


## Lúc cúi nhìn gần: hạ đèn pin và giảm độ sáng tia đèn.
func _set_looking_close(close_up: bool) -> void:
	if player.viewmodel != null:
		player.viewmodel.lowered = close_up
	var spot := player.get_node("Flashlight") as SpotLight3D
	if not spot.has_meta("energy"):
		spot.set_meta("energy", spot.light_energy)
	spot.light_energy = float(spot.get_meta("energy")) * (0.2 if close_up else 1.0)


func _on_drawer_closed() -> void:
	_set_looking_close(false)
	player.visible = true
	hud.set_controls_visible(true)
	player.set_physics_process(true)
	_announce_idea()


func _on_deduction_confirmed(link_id: String) -> void:
	if progress.add_deduction(link_id):
		_save()


func _on_accuse_requested(case_id: String) -> void:
	board_screen.close(false)
	accusation_screen.open(progress, case_id)


func _on_concluded(_case_id: String, _verdict: String) -> void:
	_save()
	hud.show_message("Hoàn thành vụ án!", 4.0)


func _on_interrogation_changed() -> void:
	_save()


## Gửi đơn hoặc xem phản hồi: lưu, cập nhật người đang có mặt (xem đơn đã duyệt là sang ngày mới).
func _on_mail_changed() -> void:
	_save()
	_refresh_visitors()
	_refresh_idea()
	cases_screen.refresh()


func _refresh_idea() -> void:
	var key := ""
	if progress.has_heir_mail() and not progress.heir.get("seen", false):
		key = "alert"
	elif progress.can_summon_heir():
		key = "idea"
	hud.set_idea(str(HeirData.get_data().get(key, "")))


## Hiện lời nhắn của bóng đèn (gọi khi HUD đang nhìn thấy được).
func _announce_idea() -> void:
	_refresh_idea()
	hud.announce_idea()


## Đếm giờ công an duyệt đơn (không đếm ở trang đầu).
func _tick_petitions(delta: float) -> void:
	if (menu != null and menu.visible) or not progress.has_waiting():
		return
	var answered := progress.tick(delta)
	_wait_save += delta
	if answered.is_empty() and _wait_save < 5.0:
		return
	_wait_save = 0.0
	_save()
	if not answered.is_empty():
		hud.show_message("Công an đã phản hồi. Kiểm tra mail trên máy tính.", 4.0)
		if cases_screen.visible:
			cases_screen.refresh()
		if mail_screen.visible:
			mail_screen.refresh()


## Đặt những người đang có mặt theo giấy triệu tập vào văn phòng (hiện trường thì không có ai).
func _refresh_visitors() -> void:
	for node in get_tree().get_nodes_in_group("office_visitors"):
		for group in ["office_visitors", "usable", "use_points"]:
			node.remove_from_group(group)
		node.queue_free()
	if _location == null or not is_instance_valid(_location) or _location.scene_file_path != OFFICE_SCENE:
		return
	var i := 0
	for case_data in CaseDatabase.all_cases():
		for id in progress.present_witnesses(str(case_data.get("id", ""))):
			var visitor := OfficeVisitor.new()
			visitor.setup(InterrogationDatabase.get_witness(id))
			# Cạnh ghế khách phía Bắc bàn làm việc.
			visitor.position = Vector3(1.5 + i * 1.1, 0.0, -2.25)
			visitor.used.connect(_on_use_point)
			_location.add_child(visitor)
			i += 1


func _on_cases_closed() -> void:
	player.set_physics_process(true)
	_announce_idea()


## "Tắt máy" ở menu Start của máy tính: lưu tiến trình rồi quay về trang đầu (Tiếp tục dùng lại file lưu).
func _on_menu_requested() -> void:
	if _traveling:
		return
	_save()
	cases_screen.close(false)
	_enter_menu()


func _on_travel_requested(case_data: Dictionary) -> void:
	var start_arr: Array = case_data.get("start", [0, 0.05, 0])
	var start := Vector3(float(start_arr[0]), float(start_arr[1]), float(start_arr[2]))
	progress.visit(str(case_data.get("id", "")))
	_save()
	_change_location(str(case_data.get("scene", "")), start, float(case_data.get("start_yaw", 180.0)),
			"Đến hiện trường: %s" % case_data.get("title", ""), true)


## Chuyển người chơi sang cảnh khác (văn phòng <-> hiện trường): mờ dần, thay cảnh, đặt lại nhân vật và camera.
func _change_location(scene_path: String, start: Vector3, yaw_deg: float, message: String, add_exit: bool) -> void:
	if _traveling or scene_path.is_empty():
		return
	var packed := load(scene_path) as PackedScene
	if packed == null:
		hud.show_message("Không mở được địa điểm này.")
		cases_screen.close()
		return
	_traveling = true
	cases_screen.close(false)
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.35)
	await tw.finished
	_zones.clear()
	# Rời đi thì tự gom lại đồ đã ném; món không còn chỗ thì bỏ đi.
	for node in get_tree().get_nodes_in_group("thrown_items"):
		if not _restore(node as ThrownItem):
			node.queue_free()
	_save()
	if _location != null and is_instance_valid(_location):
		_location.queue_free()
	_location = packed.instantiate()
	add_child(_location)
	if add_exit:
		var exit_point := UsePoint.new()
		exit_point.name = "ExitToOffice"
		exit_point.action = &"return_office"
		exit_point.prompt_text = "Về văn phòng"
		exit_point.reach = 3.0
		exit_point.size = Vector3(3.4, 1.2, 1.2)
		exit_point.position = Vector3(start.x, 0.6, start.z + 1.9)
		_location.add_child(exit_point)
	var env := ($WorldEnvironment as WorldEnvironment).environment
	env.ambient_light_energy = SCENE_AMBIENT if add_exit else OFFICE_AMBIENT
	await get_tree().process_frame
	await get_tree().process_frame
	player.global_position = start
	player.rotation.y = deg_to_rad(yaw_deg)
	player.reset_physics_interpolation()
	camera_rig.snap_behind()
	_wire_location()
	_refresh_visitors()
	if add_exit and not _has_notebook():
		message += "\nBạn chưa mang sổ tay (ngăn kéo bàn ở văn phòng)."
	hud.show_message(message, 4.0)
	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.5)
	await tw2.finished
	player.set_physics_process(true)
	_traveling = false
	if add_exit:
		_show_opening_story()


## Lần đầu đến hiện trường: nhân vật trò chuyện với thám tử trước khi khám xét.
func _show_opening_story() -> void:
	var pages := progress.unseen_stories()
	if pages.is_empty():
		return
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	story_screen.open(progress, pages[0])


func _process(delta: float) -> void:
	_tick_petitions(delta)
	_update_hint()
	for zone in _zones:
		if not is_instance_valid(zone):
			continue
		if zone.contains(player.global_position):
			if zone.display_name != current_area:
				# Lần đầu (vừa vào game) chỉ ghi nhận, không báo.
				var first := current_area.is_empty()
				current_area = zone.display_name
				if not first:
					hud.show_message("Khu vực: %s" % current_area)
			break


func _unhandled_input(event: InputEvent) -> void:
	if menu != null and menu.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_B:
		_toggle_bag()
	elif event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_G or event.physical_keycode == KEY_G):
		_throw()
	elif event.is_action_pressed("pick_up"):
		_pick_nearest()
	elif event.is_action_pressed("interact"):
		_use()


func _pick_nearest() -> void:
	var item := _nearest_pick_up()
	if item != null:
		_on_interacted(item)


## Nút "Dùng": ưu tiên thứ ở trước mặt (người, công tắc, sự kiện), không có thì dùng món đang cầm.
func _use() -> void:
	if not _can_act():
		return
	var target := _nearest_use()
	# Đứng cạnh ngăn kéo mà đang cầm sổ / đơn thì mở món đang cầm, không mở lại ngăn kéo.
	var at_drawer := target is UsePoint and (target as UsePoint).action == &"open_drawer"
	if target != null and not (at_drawer and DRAWER_ITEMS.has(held_id)):
		_interact()
	elif held_id == "tool_flashlight":
		player.toggle_flashlight()
	elif held_id == "tool_notebook" or held_id == "tool_petition":
		player.velocity = Vector3.ZERO
		player.set_physics_process(false)
		if held_id == "tool_notebook":
			_open_notebook()
		else:
			petition_screen.open_form(progress)
	elif not held_id.is_empty():
		hud.show_message("Chưa dùng được món này ở đây.")


func _hold(item_id: String) -> void:
	held_id = item_id
	player.held_id = item_id
	inventory_screen.held_id = item_id
	# Không cầm đèn thì đèn tắt.
	if item_id != "tool_flashlight" and player.flashlight_on:
		player.toggle_flashlight()


## Ném món đang cầm ra phía trước; nó nằm đó tới khi nhặt lại hoặc rời địa điểm.
func _throw() -> void:
	if not _can_act() or held_id.is_empty():
		return
	for entry in progress.bag.items:
		if entry["id"] != held_id:
			continue
		var thrown := ThrownItem.new(entry)
		add_child(thrown)
		thrown.interacted.connect(_on_interacted)
		thrown.too_far.connect(_on_too_far)
		if entry["kind"] == "tool":
			progress.bag.reserved += 1
		if held_id == "tool_flashlight":
			if player.flashlight_on:
				player.toggle_flashlight()
			player.has_flashlight = false
		progress.bag.remove(held_id)
		thrown.launch(player, player.facing())
		_save()
		return


## Nhặt lại món đã ném.
func _recover(thrown: ThrownItem) -> void:
	if thrown.is_queued_for_deletion() or not _restore(thrown):
		hud.show_message("Túi đã đầy (%d/%d). Mở túi và bỏ bớt đồ." % [progress.bag.count(), Inventory.CAPACITY])
		return
	player.play_pick_up(thrown.global_position)
	if held_id.is_empty() and thrown.item["kind"] == "tool":
		_hold(str(thrown.item["id"]))
	_save()


## Đưa món đã ném về túi; false nếu túi đầy.
func _restore(thrown: ThrownItem) -> bool:
	var tool: bool = thrown.item["kind"] == "tool"
	if tool:
		progress.bag.reserved -= 1
	if not progress.bag.add(thrown.item) and not progress.bag.has_item(thrown.item["id"]):
		return false
	if thrown.item["id"] == "tool_flashlight":
		player.has_flashlight = true
	thrown.remove_from_group("interactable")
	thrown.remove_from_group("thrown_items")
	thrown.queue_free()
	return true


## F: nhặt đồ / thu thập vật chứng gần nhất (trong tầm với).
func _nearest_pick_up() -> Interactable:
	if not _can_act():
		return null
	var best: Interactable = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("interactable"):
		var item := node as Interactable
		if item == null or item.kind == Interactable.Kind.NPC or not is_instance_valid(item):
			continue
		var d := _flat_distance(item)
		if d <= item.reach and d < best_d:
			best = item
			best_d = d
	return best


## D: tương tác (nói chuyện NPC, công tắc đèn, sự kiện). Trả về node gần nhất hoặc null.
func _nearest_use() -> Node3D:
	if not _can_act():
		return null
	var best: Node3D = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("interactable"):
		var item := node as Interactable
		if item == null or item.kind != Interactable.Kind.NPC:
			continue
		var d := _flat_distance(item)
		if d <= item.reach and d < best_d:
			best = item
			best_d = d
	for node in get_tree().get_nodes_in_group("usable"):
		if node.has_method("can_use") and node.can_use(player):
			var n3 := node as Node3D
			var d2 := _flat_distance(n3) if n3 != null and n3 is Area3D else 0.0
			if d2 < best_d:
				best = n3 if n3 != null else best
				best_d = d2
	return best


func _interact() -> void:
	var target := _nearest_use()
	if target == null:
		return
	if target is DialogueTrigger:
		_talk(target as DialogueTrigger)
	else:
		target.call("use")


func _can_act() -> bool:
	return not _in_dialogue() and player.is_physics_processing()


func _flat_distance(n: Node3D) -> float:
	var o := player.global_position - n.global_position
	o.y = 0.0
	return o.length()


func _update_hint() -> void:
	var pick_icon := ""
	var pick := _nearest_pick_up()
	if pick != null:
		pick_icon = "look" if _is_examine(pick) else "pick"
	var use_icon := ""
	var use := _nearest_use()
	if use != null:
		use_icon = "talk" if use is DialogueTrigger else "use"
	hud.set_actions(pick_icon, use_icon, not held_id.is_empty())
	var lines: Array[String] = []
	if pick != null:
		var verb := "Nhặt"
		if _is_examine(pick):
			verb = "Xem" if String(pick.clue_id).begins_with("ref_") else "Ghi chép"
		lines.append("%s: %s" % [verb, pick.display_name])
	if use is DialogueTrigger:
		lines.append("Nói chuyện: %s" % (use as DialogueTrigger).display_name)
	elif use != null and use.has_method("prompt"):
		lines.append(str(use.call("prompt")))
	hud.set_caption("  ·  ".join(lines))


## Vật ở hiện trường chỉ xem và ghi chép; công cụ và đồ đã ném mới nhặt lên.
func _is_examine(item: Interactable) -> bool:
	return item.kind == Interactable.Kind.OBJECT and not item is ThrownItem


## Trang manh mối trong cuốn sổ (sổ lấy từ ngăn kéo ở văn phòng).
func _open_notebook() -> void:
	petition_screen.close(false)
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	notebook.open(progress)


func _on_notebook_closed() -> void:
	player.set_physics_process(true)


## Một điểm vào chung cho mọi tương tác; chia việc theo loại.
func _on_interacted(item: Interactable) -> void:
	if _in_dialogue():
		return
	if item is ThrownItem:
		_recover(item as ThrownItem)
		return
	match item.kind:
		Interactable.Kind.OBJECT:
			_examine(item)
		Interactable.Kind.NPC:
			_talk(item as DialogueTrigger)
		Interactable.Kind.TOOL:
			_pick_up(item as ToolPickup)


func _examine(item: Interactable) -> void:
	player.play_inspect(item.global_position)
	var id := String(item.clue_id)
	var clue := ClueDatabase.get_clue(id)
	if clue.is_empty():
		push_warning("Manh mối %s chưa có trong data/clues.json" % id)
	var clue_name := str(clue.get("name", item.display_name))
	if id.begins_with("ref_"):
		if not _has_notebook() and id not in progress.found_refs:
			hud.show_message("%s: %s\n(Chưa ghi lại: cần mang sổ tay.)" % [clue_name, clue.get("description", "")], 6.0)
			return
		if progress.add_reference(id):
			_save()
		hud.show_message("%s: %s" % [clue_name, clue.get("description", "")], 6.0)
		return
	if id in progress.found_clues:
		hud.show_message(tr("Đã có trong sổ: %s") % clue_name)
		return
	if not _has_notebook():
		hud.show_message("Cần mang sổ tay mới ghi được. Lấy sổ trong ngăn kéo bàn ở văn phòng.", 4.0)
		return
	progress.add_clue(id)
	_save()
	hud.show_message(tr("Đã ghi vào sổ tay: %s") % clue_name)


## Đóng trang truyện: trả quyền điều khiển, trừ khi đang xem lại từ máy tính.
func _on_story_closed() -> void:
	if not cases_screen.visible:
		player.set_physics_process(true)


func _save() -> void:
	var data := progress.to_save()
	data["notebook"] = _has_notebook()
	SaveManager.save_game(data)


## Phải mang sổ tay trong giỏ mới ghi chép được.
func _has_notebook() -> bool:
	return progress.bag.has_item("tool_notebook")


func _toggle_bag() -> void:
	if inventory_screen.visible:
		inventory_screen.close()
		return
	if Dialogic.current_timeline != null or drawer_view.active or notebook.visible or cases_screen.visible or board_screen.visible or accusation_screen.visible or interrogation_screen.visible or petition_screen.visible or grid_screen.visible or story_screen.visible or _traveling:
		return
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	inventory_screen.open()


func _talk(npc: DialogueTrigger) -> void:
	# Đứng yên và ẩn HUD (kể cả joystick) trong lúc nói chuyện.
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	hud.hide()
	Dialogic.start(npc.timeline_path)


func _pick_up(tool: ToolPickup) -> void:
	if progress.bag.is_full():
		hud.show_message("Túi đã đầy (%d/%d). Mở túi và bỏ bớt đồ." % [progress.bag.count(), Inventory.CAPACITY])
		return
	var desc := "Công cụ điều tra."
	if tool.tool_id == &"flashlight":
		desc = "Đèn pin cầm tay, soi sáng nơi tối và làm lộ dấu vết ẩn. Cầm trên tay rồi bấm Dùng để bật/tắt."
	progress.bag.add({"id": "tool_%s" % tool.tool_id, "name": tool.display_name, "kind": "tool", "desc": desc, "no": 0})
	player.play_pick_up(tool.global_position)
	var id := String(tool.tool_id)
	if id not in tools:
		tools.append(id)
	tool.queue_free()
	if tool.tool_id == &"flashlight":
		player.has_flashlight = true
		if held_id.is_empty():
			_hold("tool_flashlight")
		hud.show_message("Đã nhặt: %s (D bật/tắt, G ném)" % tool.display_name)
	else:
		hud.show_message("Đã nhặt: %s" % tool.display_name)


func _on_revealed(item: LightReveal) -> void:
	hud.show_message("Đèn pin chiếu ra: %s" % item.display_name)


func _on_dialogue_ended() -> void:
	player.set_physics_process(true)
	hud.show()
	_dialogue_ended_at = Time.get_ticks_msec()


## Đang hội thoại, hoặc vừa đóng: cú chạm đóng hội thoại không được mở lại ngay.
func _in_dialogue() -> bool:
	return (menu != null and menu.visible) or notebook.visible or cases_screen.visible or inventory_screen.visible or drawer_view.active or board_screen.visible or accusation_screen.visible or interrogation_screen.visible or petition_screen.visible or grid_screen.visible or story_screen.visible or _traveling or Dialogic.current_timeline != null or Time.get_ticks_msec() - _dialogue_ended_at < DIALOGUE_REOPEN_DELAY_MS


func _on_too_far(_item: Interactable) -> void:
	if _in_dialogue():
		return
	hud.show_message("Lại gần hơn để khám xét.")
