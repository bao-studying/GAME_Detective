class_name HouseDecor
extends Node3D
## Môi trường nhà phố Việt Nam cho khu vực điều tra: sàn, tường, đồ nội thất, đèn điểm.
## Dựng bằng mesh gốc Godot (nhẵn mịn, không viền, cùng bảng màu ấm với đồ vật) cùng vài texture tự vẽ
## trong art/textures/ (sinh bởi tools/make_textures.py), không dùng asset ngoài.
## Đặt làm node con của CrimeArea. Mặt phẳng: 3 phòng xếp theo trục X (Phòng khách x=-12,
## Nhà bếp x=0, Sân sau x=12), mỗi phòng 12 x 18; cửa thông ở z từ -1.5 đến 1.5 trên mỗi vách.
## Camera nhìn từ phía +X/+Z nên đồ phía gần camera giữ thấp (<= 1.1 m), đồ cao đặt phía xa.
## Muốn đổi bố trí: sửa hàm _build_xxx tương ứng; đồ có va chạm khai báo bằng solid = true.

const ROOM_W := 12.0
const ROOM_D := 18.0

@export_group("Màu sắc")
@export var wall_color := Color(0.43, 0.31, 0.26)
@export var trim_color := Color(0.28, 0.19, 0.15)
@export var wood_color := Color(0.62, 0.40, 0.22)
@export var wood_dark_color := Color(0.38, 0.23, 0.13)
@export var fabric_color := Color(0.78, 0.38, 0.28)
@export var rug_color := Color(0.62, 0.20, 0.20)
@export var cream_color := Color(0.88, 0.82, 0.68)
@export var teal_color := Color(0.30, 0.55, 0.55)
@export var leaf_color := Color(0.30, 0.55, 0.32)
@export var steel_color := Color(0.62, 0.66, 0.72)
@export var gold_color := Color(1.0, 0.80, 0.28)
@export var lamp_color := Color(1.0, 0.78, 0.45)

@export_group("Ánh sáng")
@export var lamp_energy := 3.1
@export var lamp_range := 7.0
@export var moon_color := Color(0.62, 0.74, 1.0)

const TEX_DIR := "res://art/textures/"
const WALL_TALL := 2.6    # tường Bắc và Tây cao; các tường còn lại thấp để nhìn xuyên vào trong
const WALL_LOW := 2.6    # nay cũng cao bằng WALL_TALL: nhà kín, nhìn từ trong không thấy nền đen bên ngoài
const WALL_ISO := 1.0    # góc isometric: hạ tường Nam/Đông/vách ngăn xuống cho nhìn xuyên vào
const HALF_W := 18.5      # nửa chiều ngang tính cả bề dày tường ngoài
const HALF_D := 9.5

const DOOR_X := 6.0
const DOOR_HALF_GAP := 1.5
const DOOR_OPEN_ANGLE := deg_to_rad(85.0)
const DOOR_SPEED := 7.0

var _mat_cache: Dictionary = {}
var _tex_mat_cache: Dictionary = {}
var _contact_tex: Texture2D
var _door_leaves: Array[Node3D] = []   # [cánh phía -Z, cánh phía +Z]
var _door_angle := 0.0                 # góc mở hiện tại (có dấu: + là đẩy về phía sân)
var _player: Node3D
## Đèn theo phòng: room -> [{light, mat, energy, emission}]. Công tắc bật/tắt cả nhóm.
var _lamps: Dictionary = {}
var _lamp_tweens: Dictionary = {}
var _all_lights: Array[OmniLight3D] = []
var _cull_timer := 0.0
var _iso_walls: Array[MeshInstance3D] = []   # mesh tường cần hạ thấp ở góc isometric
var _iso_holder: Node3D                      # lớp ốp/mũ tường Nam, Đông, vách ngăn (hạ cùng)
var _ceiling: MeshInstance3D
var _iso_state := false


func _ready() -> void:
	_style_floors()
	_style_walls()
	_build_windows()
	_build_living_room()
	_build_kitchen()
	_build_garden()
	_build_garden_door()
	_build_entrance()
	_build_switches()
	_build_crime_scene()
	_build_evidence()
	_build_ceiling()
	_start_dark()
	_merge_static_meshes()


func _process(delta: float) -> void:
	_update_garden_door(delta)
	_update_view_mode()
	_cull_timer -= delta
	if _cull_timer <= 0.0:
		_cull_timer = 0.2
		_cull_lights()


# --- Sàn và tường ------------------------------------------------------------------

func _style_floors() -> void:
	var floors := get_node_or_null("../Floors")
	if floors == null:
		return
	# Mỗi tấm sàn rộng 12 x 18 m; số lần lặp = kích thước / số mét một ô texture phủ.
	_set_floor(floors, "Floor1", "floor_wood", Vector2(6.0, 9.0))   # ván gỗ dọc, ô 2 m
	_set_floor(floors, "Floor2", "floor_tile", Vector2(6.0, 9.0))   # gạch men caro, ô 2 m (mỗi viên 1 m)
	_set_floor(floors, "Floor3", "floor_yard", Vector2(4.0, 6.0), Color(0.5, 0.56, 0.6))   # sân bê tông rêu, ô 3 m, tối hơn trong nhà
	# Đế nhà: khối móng tối dưới sàn, để mô hình có độ dày thay vì lơ lửng giữa nền đen.
	_box(self, Vector3(0, -0.34, 0), Vector3(HALF_W * 2.0 + 0.4, 0.64, HALF_D * 2.0 + 0.4), Color(0.17, 0.15, 0.15))
	_box(self, Vector3(0, -0.66, 0), Vector3(HALF_W * 2.0 + 0.9, 0.04, HALF_D * 2.0 + 0.9), Color(0.07, 0.07, 0.09))


func _set_floor(floors: Node, node_name: String, tex_name: String, uv_scale: Vector2, tint := Color.WHITE) -> void:
	var mi := floors.get_node_or_null(node_name) as MeshInstance3D
	if mi == null:
		return
	mi.set_surface_override_material(0, _textured_material(tex_name, uv_scale, tint))


## Vật liệu có texture lát. `tint` nhân với màu texture để dùng lại một ảnh cho nhiều phòng.
func _textured_material(tex_name: String, uv_scale: Vector2, tint := Color.WHITE) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [tex_name, uv_scale, tint.to_html(false)]
	if _tex_mat_cache.has(key):
		return _tex_mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(TEX_DIR + tex_name + ".png") as Texture2D
	mat.albedo_color = tint
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_tex_mat_cache[key] = mat
	return mat


## Mặt tường phẳng có texture (quad một mặt). `pos` là tâm; `facing` là hướng pháp tuyến nhìn vào phòng:
## 0 = +Z, 90 = +X (xoay quanh Y). `size_m` là kích thước thật (m); texture lặp mỗi `tile_m` mét.
func _wall_skin(parent: Node3D, pos: Vector3, size_m: Vector2, facing: float, tex_name: String,
		tile_m: float, tint := Color.WHITE) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size_m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = pos
	mi.rotation_degrees.y = facing
	mi.set_surface_override_material(0, _textured_material(tex_name, size_m / tile_m, tint))
	parent.add_child(mi)
	return mi


## Texture nhỏ vẽ từ bảng màu (dùng cho nền hiên nhà).
func _texture(rows: Array) -> ImageTexture:
	var h := rows.size()
	var w: int = rows[0].size()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, rows[y][x])
	return ImageTexture.create_from_image(img)


## Trần nhà phủ phòng khách và nhà bếp (sân sau để hở trời đêm). Ẩn khi chơi ở góc isometric.
func _build_ceiling() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.46, 0.4)
	mat.roughness = 1.0
	var bm := BoxMesh.new()
	bm.size = Vector3(24.6, 0.14, HALF_D * 2.0 + 0.1)
	_ceiling = MeshInstance3D.new()
	_ceiling.name = "Ceiling"
	_ceiling.mesh = bm
	_ceiling.material_override = mat
	_ceiling.position = Vector3(-6.0 - 0.1, WALL_TALL + 0.07, 0)
	_ceiling.set_meta("no_merge", true)
	add_child(_ceiling)


## Góc isometric (camera cao, nhìn từ Nam-Đông): bỏ trần, hạ tường Nam/Đông và vách ngăn.
func _update_view_mode() -> void:
	var rig := get_node_or_null("../../CameraRig")
	if rig == null:
		return
	var iso: bool = rig.get("mode") == 2
	if iso == _iso_state:
		return
	_iso_state = iso
	if _ceiling != null:
		_ceiling.visible = not iso
	var k := WALL_ISO / WALL_TALL if iso else 1.0
	for m in _iso_walls:
		m.scale.y = k * WALL_TALL / (m.mesh as BoxMesh).size.y
		m.position.y = k * WALL_TALL / 2.0
	if _iso_holder != null:
		_iso_holder.scale.y = k


