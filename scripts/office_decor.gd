class_name OfficeDecor
extends HouseDecor
## Văn phòng thám tử — không gian chính của game (thay căn nhà phố dùng để thử nghiệm).
## Một phòng 10 x 8 m, trần cao 2,8 m: cửa kính mờ "DETECTIVE RONK" và cửa sổ mành ở tường Bắc/Tây, bảng chứng cứ
## ghim dây đỏ và tủ hồ sơ ở tường Đông, bàn làm việc có máy chữ, điện thoại bàn, đèn bàn, két sắt, giá sách, mắc áo.
## Dựng bằng mesh gốc Godot cùng bộ helper và bảng màu với HouseDecor (kế thừa), không dùng asset ngoài.
## Người chơi vào từ phía Nam, nhìn về hướng Bắc. Đèn pin nằm trên sàn cạnh cửa ra vào.
##
## Vật tương tác (nhóm "interactable", main.gd tự nối tín hiệu): két sắt, tài liệu, điện thoại, ngăn kéo, bảng chứng cứ.
## Muốn đổi bố trí: sửa hàm _build_xxx tương ứng.

const OFFICE_W := 10.0
const OFFICE_D := 8.0
const OFFICE_H := 2.8

const PAPER_COLOR := Color(0.93, 0.89, 0.78)
const STEEL_FILE := Color(0.42, 0.45, 0.40)
const STEEL_FILE_DARK := Color(0.30, 0.33, 0.30)
const BOX_COLOR := Color(0.74, 0.60, 0.40)
const RED_STRING := Color(0.82, 0.14, 0.14)

var _walls_holder: Node3D


func _ready() -> void:
	# Bảng màu văn phòng: gỗ ấm, ánh sáng ban ngày xanh nhạt qua cửa sổ.
	moon_color = Color(0.78, 0.9, 1.0)
	wall_color = Color(0.58, 0.45, 0.33)
	_build_shell()
	_build_windows_office()
	_build_door()
	_build_desk()
	_build_computer()
	_build_seating()
	_build_board_wall()
	_build_storage()
	_build_safe_corner()
	_build_clutter()
	_build_lighting()
	_build_interactables()
	_build_ceiling()
	_merge_static_meshes()


## Không dùng logic cửa sân/đèn theo phòng của nhà cũ; chỉ giữ chuyển góc nhìn isometric (hạ tường Nam/Đông, bỏ trần).
func _process(_delta: float) -> void:
	_update_view_mode()


# --- Vỏ phòng: sàn, tường, phào, thảm -------------------------------------------------

