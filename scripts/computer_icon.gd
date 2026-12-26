class_name ComputerIcon
extends Control
## Biểu tượng nhỏ vẽ bằng nét cho giao diện máy tính (không cần file ảnh).

var kind := ""
var color := Color.WHITE


func _init(icon_kind := "", icon_color := Color.WHITE) -> void:
	kind = icon_kind
	color = icon_color
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := size
	var w := maxf(1.5, s.x * 0.08)
	match kind:
		"mail":
			var r := Rect2(s.x * 0.05, s.y * 0.18, s.x * 0.9, s.y * 0.64)
			draw_rect(r, color, false, w)
			draw_polyline([r.position, r.get_center() + Vector2(0, s.y * 0.06), Vector2(r.end.x, r.position.y)], color, w)
		"book":
			for side in [-1.0, 1.0]:
				var x: float = s.x * 0.5 + side * s.x * 0.45
				draw_polyline([Vector2(s.x * 0.5, s.y * 0.25), Vector2(x, s.y * 0.15), Vector2(x, s.y * 0.75),
						Vector2(s.x * 0.5, s.y * 0.85), Vector2(s.x * 0.5, s.y * 0.25)], color, w)
		"grid":
			for i in 4:
				draw_rect(Rect2(s * Vector2(0.1 + (i % 2) * 0.45, 0.1 + (i / 2) * 0.45), s * 0.35), color)
		"search":
			draw_arc(s * 0.42, s.x * 0.28, 0, TAU, 24, color, w)
			draw_line(s * 0.62, s * 0.9, color, w * 1.4)
		"file", "clipboard":
			draw_rect(Rect2(s.x * 0.18, s.y * 0.1, s.x * 0.64, s.y * 0.82), color, false, w)
			if kind == "clipboard":
				draw_rect(Rect2(s.x * 0.34, s.y * 0.02, s.x * 0.32, s.y * 0.14), color)
			for i in 3:
				var y: float = s.y * (0.36 + i * 0.18)
				draw_line(Vector2(s.x * 0.3, y), Vector2(s.x * 0.7, y), color, w * 0.8)
		"folder":
			draw_polyline([s * Vector2(0.08, 0.2), s * Vector2(0.4, 0.2), s * Vector2(0.5, 0.32), s * Vector2(0.92, 0.32),
					s * Vector2(0.92, 0.82), s * Vector2(0.08, 0.82), s * Vector2(0.08, 0.2)], color, w)
		"person":
			draw_arc(s * Vector2(0.5, 0.32), s.x * 0.18, 0, TAU, 20, color, w)
			draw_arc(s * Vector2(0.5, 0.95), s.x * 0.34, PI, TAU, 20, color, w)
		"clip":
			draw_arc(s * Vector2(0.5, 0.25), s.x * 0.22, PI, TAU, 12, color, w)
			draw_line(s * Vector2(0.28, 0.25), s * Vector2(0.28, 0.72), color, w)
			draw_line(s * Vector2(0.72, 0.25), s * Vector2(0.72, 0.8), color, w)
			draw_arc(s * Vector2(0.55, 0.8), s.x * 0.17, 0, PI, 12, color, w)
			draw_line(s * Vector2(0.38, 0.8), s * Vector2(0.38, 0.35), color, w)
		"send":
			draw_colored_polygon(PackedVector2Array([s * Vector2(0.05, 0.12), s * Vector2(0.95, 0.5),
					s * Vector2(0.05, 0.88), s * Vector2(0.28, 0.5)]), color)
		"wifi":
			for i in 3:
				draw_arc(s * Vector2(0.5, 0.82), s.x * (0.14 + i * 0.17), PI * 1.25, PI * 1.75, 12, color, w)
		"signal":
			for i in 4:
				var h: float = s.y * (0.28 + i * 0.22)
				draw_rect(Rect2(s.x * i * 0.26, s.y - h, s.x * 0.18, h), color)
		"emblem":
			_draw_emblem(color)


## Huy hiệu hư cấu của game: khiên viền vàng, ngôi sao giữa.
func _draw_emblem(tone: Color) -> void:
	var s := size
	var shield := PackedVector2Array([s * Vector2(0.5, 0.02), s * Vector2(0.95, 0.16), s * Vector2(0.9, 0.62),
			s * Vector2(0.5, 0.98), s * Vector2(0.1, 0.62), s * Vector2(0.05, 0.16), s * Vector2(0.5, 0.02)])
	draw_colored_polygon(shield.slice(0, 6), Color(0.45, 0.1, 0.08, tone.a))
	draw_polyline(shield, tone, maxf(1.5, s.x * 0.06))
	var star := PackedVector2Array()
	for i in 10:
		var r: float = s.x * (0.25 if i % 2 == 0 else 0.1)
		star.append(s * Vector2(0.5, 0.45) + Vector2.from_angle(-PI / 2 + i * PI / 5) * r)
	draw_colored_polygon(star, tone)