## Vào nhà là tối: mọi đèn phòng tắt sẵn, công tắc ở vị trí tắt. Người chơi dùng đèn pin hoặc tự bật công tắc.
func _start_dark() -> void:
	for room in _lamps:
		for lamp in _lamps[room]:
			var l: Light3D = lamp["light"]
			l.light_energy = 0.0
			l.visible = false
			var m := lamp["mat"] as StandardMaterial3D
			if m != null:
				m.emission_energy_multiplier = 0.0
				m.albedo_color = lamp_color.darkened(0.55)
	var holder := get_node_or_null("Switches")
	if holder != null:
		for sw in holder.get_children():
			if sw is LightSwitch:
				sw.is_on = false


func _style_walls() -> void:
	var walls := get_node_or_null("../Walls")
	if walls == null:
		return
	# Mọi bức tường (ngoài và vách ngăn) cao đủ che tầm nhìn góc người thứ nhất.
	for body in walls.get_children():
		var mesh := body.get_node_or_null("Mesh") as MeshInstance3D
		if mesh == null or not (mesh.mesh is BoxMesh):
			continue
		var h: float = (mesh.mesh as BoxMesh).size.y
		mesh.scale = Vector3(1, WALL_TALL / h, 1)
		mesh.position.y = WALL_TALL / 2.0
		_iso_walls.append(mesh)
		if body.name.begins_with("Outer") and body.name in ["OuterNorth", "OuterWest"]:
			_iso_walls.erase(mesh)
	var w := Node3D.new()
	w.name = "WallDetail"
	add_child(w)
	_iso_holder = Node3D.new()
	_iso_holder.name = "IsoWalls"
	w.add_child(_iso_holder)
	_build_inner_walls(w)
	_build_outer_walls(_iso_holder)
	_build_wall_caps(w)
	# Khung cửa thông giữa các phòng.
	for x in [-6.0, 6.0]:
		for z in [-1.5, 1.5]:
			_box(self, Vector3(x, 0.8, z), Vector3(0.7, 1.6, 0.7), wood_dark_color)
		# Ngưỡng cửa: dải gỗ sáng trên sàn.
		_box(self, Vector3(x, 0.01, 0.0), Vector3(0.7, 0.02, 3.0), wood_color)


## Mặt trong hai tường cao (Bắc, Tây): mỗi phòng một kiểu ốp, kèm phào chân và phào đỉnh.
func _build_inner_walls(w: Node3D) -> void:
	var z_in := -ROOM_D / 2.0 + 0.01       # mặt trong tường Bắc (z = -9)
	var x_in := -18.0 + 0.01               # mặt trong tường Tây (x = -18)
	var rail := cream_color.darkened(0.25)
	# Phòng khách: giấy dán tường sọc, ốp ván gỗ tối phía dưới, đường gờ giữa.
	_wall_skin(w, Vector3(-12, WALL_TALL / 2.0, z_in), Vector2(12, WALL_TALL), 0, "wall_paper", 1.0)
	_wall_skin(w, Vector3(-12, 0.5, z_in + 0.012), Vector2(12, 1.0), 0, "wall_wood", 1.0)
	_wall_skin(w, Vector3(x_in, WALL_TALL / 2.0, 0), Vector2(18, WALL_TALL), 90, "wall_paper", 1.0)
	_wall_skin(w, Vector3(x_in + 0.012, 0.5, 0), Vector2(18, 1.0), 90, "wall_wood", 1.0)
	_box(w, Vector3(-12, 1.03, z_in + 0.04), Vector3(12, 0.07, 0.08), rail)
	_box(w, Vector3(x_in + 0.04, 1.03, 0), Vector3(0.08, 0.07, 18), rail)
	# Nhà bếp: vữa ố vàng phía trên, gạch ốp xanh ngọc cao 1.3 m, gờ kem.
	_wall_skin(w, Vector3(0, WALL_TALL / 2.0, z_in), Vector2(12, WALL_TALL), 0, "wall_plaster", 2.0, Color(0.98, 0.90, 0.66))
	_wall_skin(w, Vector3(0, 0.65, z_in + 0.012), Vector2(12, 1.3), 0, "wall_tile", 1.0)
	_box(w, Vector3(0, 1.33, z_in + 0.04), Vector3(12, 0.07, 0.08), rail.lightened(0.2))
	# Sân sau: tường rào vữa xám loang, chân tường rêu.
	_wall_skin(w, Vector3(12, WALL_TALL / 2.0, z_in), Vector2(12, WALL_TALL), 0, "wall_plaster", 2.0, Color(0.42, 0.44, 0.42))
	_wall_skin(w, Vector3(12, 0.3, z_in + 0.012), Vector2(12, 0.6), 0, "wall_plaster", 2.0, Color(0.34, 0.46, 0.30))
	# Mặt trong tường Nam, Đông và hai mặt vách ngăn quay vào phòng (trước đây chỉ có mặt ngoài).
	var z_s := HALF_D - 0.5 - 0.01   # mặt trong tường Nam (z = 9)
	var x_e := HALF_W - 0.5 - 0.01   # mặt trong tường Đông (x = 18)
	var gray := Color(0.42, 0.44, 0.42)
	for seg in [[-18.0, -13.5], [-10.5, -6.0]]:   # phòng khách, chừa lối vào chính
		var cx: float = (seg[0] + seg[1]) / 2.0
		_wall_skin(_iso_holder, Vector3(cx, WALL_TALL / 2.0, z_s), Vector2(seg[1] - seg[0], WALL_TALL), 180, "wall_paper", 1.0)
	_wall_skin(_iso_holder, Vector3(0, WALL_TALL / 2.0, z_s), Vector2(12, WALL_TALL), 180, "wall_plaster", 2.0, Color(0.98, 0.90, 0.66))
	_wall_skin(_iso_holder, Vector3(12, WALL_TALL / 2.0, z_s), Vector2(12, WALL_TALL), 180, "wall_plaster", 2.0, gray)
	_wall_skin(_iso_holder, Vector3(x_e, WALL_TALL / 2.0, 0), Vector2(HALF_D * 2.0 - 1.0, WALL_TALL), -90, "wall_plaster", 2.0, gray)
	for z_mid in [-5.25, 5.25]:
		_wall_skin(_iso_holder, Vector3(-6.0 - 0.26, WALL_TALL / 2.0, z_mid), Vector2(7.5, WALL_TALL), -90, "wall_paper", 1.0)
		_wall_skin(_iso_holder, Vector3(6.0 - 0.26, WALL_TALL / 2.0, z_mid), Vector2(7.5, WALL_TALL), -90, "wall_plaster", 2.0, Color(0.98, 0.90, 0.66))
	# Phào chân tường: sát mặt tường (trước đây cách tường 0.25 m).
	for room_x in [-12.0, 0.0, 12.0]:
		_box(w, Vector3(room_x, 0.09, z_in + 0.045), Vector3(ROOM_W, 0.18, 0.09), trim_color)
	_box(w, Vector3(x_in + 0.045, 0.09, 0), Vector3(0.09, 0.18, ROOM_D), trim_color)
	# Phào đỉnh.
	_box(w, Vector3(-12, WALL_TALL - 0.06, z_in + 0.05), Vector3(12, 0.12, 0.1), trim_color)
	_box(w, Vector3(x_in + 0.05, WALL_TALL - 0.06, 0), Vector3(0.1, 0.12, 18), trim_color)
	_box(w, Vector3(0, WALL_TALL - 0.06, z_in + 0.05), Vector3(12, 0.12, 0.1), trim_color)


## Mặt ngoài hai tường thấp (Nam, Đông) và mặt đông của hai vách ngăn: những mặt camera nhìn thấy.
func _build_outer_walls(w: Node3D) -> void:
	var stucco := Color(0.66, 0.58, 0.48)
	var z_out := HALF_D + 0.01
	var x_out := HALF_W + 0.01
	# Tường nam có lối vào chính ở x = -13.5 .. -10.5, nên chia làm hai đoạn.
	for seg in [[-18.5, -13.5], [-10.5, 18.5]]:
		var cx: float = (seg[0] + seg[1]) / 2.0
		var len: float = seg[1] - seg[0]
		_wall_skin(w, Vector3(cx, WALL_LOW / 2.0, z_out), Vector2(len, WALL_LOW), 0, "wall_plaster", 2.0, stucco)
		_wall_skin(w, Vector3(cx, 0.13, z_out + 0.012), Vector2(len, 0.26), 0, "wall_plaster", 2.0, Color(0.30, 0.27, 0.25))
	_wall_skin(w, Vector3(x_out, WALL_LOW / 2.0, 0), Vector2(HALF_D * 2.0, WALL_LOW), 90, "wall_plaster", 2.0, stucco)
	_wall_skin(w, Vector3(x_out + 0.012, 0.13, 0), Vector2(HALF_D * 2.0, 0.26), 90, "wall_plaster", 2.0, Color(0.30, 0.27, 0.25))
	# Vách ngăn: phía bếp ốp gạch xanh, phía sân vữa xám.
	for z_mid in [-5.25, 5.25]:
		_wall_skin(w, Vector3(-6.0 + 0.26, WALL_LOW / 2.0, z_mid), Vector2(7.5, WALL_LOW), 90, "wall_tile", 1.0)
		_wall_skin(w, Vector3(6.0 + 0.26, WALL_LOW / 2.0, z_mid), Vector2(7.5, WALL_LOW), 90, "wall_plaster", 2.0, Color(0.42, 0.44, 0.42))


