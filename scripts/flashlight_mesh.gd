class_name FlashlightMesh
extends RefCounted
## Mô hình đèn pin vàng dựng bằng mesh gốc Godot (không dùng asset ngoài), dùng chung cho
## đèn cầm tay góc nhìn thứ nhất (FlashlightViewmodel) và đèn trên mô hình nhân vật (DetectiveModel).
##
## Quy ước toạ độ cục bộ: thân đèn nằm dọc trục Y, ĐẦU đèn (kính) ở phía -Y, đuôi ở +Y.
## Nút bấm đen nằm ở phía -Z ("mặt trên"). Kính đèn nằm ở y = LENS_Y.
## Dựng kèm bàn tay (ngón cuộn quanh thân, ngón cái đặt trên nút) và ống tay áo khi `with_hand = true`.

const LENS_Y := -0.268

const YELLOW := Color(1.0, 0.76, 0.10)
const YELLOW_DARK := Color(0.86, 0.56, 0.06)
const NAVY := Color(0.11, 0.15, 0.30)
const NAVY_LIGHT := Color(0.20, 0.26, 0.46)
const BLACK := Color(0.06, 0.06, 0.07)
const LENS_COLOR := Color(1.0, 0.95, 0.70)

static var _mat_cache: Dictionary = {}


## Dựng đèn (và tay nếu cần) làm con của `parent`. Trả về node gốc "Torch"; node con "Lens" nằm đúng tâm kính,
## node con "Button" là nút bấm (để làm hoạt ảnh ấn nút).
static func build(parent: Node3D, with_hand := false, skin := Color(0.96, 0.76, 0.60),
		sleeve := Color(0.64, 0.46, 0.28), cuff := Color(0.50, 0.34, 0.19)) -> Node3D:
	var root := Node3D.new()
	root.name = "Torch"
	parent.add_child(root)

	# Thân vàng thon dần về phía đầu, hai đai chống trượt sẫm màu.
	_cyl(root, 0.033, 0.037, 0.215, YELLOW, Vector3(0.0, -0.005, 0.0), 0.42)
	for y in [-0.02, 0.025, 0.07]:
		_cyl(root, 0.0372, 0.0372, 0.011, YELLOW_DARK, Vector3(0.0, y, 0.0), 0.8)
	# Đuôi xanh navy tròn, có vòng đệm.
	_blob(root, Vector3(0.036, 0.022, 0.036), NAVY, Vector3(0.0, 0.1, 0.0))
	_cyl(root, 0.039, 0.039, 0.008, NAVY_LIGHT, Vector3(0.0, 0.088, 0.0), 0.5)
	# Cổ đèn loe ra thành đầu: các gân xanh navy xen kẽ.
	_cyl(root, 0.040, 0.036, 0.022, NAVY, Vector3(0.0, -0.122, 0.0), 0.5)
	for i in 5:
		var r := 0.053 if i % 2 == 0 else 0.0495
		_cyl(root, r, r, 0.011, NAVY if i % 2 == 0 else NAVY_LIGHT, Vector3(0.0, -0.145 - i * 0.0115, 0.0), 0.5)
	# Mặt loe: nón ngược, vành bạc, kính phát sáng.
	_cyl(root, 0.064, 0.053, 0.028, NAVY, Vector3(0.0, -0.2285, 0.0), 0.5)
	_cyl(root, 0.0655, 0.0655, 0.006, Color(0.62, 0.66, 0.72), Vector3(0.0, -0.2445, 0.0), 0.25)
	var lens := _cyl(root, 0.052, 0.052, 0.008, LENS_COLOR, Vector3(0.0, -0.2625, 0.0), 1.0, 2.4)
	lens.name = "LensGlass"
	_cyl(root, 0.025, 0.025, 0.004, Color(1.0, 1.0, 0.92), Vector3(0.0, -0.2665, 0.0), 1.0, 3.0)
	var lens_point := Marker3D.new()
	lens_point.name = "Lens"
	lens_point.position = Vector3(0.0, LENS_Y, 0.0)
	root.add_child(lens_point)

	# Nút bấm đen trên mặt trên (-Z), có đế.
	var button := Node3D.new()
	button.name = "Button"
	button.position = Vector3(0.0, -0.07, -0.038)
	root.add_child(button)
	var base := _box(button, Vector3(0.026, 0.046, 0.008), YELLOW_DARK, Vector3.ZERO, 0.7)
	base.name = "ButtonBase"
	_box(button, Vector3(0.017, 0.03, 0.011), BLACK, Vector3(0.0, 0.0, -0.007), 0.35)

	if with_hand:
		_build_hand(root, skin, sleeve, cuff)
	return root