func _build_shell() -> void:
	var hw := OFFICE_W / 2.0
	var hd := OFFICE_D / 2.0
	# Sàn: tấm ván gỗ + khối va chạm dày.
	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(OFFICE_W, OFFICE_D)
	floor_mi.mesh = plane
	floor_mi.set_surface_override_material(0, _textured_material("floor_wood", Vector2(OFFICE_W / 2.0, OFFICE_D / 2.0), Color(1.0, 0.92, 0.82)))
	add_child(floor_mi)
	var floor_body := StaticBody3D.new()
	floor_body.input_ray_pickable = false
	var fshape := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = Vector3(OFFICE_W + 4.0, 1.0, OFFICE_D + 4.0)
	fshape.shape = fbox
	floor_body.position = Vector3(0, -0.5, 0)
	floor_body.add_child(fshape)
	add_child(floor_body)
	# Đế nhà tối bên dưới cho mô hình có độ dày.
	_box(self, Vector3(0, -0.34, 0), Vector3(OFFICE_W + 1.2, 0.64, OFFICE_D + 1.2), Color(0.17, 0.15, 0.15))
	_box(self, Vector3(0, -0.66, 0), Vector3(OFFICE_W + 1.8, 0.04, OFFICE_D + 1.8), Color(0.07, 0.07, 0.09))

	# Tường: khối ngoài (thấy từ góc isometric) + va chạm. Nam và Đông gom vào _walls_holder để hạ thấp ở góc isometric.
	_walls_holder = Node3D.new()
	_walls_holder.name = "IsoWalls"
	add_child(_walls_holder)
	_iso_holder = _walls_holder
	var t := 0.5
	var stucco := Color(0.66, 0.58, 0.48)
	_wall_block(self, Vector3(0, OFFICE_H / 2.0, -hd - t / 2.0), Vector3(OFFICE_W + t * 2.0, OFFICE_H, t), stucco)       # Bắc
	_wall_block(self, Vector3(-hw - t / 2.0, OFFICE_H / 2.0, 0), Vector3(t, OFFICE_H, OFFICE_D), stucco)                 # Tây
	_wall_block(_walls_holder, Vector3(0, OFFICE_H / 2.0, hd + t / 2.0), Vector3(OFFICE_W + t * 2.0, OFFICE_H, t), stucco)  # Nam
	_wall_block(_walls_holder, Vector3(hw + t / 2.0, OFFICE_H / 2.0, 0), Vector3(t, OFFICE_H, OFFICE_D), stucco)          # Đông

	# Mặt trong: giấy dán tường sọc phía trên, ốp ván gỗ phía dưới, gờ giữa và phào chân/đỉnh.
	var rail := cream_color.darkened(0.3)
	var in_n := -hd + 0.01
	var in_w := -hw + 0.01
	var in_s := hd - 0.01
	var in_e := hw - 0.01
	_wall_skin(self, Vector3(0, OFFICE_H / 2.0, in_n), Vector2(OFFICE_W, OFFICE_H), 0, "wall_paper", 1.0, Color(1.0, 0.94, 0.82))
	_wall_skin(self, Vector3(0, 0.5, in_n + 0.012), Vector2(OFFICE_W, 1.0), 0, "wall_wood", 1.0)
	_wall_skin(self, Vector3(in_w, OFFICE_H / 2.0, 0), Vector2(OFFICE_D, OFFICE_H), 90, "wall_paper", 1.0, Color(1.0, 0.94, 0.82))
	_wall_skin(self, Vector3(in_w + 0.012, 0.5, 0), Vector2(OFFICE_D, 1.0), 90, "wall_wood", 1.0)
	_wall_skin(_walls_holder, Vector3(0, OFFICE_H / 2.0, in_s), Vector2(OFFICE_W, OFFICE_H), 180, "wall_paper", 1.0, Color(1.0, 0.94, 0.82))
	_wall_skin(_walls_holder, Vector3(0, 0.5, in_s - 0.012), Vector2(OFFICE_W, 1.0), 180, "wall_wood", 1.0)
	_wall_skin(_walls_holder, Vector3(in_e, OFFICE_H / 2.0, 0), Vector2(OFFICE_D, OFFICE_H), -90, "wall_paper", 1.0, Color(1.0, 0.94, 0.82))
	_wall_skin(_walls_holder, Vector3(in_e - 0.012, 0.5, 0), Vector2(OFFICE_D, 1.0), -90, "wall_wood", 1.0)
	for entry in [[Vector3(0, 1.03, in_n + 0.04), Vector3(OFFICE_W, 0.07, 0.08)], [Vector3(in_w + 0.04, 1.03, 0), Vector3(0.08, 0.07, OFFICE_D)]]:
		_box(self, entry[0], entry[1], rail)
	for entry in [[Vector3(0, 1.03, in_s - 0.04), Vector3(OFFICE_W, 0.07, 0.08)], [Vector3(in_e - 0.04, 1.03, 0), Vector3(0.08, 0.07, OFFICE_D)]]:
		_box(_walls_holder, entry[0], entry[1], rail)
	# Phào chân tường và phào đỉnh.
	_box(self, Vector3(0, 0.09, in_n + 0.045), Vector3(OFFICE_W, 0.18, 0.09), trim_color)
	_box(self, Vector3(in_w + 0.045, 0.09, 0), Vector3(0.09, 0.18, OFFICE_D), trim_color)
	_box(_walls_holder, Vector3(0, 0.09, in_s - 0.045), Vector3(OFFICE_W, 0.18, 0.09), trim_color)
	_box(_walls_holder, Vector3(in_e - 0.045, 0.09, 0), Vector3(0.09, 0.18, OFFICE_D), trim_color)
	_box(self, Vector3(0, OFFICE_H - 0.06, in_n + 0.05), Vector3(OFFICE_W, 0.12, 0.1), trim_color)
	_box(self, Vector3(in_w + 0.05, OFFICE_H - 0.06, 0), Vector3(0.1, 0.12, OFFICE_D), trim_color)
	_box(_walls_holder, Vector3(0, OFFICE_H - 0.06, in_s - 0.05), Vector3(OFFICE_W, 0.12, 0.1), trim_color)
	_box(_walls_holder, Vector3(in_e - 0.05, OFFICE_H - 0.06, 0), Vector3(0.1, 0.12, OFFICE_D), trim_color)
	# Mũ tường tối trên đỉnh, cho nét diorama khi nhìn từ trên.
	var cap := Color(0.36, 0.26, 0.21)
	_box(self, Vector3(0, OFFICE_H + 0.04, -hd - t / 2.0), Vector3(OFFICE_W + t * 2.0, 0.08, t + 0.1), cap)
	_box(self, Vector3(-hw - t / 2.0, OFFICE_H + 0.04, 0), Vector3(t + 0.1, 0.08, OFFICE_D), cap)
	_box(_walls_holder, Vector3(0, OFFICE_H + 0.04, hd + t / 2.0), Vector3(OFFICE_W + t * 2.0, 0.08, t + 0.1), cap)
	_box(_walls_holder, Vector3(hw + t / 2.0, OFFICE_H + 0.04, 0), Vector3(t + 0.1, 0.08, OFFICE_D), cap)

	# Thảm đỏ sẫm dưới bàn và lối vào.
	_box(self, Vector3(1.2, 0.012, -0.3), Vector3(4.2, 0.024, 3.2), Color(0.42, 0.12, 0.12))
	_box(self, Vector3(1.2, 0.026, -0.3), Vector3(3.8, 0.012, 2.8), Color(0.5, 0.16, 0.14))
	_box(self, Vector3(-0.2, 0.012, 3.15), Vector3(2.0, 0.024, 1.1), Color(0.25, 0.16, 0.12))   # thảm chùi chân cạnh cửa ra vào


