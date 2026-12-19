class_name HouseDecor
extends Node3D
## Môi trường nhà phố Việt Nam cho khu vực điều tra: sàn, tường, đồ nội thất, đèn điểm.
## Dựng bằng mesh gốc Godot (nhẵn mịn, không viền, cùng bảng màu ấm với đồ vật), không dùng asset ngoài.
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
@export var lamp_energy := 2.2
@export var lamp_range := 10.0

const DOOR_X := 6.0
const DOOR_HALF_GAP := 1.5
const DOOR_OPEN_ANGLE := deg_to_rad(85.0)
const DOOR_SPEED := 7.0

var _mat_cache: Dictionary = {}
var _door_leaves: Array[Node3D] = []   # [cánh phía -Z, cánh phía +Z]
var _door_angle := 0.0                 # góc mở hiện tại (có dấu: + là đẩy về phía sân)
var _player: Node3D
## Đèn theo phòng: room -> [{light, mat, energy, emission}]. Công tắc bật/tắt cả nhóm.
var _lamps: Dictionary = {}
var _lamp_tweens: Dictionary = {}


func _ready() -> void:
	_style_floors()
	_style_walls()
	_build_living_room()
	_build_kitchen()
	_build_garden()
	_build_garden_door()
	_build_entrance()
	_build_switches()


func _process(delta: float) -> void:
	_update_garden_door(delta)


# --- Sàn và tường ------------------------------------------------------------------

func _style_floors() -> void:
	var floors := get_node_or_null("../Floors")
	if floors == null:
		return
	# Phòng khách: sàn gỗ ván dọc.
	var planks := _texture([
		[Color(0.50, 0.32, 0.18), Color(0.45, 0.28, 0.16), Color(0.53, 0.35, 0.20), Color(0.47, 0.30, 0.17),
		Color(0.51, 0.33, 0.19), Color(0.44, 0.27, 0.15), Color(0.54, 0.36, 0.21), Color(0.48, 0.31, 0.18)]])
	_set_floor(floors, "Floor1", planks, Vector2(1.5, 1.0))
	# Nhà bếp: gạch men ô caro kem và xanh ngọc.
	var tile_a := Color(0.62, 0.56, 0.45)
	var tile_b := Color(0.22, 0.40, 0.41)
	var tiles := _texture([[tile_a, tile_b], [tile_b, tile_a]])
	_set_floor(floors, "Floor2", tiles, Vector2(4.0, 6.0))
	# Sân sau: nền xi măng lẫn mảng cỏ.
	var g1 := Color(0.27, 0.42, 0.27)
	var g2 := Color(0.24, 0.38, 0.25)
	var c1 := Color(0.46, 0.45, 0.42)
	var yard := _texture([[g1, g2, c1, g1], [g2, g1, g2, g2], [c1, g2, g1, c1], [g1, c1, g2, g1]])
	_set_floor(floors, "Floor3", yard, Vector2(3.0, 4.5))


func _set_floor(floors: Node, node_name: String, tex: Texture2D, uv_scale: Vector2) -> void:
	var mi := floors.get_node_or_null(node_name) as MeshInstance3D
	if mi == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mi.set_surface_override_material(0, mat)


func _texture(rows: Array) -> ImageTexture:
	var h := rows.size()
	var w: int = rows[0].size()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, rows[y][x])
	return ImageTexture.create_from_image(img)


