extends Control
# A small fitness bar: green when fresh, amber when tired, red when exhausted.

const FT = preload("res://scripts/fitness.gd")
var v := 100.0


func setup(p: Dictionary, w := 52.0, h := 9.0) -> Control:
	v = FT.fresh(p)
	custom_minimum_size = Vector2(w, h)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_text = "Fitness %d%%" % int(v)
	return self


func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.1) if not UI.light else Color(0, 0, 0, 0.1))
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(v / 100.0, 0.0, 1.0), size.y)), FT.colour(v))