## Bàn tay trái cầm đèn từ phía dưới-phải: bàn tay ôm thân, bốn ngón cuộn qua mặt trên sang bên trái,
## ngón cái đặt dọc theo mặt trên cạnh nút; cổ tay nối ống tay áo măng tô kéo chéo về phía người nhìn.
static func _build_hand(root: Node3D, skin: Color, sleeve: Color, cuff: Color) -> void:
	var hand := Node3D.new()
	hand.name = "Hand"
	root.add_child(hand)
	# Mu bàn tay + lòng bàn tay (phía +X/+Z của thân).
	_blob(hand, Vector3(0.036, 0.058, 0.034), skin, Vector3(0.036, 0.012, 0.018), Vector3(0.0, 0.0, 0.25), 0.9)
	_blob(hand, Vector3(0.030, 0.050, 0.030), skin, Vector3(0.022, 0.016, 0.034), Vector3.ZERO, 0.9)
	# Bốn ngón: ống cong quanh thân, từ mu bàn tay (phi ~ +50 độ) qua mặt trên (-90) sang trái (~ -165).
	var finger_y: Array[float] = [-0.043, -0.019, 0.005, 0.029]
	var finger_len: Array[float] = [0.86, 1.0, 0.95, 0.8]
	for i in 4:
		var pts := PackedVector3Array()
		var steps := 9
		var a0 := deg_to_rad(52.0)
		var a1 := deg_to_rad(52.0 - 215.0 * finger_len[i])
		for s in steps + 1:
			var t := float(s) / float(steps)
			var a := lerpf(a0, a1, t)
			var rad := 0.0452 - 0.0022 * t
			pts.append(Vector3(cos(a) * rad, finger_y[i] + 0.0015 * t, sin(a) * rad))
		var finger := _tube(pts, 0.0112 - 0.0006 * i if i < 3 else 0.0098, skin)
		finger.name = "Finger%d" % (i + 1)
		hand.add_child(finger)
		# Đầu ngón tròn.
		var tip := pts[pts.size() - 1]
		_blob(hand, Vector3(0.0112, 0.0112, 0.0112), skin, tip, Vector3.ZERO, 0.9)
	# Ngón cái: từ gốc ngón cái (bên phải) vắt lên mặt trên, mũi chạm gần nút bấm.
	var thumb_pts := PackedVector3Array([
		Vector3(0.062, 0.046, 0.004), Vector3(0.050, 0.022, -0.022), Vector3(0.030, -0.005, -0.043),
		Vector3(0.016, -0.034, -0.050), Vector3(0.011, -0.052, -0.047)])
	hand.add_child(_tube(thumb_pts, 0.0125, skin))
	_blob(hand, Vector3(0.0125, 0.0125, 0.0125), skin, thumb_pts[thumb_pts.size() - 1], Vector3.ZERO, 0.9)

	# Cổ tay và ống tay áo: kéo dọc theo hướng cẳng tay (ra sau, sang phải, xuống dưới theo hệ đèn).
	var wrist := Vector3(0.060, 0.062, 0.030)
	var dir := Vector3(0.50, 0.62, 0.60).normalized()
	var forearm := Node3D.new()
	forearm.name = "Forearm"
	forearm.position = wrist
	hand.add_child(forearm)
	forearm.basis = Basis.looking_at(-dir, Vector3.UP) * Basis(Vector3.RIGHT, PI / 2.0)   # trục Y của node chạy dọc dir
	_cyl(forearm, 0.036, 0.040, 0.08, skin, Vector3(0.0, 0.02, 0.0), 0.9)
	_cyl(forearm, 0.052, 0.048, 0.060, cuff, Vector3(0.0, 0.085, 0.0), 1.0)            # gấu tay áo xắn
	_cyl(forearm, 0.066, 0.056, 0.30, sleeve, Vector3(0.0, 0.265, 0.0), 1.0)           # ống tay áo


# --- Hàm hỗ trợ -----------------------------------------------------------------

static func _material(color: Color, rough := 0.7, emission := 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [color.to_html(true), rough, emission]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic_specular = 0.2
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission
	_mat_cache[key] = mat
	return mat


static func _cyl(parent: Node3D, top_r: float, bottom_r: float, height: float, color: Color, pos: Vector3,
		rough := 0.7, emission := 0.0) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = height
	m.radial_segments = 20
	m.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.material_override = _material(color, rough, emission)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _box(parent: Node3D, size: Vector3, color: Color, pos: Vector3, rough := 0.7) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.material_override = _material(color, rough)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _blob(parent: Node3D, radii: Vector3, color: Color, pos: Vector3, rot := Vector3.ZERO,
		rough := 0.7) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 16
	m.rings = 8
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation = rot
	mi.scale = radii
	mi.material_override = _material(color, rough)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Ống tròn đi qua các điểm (cho ngón tay). Mặt cắt `sides` cạnh, có nắp hai đầu.
static func _tube(points: PackedVector3Array, radius: float, color: Color, sides := 10) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var n := points.size()
	for i in n:
		var tangent: Vector3
		if i == 0:
			tangent = points[1] - points[0]
		elif i == n - 1:
			tangent = points[i] - points[i - 1]
		else:
			tangent = points[i + 1] - points[i - 1]
		tangent = tangent.normalized()
		var ref := Vector3.UP if absf(tangent.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		var side := tangent.cross(ref).normalized()
		var up := side.cross(tangent).normalized()
		for j in sides:
			var a := TAU * float(j) / float(sides)
			var normal := side * cos(a) + up * sin(a)
			verts.append(points[i] + normal * radius)
			normals.append(normal)
	for i in n - 1:
		for j in sides:
			var j2 := (j + 1) % sides
			var a := i * sides + j
			var b := i * sides + j2
			var c := (i + 1) * sides + j
			var d := (i + 1) * sides + j2
			indices.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _material(color, 0.9)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