## Mũ tường: dải tối trên đỉnh mọi bức tường, cho mô hình nét viền gọn như một diorama.
func _build_wall_caps(w: Node3D) -> void:
	var cap := Color(0.36, 0.26, 0.21)
	_box(w, Vector3(0, WALL_TALL + 0.04, -9.25), Vector3(HALF_W * 2.0 + 0.1, 0.08, 0.66), cap)
	_box(w, Vector3(-18.25, WALL_TALL + 0.04, 0), Vector3(0.66, 0.08, HALF_D * 2.0 + 0.1), cap)
	_box(w, Vector3(-16.0, WALL_LOW + 0.04, 9.25), Vector3(5.1, 0.08, 0.66), cap)
	_box(w, Vector3(4.0, WALL_LOW + 0.04, 9.25), Vector3(29.1, 0.08, 0.66), cap)
	_box(w, Vector3(18.25, WALL_LOW + 0.04, 0), Vector3(0.66, 0.08, HALF_D * 2.0 + 0.1), cap)
	for x in [-6.0, 6.0]:
		for z in [-5.25, 5.25]:
			_box(w, Vector3(x, WALL_LOW + 0.04, z), Vector3(0.66, 0.08, 7.5), cap)


# --- Phòng khách (x = -12) ----------------------------------------------------------

func _build_living_room() -> void:
	var r := Node3D.new()
	r.name = "LivingRoom"
	add_child(r)
	var cx := -12.0
	# Thảm đỏ giữa phòng và bàn trà (bàn gỗ lớn có sẵn ở phía xa).
	_box(r, Vector3(cx, 0.015, 0.5), Vector3(5.0, 0.03, 3.4), rug_color)
	_box(r, Vector3(cx, 0.03, 0.5), Vector3(4.4, 0.02, 2.8), rug_color.lightened(0.12))
	# Sofa dựa tường nam (thấp, không che tầm nhìn).
	_sofa(r, Vector3(-8.1, 0, 7.7))
	# Bàn thờ sát tường tây: tủ gỗ đỏ, bát hương, đèn đỏ.
	_altar(r, Vector3(-17.3, 0, -3.0))
	# Tủ tivi và tivi ở tường bắc.
	_box(r, Vector3(-8.6, 0.35, -8.4), Vector3(2.6, 0.7, 0.8), wood_dark_color, true)
	_box(r, Vector3(-8.6, 1.3, -8.55), Vector3(1.9, 1.05, 0.12), Color(0.1, 0.12, 0.15))
	_box(r, Vector3(-8.6, 1.3, -8.48), Vector3(1.75, 0.9, 0.04), Color(0.16, 0.2, 0.26), false, 0.4)
	# Đồng hồ treo và tranh trên tường bắc.
	_clock(r, Vector3(-13.5, 2.0, -8.95))
	_box(r, Vector3(-11.0, 1.9, -8.97), Vector3(1.2, 0.9, 0.06), wood_dark_color)
	_box(r, Vector3(-11.0, 1.9, -8.93), Vector3(1.0, 0.7, 0.03), teal_color.lightened(0.1))
	# Đèn cây góc tây-nam kèm đèn sáng ấm.
	_floor_lamp(r, Vector3(-16.8, 0, 5.2), &"living")
	# Chậu cây, quạt đứng.
	_plant(r, Vector3(-17.2, 0, 6.4), 0.9)
	_plant(r, Vector3(-6.9, 0, -8.2), 1.0)
	_fan(r, Vector3(-7.2, 0, 4.2))
	# Kệ giày nhỏ cạnh cửa sang bếp.
	_box(r, Vector3(-6.9, 0.3, -3.0), Vector3(0.8, 0.6, 1.6), wood_color, true)


func _sofa(parent: Node3D, pos: Vector3) -> void:
	var s := Node3D.new()
	s.position = pos
	parent.add_child(s)
	_box(s, Vector3(0, 0.25, 0), Vector3(3.8, 0.5, 1.2), fabric_color.darkened(0.2), true)
	_box(s, Vector3(0, 0.62, -0.4), Vector3(3.8, 0.8, 0.4), fabric_color)
	_box(s, Vector3(-1.95, 0.45, 0), Vector3(0.3, 0.7, 1.2), fabric_color)
	_box(s, Vector3(1.95, 0.45, 0), Vector3(0.3, 0.7, 1.2), fabric_color)
	_blob(s, Vector3(0, 0.58, 0.05), Vector3(1.6, 0.18, 0.55), fabric_color.lightened(0.15))
	_blob(s, Vector3(-1.1, 0.78, -0.1), Vector3(0.35, 0.3, 0.12), gold_color.darkened(0.15))


func _altar(parent: Node3D, pos: Vector3) -> void:
	var a := Node3D.new()
	a.position = pos
	parent.add_child(a)
	var red_wood := Color(0.50, 0.14, 0.12)
	_box(a, Vector3(0, 0.55, 0), Vector3(0.9, 1.1, 2.2), red_wood, true)
	_box(a, Vector3(0.05, 1.12, 0), Vector3(1.0, 0.06, 2.4), wood_dark_color)
	_box(a, Vector3(0.05, 1.3, 0), Vector3(0.8, 0.36, 0.06), red_wood.lightened(0.1))
	_cylinder(a, Vector3(0.1, 1.2, 0), 0.14, 0.2, gold_color)
	for z in [-0.6, 0.6]:
		_cylinder(a, Vector3(0.1, 1.28, z), 0.05, 0.3, Color(0.9, 0.2, 0.2), false, 1.2)
	_blob(a, Vector3(0.15, 1.2, 0.85), Vector3(0.16, 0.12, 0.16), Color(1.0, 0.55, 0.3))
	_light(a, Vector3(0.3, 1.9, 0), Color(1.0, 0.35, 0.25), 0.9, 4.5)


func _clock(parent: Node3D, pos: Vector3) -> void:
	var c := _cylinder(parent, pos, 0.4, 0.06, wood_dark_color, false, 0.0, Vector3(PI / 2.0, 0, 0))
	_cylinder(c, Vector3(0, 0.035, 0), 0.34, 0.02, cream_color, false, 0.0)
	_box(c, Vector3(0, 0.05, 0.1), Vector3(0.03, 0.01, 0.2), trim_color)
	_box(c, Vector3(0.07, 0.05, 0), Vector3(0.14, 0.01, 0.03), trim_color)


func _floor_lamp(parent: Node3D, pos: Vector3, room: StringName = &"") -> void:
	parent.add_child(_shadow_at(pos, Vector2(0.7, 0.7)))
	_cylinder(parent, pos + Vector3(0, 0.04, 0), 0.25, 0.08, wood_dark_color)
	_cylinder(parent, pos + Vector3(0, 0.8, 0), 0.03, 1.6, wood_dark_color)
	var shade := _cylinder(parent, pos + Vector3(0, 1.7, 0), 0.3, 0.4, lamp_color, false, 1.6)
	(shade.mesh as CylinderMesh).top_radius = 0.2
	var l := _light(parent, pos + Vector3(0, 1.8, 0), lamp_color, lamp_energy, lamp_range)
	_register_lamp(room, l, shade)


func _fan(parent: Node3D, pos: Vector3) -> void:
	parent.add_child(_shadow_at(pos, Vector2(0.7, 0.7)))
	_cylinder(parent, pos + Vector3(0, 0.03, 0), 0.3, 0.06, steel_color.darkened(0.2))
	_cylinder(parent, pos + Vector3(0, 0.6, 0), 0.04, 1.2, steel_color)
	var head := _cylinder(parent, pos + Vector3(0, 1.25, 0), 0.38, 0.1, steel_color, false, 0.0, Vector3(PI / 2.0, 0, 0))
	_cylinder(head, Vector3(0, 0.07, 0), 0.34, 0.02, steel_color.darkened(0.3))


