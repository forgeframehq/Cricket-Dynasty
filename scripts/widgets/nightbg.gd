extends Control
# The page: flat paper on the light skin; on dark skins: a floodlit pitch-dark gradient, faint light beams and the boundary rope.


func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw():
	if UI.light:
		draw_rect(Rect2(Vector2.ZERO, size), UI.BG)
		return
	var top = UI.TOPC
	var bot = UI.BG.darkened(0.55)
	var n = 24
	for i in n:
		var y0 = size.y * i / n
		draw_rect(Rect2(0, y0, size.x, size.y / n + 1), top.lerp(bot, pow(float(i) / (n - 1), 0.8)))
	for k in 3:
		var x0 = size.x * (0.2 + k * 0.33)
		draw_colored_polygon(PackedVector2Array([Vector2(x0 - 30, -10), Vector2(x0 + 30, -10), Vector2(x0 + 260, size.y), Vector2(x0 - 140, size.y)]), Color(1, 1, 1, 0.02))
	draw_arc(Vector2(size.x / 2, size.y * 2.1), size.y * 1.75, PI * 1.2, PI * 1.8, 96, Color(1, 1, 1, 0.05), 2, true)