## Khối tường có va chạm. `parent` quyết định nhóm hạ thấp ở isometric (va chạm không bị hạ).
func _wall_block(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> void:
	_box(parent, pos, size, color)
	var body := StaticBody3D.new()
	body.input_ray_pickable = false
	body.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	add_child(body)


# --- Cửa sổ, cửa ra vào -----------------------------------------------------------------

func _build_windows_office() -> void:
	var r := Node3D.new()
	r.name = "Windows"
	add_child(r)
	# Cửa sổ lớn có mành trên tường Tây (nhìn từ sau bàn thấy rõ), vệt nắng xuyên mành rơi xuống sàn.
	_window(r, Vector3(-OFFICE_W / 2.0 + 0.01, 1.72, 0.9), 90.0, Vector2(2.7, 1.4), true)
	_moon_stripes(r, Vector3(-OFFICE_W / 2.0 + 0.4, 0.0, 0.9), 2.7)
	# Cửa sổ nhỏ có mành trên tường Bắc, cạnh cửa ra vào.
	_window(r, Vector3(-0.6, 1.75, -OFFICE_D / 2.0 + 0.01), 0.0, Vector2(1.3, 1.0), true)


## Cửa ra vào kính mờ trên tường Bắc, chữ DETECTIVE RONK đọc ngược (nhìn từ trong phòng).
func _build_door() -> void:
	var r := Node3D.new()
	r.name = "DoorFrame"
	add_child(r)
	var x := -3.3
	var z := -OFFICE_D / 2.0 + 0.02
	var frame := wood_dark_color.darkened(0.15)
	# Khung cửa và cánh gỗ.
	_box(r, Vector3(x - 0.62, 1.05, z + 0.05), Vector3(0.14, 2.1, 0.12), frame)
	_box(r, Vector3(x + 0.62, 1.05, z + 0.05), Vector3(0.14, 2.1, 0.12), frame)
	_box(r, Vector3(x, 2.13, z + 0.05), Vector3(1.4, 0.14, 0.12), frame)
	_box(r, Vector3(x, 1.05, z + 0.03), Vector3(1.12, 2.1, 0.06), wood_color.darkened(0.12))
	# Ô kính mờ ở nửa trên, có nẹp gỗ.
	_box(r, Vector3(x, 1.5, z + 0.07), Vector3(0.78, 0.82, 0.02), Color(0.92, 0.88, 0.72), false, 0.55)
	for off in [-0.41, 0.41]:
		_box(r, Vector3(x + off, 1.5, z + 0.08), Vector3(0.05, 0.9, 0.03), frame)
	_box(r, Vector3(x, 1.95, z + 0.08), Vector3(0.88, 0.05, 0.03), frame)
	_box(r, Vector3(x, 1.05, z + 0.08), Vector3(0.88, 0.05, 0.03), frame)
	# Tay nắm đồng.
	_blob(r, Vector3(x + 0.44, 1.0, z + 0.12), Vector3(0.05, 0.05, 0.05), gold_color)
	_box(r, Vector3(x + 0.44, 1.0, z + 0.08), Vector3(0.08, 0.14, 0.02), gold_color.darkened(0.25))
	# Chữ trên kính, đọc ngược như nhìn từ phía trong.
	var l := Label3D.new()
	l.text = "DETECTIVE\nRONK"
	l.font = load("res://art/fonts/BlackOpsOne-Regular.ttf") as Font
	l.font_size = 34
	l.pixel_size = 0.0042
	l.line_spacing = -4.0
	l.modulate = Color(0.46, 0.34, 0.22)
	l.outline_size = 0
	l.double_sided = true
	l.shaded = false
	l.position = Vector3(x, 1.5, z + 0.09)
	l.scale = Vector3(-1.0, 1.0, 1.0)
	add_child(l)
	# Ngưỡng cửa.
	_box(r, Vector3(x, 0.015, z + 0.35), Vector3(1.3, 0.03, 0.7), wood_color)
	_add_solid(r, Vector3(x, 1.0, z + 0.05), Vector3(1.3, 2.0, 0.2))


# --- Bàn làm việc -------------------------------------------------------------------

const DESK_POS := Vector3(1.5, 0.0, -0.7)

func _build_desk() -> void:
	var d := Node3D.new()
	d.name = "Desk"
	d.position = DESK_POS
	add_child(d)
	var wood := Color(0.62, 0.38, 0.20)
	var dark := Color(0.46, 0.27, 0.14)
	# Mặt bàn, hai tủ ngăn kéo hai bên, tấm chắn gối.
	_box(d, Vector3(0, 0.77, 0), Vector3(2.3, 0.07, 1.05), wood)
	_box(d, Vector3(0, 0.805, 0), Vector3(2.34, 0.02, 1.09), wood.lightened(0.08))
	for side in [-1.0, 1.0]:
		_box(d, Vector3(side * 0.82, 0.37, 0), Vector3(0.62, 0.74, 0.96), dark)
		for i in 3:
			var y := 0.13 + i * 0.22
			_box(d, Vector3(side * 0.82, y + 0.03, 0.49), Vector3(0.54, 0.19, 0.02), wood.darkened(0.05))
			_box(d, Vector3(side * 0.82, y + 0.03, 0.51), Vector3(0.16, 0.03, 0.03), gold_color.darkened(0.2))
	_box(d, Vector3(0, 0.42, -0.45), Vector3(1.0, 0.64, 0.05), dark)
	_add_solid(d, Vector3(0, 0.4, 0), Vector3(2.3, 0.8, 1.0))
	# Máy chữ: thân đen, trục cuốn, tờ giấy, hàng phím.
	var tw := Node3D.new()
	tw.name = "Typewriter"
	tw.position = Vector3(-0.15, 0.805, 0.02)
	tw.rotation_degrees.y = 8.0
	d.add_child(tw)
	_box(tw, Vector3(0, 0.07, 0), Vector3(0.44, 0.13, 0.34), Color(0.14, 0.15, 0.15))
	_box(tw, Vector3(0, 0.15, -0.06), Vector3(0.40, 0.07, 0.2), Color(0.18, 0.19, 0.19))
	_cylinder(tw, Vector3(0, 0.2, -0.1), 0.035, 0.46, Color(0.08, 0.08, 0.08), false, 0.0, Vector3(0, 0, PI / 2.0))
	_box(tw, Vector3(0, 0.3, -0.12), Vector3(0.26, 0.2, 0.008), PAPER_COLOR)
	for row in 3:
		for k in 7:
			_cylinder(tw, Vector3(-0.15 + k * 0.05, 0.14 - row * 0.01, 0.06 + row * 0.04), 0.014, 0.014, Color(0.82, 0.8, 0.72))
	# Điện thoại bàn xoay số (đen bóng) với ống nghe.
	var ph := Node3D.new()
	ph.name = "Phone"
	ph.position = Vector3(0.85, 0.805, -0.15)
	ph.rotation_degrees.y = -25.0
	d.add_child(ph)
	_box(ph, Vector3(0, 0.05, 0), Vector3(0.26, 0.1, 0.22), Color(0.06, 0.06, 0.07))
	_blob(ph, Vector3(0, 0.1, 0.02), Vector3(0.1, 0.05, 0.09), Color(0.08, 0.08, 0.09))
	_cylinder(ph, Vector3(0, 0.11, 0.03), 0.075, 0.015, Color(0.78, 0.74, 0.62))
	_box(ph, Vector3(0, 0.15, -0.04), Vector3(0.24, 0.035, 0.06), Color(0.05, 0.05, 0.06))
	_box(ph, Vector3(-0.115, 0.13, -0.04), Vector3(0.05, 0.07, 0.07), Color(0.05, 0.05, 0.06))
	_box(ph, Vector3(0.115, 0.13, -0.04), Vector3(0.05, 0.07, 0.07), Color(0.05, 0.05, 0.06))
	# Đèn bàn vàng: đế, cần hai đốt, chụp nón phát sáng, kèm bóng đèn.
	var lamp := Node3D.new()
	lamp.name = "DeskLamp"
	lamp.position = Vector3(0.62, 0.805, -0.3)
	d.add_child(lamp)
	_cylinder(lamp, Vector3(0, 0.02, 0), 0.1, 0.04, Color(0.18, 0.40, 0.30))
	_cylinder(lamp, Vector3(-0.05, 0.2, 0), 0.012, 0.36, gold_color.darkened(0.1), false, 0.0, Vector3(0, 0, 0.3))
	_cylinder(lamp, Vector3(-0.17, 0.4, 0), 0.012, 0.32, gold_color.darkened(0.1), false, 0.0, Vector3(0, 0, -0.9))
	var shade := _cylinder(lamp, Vector3(-0.3, 0.46, 0), 0.09, 0.15, gold_color, false, 0.9, Vector3(0, 0, -1.15))
	(shade.mesh as CylinderMesh).top_radius = 0.035
	_blob(lamp, Vector3(-0.35, 0.43, 0), Vector3(0.04, 0.04, 0.04), Color(1.0, 0.95, 0.7), false, 2.4)
	_light(lamp, Vector3(-0.35, 0.5, 0.02), lamp_color, 1.5, 3.4)
	# Chồng hồ sơ và tập tài liệu, tách trà, ống bút, giấy ghi chú, gạt tàn.
	_box(d, Vector3(-0.75, 0.855, -0.05), Vector3(0.34, 0.05, 0.44), Color(0.78, 0.65, 0.42))
	_box(d, Vector3(-0.74, 0.9, -0.04), Vector3(0.32, 0.04, 0.42), Color(0.7, 0.57, 0.36))
	_box(d, Vector3(-0.74, 0.94, -0.03), Vector3(0.3, 0.04, 0.4), PAPER_COLOR)
	_box(d, Vector3(-0.28, 0.82, 0.32), Vector3(0.3, 0.012, 0.22), PAPER_COLOR)        # tờ giấy rời
	_cylinder(d, Vector3(-0.98, 0.875, -0.4), 0.045, 0.1, Color(0.92, 0.92, 0.88))      # cốc trắng
	_cylinder(d, Vector3(0.28, 0.84, -0.3), 0.04, 0.1, Color(0.35, 0.22, 0.14))        # ống bút
	_box(d, Vector3(0.45, 0.815, 0.18), Vector3(0.12, 0.012, 0.12), Color(1.0, 0.88, 0.25))   # giấy ghi chú vàng
	_cylinder(d, Vector3(0.08, 0.815, 0.05), 0.07, 0.03, Color(0.30, 0.32, 0.34))             # gạt tàn
	# Cọc đánh số vật chứng trên mặt bàn.
	_evidence_marker(d, Vector3(0.35, 0.8, 0.28), "4")


## Máy tính trên bàn: màn hình quay về phía ghế (Nam). Dùng (D / chạm) để mở danh sách vụ án đã nhận.
func _build_computer() -> void:
	var c := Node3D.new()
	c.name = "Computer"
	c.position = DESK_POS + Vector3(0.38, 0.805, -0.22)
	add_child(c)
	var case_col := Color(0.66, 0.62, 0.52)
	_box(c, Vector3(0, 0.02, 0), Vector3(0.26, 0.04, 0.2), case_col.darkened(0.15))
	_box(c, Vector3(0, 0.1, -0.02), Vector3(0.08, 0.14, 0.06), case_col.darkened(0.1))
	_box(c, Vector3(0, 0.34, -0.04), Vector3(0.58, 0.42, 0.12), case_col)
	var screen := _box(c, Vector3(0, 0.345, 0.025), Vector3(0.5, 0.34, 0.012), Color(0.06, 0.2, 0.26), false, 0.9)
	screen.name = "Screen"
	# Vài dòng chữ vàng trên màn hình.
	for i in 5:
		var w := 0.34 - (i % 3) * 0.08
		_box(c, Vector3(-0.08 + (w - 0.34) / 2.0, 0.44 - i * 0.055, 0.033), Vector3(w, 0.018, 0.004), Color(1.0, 0.78, 0.28), false, 0.8)
	_box(c, Vector3(0.0, 0.01, 0.3), Vector3(0.44, 0.025, 0.14), case_col.darkened(0.1))
	var up := UsePoint.new()
	up.name = "ComputerUse"
	up.action = &"open_computer"
	up.prompt_text = "Dùng máy tính"
	up.reach = 2.6
	up.size = Vector3(0.7, 0.6, 0.5)
	up.position = Vector3(0, 0.3, 0.0)
	c.add_child(up)
	for n in c.find_children("*", "MeshInstance3D", true, false):
		n.set_meta("no_merge", true)


func _build_seating() -> void:
	var r := Node3D.new()
	r.name = "Seating"
	add_child(r)
	# Ghế xoay gỗ của thám tử, phía Nam bàn (quay lưng về người chơi lúc vào).
	_chair(r, DESK_POS + Vector3(-0.1, 0, 1.15), 180.0, Color(0.55, 0.32, 0.17), true)
	# Ghế khách bọc da ở phía Bắc bàn, hướng về bàn.
	_chair(r, DESK_POS + Vector3(0.0, 0, -1.55), 0.0, Color(0.62, 0.30, 0.15), false)


## Ghế gỗ có tựa lưng thanh dọc. `facing` = góc quay quanh Y; mặt ghế nhìn về +Z khi facing = 0.
func _chair(parent: Node3D, pos: Vector3, facing: float, color: Color, with_arms: bool) -> void:
	var c := Node3D.new()
	c.position = pos
	c.rotation_degrees.y = facing
	parent.add_child(c)
	_box(c, Vector3(0, 0.46, 0), Vector3(0.56, 0.07, 0.54), color)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(c, Vector3(sx * 0.24, 0.21, sz * 0.22), Vector3(0.06, 0.42, 0.06), color.darkened(0.25))
	_box(c, Vector3(0, 0.82, -0.25), Vector3(0.52, 0.5, 0.05), color)
	for i in 4:
		_box(c, Vector3(-0.18 + i * 0.12, 0.82, -0.215), Vector3(0.04, 0.44, 0.03), color.darkened(0.2))
	_box(c, Vector3(0, 1.1, -0.25), Vector3(0.56, 0.08, 0.06), color.darkened(0.12))
	if with_arms:
		for sx in [-1, 1]:
			_box(c, Vector3(sx * 0.29, 0.64, -0.02), Vector3(0.05, 0.04, 0.4), color.darkened(0.2))
			_box(c, Vector3(sx * 0.29, 0.55, 0.14), Vector3(0.04, 0.18, 0.04), color.darkened(0.25))
	_add_solid(c, Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 0.6))