# --- Nhà bếp (x = 0) -------------------------------------------------------------------

func _build_kitchen() -> void:
	var r := Node3D.new()
	r.name = "Kitchen"
	add_child(r)
	# Tủ lạnh và bếp sát tường bắc.
	_box(r, Vector3(4.2, 1.1, -8.3), Vector3(1.1, 2.2, 1.0), teal_color.lightened(0.25), true)
	_box(r, Vector3(4.2, 1.4, -7.78), Vector3(0.06, 0.5, 0.04), steel_color)
	_box(r, Vector3(4.2, 0.55, -7.78), Vector3(0.06, 0.4, 0.04), steel_color)
	_box(r, Vector3(0.6, 0.45, -8.4), Vector3(2.2, 0.9, 0.9), cream_color.darkened(0.1), true)
	_box(r, Vector3(0.6, 0.92, -8.4), Vector3(2.3, 0.05, 1.0), wood_dark_color)
	for x in [0.1, 1.1]:
		_cylinder(r, Vector3(x, 0.97, -8.4), 0.2, 0.04, Color(0.12, 0.12, 0.14))
		_cylinder(r, Vector3(x, 1.0, -8.4), 0.1, 0.03, Color(1.0, 0.45, 0.2), false, 0.8)
	# Kệ chén trên tường bắc với đĩa và hũ.
	_box(r, Vector3(-3.8, 1.7, -8.8), Vector3(2.6, 0.08, 0.4), wood_color)
	for x in [-4.7, -4.0, -3.3]:
		_cylinder(r, Vector3(x, 1.95, -8.8), 0.22, 0.04, cream_color, false, 0.0, Vector3(PI / 2.0, 0, 0))
	_cylinder(r, Vector3(-2.9, 1.85, -8.8), 0.12, 0.22, teal_color)
	# Bàn ăn nhỏ và 4 ghế đẩu nhựa.
	var tx := 1.8
	var tz := -3.8
	_box(r, Vector3(tx, 0.4, tz), Vector3(2.2, 0.8, 1.2), wood_color, true)
	_box(r, Vector3(tx, 0.82, tz), Vector3(2.3, 0.06, 1.3), cream_color.darkened(0.08))
	_cylinder(r, Vector3(tx, 0.95, tz), 0.15, 0.18, Color(0.85, 0.4, 0.3))
	for p in [Vector2(-0.6, -1.0), Vector2(0.6, -1.0), Vector2(-0.6, 1.0), Vector2(0.6, 1.0)]:
		_stool(r, Vector3(tx + p.x, 0, tz + p.y))
	# Đèn treo trên bàn ăn.
	_cylinder(r, Vector3(tx, 2.7, tz), 0.015, 1.2, trim_color)
	var shade := _cylinder(r, Vector3(tx, 2.0, tz), 0.32, 0.25, lamp_color, false, 1.6)
	(shade.mesh as CylinderMesh).top_radius = 0.1
	var pl := _light(r, Vector3(tx, 1.8, tz), lamp_color, lamp_energy, lamp_range)
	_register_lamp(&"kitchen", pl, shade)
	# Vầng sáng ấm đổ bóng thật của bàn và ghế xuống sàn gạch: điểm nhấn của phòng bếp.
	_register_lamp(&"kitchen", _spot(r, Vector3(tx, 2.05, tz), lamp_color, 2.9, 9.0, 58.0, false), null)
	# Bồn rửa trên quầy phía nam (quầy gỗ có sẵn): chậu, vòi, nồi cơm.
	_box(r, Vector3(-0.6, 0.93, 6.5), Vector3(1.0, 0.05, 0.8), steel_color)
	_box(r, Vector3(-0.6, 1.2, 6.9), Vector3(0.06, 0.5, 0.06), steel_color)
	_box(r, Vector3(-0.6, 1.42, 6.75), Vector3(0.06, 0.06, 0.3), steel_color)
	_cylinder(r, Vector3(2.6, 1.08, 6.5), 0.28, 0.32, cream_color)
	_cylinder(r, Vector3(2.6, 1.28, 6.5), 0.2, 0.1, steel_color)
	# Thùng rác và chậu rau thơm cạnh cửa sân sau.
	_cylinder(r, Vector3(4.9, 0.35, 6.9), 0.3, 0.7, teal_color.darkened(0.25), true)
	_plant(r, Vector3(5.0, 0, -6.0), 0.5)


func _stool(parent: Node3D, pos: Vector3, shadow := true) -> void:
	if shadow:
		parent.add_child(_shadow_at(pos, Vector2(0.55, 0.55)))
	_cylinder(parent, pos + Vector3(0, 0.25, 0), 0.22, 0.5, Color(0.80, 0.30, 0.25))
	_cylinder(parent, pos + Vector3(0, 0.52, 0), 0.26, 0.05, Color(0.90, 0.38, 0.30))


# --- Sân sau (x = 12) --------------------------------------------------------------------

func _build_garden() -> void:
	var r := Node3D.new()
	r.name = "Garden"
	add_child(r)
	# Lối đá lát từ cửa bếp ra giữa sân.
	for i in 5:
		_cylinder(r, Vector3(7.0 + i * 1.3, 0.02, 0.0), 0.5, 0.04, Color(0.40, 0.39, 0.36))
	# Cây chuối và cây ổi ở góc phía xa; hàng chậu dọc tường bắc.
	_tree(r, Vector3(8.0, 0, -7.6), true)
	_tree(r, Vector3(14.8, 0, -8.0), false)
	_coconut(r, Vector3(16.3, 0, -4.6))
	for x in [9.6, 10.6, 11.6]:
		_pot(r, Vector3(x, 0, -8.5))
	# Giàn phơi đồ: hai cột, dây, vài món đồ treo.
	var lx := 13.5
	for z in [-4.8, 0.2]:
		_cylinder(r, Vector3(lx, 1.1, z), 0.05, 2.2, steel_color.darkened(0.3))
	_box(r, Vector3(lx, 2.1, -2.3), Vector3(0.03, 0.03, 5.0), steel_color)
	_box(r, Vector3(lx, 1.6, -3.6), Vector3(0.05, 0.9, 0.7), Color(0.9, 0.85, 0.8))
	_box(r, Vector3(lx, 1.7, -2.4), Vector3(0.05, 0.7, 0.6), teal_color)
	_box(r, Vector3(lx, 1.65, -1.2), Vector3(0.05, 0.8, 0.7), fabric_color)
	# Lu nước, ghế đẩu nhựa, đèn trụ.
	_cylinder(r, Vector3(8.2, 0.5, 6.6), 0.55, 1.0, wood_dark_color.darkened(0.1), true)
	_cylinder(r, Vector3(8.2, 1.02, 6.6), 0.5, 0.06, wood_dark_color.lightened(0.2))
	_stool(r, Vector3(9.4, 0, 3.4))
	_post_lamp(r, Vector3(8.6, 0, -3.2), &"garden")
	# Sân ngoài trời tối hẳn: đèn âm (trừ sáng) phủ cả sân, chỉ còn vầng sáng ấm quanh đèn trụ.
	var night := _light(r, Vector3(13.0, 3.0, 0.0), Color.WHITE, 0.7, 12.0)
	night.light_negative = true
	# Bụi cỏ rải rác.
	for p in [Vector2(10, 7.5), Vector2(16.5, 6.0), Vector2(15.5, 2.2), Vector2(17.0, -4.0), Vector2(10.0, -5.8)]:
		_blob(r, Vector3(p.x, 0.2, p.y), Vector3(0.5, 0.25, 0.5), leaf_color.darkened(0.1))
		_blob(r, Vector3(p.x + 0.3, 0.16, p.y + 0.2), Vector3(0.3, 0.2, 0.3), leaf_color)


func _tree(parent: Node3D, pos: Vector3, banana: bool) -> void:
	parent.add_child(_shadow_at(pos, Vector2(1.6, 1.6)))
	if banana:
		_cylinder(parent, pos + Vector3(0, 1.0, 0), 0.18, 2.0, Color(0.42, 0.52, 0.28))
		for i in 6:
			var ang := i * TAU / 6.0
			var leaf := _blob(parent, pos + Vector3(cos(ang) * 0.7, 2.1, sin(ang) * 0.7),
					Vector3(0.9, 0.06, 0.28), leaf_color.lightened(0.1))
			leaf.rotation = Vector3(0, -ang, 0.25)
	else:
		_cylinder(parent, pos + Vector3(0, 0.8, 0), 0.14, 1.6, wood_dark_color)
		_blob(parent, pos + Vector3(0, 2.1, 0), Vector3(1.0, 0.8, 1.0), leaf_color)
		_blob(parent, pos + Vector3(0.5, 1.8, 0.3), Vector3(0.6, 0.5, 0.6), leaf_color.darkened(0.12))
		_blob(parent, pos + Vector3(-0.4, 2.3, -0.3), Vector3(0.6, 0.5, 0.6), leaf_color.lightened(0.1))


