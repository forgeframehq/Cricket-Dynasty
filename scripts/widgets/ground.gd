extends Control
# A cricket ground seen from above, drawn in code: outfield with mowing stripes, the 30-yard circle,
# the pitch, fielders as dots and the last ball's path. Also draws a wagon wheel of shots.
#
#   mode "live":  fielders (from the field preset), the batter's end, the last shot
#   mode "wheel": every shot of one batter or innings, coloured by runs
#   mode "title": decoration only, with floodlight glow

var mode := "live"
var field := 1                 # 0 attacking, 1 balanced, 2 defensive
var spin := false              # spinner on: keeper stands up, slips go
var lefty := false             # left-handed striker: the field mirrors
var shots: Array = []          # [pid, ang, dist, runs]
var last = null                # the last ball's [ang, dist, runs, wicket]
var anim := 1.0                # 0..1 progress of the last ball's path
var c1 := Color("38bdf8")
var c2 := Color("0b1530")
var lights := true
var art: Texture2D = null      # Sudhi's painted ground (day or night); the game draws fielders and the ball on top

# fielder spots as [angle, distance] from the striker's view: angle 0 = straight past the bowler, + = off side for a right-hander
const SPOTS = {
	0: [[2.6, 0.30], [2.4, 0.32], [2.25, 0.34], [1.6, 0.42], [0.9, 0.45], [-0.9, 0.45], [-1.6, 0.42], [-2.6, 0.85], [0.25, 0.42]],
	1: [[2.5, 0.34], [1.7, 0.45], [0.9, 0.48], [0.3, 0.90], [-0.3, 0.90], [-0.9, 0.48], [-1.6, 0.80], [-2.5, 0.88], [2.9, 0.88]],
	2: [[2.6, 0.90], [1.75, 0.92], [1.0, 0.93], [0.35, 0.94], [-0.35, 0.94], [-1.0, 0.93], [-1.75, 0.92], [-2.6, 0.90], [1.4, 0.48]],
}