# --- Tường Đông: bảng chứng cứ và tủ hồ sơ -----------------------------------------------

func _build_board_wall() -> void:
	var hw := OFFICE_W / 2.0
	var b := Node3D.new()
	b.name = "EvidenceBoard"
	add_child(b)
	var bx := hw - 0.06
	var bz := -1.25
	var by := 1.62
	var size := Vector2(2.6, 1.35)   # rộng theo Z, cao theo Y
	# Khung gỗ và mặt bần.
	_box(b, Vector3(bx, by, bz), Vector3(0.05, size.y + 0.14, size.x + 0.14), Color(0.42, 0.25, 0.14))
	_box(b, Vector3(bx - 0.03, by, bz), Vector3(0.03, size.y, size.x), Color(0.74, 0.52, 0.30))
	# Ảnh, bài báo và giấy nhớ ghim lên bảng: (z lệch, y lệch, rộng, cao, màu, kiểu).
	var items := [
		[-1.0, 0.38, 0.34, 0.46, PAPER_COLOR, "paper"], [-0.55, 0.42, 0.3, 0.24, Color(1.0, 0.86, 0.25), "note"],
		[-0.35, -0.1, 0.30, 0.38, Color(0.2, 0.2, 0.22), "photo"], [0.1, 0.35, 0.28, 0.34, Color(0.16, 0.16, 0.18), "photo"],
		[0.55, 0.05, 0.34, 0.5, PAPER_COLOR, "paper"], [0.95, 0.38, 0.3, 0.4, Color(0.2, 0.2, 0.22), "photo"],
		[-0.9, -0.28, 0.26, 0.26, Color(1.0, 0.86, 0.25), "note"], [0.2, -0.32, 0.3, 0.3, PAPER_COLOR, "paper"],
		[0.95, -0.25, 0.26, 0.26, Color(0.95, 0.55, 0.65), "note"], [-0.05, 0.02, 0.24, 0.3, Color(0.94, 0.92, 0.84), "paper"],
	]
	var pins: Array[Vector3] = []
	for it in items:
		var pos := Vector3(bx - 0.05, by + it[1], bz + it[0])
		var col: Color = it[4]
		var h: float = it[3]
		_box(b, pos, Vector3(0.012, h, it[2]), col)
		if it[5] == "photo":
			_box(b, pos + Vector3(-0.008, 0.0, 0.0), Vector3(0.008, h - 0.1, float(it[2]) - 0.08), Color(0.42, 0.40, 0.38))
		elif it[5] == "paper":
			for k in 3:
				_box(b, pos + Vector3(-0.008, h * 0.25 - k * 0.07, 0.0), Vector3(0.006, 0.012, float(it[2]) - 0.08), Color(0.45, 0.42, 0.38))
		var pin := pos + Vector3(-0.012, h * 0.4, 0.0)
		pins.append(pin)
		_blob(b, pin, Vector3(0.016, 0.016, 0.016), Color(0.85, 0.16, 0.14))
	# Dây đỏ nối các đinh ghim.
	var links := [[0, 2], [2, 4], [4, 5], [1, 3], [3, 4], [0, 6], [6, 2], [3, 9], [9, 7], [7, 8], [5, 8], [1, 9]]
	for lk in links:
		_string(b, pins[lk[0]], pins[lk[1]], RED_STRING)
	_light(b, Vector3(bx - 1.0, by + 0.3, bz), Color(1.0, 0.9, 0.7), 0.7, 3.0)