## Cây dừa cao, thân hơi nghiêng, tán lá rủ và vài trái dừa (đứng sau giàn phơi đồ, sát tường Đông).
func _coconut(parent: Node3D, pos: Vector3) -> void:
	parent.add_child(_shadow_at(pos, Vector2(1.4, 1.4)))
	var trunk := Color(0.40, 0.30, 0.20)
	for i in 5:
		var k := float(i) / 4.0
		_cylinder(parent, pos + Vector3(0.18 * k * k, 0.5 + i * 0.62, 0.0), 0.16 - 0.025 * k, 0.7, trunk.lightened(0.05 * (i % 2)))
	var top := pos + Vector3(0.2, 3.2, 0.0)
	for i in 8:
		var ang := i * TAU / 8.0
		var leaf := _blob(parent, top + Vector3(cos(ang) * 0.8, -0.1, sin(ang) * 0.8),
				Vector3(1.0, 0.05, 0.22), leaf_color.darkened(0.1 + 0.05 * (i % 2)))
		leaf.rotation = Vector3(0, -ang, 0.45)
	for i in 3:
		var a := i * TAU / 3.0 + 0.4
		_blob(parent, top + Vector3(cos(a) * 0.2, -0.3, sin(a) * 0.2), Vector3(0.14, 0.14, 0.14), Color(0.30, 0.25, 0.14))


func _pot(parent: Node3D, pos: Vector3) -> void:
	_contact_shadow(parent, pos, Vector2(0.9, 0.9), 0.45)
	_cylinder(parent, pos + Vector3(0, 0.22, 0), 0.26, 0.44, fabric_color.darkened(0.1), true)
	_blob(parent, pos + Vector3(0, 0.6, 0), Vector3(0.38, 0.3, 0.38), leaf_color)


func _plant(parent: Node3D, pos: Vector3, scale_factor: float) -> void:
	parent.add_child(_shadow_at(pos, Vector2(0.7, 0.7) * scale_factor))
	_cylinder(parent, pos + Vector3(0, 0.25 * scale_factor, 0), 0.28 * scale_factor, 0.5 * scale_factor, fabric_color.darkened(0.15))
	_blob(parent, pos + Vector3(0, 0.85 * scale_factor, 0), Vector3(0.5, 0.45, 0.5) * scale_factor, leaf_color)
	_blob(parent, pos + Vector3(0.18, 1.1 * scale_factor, 0.1), Vector3(0.3, 0.3, 0.3) * scale_factor, leaf_color.lightened(0.12))


func _post_lamp(parent: Node3D, pos: Vector3, room: StringName = &"") -> void:
	parent.add_child(_shadow_at(pos, Vector2(0.5, 0.5)))
	_cylinder(parent, pos + Vector3(0, 1.1, 0), 0.06, 2.2, trim_color)
	var bulb := _blob(parent, pos + Vector3(0, 2.25, 0), Vector3(0.22, 0.26, 0.22), lamp_color, false, 1.8)
	var l := _light(parent, pos + Vector3(0, 2.2, 0), lamp_color, lamp_energy, lamp_range)
	_register_lamp(room, l, bulb)


# --- Cửa hai cánh ra sân sau ---------------------------------------------------------

## Hai cánh cửa gỗ nâu đẩy ra vào: gắn bản lề ở hai bên khung cửa. Nhân vật đến gần thì cánh
## tự bật mở theo hướng đi (bị "đẩy" ra phía trước), đi xa thì khép lại. Không có va chạm nên không kẹt người.
func _build_garden_door() -> void:
	var door := Node3D.new()
	door.name = "GardenDoor"
	add_child(door)
	var door_wood := Color(0.45, 0.27, 0.14)
	var leaf_len := DOOR_HALF_GAP - 0.05
	for side in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.name = "LeafMinusZ" if side < 0.0 else "LeafPlusZ"
		hinge.position = Vector3(DOOR_X, 0, side * DOOR_HALF_GAP)
		door.add_child(hinge)
		var c: float = -side * leaf_len / 2.0   # cánh trải về phía giữa lối đi
		_box(hinge, Vector3(0, 0.8, c), Vector3(0.1, 1.6, leaf_len), door_wood)
		_box(hinge, Vector3(0.06, 0.8, c), Vector3(0.03, 1.3, leaf_len - 0.25), door_wood.lightened(0.12))
		_box(hinge, Vector3(0.06, 0.8, c), Vector3(0.035, 1.0, 0.05), door_wood.darkened(0.25))
		_blob(hinge, Vector3(0.12, 0.85, -side * (leaf_len - 0.18)), Vector3(0.05, 0.05, 0.05), gold_color)
		_blob(hinge, Vector3(-0.12, 0.85, -side * (leaf_len - 0.18)), Vector3(0.05, 0.05, 0.05), gold_color)
		_door_leaves.append(hinge)


func _update_garden_door(delta: float) -> void:
	if _door_leaves.is_empty():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	var target := 0.0
	if _player != null:
		var rel := _player.global_position - global_position - Vector3(DOOR_X, 0, 0)
		if absf(rel.z) < DOOR_HALF_GAP + 0.8 and absf(rel.x) < 1.8:
			# Đứng bên bếp (x < 6) thì đẩy cánh ra phía sân (+X) và ngược lại.
			target = DOOR_OPEN_ANGLE * (1.0 if rel.x < 0.0 else -1.0)
	_door_angle = lerpf(_door_angle, target, clampf(delta * DOOR_SPEED, 0.0, 1.0))
	# Cánh -Z trải về +Z: xoay +θ hất về +X. Cánh +Z trải về -Z: xoay -θ hất về +X.
	_door_leaves[0].rotation.y = _door_angle
	_door_leaves[1].rotation.y = -_door_angle


# --- Tối ưu: cắt đèn xa, gộp mesh tĩnh ---------------------------------------------------

## Chỉ bật đèn điểm đang sáng và ở gần nhân vật: mỗi điểm ảnh sàn chỉ chịu 1-2 đèn thay vì cả 7 đèn.
func _cull_lights() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	var pos := _player.global_position
	for l in _all_lights:
		l.visible = l.light_energy > 0.02 and l.global_position.distance_to(pos) < l.omni_range + 4.0


## Gộp các khối tĩnh có cùng vật liệu trong cùng một ô vuông 9 m thành một mesh để giảm số lần vẽ.
## Không gộp cửa, công tắc, chụp đèn (cần di chuyển/đổi màu riêng).
func _merge_static_meshes() -> void:
	var cell := 9.0
	var groups: Dictionary = {}
	var originals: Array[MeshInstance3D] = []
	var inv := global_transform.affine_inverse()
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.has_meta("no_merge") or _is_dynamic(mi):
			continue
		var mat: Material = mi.material_override
		if mat == null:
			mat = mi.get_surface_override_material(0)
		if mat == null:
			continue
		var gp := mi.global_position
		var key := "%s|%d|%d" % [mat.get_instance_id(), floori(gp.x / cell), floori(gp.z / cell)]
		if not groups.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = {"st": st, "mat": mat}
		(groups[key]["st"] as SurfaceTool).append_from(mi.mesh, 0, inv * mi.global_transform)
		originals.append(mi)
	for mi in originals:
		mi.get_parent().remove_child(mi)
		mi.queue_free()
	var merged := Node3D.new()
	merged.name = "Merged"
	add_child(merged)
	for key in groups:
		var mesh := (groups[key]["st"] as SurfaceTool).commit()
		mesh.surface_set_material(0, groups[key]["mat"])
		var out := MeshInstance3D.new()
		out.mesh = mesh
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		merged.add_child(out)


func _is_dynamic(mi: Node) -> bool:
	var n := mi.get_parent()
	while n != null and n != self:
		if n is SwingDoor or n is LightSwitch or n.name == "GardenDoor":
			return true
		n = n.get_parent()
	return false


# --- Đèn bật/tắt và công tắc ------------------------------------------------------------

