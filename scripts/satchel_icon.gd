class_name SatchelIcon
extends Control
## Hình túi đeo chéo vẽ bằng code (không dùng ảnh ngoài): thân da nâu, nắp túi, khoá vàng và dây đeo vòng lên trên.

var leather := Color(0.58, 0.37, 0.18)
var flap := Color(0.45, 0.28, 0.13)
var gold := Color(0.95, 0.76, 0.28)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := minf(size.x, size.y) / 100.0
	var o := (size - Vector2(100, 100) * s) / 2.0
	# Dây đeo: đường cong Bezier bậc hai từ hai mép trên của túi lên đỉnh.
	var pts := PackedVector2Array()
	for i in 21:
		var t := i / 20.0
		var a := Vector2(28, 44).lerp(Vector2(50, -26), t)
		var b := Vector2(50, -26).lerp(Vector2(72, 44), t)
		pts.append(o + a.lerp(b, t) * s)
	draw_polyline(pts, flap.darkened(0.15), 5.5 * s, true)
	# Thân túi.
	var body := StyleBoxFlat.new()
	body.bg_color = leather
	body.set_corner_radius_all(int(9 * s))
	draw_style_box(body, Rect2(o + Vector2(14, 40) * s, Vector2(72, 50) * s))
	# Nắp túi: hình thang bo tròn phía dưới.
	var f := PackedVector2Array([
		o + Vector2(14, 40) * s, o + Vector2(86, 40) * s, o + Vector2(86, 62) * s,
		o + Vector2(68, 74) * s, o + Vector2(50, 78) * s, o + Vector2(32, 74) * s, o + Vector2(14, 62) * s])
	draw_colored_polygon(f, flap)
	draw_polyline(PackedVector2Array([o + Vector2(20, 46) * s, o + Vector2(80, 46) * s]), flap.lightened(0.25), 1.6 * s)
	# Khoá vàng.
	var buckle := StyleBoxFlat.new()
	buckle.bg_color = gold
	buckle.set_corner_radius_all(int(3 * s))
	draw_style_box(buckle, Rect2(o + Vector2(43, 62) * s, Vector2(14, 12) * s))
	draw_rect(Rect2(o + Vector2(47, 66) * s, Vector2(6, 4) * s), flap.darkened(0.3))