## Dây (hình trụ mảnh) nối hai điểm.
func _string(parent: Node3D, a: Vector3, b: Vector3, color: Color) -> void:
	var dir := b - a
	var length := dir.length()
	if length < 0.01:
		return
	var m := CylinderMesh.new()
	m.top_radius = 0.0045
	m.bottom_radius = 0.0045
	m.height = length
	m.radial_segments = 4
	m.rings = 1
	var mi := _mesh_node(parent, m, color, (a + b) * 0.5, 0.2)
	mi.basis = Basis(Quaternion(Vector3.UP, dir.normalized()))


func _build_storage() -> void:
	var hw := OFFICE_W / 2.0
	var s := Node3D.new()
	s.name = "Storage"
	add_child(s)
	# Hai tủ hồ sơ sắt ba ngăn sát tường Đông (phía Bắc và phía Nam bảng chứng cứ).
	_file_cabinet(s, Vector3(hw - 0.4, 0, -3.0), -90.0)
	_file_cabinet(s, Vector3(hw - 0.4, 0, 1.25), -90.0)
	_file_cabinet(s, Vector3(hw - 0.4, 0, 2.05), -90.0)
	# Thùng carton "CASE FILES" trên tủ hồ sơ.
	_case_box(s, Vector3(hw - 0.42, 1.47, 1.25), -90.0, "CASE FILES")
	_case_box(s, Vector3(hw - 0.42, 1.47, -3.0), -85.0, "CASE FILES")
	# Hai thùng hồ sơ xếp dưới sàn cạnh tủ.
	_case_box(s, Vector3(hw - 0.55, 0.19, -2.0), -92.0, "CASE FILES")
	_case_box(s, Vector3(hw - 0.55, 0.55, -2.0), -88.0, "CASE FILES")
	_add_solid(s, Vector3(hw - 0.55, 0.4, -2.0), Vector3(0.6, 0.8, 0.7))
	# Giá sách ở tường Bắc, kê sát phía Đông của cửa sổ.
	_bookshelf(s, Vector3(2.4, 0, -OFFICE_D / 2.0 + 0.3))
	# Mắc áo có áo măng tô và mũ phớt, ở góc Đông Nam.
	_coat_rack(s, Vector3(hw - 0.6, 0, 3.2))