func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func play_ball(ang: float, dist: float, runs: int, wkt: bool):
	last = [ang, dist, runs, wkt]
	anim = 0.0
	var tw = create_tween()
	tw.tween_method(func(v):
		anim = v
		queue_redraw(), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func set_view(f: int, sp: bool, lh: bool):
	field = f
	spin = sp
	lefty = lh
	queue_redraw()


func _geom() -> Array:
	# centre, radius x, radius y of the boundary
	var w = size.x
	var h = size.y
	if art != null:
		# measured on the painting: rope 0.470 of its width across, 0.452 up and down
		var S = min(w, h)
		return [Vector2(w / 2.0, h / 2.0), S * 0.470, S * 0.452]
	var ry = h * 0.47
	var rx = min(w * 0.47, ry * 1.08)
	return [Vector2(w / 2.0, h / 2.0), rx, ry]


func _pt(ang: float, dist: float, mirror := true) -> Vector2:
	# the striker stands near the bottom of the pitch; angle 0 points up the screen
	var g = _geom()
	var a = -ang if lefty and mirror else ang
	var o = g[0] + Vector2(0, g[2] * (0.17 if art != null else 0.12))
	var d = Vector2(sin(a) * g[1], -cos(a) * g[2]) * dist
	var p = o + d
	# keep inside the rope
	var rel = (p - g[0]) / Vector2(g[1], g[2])
	if rel.length() > 0.97:
		p = g[0] + rel.normalized() * 0.97 * Vector2(g[1], g[2])
	return p


func _ellipse(c: Vector2, rx: float, ry: float, n := 64) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in n + 1:
		var t = TAU * i / n
		pts.append(c + Vector2(cos(t) * rx, sin(t) * ry))
	return pts


func _draw():
	var g = _geom()
	var c = g[0]
	var rx = g[1]
	var ry = g[2]
	var pw = rx * 0.07
	var ph = ry * 0.36
	if art != null:
		var S = min(size.x, size.y)
		draw_texture_rect(art, Rect2(c - Vector2(S, S) / 2.0, Vector2(S, S)), false)
		ph = S * 0.187
		c = c + Vector2(0, -S * 0.009)
	else:
		_draw_plain(c, rx, ry, pw, ph)
	if mode == "title":
		return
	_draw_play(g[0], c, rx, ry, pw, ph)


func _draw_plain(c: Vector2, rx: float, ry: float, pw: float, ph: float):
	if lights and mode != "wheel":
		# floodlight glow from four pylons
		for k in 4:
			var a = PI / 4 + k * PI / 2
			var lp = c + Vector2(cos(a) * rx * 1.12, sin(a) * ry * 1.12)
			for i in 6:
				draw_circle(lp, 14.0 + i * 10.0, Color(1, 0.97, 0.85, 0.05))
			draw_circle(lp, 5.0, Color(1, 0.98, 0.9, 0.9))
	# stands ring
	draw_colored_polygon(_ellipse(c, rx * 1.06, ry * 1.06), Color(c2, 0.95))
	draw_polyline(_ellipse(c, rx * 1.06, ry * 1.06), Color(c1, 0.55), 2.0, true)
	# outfield with stripes
	var grass = Color("1f6a3a")
	draw_colored_polygon(_ellipse(c, rx, ry), grass)
	var n = 9
	for i in n:
		if i % 2 == 0:
			continue
		var y0 = c.y - ry + ry * 2.0 * i / n
		var y1 = c.y - ry + ry * 2.0 * (i + 1) / n
		var poly = PackedVector2Array()
		# a band clipped to the ellipse
		var steps = 10
		var left = PackedVector2Array()
		var right = PackedVector2Array()
		for j in steps + 1:
			var y = lerp(y0, y1, float(j) / steps)
			var t = clampf((y - c.y) / ry, -1.0, 1.0)
			var hw = rx * sqrt(max(0.0, 1.0 - t * t))
			left.append(Vector2(c.x - hw, y))
			right.append(Vector2(c.x + hw, y))
		right.reverse()
		poly.append_array(left)
		poly.append_array(right)
		if poly.size() >= 3:
			draw_colored_polygon(poly, Color(1, 1, 1, 0.045))
	# boundary rope
	draw_polyline(_ellipse(c, rx, ry), Color(1, 1, 1, 0.85), 2.0, true)
	# 30-yard circle
	_dashed_ellipse(c, rx * 0.5, ry * 0.5, Color(1, 1, 1, 0.4))
	# pitch
	draw_rect(Rect2(c.x - pw / 2, c.y - ph / 2, pw, ph), Color("c9b27c"))
	draw_line(Vector2(c.x - pw / 2, c.y - ph / 2 + ph * 0.08), Vector2(c.x + pw / 2, c.y - ph / 2 + ph * 0.08), Color.WHITE, 1.5)
	draw_line(Vector2(c.x - pw / 2, c.y + ph / 2 - ph * 0.08), Vector2(c.x + pw / 2, c.y + ph / 2 - ph * 0.08), Color.WHITE, 1.5)



func _draw_play(c0: Vector2, c: Vector2, rx: float, ry: float, pw: float, ph: float):
	if mode == "wheel":
		for s in shots:
			if s[3] <= 0:
				continue
			var col = Color("f6ad3c") if s[3] == 4 else (Color("ff5c72") if s[3] >= 6 else Color(1, 1, 1, 0.55))
			var o = _pt(0, 0)
			draw_line(o, _pt(s[1], s[2]), col, 2.0 if s[3] >= 4 else 1.2, true)
		return
	# fielders
	var spots = SPOTS.get(field, SPOTS[1])
	for i in spots.size():
		var sp = spots[i]
		var a = sp[0]
		var d = sp[1]
		if spin and i < 2 and field == 0:
			d = 0.22
		draw_circle(_pt(a, d), 7.0, Color(c1))
		draw_arc(_pt(a, d), 7.0, 0, TAU, 16, Color(1, 1, 1, 0.85) if art != null else Color(0, 0, 0, 0.4), 1.5)
	# bowler and keeper
	draw_circle(Vector2(c.x, c.y - ph / 2 - 10), 6.0, Color(c1).lightened(0.3))
	draw_circle(Vector2(c.x, c.y + ph / 2 + (8 if spin else 22)), 6.0, Color(c1).darkened(0.2))
	# batters
	draw_circle(Vector2(c.x + 5, c.y + ph / 2 - 4), 5.0, Color.WHITE)
	draw_circle(Vector2(c.x - 5, c.y - ph / 2 + 4), 5.0, Color(1, 1, 1, 0.7))
	# the last ball
	if last != null and last[1] > 0.0:
		var o = Vector2(c.x + 5, c.y + ph / 2 - 4)
		var e = _pt(last[0], last[1], false)
		var p = o.lerp(e, anim)
		var col = Color("ff5c72") if last[3] else (Color("f6ad3c") if last[2] == 4 else (Color("e9c46a") if last[2] >= 6 else Color.WHITE))
		draw_line(o, p, Color(col, 0.7), 2.0, true)
		draw_circle(p, 4.5, col)


func _dashed_ellipse(c: Vector2, rx: float, ry: float, col: Color):
	var n = 48
	for i in n:
		if i % 2 == 0:
			var t0 = TAU * i / n
			var t1 = TAU * (i + 1) / n
			draw_line(c + Vector2(cos(t0) * rx, sin(t0) * ry), c + Vector2(cos(t1) * rx, sin(t1) * ry), col, 1.5, true)