func _style_walls() -> void:
	var walls := get_node_or_null("../Walls")
	if walls == null:
		return
	# Hai tường phía xa camera (Bắc và Tây) cao lên cho có cảm giác căn phòng; các tường còn lại giữ thấp.
	for tall in ["OuterNorth", "OuterWest"]:
		var mesh := walls.get_node_or_null("%s/Mesh" % tall) as MeshInstance3D
		if mesh != null:
			mesh.scale = Vector3(1, 2.6, 1)
			mesh.position.y = 1.3
	# Phào chân tường và khung cửa.
	for room_x in [-12.0, 0.0, 12.0]:
		_box(self, Vector3(room_x, 0.1, -ROOM_D / 2.0 + 0.3), Vector3(ROOM_W, 0.2, 0.1), trim_color)
	for x in [-6.0, 6.0]:
		for z in [-1.5, 1.5]:
			_box(self, Vector3(x, 0.8, z), Vector3(0.7, 1.6, 0.7), wood_dark_color)
	# Ngưỡng cửa: dải gỗ sáng trên sàn.
	for x in [-6.0, 6.0]:
		_box(self, Vector3(x, 0.01, 0.0), Vector3(0.7, 0.02, 3.0), wood_color)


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
	# Bồn rửa trên quầy phía nam (quầy gỗ có sẵn): chậu, vòi, nồi cơm.
	_box(r, Vector3(-0.6, 0.93, 6.5), Vector3(1.0, 0.05, 0.8), steel_color)
	_box(r, Vector3(-0.6, 1.2, 6.9), Vector3(0.06, 0.5, 0.06), steel_color)
	_box(r, Vector3(-0.6, 1.42, 6.75), Vector3(0.06, 0.06, 0.3), steel_color)
	_cylinder(r, Vector3(2.6, 1.08, 6.5), 0.28, 0.32, cream_color)
	_cylinder(r, Vector3(2.6, 1.28, 6.5), 0.2, 0.1, steel_color)
	# Thùng rác và chậu rau thơm cạnh cửa sân sau.
	_cylinder(r, Vector3(4.9, 0.35, 6.9), 0.3, 0.7, teal_color.darkened(0.25), true)
	_plant(r, Vector3(5.0, 0, -6.0), 0.5)


func _stool(parent: Node3D, pos: Vector3) -> void:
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
		_cylinder(r, Vector3(7.0 + i * 1.3, 0.02, 0.0), 0.5, 0.04, Color(0.62, 0.60, 0.56))
	# Cây chuối và cây ổi ở góc phía xa; hàng chậu dọc tường bắc.
	_tree(r, Vector3(8.0, 0, -7.6), true)
	_tree(r, Vector3(14.8, 0, -8.0), false)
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


func _pot(parent: Node3D, pos: Vector3) -> void:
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


# --- Đèn bật/tắt và công tắc ------------------------------------------------------------

func _register_lamp(room: StringName, light: OmniLight3D, shade: MeshInstance3D) -> void:
	if room == &"":
		return
	# Mỗi chụp đèn dùng bản sao vật liệu riêng để tắt được độc lập.
	var mat := (shade.get_surface_override_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	shade.set_surface_override_material(0, mat)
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
		var l: OmniLight3D = lamp["light"]
		var m: StandardMaterial3D = lamp["mat"]
		tw.tween_property(l, "light_energy", lamp["energy"] if lit else 0.0, 0.25)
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
	for i in 24:
		_box(r, Vector3(-17.7 + i * 0.5, 0.62, 14.15), Vector3(0.05, 0.85, 0.05), steel_color.darkened(0.45))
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


# --- Hàm hỗ trợ dựng mesh -------------------------------------------------------------------

func _light(parent: Node3D, pos: Vector3, color: Color, energy: float, light_range: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.shadow_enabled = false
	parent.add_child(l)
	return l


func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, solid := false, emission := 0.0) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var mi := _mesh_node(parent, m, color, pos, emission)
	if solid:
		_add_solid(parent, pos, size)
	return mi


func _cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, solid := false,
		emission := 0.0, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = 20
	m.rings = 1
	var mi := _mesh_node(parent, m, color, pos, emission)
	mi.rotation = rot
	if solid:
		_add_solid(parent, pos, Vector3(radius * 2.0, height, radius * 2.0))
	return mi


func _blob(parent: Node3D, pos: Vector3, radii: Vector3, color: Color, solid := false, emission := 0.0) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 16
	m.rings = 8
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