func _register_lamp(room: StringName, light: Light3D, shade: MeshInstance3D) -> void:
	if room == &"":
		return
	if not _lamps.has(room):
		_lamps[room] = []
	if shade == null:
		_lamps[room].append({"light": light, "mat": null, "energy": light.light_energy, "emission": 0.0})
		return
	# Mỗi chụp đèn dùng bản sao vật liệu riêng để tắt được độc lập.
	var mat := (shade.get_surface_override_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	shade.set_surface_override_material(0, mat)
	shade.set_meta("no_merge", true)
	if not _lamps.has(room):
		_lamps[room] = []
	_lamps[room].append({"light": light, "mat": mat, "energy": light.light_energy, "emission": mat.emission_energy_multiplier})


func set_room_lit(room: StringName, lit: bool) -> void:
	if not _lamps.has(room):
		return
	if _lamp_tweens.has(room) and (_lamp_tweens[room] as Tween).is_valid():
		(_lamp_tweens[room] as Tween).kill()
	var tw := create_tween().set_parallel(true)
	_lamp_tweens[room] = tw
	for lamp in _lamps[room]:
		var l: Light3D = lamp["light"]
		tw.tween_property(l, "light_energy", lamp["energy"] if lit else 0.0, 0.25)
		var m := lamp["mat"] as StandardMaterial3D
		if m != null:
			tw.tween_property(m, "emission_energy_multiplier", lamp["emission"] if lit else 0.0, 0.25)
			m.albedo_color = lamp_color if lit else lamp_color.darkened(0.55)


func _build_switches() -> void:
	var holder := Node3D.new()
	holder.name = "Switches"
	add_child(holder)
	# Gắn trên tường bắc (phía xa camera, luôn nhìn thấy).
	for entry in [[&"living", Vector3(-15.6, 1.25, -8.95)], [&"kitchen", Vector3(2.8, 1.25, -8.95)], [&"garden", Vector3(12.8, 1.25, -8.95)]]:
		var sw := LightSwitch.new()
		sw.room = entry[0]
		sw.position = entry[1]
		sw.toggled.connect(func(r: StringName, on: bool) -> void: set_room_lit(r, on))
		holder.add_child(sw)


func _shadow_at(pos: Vector3, footprint: Vector2) -> MeshInstance3D:
	var sh := BlobShadow.make(footprint)
	sh.position = Vector3(pos.x, 0.045, pos.z)
	return sh


# --- Cửa chính và hiên nhà (phía nam phòng khách) ----------------------------------------

func _build_entrance() -> void:
	var r := Node3D.new()
	r.name = "Entrance"
	add_child(r)
	var door_x := -12.0
	# Khung cửa, ngưỡng cửa và cửa gỗ hai cánh trên tường nam.
	for x in [door_x - 1.5, door_x + 1.5]:
		_box(r, Vector3(x, 0.8, 9.25), Vector3(0.7, 1.6, 0.7), wood_dark_color)
	_box(r, Vector3(door_x, 0.02, 9.25), Vector3(3.0, 0.04, 0.6), wood_color)
	_add_floor_solid(r, Vector3(door_x, -0.5, 9.25), Vector3(3.0, 1.0, 0.6))
	var door := SwingDoor.new()
	door.position = Vector3(door_x, 0, 9.25)
	r.add_child(door)
	# Thảm chùi chân trong và ngoài cửa, tủ giày và dép bên trong.
	_box(r, Vector3(door_x, 0.03, 8.2), Vector3(2.2, 0.04, 1.0), Color(0.25, 0.16, 0.12))
	_box(r, Vector3(door_x, 0.03, 10.2), Vector3(2.2, 0.04, 1.0), Color(0.30, 0.20, 0.14))
	_box(r, Vector3(door_x, 0.05, 10.2), Vector3(1.6, 0.02, 0.6), Color(0.55, 0.20, 0.18))
	_box(r, Vector3(-16.0, 0.45, 8.6), Vector3(1.9, 0.9, 0.5), wood_dark_color, true)
	_box(r, Vector3(-16.0, 0.93, 8.6), Vector3(2.0, 0.05, 0.6), wood_color)
	for x in [-16.5, -15.9]:
		_blob(r, Vector3(x, 0.99, 8.55), Vector3(0.12, 0.05, 0.22), teal_color.lightened(0.1))
	# Hiên nhà: nền xi măng, tường thấp hai bên, cổng sắt ở phía nam.
	var porch_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12.5, 4.7)
	porch_mi.mesh = plane
	porch_mi.position = Vector3(-12.0, 0.0, 11.85)
	var pm := StandardMaterial3D.new()
	pm.albedo_texture = _texture([[Color(0.42, 0.42, 0.44), Color(0.38, 0.38, 0.41)], [Color(0.38, 0.38, 0.41), Color(0.42, 0.42, 0.44)]])
	pm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pm.uv1_scale = Vector3(6.0, 2.4, 1.0)
	pm.roughness = 1.0
	pm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	porch_mi.set_surface_override_material(0, pm)
	r.add_child(porch_mi)
	_add_floor_solid(r, Vector3(-12.0, -0.5, 11.85), Vector3(12.5, 1.0, 4.7))
	for x in [-18.15, -5.85]:
		_box(r, Vector3(x, 0.4, 11.85), Vector3(0.2, 0.8, 4.7), wall_color, true)
		_box(r, Vector3(x, 0.8, 11.85), Vector3(0.3, 0.08, 4.8), trim_color)
	# Cổng sắt: hai trụ, thanh ngang và các song đứng.
	for x in [-18.15, -5.85]:
		_box(r, Vector3(x, 0.8, 14.15), Vector3(0.45, 1.6, 0.45), wall_color.darkened(0.1))
	_box(r, Vector3(-12.0, 0.5, 14.2), Vector3(11.7, 1.0, 0.2), steel_color.darkened(0.55), true, 0.0)
	_box(r, Vector3(-12.0, 1.05, 14.15), Vector3(11.7, 0.07, 0.07), steel_color.darkened(0.45))
	_box(r, Vector3(-12.0, 0.2, 14.15), Vector3(11.7, 0.07, 0.07), steel_color.darkened(0.45))
	for i in 12:
		_box(r, Vector3(-17.6 + i * 1.0, 0.62, 14.15), Vector3(0.07, 0.85, 0.07), steel_color.darkened(0.45))
	# Xe máy dựng bên phải hiên, đèn hiên phía trái.
	_motorbike(r, Vector3(-8.3, 0, 12.1))
	_post_lamp(r, Vector3(-17.2, 0, 13.2))


func _motorbike(parent: Node3D, pos: Vector3) -> void:
	var m := Node3D.new()
	m.position = pos
	parent.add_child(m)
	var tire := Color(0.12, 0.12, 0.14)
	var paint := Color(0.78, 0.22, 0.20)
	for z in [-0.7, 0.7]:
		_cylinder(m, Vector3(0, 0.34, z), 0.34, 0.14, tire, false, 0.0, Vector3(0, 0, PI / 2.0))
		_cylinder(m, Vector3(0, 0.34, z), 0.14, 0.17, steel_color, false, 0.0, Vector3(0, 0, PI / 2.0))
	_blob(m, Vector3(0, 0.62, -0.15), Vector3(0.28, 0.24, 0.6), paint)
	_box(m, Vector3(0, 0.86, -0.3), Vector3(0.34, 0.12, 0.7), Color(0.12, 0.12, 0.14))
	_box(m, Vector3(0, 0.62, 0.55), Vector3(0.07, 0.7, 0.07), steel_color)
	_box(m, Vector3(0, 1.0, 0.62), Vector3(0.75, 0.06, 0.06), steel_color)
	_blob(m, Vector3(0, 0.98, 0.78), Vector3(0.12, 0.1, 0.08), lamp_color, false, 1.6)
	_box(m, Vector3(0, 0.55, -0.85), Vector3(0.3, 0.06, 0.4), paint.darkened(0.2))
	_add_solid(m, Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 2.0))


func _add_floor_solid(parent: Node3D, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.input_ray_pickable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)


# --- Cửa sổ và ánh trăng -------------------------------------------------------------

## Điểm nhấn của căn nhà: ánh trăng lọt qua mành cửa sổ phòng khách, đổ vệt sọc lên sàn gỗ.
func _build_windows() -> void:
	var r := Node3D.new()
	r.name = "Windows"
	add_child(r)
	# Phòng khách: cửa sổ lớn kéo nửa mành trên tường Tây.
	_window(r, Vector3(-17.99, 1.75, 1.0), 90.0, Vector2(2.4, 1.3), true)
	_moon_stripes(r, Vector3(-17.6, 0.0, 1.0), 2.4)
	# Ánh sáng lạnh sát cửa sổ để vùng này ngả xanh, đối lập với ánh đèn vàng.
	_light(r, Vector3(-16.3, 1.9, 1.0), moon_color, 0.1, 6.5)
	# Nhà bếp: cửa sổ nhỏ trên tường Bắc, giữa bếp và tủ lạnh.
	_window(r, Vector3(2.7, 1.9, -8.99), 0.0, Vector2(1.0, 0.9), false)


