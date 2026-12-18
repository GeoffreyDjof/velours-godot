extends Control

# Le même ciel borde la phrase de chaque soir et le titre du matin.
const GOLD := Color("ebc272")

@export var title := false


func _draw() -> void:
	var center := size * 0.5
	if title:
		_moon(center)
		_star(center + Vector2(17, -8), 8)
		_star(center + Vector2(4, -26), 3)
	for side: int in [-1, 1]:
		var axis := Vector2.RIGHT * side
		var offset := 58 if title else 91
		_star(center + axis * offset, 5)
		draw_line(center + axis * (offset + 14), center + axis * (size.x * 0.47), GOLD, 1.2, true)


func _moon(center: Vector2) -> void:
	var points := PackedVector2Array()
	for i in 65:
		points.append(center + Vector2.from_angle(lerpf(0.35, 4.65, i / 64.0)) * 29)
	var hollow := center + Vector2(15, -12)
	var a := points[-1] - hollow
	var b := points[0] - hollow
	for i in range(1, 48):
		var angle := lerpf(a.angle() + TAU, b.angle(), i / 48.0)
		points.append(hollow + Vector2.from_angle(angle) * lerpf(a.length(), b.length(), i / 48.0))
	draw_colored_polygon(points, GOLD)


func _star(center: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for i in 8:
		var arm := Vector2.from_angle(i * PI / 4.0)
		points.append(center + arm * (radius if i % 2 == 0 else radius * 0.34))
	draw_colored_polygon(points, GOLD)