func _file_cabinet(parent: Node3D, pos: Vector3, facing: float) -> void:
	var c := Node3D.new()
	c.position = pos
	c.rotation_degrees.y = facing
	parent.add_child(c)
	_box(c, Vector3(0, 0.7, 0), Vector3(0.7, 1.4, 0.6), STEEL_FILE)
	_box(c, Vector3(0, 1.41, 0), Vector3(0.74, 0.04, 0.64), STEEL_FILE.lightened(0.1))
	for i in 3:
		var y := 0.28 + i * 0.42
		_box(c, Vector3(0, y, 0.31), Vector3(0.64, 0.36, 0.02), STEEL_FILE_DARK)
		_box(c, Vector3(0, y + 0.07, 0.33), Vector3(0.22, 0.05, 0.03), Color(0.82, 0.8, 0.7))   # khung nhãn
		_box(c, Vector3(0, y - 0.07, 0.34), Vector3(0.2, 0.025, 0.04), Color(0.7, 0.72, 0.74))   # tay nắm
	_add_solid(c, Vector3(0, 0.7, 0), Vector3(0.72, 1.4, 0.64))


func _case_box(parent: Node3D, pos: Vector3, facing: float, text: String) -> void:
	var c := Node3D.new()
	c.position = pos
	c.rotation_degrees.y = facing
	parent.add_child(c)
	_box(c, Vector3(0, 0, 0), Vector3(0.52, 0.34, 0.4), BOX_COLOR)
	_box(c, Vector3(0, 0.175, 0), Vector3(0.54, 0.02, 0.42), BOX_COLOR.darkened(0.12))
	_box(c, Vector3(0, 0.02, 0.205), Vector3(0.26, 0.1, 0.01), PAPER_COLOR)
	var l := Label3D.new()
	l.text = text
	l.font_size = 22
	l.pixel_size = 0.0034
	l.modulate = Color(0.25, 0.2, 0.16)
	l.shaded = false
	l.position = Vector3(0, 0.02, 0.212)
	c.add_child(l)