## Cửa sổ nhìn ra đêm trăng. `facing` là hướng xoay quanh Y (0: hướng +Z, 90: hướng +X); gốc ở tâm khung.
func _window(parent: Node3D, pos: Vector3, facing: float, size: Vector2, blinds: bool) -> void:
	var win := Node3D.new()
	win.name = "Window"
	win.position = pos
	win.rotation_degrees.y = facing
	parent.add_child(win)
	var frame := wood_dark_color.darkened(0.25)
	var t := 0.1
	_box(win, Vector3(0, 0, 0.01), Vector3(size.x, size.y, 0.02), moon_color.darkened(0.2), false, 0.55)
	_box(win, Vector3(0, size.y / 2.0 + t / 2.0, 0.05), Vector3(size.x + t * 2.0, t, 0.1), frame)
	_box(win, Vector3(0, -size.y / 2.0 - t / 2.0, 0.05), Vector3(size.x + t * 2.0, t, 0.1), frame)
	_box(win, Vector3(-size.x / 2.0 - t / 2.0, 0, 0.05), Vector3(t, size.y, 0.1), frame)
	_box(win, Vector3(size.x / 2.0 + t / 2.0, 0, 0.05), Vector3(t, size.y, 0.1), frame)
	_box(win, Vector3(0, 0, 0.05), Vector3(0.05, size.y, 0.06), frame)
	_box(win, Vector3(0, 0, 0.05), Vector3(size.x, 0.05, 0.06), frame)
	_box(win, Vector3(0, -size.y / 2.0 - t - 0.03, 0.13), Vector3(size.x + 0.5, 0.06, 0.28), cream_color.darkened(0.35))
	if blinds:
		# Mành cuốn kéo xuống nửa cửa: các nan ngang mỏng, thanh nặng ở dưới cùng.
		var drop := size.y * 0.55
		var top := size.y / 2.0
		var n := int(drop / 0.09)
		for i in n:
			_box(win, Vector3(0, top - 0.05 - i * 0.09, 0.1), Vector3(size.x - 0.04, 0.05, 0.025), cream_color.darkened(0.12))
		_box(win, Vector3(0, top - drop - 0.02, 0.1), Vector3(size.x - 0.02, 0.06, 0.04), wood_dark_color)
		_box(win, Vector3(0, top + 0.03, 0.1), Vector3(size.x + 0.1, 0.08, 0.08), wood_dark_color)
		_cylinder(win, Vector3(size.x / 2.0 - 0.15, top - drop / 2.0 - 0.3, 0.12), 0.008, drop + 0.6, cream_color.darkened(0.3))


## Vệt trăng lọt qua nan mành xuống sàn: các dải sáng xanh nhạt, càng xa cửa càng mờ.
## `origin` là điểm sát tường ngay trước cửa sổ; dải trải về +X.
func _moon_stripes(parent: Node3D, origin: Vector3, width: float) -> void:
	for i in 5:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = Color(moon_color, 0.2 - i * 0.034)
		mat.disable_receive_shadows = true
		var m := BoxMesh.new()
		m.size = Vector3(0.3, 0.01, width)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.position = origin + Vector3(i * 0.66, 0.022, 0.0)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)


# --- Dấu vết hiện trường -----------------------------------------------------------

## Vài chi tiết kể chuyện nhẹ nhàng, không có va chạm (không cản đường đi): ghế đổ, giấy tờ vương vãi,
## tách trà đổ, và cọc đánh số vật chứng đặt cạnh các manh mối.
func _build_crime_scene() -> void:
	var r := Node3D.new()
	r.name = "CrimeScene"
	add_child(r)
	# Ghế đẩu đổ ngang cạnh bàn trà.
	var stool := Node3D.new()
	stool.position = Vector3(-9.7, 0.23, 4.6)
	stool.rotation_degrees = Vector3(8.0, 25.0, 84.0)
	r.add_child(stool)
	_stool(stool, Vector3(0, -0.26, 0), false)
	_contact_shadow(r, Vector3(-9.7, 0.0, 4.6), Vector2(1.3, 0.8), 0.4)
	# Giấy tờ vương vãi trên sàn trước bàn lớn.
	var paper := Color(0.93, 0.90, 0.80)
	for p in [[-13.4, -3.1, 20.0], [-12.7, -3.55, -35.0], [-13.9, -3.7, 72.0], [-12.2, -2.95, 8.0]]:
		var sheet := _box(r, Vector3(p[0], 0.02, p[1]), Vector3(0.34, 0.012, 0.24), paper)
		sheet.rotation_degrees.y = p[2]
	var ink := _box(r, Vector3(-12.7, 0.03, -3.55), Vector3(0.22, 0.004, 0.02), Color(0.2, 0.2, 0.25))
	ink.rotation_degrees.y = -35.0
	# Tách trà đổ và vệt nước trà.
	var stain := _blob(r, Vector3(-10.1, 0.016, -2.1), Vector3(0.42, 0.006, 0.28), Color(0.24, 0.13, 0.07))
	stain.rotation_degrees.y = 30.0
	var cup := _cylinder(r, Vector3(-10.6, 0.1, -1.9), 0.1, 0.17, Color(0.92, 0.9, 0.84), false, 0.0, Vector3(0, 0, PI / 2.0))
	cup.rotation_degrees.y = 20.0
	# Cọc đánh số vật chứng cạnh hai manh mối đầu tiên.
	_evidence_marker(r, Vector3(10.0, 0.0, -2.9), "1")
	_evidence_marker(r, Vector3(-0.8, 0.0, -4.3), "2")


