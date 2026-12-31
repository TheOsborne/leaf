extends Control
## The ornate frame around the king's words. Drawn to fit whatever size this node is.

const INK := Color(0.05, 0.09, 0.09, 0.93)
const GOLD := Color("c7a45f")
const PALE_GOLD := Color("e6cf95")
const LEAF := Color("626e50")
const NOTCH := 30.0


func _draw() -> void:
	var outer := _frame(0.0)
	draw_colored_polygon(outer, INK)
	_line(outer, GOLD, 5.0)
	_line(_frame(13.0), Color(GOLD, 0.6), 2.0)
	for corner in [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]:
		draw_circle(corner, 9.0, GOLD, true, -1.0, true)
		draw_circle(corner, 4.0, PALE_GOLD, true, -1.0, true)
	for side: float in [-1.0, 1.0]:
		var middle := Vector2(size.x / 2.0, 0)
		# Vines run out from the crest along the top edge, then curl.
		_curl(middle + Vector2(side * 150, -20), side, 20.0)
		_curl(middle + Vector2(side * 96, -14), side, 13.0)
		_leaf(middle + Vector2(side * 14, -4), Vector2(side * 62, -34), 15.0)
		_leaf(middle + Vector2(side * 10, -2), Vector2(side * 34, -56), 12.0)
		var end := Vector2(size.x / 2.0 + side * size.x / 2.0, size.y / 2.0)
		_leaf(end, Vector2(0, -44), 10.0)
		_leaf(end, Vector2(0, 44), 10.0)
		draw_circle(end, 8.0, GOLD, true, -1.0, true)
	_leaf(Vector2(size.x / 2.0, 2), Vector2(0, -72), 15.0)
	draw_circle(Vector2(size.x / 2.0, 0), 13.0, GOLD, true, -1.0, true)
	draw_circle(Vector2(size.x / 2.0, 0), 6.0, PALE_GOLD, true, -1.0, true)


## The box outline, with a round bite taken out of each corner.
func _frame(inset: float) -> PackedVector2Array:
	var box := Rect2(Vector2.ZERO, size).grow(-inset)
	var corners := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	var points := PackedVector2Array()
	for i in 4:
		for step in 9:
			points.append(corners[i] + Vector2.from_angle(PI / 2.0 * (i + 1 - step / 8.0)) * NOTCH)
	return points


func _line(points: PackedVector2Array, color: Color, width: float) -> void:
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, color, width, true)


func _curl(center: Vector2, side: float, radius: float) -> void:
	var points := PackedVector2Array([Vector2(center.x - side * radius * 2.6, 0)])
	for step in 33:
		var t := step / 32.0
		var spin := PI / 2.0 - t * PI * 2.7
		points.append(center + Vector2(cos(spin) * side, sin(spin)) * radius * (1.0 - t * 0.8))
	draw_polyline(points, GOLD, 4.0, true)
	draw_circle(points[-1], 4.0, PALE_GOLD, true, -1.0, true)


func _leaf(root: Vector2, reach: Vector2, width: float) -> void:
	var across := reach.orthogonal().normalized() * width
	var points := PackedVector2Array()
	for step in 11:
		points.append(root + reach * step / 10.0 + across * sin(PI * step / 10.0))
	for step in range(9, 0, -1):
		points.append(root + reach * step / 10.0 - across * sin(PI * step / 10.0))
	draw_colored_polygon(points, LEAF)
	_line(points, GOLD, 2.5)
	draw_line(root, root + reach * 0.8, GOLD, 2.0, true)