func _bookshelf(parent: Node3D, pos: Vector3) -> void:
	var s := Node3D.new()
	s.position = pos
	parent.add_child(s)
	var wood := Color(0.40, 0.24, 0.13)
	_box(s, Vector3(0, 1.0, 0), Vector3(1.5, 2.0, 0.04), wood.darkened(0.2))
	for sx in [-0.75, 0.75]:
		_box(s, Vector3(sx, 1.0, 0.15), Vector3(0.05, 2.0, 0.34), wood)
	for i in 5:
		_box(s, Vector3(0, 0.05 + i * 0.47, 0.15), Vector3(1.5, 0.05, 0.34), wood)
	_box(s, Vector3(0, 2.02, 0.15), Vector3(1.56, 0.05, 0.38), wood.darkened(0.1))
	var spine := [Color(0.55, 0.16, 0.14), Color(0.18, 0.30, 0.42), Color(0.74, 0.60, 0.30), Color(0.26, 0.36, 0.26),
		Color(0.40, 0.24, 0.18), Color(0.2, 0.2, 0.28)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for shelf in 4:
		var x := -0.68
		var y := 0.08 + shelf * 0.47
		while x < 0.62:
			var w := rng.randf_range(0.05, 0.11)
			var h := rng.randf_range(0.26, 0.4)
			if rng.randf() < 0.12:
				x += 0.14   # khoảng trống giữa các cuốn
				continue
			_box(s, Vector3(x + w * 0.5, y + 0.025 + h * 0.5, 0.15), Vector3(w, h, 0.22), spine[rng.randi() % spine.size()])
			x += w + 0.008
	_add_solid(s, Vector3(0, 1.0, 0.15), Vector3(1.5, 2.0, 0.4))


func _coat_rack(parent: Node3D, pos: Vector3) -> void:
	var r := Node3D.new()
	r.position = pos
	parent.add_child(r)
	var wood := Color(0.30, 0.18, 0.10)
	_cylinder(r, Vector3(0, 0.04, 0), 0.22, 0.08, wood)
	_cylinder(r, Vector3(0, 0.9, 0), 0.03, 1.8, wood)
	for ang in [0.0, 90.0, 180.0, 270.0]:
		var hook := _cylinder(r, Vector3(sin(deg_to_rad(ang)) * 0.12, 1.72, cos(deg_to_rad(ang)) * 0.12), 0.015, 0.28, wood, false, 0.0,
				Vector3(deg_to_rad(55.0) * cos(deg_to_rad(ang)), 0.0, -deg_to_rad(55.0) * sin(deg_to_rad(ang))))
		hook.name = "Hook"
	# Áo măng tô treo (be) và mũ phớt trên đỉnh.
	var coat_col := Color(0.76, 0.64, 0.42)
	var coat := _cylinder(r, Vector3(0, 1.3, 0.12), 0.2, 0.85, coat_col)
	(coat.mesh as CylinderMesh).top_radius = 0.11
	_box(r, Vector3(0, 1.55, 0.3), Vector3(0.16, 0.5, 0.05), coat_col.darkened(0.12))
	_blob(r, Vector3(0, 1.88, 0), Vector3(0.17, 0.09, 0.17), Color(0.22, 0.16, 0.12))
	_cylinder(r, Vector3(0, 1.97, 0), 0.11, 0.1, Color(0.2, 0.14, 0.1))
	_add_solid(r, Vector3(0, 0.9, 0), Vector3(0.5, 1.8, 0.5))


# --- Góc két sắt (tường Tây) -------------------------------------------------------------

func _build_safe_corner() -> void:
	var hw := OFFICE_W / 2.0
	var s := Node3D.new()
	s.name = "SafeCorner"
	add_child(s)
	var sx := -hw + 0.45
	var sz := -2.7
	var steel := Color(0.34, 0.36, 0.38)
	# Két sắt có đĩa xoay số, tay nắm và bản lề.
	_box(s, Vector3(sx, 0.38, sz), Vector3(0.7, 0.76, 0.72), steel)
	_box(s, Vector3(sx + 0.36, 0.38, sz), Vector3(0.03, 0.66, 0.62), steel.lightened(0.08))
	_cylinder(s, Vector3(sx + 0.39, 0.42, sz), 0.14, 0.03, Color(0.74, 0.72, 0.62), false, 0.0, Vector3(0, 0, PI / 2.0))
	for k in 8:
		var a := TAU * k / 8.0
		_cylinder(s, Vector3(sx + 0.41, 0.42 + sin(a) * 0.08, sz + cos(a) * 0.08), 0.01, 0.02, Color(0.2, 0.2, 0.2), false, 0.0, Vector3(0, 0, PI / 2.0))
	_box(s, Vector3(sx + 0.4, 0.42, sz + 0.26), Vector3(0.03, 0.24, 0.04), Color(0.6, 0.58, 0.5))
	_add_solid(s, Vector3(sx, 0.38, sz), Vector3(0.72, 0.76, 0.74))
	# Bình chữa cháy đỏ sát tường Tây phía Nam.
	var ex := -hw + 0.25
	var ez := 2.7
	_cylinder(s, Vector3(ex, 0.3, ez), 0.1, 0.6, Color(0.72, 0.12, 0.10))
	_cylinder(s, Vector3(ex, 0.64, ez), 0.04, 0.08, Color(0.12, 0.12, 0.12))
	_box(s, Vector3(ex + 0.05, 0.68, ez), Vector3(0.14, 0.03, 0.04), Color(0.12, 0.12, 0.12))
	_blob(s, Vector3(ex, 0.58, ez), Vector3(0.1, 0.06, 0.1), Color(0.72, 0.12, 0.10))
	_add_solid(s, Vector3(ex, 0.3, ez), Vector3(0.24, 0.6, 0.24))
	# Vết đỏ trên sàn gần góc két sắt kèm cọc số 2 (chi tiết kể chuyện, không cản đường).
	_blob(s, Vector3(-hw + 1.55, 0.016, -1.8), Vector3(0.38, 0.006, 0.22), Color(0.55, 0.08, 0.08))
	_blob(s, Vector3(-hw + 1.7, 0.017, -1.62), Vector3(0.12, 0.006, 0.08), Color(0.62, 0.1, 0.1))
	_evidence_marker(s, Vector3(-hw + 1.1, 0.0, -2.0), "2")


# --- Đồ lặt vặt kể chuyện -----------------------------------------------------------------

func _build_clutter() -> void:
	var c := Node3D.new()
	c.name = "Clutter"
	add_child(c)
	# Thùng rác có giấy vo viên rơi quanh, phía trước bàn.
	_cylinder(c, Vector3(-0.9, 0.2, 0.7), 0.24, 0.4, Color(0.18, 0.22, 0.28))
	_cylinder(c, Vector3(-0.9, 0.41, 0.7), 0.25, 0.03, Color(0.3, 0.34, 0.4))
	for p in [Vector3(-0.78, 0.45, 0.65), Vector3(-0.95, 0.46, 0.78)]:
		_blob(c, p, Vector3(0.1, 0.09, 0.1), Color(0.9, 0.9, 0.86))
	for p in [Vector3(-0.55, 0.06, 1.0), Vector3(-1.2, 0.055, 1.15), Vector3(-0.7, 0.05, 1.5)]:
		_blob(c, p, Vector3(0.09, 0.08, 0.09), Color(0.92, 0.92, 0.88))
	_add_solid(c, Vector3(-0.9, 0.2, 0.7), Vector3(0.5, 0.4, 0.5))
	# Cây xanh trong chậu ở góc Tây Nam.
	var px := -OFFICE_W / 2.0 + 0.6
	var pz := OFFICE_D / 2.0 - 0.7
	_cylinder(c, Vector3(px, 0.2, pz), 0.24, 0.4, Color(0.65, 0.34, 0.22))
	_cylinder(c, Vector3(px, 0.41, pz), 0.22, 0.03, Color(0.25, 0.16, 0.1))
	for i in 5:
		var a := TAU * i / 5.0
		_blob(c, Vector3(px + cos(a) * 0.14, 0.75 + (i % 2) * 0.12, pz + sin(a) * 0.14), Vector3(0.1, 0.32, 0.1), leaf_color.darkened(0.1 * (i % 3)))
	_add_solid(c, Vector3(px, 0.4, pz), Vector3(0.5, 0.8, 0.5))
	# Đèn sàn kiểu cũ cạnh cửa sổ.
	_floor_lamp_office(c, Vector3(-OFFICE_W / 2.0 + 0.65, 0, 2.0))
	# Tờ giấy rơi và cái mũ nhỏ trên thảm.
	_box(c, Vector3(2.0, 0.04, 1.5), Vector3(0.28, 0.008, 0.2), PAPER_COLOR)
	c.get_child(c.get_child_count() - 1).rotation_degrees.y = 25.0


func _floor_lamp_office(parent: Node3D, pos: Vector3) -> void:
	parent.add_child(_shadow_at(pos, Vector2(0.7, 0.7)))
	_cylinder(parent, pos + Vector3(0, 0.04, 0), 0.22, 0.08, wood_dark_color)
	_cylinder(parent, pos + Vector3(0, 0.8, 0), 0.025, 1.6, wood_dark_color)
	var shade := _cylinder(parent, pos + Vector3(0, 1.7, 0), 0.26, 0.38, cream_color, false, 0.7)
	(shade.mesh as CylinderMesh).top_radius = 0.17
	_light(parent, pos + Vector3(0, 1.75, 0), lamp_color, 1.1, 5.0)


# --- Ánh sáng và trần ----------------------------------------------------------------------

func _build_lighting() -> void:
	var r := Node3D.new()
	r.name = "Lights"
	add_child(r)
	# Đèn chụp treo giữa phòng: dây, chụp nón xanh đậm, bóng đèn.
	var lx := 0.6
	var lz := -0.2
	_cylinder(r, Vector3(lx, OFFICE_H - 0.3, lz), 0.008, 0.6, Color(0.1, 0.1, 0.1))
	var shade := _cylinder(r, Vector3(lx, OFFICE_H - 0.75, lz), 0.34, 0.3, Color(0.13, 0.16, 0.14))
	(shade.mesh as CylinderMesh).top_radius = 0.06
	_blob(r, Vector3(lx, OFFICE_H - 0.92, lz), Vector3(0.1, 0.1, 0.1), Color(1.0, 0.94, 0.72), false, 3.0)
	_cylinder(r, Vector3(lx, OFFICE_H - 0.92, lz), 0.31, 0.01, Color(1.0, 0.92, 0.7), false, 1.4)
	_light(r, Vector3(lx, OFFICE_H - 1.05, lz), lamp_color, 2.7, 9.0)
	# Ánh sáng ban ngày lạnh sát cửa sổ để vùng này ngả xanh, đối lập với đèn vàng.
	_light(r, Vector3(-OFFICE_W / 2.0 + 1.1, 1.9, 0.9), moon_color, 1.1, 6.0)
	# Điểm sáng nhẹ ở lối vào (phía Nam) để không bị tối khi mới vào.
	_light(r, Vector3(-0.5, 2.0, 3.0), Color(1.0, 0.9, 0.75), 0.9, 6.0)


func _build_ceiling() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.56, 0.46)
	mat.roughness = 1.0
	var bm := BoxMesh.new()
	bm.size = Vector3(OFFICE_W + 0.2, 0.14, OFFICE_D + 0.2)
	_ceiling = MeshInstance3D.new()
	_ceiling.name = "Ceiling"
	_ceiling.mesh = bm
	_ceiling.material_override = mat
	_ceiling.position = Vector3(0, OFFICE_H + 0.07, 0)
	_ceiling.set_meta("no_merge", true)
	add_child(_ceiling)


