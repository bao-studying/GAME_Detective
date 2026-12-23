class_name BulbIcon
extends Control
## Hình bóng đèn cho nút "Ý tưởng".


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := Vector2(size.x / 2.0, size.y * 0.4)
	draw_circle(c, size.x * 0.28, Color(1.0, 0.82, 0.25))
	draw_rect(Rect2(c.x - size.x * 0.13, c.y + size.x * 0.24, size.x * 0.26, size.y * 0.2), Color(0.7, 0.7, 0.72))
	for a in [-150.0, -90.0, -30.0]:
		var dir := Vector2.from_angle(deg_to_rad(a))
		draw_line(c + dir * size.x * 0.34, c + dir * size.x * 0.46, Color(1.0, 0.82, 0.25), 3.0)
