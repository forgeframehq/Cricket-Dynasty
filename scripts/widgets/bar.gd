extends Control
# Progress bar, square with a forward lean (Match Night).

var frac := 0.5
var color := Color.WHITE
var bg := Color(1, 1, 1, 0.08)


func _draw():
	var sb = StyleBoxFlat.new()
	sb.skew = Vector2(0.6 if UI.slant else 0.0, 0)
	if not UI.slant:
		sb.set_corner_radius_all(int(min(3.0, size.y / 2.0)))
	sb.bg_color = bg
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	if frac > 0.0:
		var sf = StyleBoxFlat.new()
		sf.skew = Vector2(0.6 if UI.slant else 0.0, 0)
		if not UI.slant:
			sf.set_corner_radius_all(int(min(3.0, size.y / 2.0)))
		sf.bg_color = color
		draw_style_box(sf, Rect2(0, 0, max(size.y, size.x * frac), size.y))