# --- Vật tương tác ---------------------------------------------------------------------------

## Mỗi vật tương tác là một Area3D (nhóm "interactable") đặt đè lên đồ vật thật; main.gd nối tín hiệu khi khởi động.
## Manh mối khai báo trong data/clues.json.
func _build_interactables() -> void:
	var hw := OFFICE_W / 2.0
	_interact(&"clue_office_safe", "Két sắt", Vector3(-hw + 0.5, 0.45, -2.7), Vector3(1.1, 1.0, 1.1))
	_interact(&"clue_office_folder", "Tài liệu trên bàn", DESK_POS + Vector3(-0.74, 0.95, -0.04), Vector3(0.7, 0.45, 0.7))
	_interact(&"clue_office_phone", "Điện thoại bàn", DESK_POS + Vector3(0.85, 0.92, -0.15), Vector3(0.5, 0.35, 0.5))
	_interact(&"clue_office_drawer", "Ngăn kéo bàn", DESK_POS + Vector3(0.82, 0.4, 0.55), Vector3(0.7, 0.6, 0.45))
	_interact(&"clue_office_board", "Bảng chứng cứ", Vector3(hw - 0.3, 1.62, -1.25), Vector3(0.6, 1.5, 2.7))
	# Nhấn D trước bảng chứng cứ để xem tiến trình của màn (bảng mở rộng toàn màn hình).
	var board_use := UsePoint.new()
	board_use.name = "BoardUse"
	board_use.action = &"open_board"
	board_use.prompt_text = "Xem bảng chứng cứ"
	board_use.reach = 3.4
	board_use.size = Vector3(0.6, 1.5, 2.7)
	board_use.position = Vector3(hw - 0.3, 1.62, -1.25)
	add_child(board_use)
	# Đèn pin nằm trên sàn cạnh cửa ra vào (phía Nam): nhặt để dùng.
	var tool := ToolPickup.new()
	tool.tool_id = &"flashlight"
	tool.display_name = "Đèn pin"
	tool.position = Vector3(-1.2, 0.0, 2.9)
	tool.add_to_group("interactable")
	var visual := SoftProp.new()
	visual.name = "Visual"
	visual.look = SoftProp.Look.FLASHLIGHT
	tool.add_child(visual)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.2, 1.2, 1.2)
	cs.shape = bs
	cs.position = Vector3(0, 0.5, 0)
	tool.add_child(cs)
	add_child(tool)
	# Dấu chân lạ chỉ hiện khi rọi đèn pin vào, gần két sắt.
	var foot := LightReveal.new()
	foot.display_name = "Dấu chân lạ"
	foot.position = Vector3(-hw + 1.6, 0.0, -3.2)
	foot.add_to_group("light_reveal")
	var fv := SoftProp.new()
	fv.name = "Visual"
	fv.look = SoftProp.Look.FOOTPRINT
	foot.add_child(fv)
	add_child(foot)
	# Vật nhặt/ẩn tự quản hình hiển thị của mình: không gộp mesh (gộp rồi thì không còn ẩn/xoá được).
	for holder in [tool, foot]:
		for n in holder.find_children("*", "MeshInstance3D", true, false):
			n.set_meta("no_merge", true)


func _interact(id: StringName, label: String, pos: Vector3, size: Vector3) -> void:
	var it := Interactable.new()
	it.clue_id = id
	it.display_name = label
	it.reach = 3.2
	it.position = pos
	it.add_to_group("interactable")
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	it.add_child(cs)
	add_child(it)