## Toàn bộ vật chứng của màn: hình dáng tạm bằng khối đơn giản, kèm vùng tương tác (F hoặc chạm).
func _build_evidence() -> void:
	var r := Node3D.new()
	r.name = "Evidence"
	add_child(r)
	var paper := Color(0.93, 0.90, 0.80)
	var steel := Color(0.34, 0.36, 0.38)

	# Sân sau: tàn thuốc cạnh cọc số 1.
	var butt := Vector3(10.35, 0.04, -2.9)
	_cylinder(r, butt, 0.03, 0.2, paper, false, 0.3, Vector3(0, 0, PI / 2.0))
	_cylinder(r, butt + Vector3(0.12, 0, 0), 0.031, 0.06, Color(0.82, 0.55, 0.25), false, 0.3, Vector3(0, 0, PI / 2.0))
	_evidence(&"clue_cigar_butt", "Tàn thuốc lá", butt)

	# Nhà bếp: mảnh vải xám cạnh cọc số 2.
	var cloth := Vector3(-0.45, 0.03, -4.3)
	_box(r, cloth, Vector3(0.3, 0.03, 0.2), Color(0.55, 0.57, 0.6), false, 0.2)
	_evidence(&"clue_torn_cloth", "Mảnh vải rách", cloth)

	# Phòng khách: két sắt sát tường Tây, kèm dấu chân chỉ hiện khi rọi đèn pin.
	var safe := Vector3(-17.3, 0.38, -6.8)
	_box(r, safe, Vector3(0.7, 0.76, 0.72), steel, true)
	_cylinder(r, safe + Vector3(0.38, 0.04, 0), 0.14, 0.03, Color(0.74, 0.72, 0.62), false, 0.0, Vector3(0, 0, PI / 2.0))
	_evidence(&"clue_office_safe", "Két sắt", safe)
	_evidence_marker(r, Vector3(-16.5, 0.0, -6.2), "3")
	var foot := LightReveal.new()
	foot.display_name = "Dấu chân lạ"
	foot.position = Vector3(-16.2, 0.0, -7.2)
	foot.add_to_group("light_reveal")
	var fv := SoftProp.new()
	fv.name = "Visual"
	fv.look = SoftProp.Look.FOOTPRINT
	foot.add_child(fv)
	add_child(foot)
	for n in foot.find_children("*", "MeshInstance3D", true, false):
		n.set_meta("no_merge", true)

	# Phòng khách: tập hồ sơ trên bàn lớn.
	var folder := Vector3(-12.8, 0.83, -5.3)
	_box(r, folder, Vector3(0.45, 0.05, 0.6), Color(0.78, 0.65, 0.42))
	_box(r, folder + Vector3(0.02, 0.035, 0), Vector3(0.38, 0.015, 0.52), paper, false, 0.2)
	_evidence(&"clue_office_folder", "Tập hồ sơ", folder)
	_evidence_marker(r, Vector3(-13.6, 0.82, -5.3), "4")

	# Phòng khách: điện thoại bàn trên tủ tivi.
	var phone := Vector3(-7.45, 0.77, -8.25)
	_box(r, phone, Vector3(0.3, 0.12, 0.24), Color(0.06, 0.06, 0.07))
	_box(r, phone + Vector3(0, 0.1, -0.02), Vector3(0.36, 0.06, 0.08), Color(0.12, 0.12, 0.14))
	_evidence(&"clue_office_phone", "Điện thoại bàn", phone)
	_evidence_marker(r, Vector3(-7.4, 0.0, -7.5), "5")

	# Nhà bếp: ngăn kéo hé mở ở quầy phía Nam, trong có hộp diêm.
	var drawer := Vector3(1.6, 0.6, 5.72)
	_box(r, drawer, Vector3(0.7, 0.14, 0.4), wood_color)
	_box(r, drawer + Vector3(0, 0.1, 0), Vector3(0.18, 0.06, 0.12), Color(0.75, 0.2, 0.15), false, 0.3)
	_evidence(&"clue_office_drawer", "Ngăn kéo tủ bếp", drawer)
	_evidence_marker(r, Vector3(2.4, 0.0, 5.4), "6")

	# Sân sau: tờ sơ đồ nối dây đỏ đặt trên thùng gỗ.
	var chart := Vector3(15.2, 0.52, -6.4)
	_box(r, Vector3(15.2, 0.25, -6.4), Vector3(0.8, 0.5, 0.7), wood_dark_color, true)
	_box(r, chart, Vector3(0.6, 0.02, 0.48), paper, false, 0.3)
	_box(r, chart + Vector3(0, 0.015, 0), Vector3(0.46, 0.008, 0.025), Color(0.8, 0.09, 0.09), false, 0.5)
	_box(r, chart + Vector3(0.05, 0.015, 0.08), Vector3(0.025, 0.008, 0.26), Color(0.8, 0.09, 0.09), false, 0.5)
	_evidence(&"clue_office_board", "Sơ đồ dây đỏ", chart)
	_evidence_marker(r, Vector3(14.4, 0.0, -5.8), "7")

	# Vật đối chiếu: đồ trong nhà để so với vật chứng (không vào túi).
	var pack := Vector3(-6.9, 0.64, -3.0)
	_box(r, pack, Vector3(0.14, 0.05, 0.22), Color(0.85, 0.85, 0.82), false, 0.2)
	_cylinder(r, pack + Vector3(0, 0, 0.35), 0.13, 0.05, steel)
	_evidence(&"ref_cigarettes", "Thuốc của gia chủ", pack)

	var coats := Vector3(-16.0, 1.5, 8.9)
	_box(r, coats + Vector3(0, 0.45, 0), Vector3(1.6, 0.06, 0.08), wood_color)
	for i in 3:
		_box(r, coats + Vector3(-0.5 + i * 0.5, 0, 0), Vector3(0.38, 0.8, 0.12), Color(0.52, 0.45, 0.3) if i < 2 else Color(0.2, 0.35, 0.42))
	_evidence(&"ref_coats", "Áo trên móc", Vector3(-16.0, 1.0, 8.5))

	var tools_box := Vector3(0.6, 1.06, -8.3)
	_box(r, tools_box, Vector3(0.55, 0.22, 0.3), Color(0.65, 0.18, 0.14))
	_box(r, tools_box + Vector3(0, 0.14, 0), Vector3(0.3, 0.05, 0.05), steel)
	_evidence(&"ref_toolbox", "Hộp đồ nghề", tools_box)

	var index_sheet := Vector3(-9.4, 0.72, -8.2)
	_box(r, index_sheet, Vector3(0.28, 0.012, 0.38), paper, false, 0.3)
	_evidence(&"ref_file_index", "Mục lục hồ sơ", index_sheet)


func _evidence(id: StringName, label: String, pos: Vector3) -> void:
	var it := Interactable.new()
	it.name = String(id)
	it.clue_id = id
	it.display_name = label
	it.reach = 3.2
	it.position = pos
	it.add_to_group("interactable")
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.0, 0.8, 1.0)
	cs.shape = bs
	it.add_child(cs)
	add_child(it)


## Cọc vật chứng màu vàng hình chữ A kèm số nổi (luôn xoay mặt về phía camera).
func _evidence_marker(parent: Node3D, pos: Vector3, label: String) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = 45.0
	parent.add_child(root)
	_contact_shadow(root, Vector3.ZERO, Vector2(0.32, 0.32), 0.4)
	var m := PrismMesh.new()
	m.size = Vector3(0.22, 0.30, 0.13)
	var mi := _mesh_node(root, m, Color(0.98, 0.78, 0.12), Vector3(0, 0.15, 0), 0.25)
	mi.name = "Tent"
	var l := Label3D.new()
	l.text = label
	l.font = load("res://art/fonts/BlackOpsOne-Regular.ttf") as Font
	l.font_size = 64
	l.pixel_size = 0.0028
	l.outline_size = 12
	l.modulate = Color(1.0, 0.95, 0.75)
	l.outline_modulate = Color(0.12, 0.08, 0.05)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0, 0.45, 0)
	root.add_child(l)


# --- Hàm hỗ trợ dựng mesh -------------------------------------------------------------------

func _light(parent: Node3D, pos: Vector3, color: Color, energy: float, light_range: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.shadow_enabled = false
	parent.add_child(l)
	_all_lights.append(l)
	return l


## Đèn rọi chiếu thẳng xuống. Chỉ bật bóng đổ cho vài đèn then chốt (bóng đổ tốn máy trên điện thoại).
func _spot(parent: Node3D, pos: Vector3, color: Color, energy: float, light_range: float, angle_deg: float,
		shadow := false) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.position = pos
	l.rotation_degrees.x = -90.0
	l.light_color = color
	l.light_energy = energy
	l.spot_range = light_range
	l.spot_angle = angle_deg
	l.spot_attenuation = 0.8
	l.shadow_enabled = shadow
	l.shadow_bias = 0.06
	l.shadow_blur = 1.6
	parent.add_child(l)
	return l


## Vệt tối mềm dưới chân đồ vật để chúng "chạm đất" (thay cho SSAO, vốn không có ở renderer Compatibility).
## `pos` chỉ dùng x, z (đặt ở y = 0.012); parent phải nằm ở độ cao sàn.
func _contact_shadow(parent: Node3D, pos: Vector3, size_xz: Vector2, strength := 0.55) -> void:
	if _contact_tex == null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		grad.colors = PackedColorArray([Color(0, 0, 0, 1.0), Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.0)])
		var gt := GradientTexture2D.new()
		gt.gradient = grad
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		_contact_tex = gt
	var key := "contact|%s" % strength
	var mat: StandardMaterial3D = _mat_cache.get(key)
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = _contact_tex
		mat.albedo_color = Color(0.02, 0.02, 0.05, strength)
		mat.disable_receive_shadows = true
		_mat_cache[key] = mat
	var pm := PlaneMesh.new()
	pm.size = size_xz
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position = Vector3(pos.x, 0.012, pos.z)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, solid := false, emission := 0.0) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var mi := _mesh_node(parent, m, color, pos, emission)
	if solid:
		_add_solid(parent, pos, size)
		if pos.y - size.y / 2.0 < 0.12:
			_contact_shadow(parent, pos, Vector2(size.x, size.z) + Vector2(0.7, 0.7))
	return mi


func _cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, solid := false,
		emission := 0.0, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = 12
	m.rings = 1
	var mi := _mesh_node(parent, m, color, pos, emission)
	mi.rotation = rot
	if solid:
		_add_solid(parent, pos, Vector3(radius * 2.0, height, radius * 2.0))
		if pos.y - height / 2.0 < 0.12:
			_contact_shadow(parent, pos, Vector2(radius * 2.0 + 0.7, radius * 2.0 + 0.7))
	return mi


func _blob(parent: Node3D, pos: Vector3, radii: Vector3, color: Color, solid := false, emission := 0.0) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 10
	m.rings = 5
	var mi := _mesh_node(parent, m, color, pos, emission)
	mi.scale = radii
	if solid:
		_add_solid(parent, pos, radii * 2.0)
	return mi


func _mesh_node(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3, emission: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.set_surface_override_material(0, _material(color, emission))
	parent.add_child(mi)
	return mi


func _material(color: Color, emission: float) -> StandardMaterial3D:
	var key := "%s|%s" % [color.to_html(true), emission]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission
	_mat_cache[key] = mat
	return mat


## Va chạm hình hộp cho đồ lớn (nhân vật không đi xuyên được). Tính theo toạ độ của parent.
func _add_solid(parent: Node3D, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.input_ray_pickable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, maxf(size.y, 1.0), size.z)
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	if size.y > 0.3:
		var sh := BlobShadow.make(Vector2(size.x, size.z))
		sh.position = Vector3(pos.x, 0.045, pos.z)
		parent.add_child(sh)
